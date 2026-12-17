@TestOn('browser')
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';
import 'package:google_places_sdk_flutter/src/internal/places_web_backend.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('direct compatibility policy permits Google HTTP operations', () async {
    late http.Request sentRequest;
    final backend = PlacesWebBackend(
      apiKey: 'browser-key',
      httpClient: MockClient((request) async {
        sentRequest = request;
        return http.Response(
          '{"name":"places/p/photos/x/media",'
          '"photoUri":"https://example.test/photo"}',
          200,
        );
      }),
    );

    await backend.fetchPhotoMedia(
      const PhotoMediaRequest(name: 'places/p/photos/x', maxWidthPx: 100),
    );

    expect(sentRequest.url.host, 'places.googleapis.com');
    expect(
      sentRequest.url.queryParameters.containsKey('key'),
      isFalse,
      reason: 'the API key authenticates via X-Goog-Api-Key, not the URL',
    );
    expect(sentRequest.headers['X-Goog-Api-Key'], 'browser-key');
    await backend.close();
  });

  test(
    'keyless web proxy routes autocomplete over authenticated REST',
    () async {
      late http.Request sentRequest;
      final backend = PlacesWebBackend(
        apiKey: '',
        proxyConfiguration: PlacesProxyConfiguration(
          placesEndpoint: Uri.parse('https://proxy.example.test/places/v1'),
          authentication: (_) => <String, String>{
            'Authorization': 'Bearer browser-token',
          },
        ),
        options: const PlacesClientOptions(
          web: PlacesWebOptions(
            fallbackPolicy: PlacesWebFallbackPolicy.proxyOnly,
          ),
        ),
        httpClient: MockClient((request) async {
          sentRequest = request;
          return http.Response(
            jsonEncode(<String, Object?>{
              'suggestions': <Object?>[
                <String, Object?>{
                  'placePrediction': <String, Object?>{
                    'placeId': 'place-1',
                    'text': <String, Object?>{'text': 'Coffee Lab'},
                  },
                },
              ],
            }),
            200,
          );
        }),
      );

      final suggestions = await backend.autocompleteSuggestions(
        const AutocompleteRequest(input: 'coffee'),
      );

      expect(suggestions.single, isA<PlaceSuggestion>());
      expect(sentRequest.url.path, '/places/v1/places:autocomplete');
      expect(sentRequest.headers['Authorization'], 'Bearer browser-token');
      expect(sentRequest.headers, isNot(contains('X-Goog-Api-Key')));
      expect(sentRequest.url.queryParameters, isNot(contains('key')));
      await backend.close();
    },
  );

  group('autocomplete circle restriction', () {
    final circle = LocationRestriction.circle(
      center: const PlaceCoordinates(latitude: 32.08, longitude: 34.78),
      radiusMeters: 1000,
    );

    test('fails before the Maps JavaScript API is called', () async {
      var httpCalls = 0;
      final backend = PlacesWebBackend(
        apiKey: 'browser-key',
        httpClient: MockClient((request) async {
          httpCalls++;
          return http.Response('{}', 200);
        }),
      );

      await expectLater(
        () => backend.autocompleteSuggestions(
          AutocompleteRequest(input: 'coffee', locationRestriction: circle),
        ),
        throwsA(
          isA<PlacesException>()
              .having((error) => error.kind, 'kind', PlacesErrorKind.validation)
              .having(
                (error) => error.code,
                'code',
                'invalid_location_restriction_shape',
              ),
        ),
      );
      expect(httpCalls, 0);
      await backend.close();
    });

    test('is sent over REST, where it is valid', () async {
      late http.Request sentRequest;
      final backend = PlacesWebBackend(
        apiKey: '',
        proxyConfiguration: PlacesProxyConfiguration(
          placesEndpoint: Uri.parse('https://proxy.example.test/places/v1'),
        ),
        httpClient: MockClient((request) async {
          sentRequest = request;
          return http.Response('{"suggestions":[]}', 200);
        }),
      );

      await backend.autocompleteSuggestions(
        AutocompleteRequest(input: 'coffee', locationRestriction: circle),
      );

      final body = jsonDecode(sentRequest.body) as Map<String, Object?>;
      expect(
        (body['locationRestriction']! as Map<String, Object?>)['circle'],
        isNotNull,
      );
      await backend.close();
    });
  });

  group('Maps JavaScript autocomplete request', () {
    // Maps JavaScript rejects this with "'inputOffset' should be less than
    // 'input.length'"; REST treats it as the default. The widget sends it
    // whenever the cursor is at the end, so this was every keystroke.
    test('leaves out an inputOffset at the end of the input', () {
      expect(
        webAutocompleteRequest(
          const AutocompleteRequest(input: 'Empire', inputOffset: 6),
        ),
        isNot(contains('inputOffset')),
      );
    });

    test('measures the end in Unicode characters, not UTF-16 units', () {
      expect(
        webAutocompleteRequest(
          const AutocompleteRequest(input: '😀ab', inputOffset: 3),
        ),
        isNot(contains('inputOffset')),
      );
    });

    test('passes a language tag with its region through unchanged', () {
      expect(
        webAutocompleteRequest(
          const AutocompleteRequest(input: 'Empire', languageCode: 'pt-PT'),
        )['language'],
        'pt-PT',
      );
    });

    test('keeps an inputOffset inside the input', () {
      expect(
        webAutocompleteRequest(
          const AutocompleteRequest(input: 'Empire', inputOffset: 3),
        )['inputOffset'],
        3,
      );
    });

    test('never asks for query predictions, which it does not have', () {
      expect(
        webAutocompleteRequest(
          const AutocompleteRequest(
            input: 'coffee',
            includeQueryPredictions: true,
          ),
        ),
        isNot(contains('includeQueryPredictions')),
      );
    });
  });

  test('the Maps JavaScript loader is the other operation that keys a URI', () {
    // Google loads the library only from a script address with the key in it.
    // Asserted explicitly, like the Time Zone API, so the exception stays
    // visible rather than becoming a habit.
    final uri = mapsJavaScriptUri(
      'browser-key',
      PlacesWebVersionChannel.quarterly,
    );

    expect(uri.host, 'maps.googleapis.com');
    expect(uri.queryParameters['key'], 'browser-key');
    expect(uri.queryParameters['v'], 'quarterly');
  });

  test('keyless web proxy returns query suggestions over REST', () async {
    final backend = PlacesWebBackend(
      apiKey: '',
      proxyConfiguration: PlacesProxyConfiguration(
        placesEndpoint: Uri.parse('https://proxy.example.test/places/v1'),
      ),
      httpClient: MockClient(
        (request) async => http.Response(
          jsonEncode(<String, Object?>{
            'suggestions': <Object?>[
              <String, Object?>{
                'queryPrediction': <String, Object?>{
                  'text': <String, Object?>{'text': 'coffee near me'},
                },
              },
            ],
          }),
          200,
        ),
      ),
    );

    final suggestions = await backend.autocompleteSuggestions(
      const AutocompleteRequest(input: 'coffee', includeQueryPredictions: true),
    );

    expect(suggestions.single, isA<QuerySuggestion>());
    await backend.close();
  });

  test('proxy-only web policy rejects direct HTTP operations', () async {
    final backend = PlacesWebBackend(
      apiKey: 'browser-key',
      options: const PlacesClientOptions(
        web: PlacesWebOptions(
          fallbackPolicy: PlacesWebFallbackPolicy.proxyOnly,
        ),
      ),
      httpClient: MockClient((request) async => http.Response('{}', 200)),
    );

    await expectLater(
      backend.fetchPhotoMedia(
        const PhotoMediaRequest(name: 'places/p/photos/x', maxWidthPx: 100),
      ),
      throwsA(
        isA<PlacesException>().having(
          (error) => error.code,
          'code',
          'web_proxy_required',
        ),
      ),
    );
    await backend.close();
  });

  test('disabled web policy rejects proxy HTTP operations', () async {
    final backend = PlacesWebBackend(
      apiKey: '',
      proxyConfiguration: PlacesProxyConfiguration(
        placesEndpoint: Uri.parse('https://proxy.example.test/v1'),
      ),
      options: const PlacesClientOptions(
        web: PlacesWebOptions(fallbackPolicy: PlacesWebFallbackPolicy.disabled),
      ),
      httpClient: MockClient((request) async => http.Response('{}', 200)),
    );

    await expectLater(
      backend.searchTextPage(const TextSearchRequest(textQuery: 'coffee')),
      throwsA(
        isA<PlacesException>().having(
          (error) => error.code,
          'code',
          'web_http_disabled',
        ),
      ),
    );
    await backend.close();
  });

  test('web backend rejects mobile application identity', () {
    expect(
      () => PlacesWebBackend(
        apiKey: 'browser-key',
        options: const PlacesClientOptions(
          applicationIdentity: PlacesApplicationIdentity.ios(
            'com.example.places',
          ),
        ),
      ),
      throwsA(
        isA<PlacesException>().having(
          (error) => error.code,
          'code',
          'unsupported_web_application_identity',
        ),
      ),
    );
  });

  group('a cross-platform identity on web', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    // A phone's browser reports Android or iOS as defaultTargetPlatform; the
    // identity must still send nothing and raise nothing there.
    for (final platform in <TargetPlatform>[
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    ]) {
      test('sends no header on ${platform.name}', () async {
        debugDefaultTargetPlatformOverride = platform;
        late http.Request sentRequest;
        final backend = PlacesWebBackend(
          apiKey: 'browser-key',
          options: const PlacesClientOptions(
            applicationIdentity: PlacesApplicationIdentity.app(
              android: (
                packageName: 'com.example.places',
                certificateSha1:
                    'BB:0D:AC:74:D3:21:E1:43:67:71:9B:62:91:AF:A1:66:6E:44:5D:75',
              ),
              iosBundleId: 'com.example.places',
            ),
          ),
          httpClient: MockClient((request) async {
            sentRequest = request;
            return http.Response(
              '{"name":"places/p/photos/x/media",'
              '"photoUri":"https://example.test/photo"}',
              200,
            );
          }),
        );

        await backend.fetchPhotoMedia(
          const PhotoMediaRequest(name: 'places/p/photos/x', maxWidthPx: 100),
        );

        expect(sentRequest.headers['X-Goog-Api-Key'], 'browser-key');
        expect(sentRequest.headers, isNot(contains('X-Android-Package')));
        expect(sentRequest.headers, isNot(contains('X-Android-Cert')));
        expect(sentRequest.headers, isNot(contains('X-Ios-Bundle-Identifier')));
        await backend.close();
      });
    }

    test('is still validated', () {
      expect(
        () => PlacesWebBackend(
          apiKey: 'browser-key',
          options: const PlacesClientOptions(
            applicationIdentity: PlacesApplicationIdentity.app(
              iosBundleId: 'not a bundle id',
            ),
          ),
        ),
        throwsA(
          isA<PlacesException>().having(
            (error) => error.code,
            'code',
            'invalid_ios_bundle_identifier',
          ),
        ),
      );
    });
  });
}
