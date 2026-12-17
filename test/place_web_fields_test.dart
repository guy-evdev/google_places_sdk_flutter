@TestOn('browser')
library;

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';
import 'package:google_places_sdk_flutter/src/internal/place_field_mapping.dart';
import 'package:google_places_sdk_flutter/src/internal/places_web_backend.dart';

void main() {
  test('the seven REST-only fields are declared', () {
    expect(webRestOnlyPlaceFields, {
      PlaceField.name,
      PlaceField.googleMapsTypeLabel,
      PlaceField.movedPlace,
      PlaceField.movedPlaceId,
      PlaceField.entrances,
      PlaceField.navigationPoints,
      PlaceField.darkIconBackgroundColor,
    });
  });

  for (final field in webRestOnlyPlaceFields) {
    group('a request with ${field.name} skips Maps JavaScript', () {
      final fields = {PlaceField.id, field};
      const placeJson = '{"id":"p"}';

      PlacesWebBackend backend(
        List<http.Request> sent, {
        PlacesWebFallbackPolicy policy = PlacesWebFallbackPolicy.direct,
      }) => PlacesWebBackend(
        apiKey: 'browser-key',
        options: PlacesClientOptions(
          web: PlacesWebOptions(fallbackPolicy: policy),
        ),
        httpClient: MockClient((request) async {
          sent.add(request);
          return http.Response(
            request.url.path.contains(':search')
                ? '{"places":[$placeJson]}'
                : placeJson,
            200,
          );
        }),
      );

      test('details, text and nearby search go straight to HTTP', () async {
        final sent = <http.Request>[];
        final b = backend(sent);
        await b.fetchPlace(
          PlaceDetailsRequest(
            placeId: 'p',
            fields: fields,
            sessionToken: AutocompleteSessionToken.generate(),
          ),
        );
        await b.searchText(
          TextSearchRequest(textQuery: 'coffee', fields: fields),
        );
        await b.searchNearby(
          NearbySearchRequest(
            locationRestriction: LocationRestriction.circle(
              center: const PlaceCoordinates(latitude: 1, longitude: 2),
              radiusMeters: 100,
            ),
            fields: fields,
          ),
        );
        expect(sent, hasLength(3));
        for (final request in sent) {
          expect(request.headers['X-Goog-FieldMask'], contains(field.apiName));
        }
        // The session's token stands for a Maps JavaScript session.
        expect(sent.first.url.queryParameters, isNot(contains('sessionToken')));
        await b.close();
      });

      for (final (policy, code) in <(PlacesWebFallbackPolicy, String)>[
        (PlacesWebFallbackPolicy.disabled, 'web_http_disabled'),
        (PlacesWebFallbackPolicy.proxyOnly, 'web_proxy_required'),
      ]) {
        test('${policy.name} fails with $code, sending nothing', () async {
          final sent = <http.Request>[];
          final b = backend(sent, policy: policy);
          final typed = throwsA(
            isA<PlacesException>().having((e) => e.code, 'code', code),
          );
          await expectLater(
            b.fetchPlace(PlaceDetailsRequest(placeId: 'p', fields: fields)),
            typed,
          );
          await expectLater(
            b.searchText(
              TextSearchRequest(textQuery: 'coffee', fields: fields),
            ),
            typed,
          );
          expect(sent, isEmpty);
          await b.close();
        });
      }
    });
  }

  test('without one, a request is not sent over HTTP up front', () async {
    final sent = <http.Request>[];
    final b = PlacesWebBackend(
      apiKey: 'browser-key',
      options: const PlacesClientOptions(
        web: PlacesWebOptions(fallbackPolicy: PlacesWebFallbackPolicy.disabled),
      ),
      httpClient: MockClient((request) async {
        sent.add(request);
        return http.Response('{}', 200);
      }),
    );
    // Maps JavaScript is tried (and cannot load here); the disabled HTTP
    // policy is never the reason it fails.
    await expectLater(
      b.fetchPlace(
        const PlaceDetailsRequest(placeId: 'p', fields: {PlaceField.id}),
      ),
      throwsA(
        isA<PlacesException>().having(
          (e) => e.code,
          'code',
          isNot('web_http_disabled'),
        ),
      ),
    );
    expect(sent, isEmpty);
    await b.close();
  });
}
