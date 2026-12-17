import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _CloseTrackingClient extends http.BaseClient {
  _CloseTrackingClient()
    : _delegate = MockClient(
        (request) async => http.Response('{"places": []}', 200),
      );

  final http.Client _delegate;
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _delegate.send(request);

  @override
  void close() {
    closed = true;
    _delegate.close();
  }
}

final class _RecordingTransport extends PlacesTransport {
  PlaceDetailsRequest? lastPlaceRequest;
  TimeZoneRequest? lastTimeZoneRequest;
  TextSearchRequest? lastTextSearchPageRequest;
  AutocompleteSessionToken? endedSessionToken;
  bool closed = false;

  @override
  Future<void> close() async => closed = true;

  @override
  Future<void> endAutocompleteSession(AutocompleteSessionToken token) async {
    endedSessionToken = token;
  }

  @override
  Future<PlaceData> fetchPlace(
    PlaceDetailsRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async {
    lastPlaceRequest = request;
    return const PlaceData(id: 'place-1');
  }

  @override
  Future<PlaceTimeZoneData> fetchTimeZone(
    TimeZoneRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async {
    lastTimeZoneRequest = request;
    return PlaceTimeZoneData(
      dstOffset: Duration.zero,
      rawOffset: Duration.zero,
      timeZoneId: 'UTC',
      timeZoneName: 'Coordinated Universal Time',
      timestamp: request.timestamp ?? DateTime.utc(2026, 4, 15),
    );
  }

  @override
  Future<TextSearchPage> searchTextPage(
    TextSearchRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async {
    lastTextSearchPageRequest = request;
    return TextSearchPage(
      results: const <PlaceData>[PlaceData(id: 'place-1')],
      nextPageToken: 'next-token',
      searchUri: 'https://www.google.com/maps/search/coffee',
    );
  }
}

/// A transport that serves only autocomplete, to exercise the defaults.
final class _SuggestionsOnlyTransport extends PlacesTransport {
  @override
  Future<List<AutocompleteSuggestion>> autocompleteSuggestions(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => const <AutocompleteSuggestion>[
    QuerySuggestion(fullText: StructuredText(text: 'parks')),
    PlaceSuggestion(
      placeId: 'p',
      placeResourceName: 'places/p',
      fullText: StructuredText(text: 'Park'),
      primaryText: StructuredText(text: 'Park'),
    ),
  ];
}

Matcher _unsupported(PlacesOperation operation) => throwsA(
  isA<PlacesException>()
      .having((e) => e.kind, 'kind', PlacesErrorKind.configuration)
      .having((e) => e.code, 'code', PlacesTransport.unsupportedOperationCode)
      .having((e) => e.operation, 'operation', operation),
);

PlacesClient _clientFor(PlacesTransport transport) =>
    PlacesClient.custom(transport: transport);

void main() {
  test('fetchPlaceById forwards a place-id-only details request', () async {
    final backend = _RecordingTransport();
    final client = _clientFor(backend);
    final sessionToken = AutocompleteSessionToken.fromValue('session');

    await client.fetchPlaceById(
      'abc123',
      fields: PlaceFieldPresets.rich,
      languageCode: 'en',
      regionCode: 'us',
      sessionToken: sessionToken,
    );

    expect(backend.lastPlaceRequest, isNotNull);
    expect(backend.lastPlaceRequest!.placeId, 'abc123');
    expect(backend.lastPlaceRequest!.fields, PlaceFieldPresets.rich);
    expect(backend.lastPlaceRequest!.languageCode, 'en');
    expect(backend.lastPlaceRequest!.regionCode, 'us');
    expect(backend.lastPlaceRequest!.sessionToken, sessionToken);
  });

  test(
    'fetchTimeZoneForPlace builds the request from place coordinates',
    () async {
      final backend = _RecordingTransport();
      final client = _clientFor(backend);
      final timestamp = DateTime.utc(2026, 4, 15, 9);

      await client.fetchTimeZoneForPlace(
        const PlaceData(
          id: 'place-1',
          location: PlaceCoordinates(latitude: 32.08, longitude: 34.78),
        ),
        timestamp: timestamp,
        languageCode: 'he',
      );

      expect(backend.lastTimeZoneRequest, isNotNull);
      expect(backend.lastTimeZoneRequest!.location.latitude, 32.08);
      expect(backend.lastTimeZoneRequest!.timestamp, timestamp);
      expect(backend.lastTimeZoneRequest!.languageCode, 'he');
    },
  );

  test('production client forwards injected HTTP ownership options', () async {
    final callerOwned = _CloseTrackingClient();
    final packageOwned = _CloseTrackingClient();
    if (kIsWeb) {
      expect(
        () => PlacesClient(apiKey: 'test', httpClient: callerOwned),
        throwsA(
          isA<PlacesException>().having(
            (error) => error.code,
            'code',
            'unsupported_web_http_client',
          ),
        ),
      );
      callerOwned.close();
      packageOwned.close();
      return;
    }
    final callerClient = PlacesClient(apiKey: 'test', httpClient: callerOwned);
    final owningClient = PlacesClient(
      apiKey: 'test',
      httpClient: packageOwned,
      options: const PlacesClientOptions(
        httpClientOwnership: PlacesHttpClientOwnership.placesClient,
      ),
    );

    await callerClient.close();
    await owningClient.close();

    expect(callerOwned.closed, isFalse);
    expect(packageOwned.closed, isTrue);
    callerOwned.close();
  });

  test('proxy constructor is keyless and defaults web to proxy-only', () async {
    final client = PlacesClient.proxy(
      placesEndpoint: Uri.parse('https://proxy.example.test/places/v1'),
      timeZoneEndpoint: Uri.parse('https://proxy.example.test/timezone'),
      authentication: (_) => <String, String>{
        'Authorization': 'Bearer app-token',
      },
    );

    expect(client.apiKey, isEmpty);
    expect(client.proxyConfiguration, isNotNull);
    expect(
      client.options.web.fallbackPolicy,
      PlacesWebFallbackPolicy.proxyOnly,
    );
    expect(client.proxyConfiguration.toString(), isNot(contains('app-token')));
    await client.close();
  });

  test('searchTextPage preserves page metadata from the backend', () async {
    final backend = _RecordingTransport();
    final client = _clientFor(backend);
    const request = TextSearchRequest(textQuery: 'coffee', pageSize: 5);

    final page = await client.searchTextPage(request);

    expect(backend.lastTextSearchPageRequest, same(request));
    expect(page.results.single.id, 'place-1');
    expect(page.nextPageToken, 'next-token');
    expect(page.searchUri, contains('/maps/search/coffee'));
  });

  test(
    'endAutocompleteSession delegates session cleanup to the backend',
    () async {
      final backend = _RecordingTransport();
      final client = _clientFor(backend);
      final token = AutocompleteSessionToken.fromValue('session-to-end');

      await client.endAutocompleteSession(token);

      expect(backend.endedSessionToken, same(token));
    },
  );

  test('a custom transport is closed only when the client owns it', () async {
    final callerOwned = _RecordingTransport();
    final clientOwned = _RecordingTransport();

    await PlacesClient.custom(transport: callerOwned).close();
    await PlacesClient.custom(
      transport: clientOwned,
      ownership: PlacesTransportOwnership.placesClient,
    ).close();

    expect(callerOwned.closed, isFalse);
    expect(clientOwned.closed, isTrue);
  });

  test('searchText defaults to the results of searchTextPage', () async {
    final backend = _RecordingTransport();
    final places = await _clientFor(
      backend,
    ).searchText(const TextSearchRequest(textQuery: 'coffee'));
    expect(places.single.id, 'place-1');
    expect(backend.lastTextSearchPageRequest?.textQuery, 'coffee');
  });

  test('autocomplete defaults to the place suggestions', () async {
    final client = _clientFor(_SuggestionsOnlyTransport());
    final places = await client.autocomplete(
      const AutocompleteRequest(input: 'park'),
    );
    expect(places.single.placeId, 'p');
  });

  test(
    'operations a transport does not override fail as unsupported',
    () async {
      final client = _clientFor(_SuggestionsOnlyTransport());
      const at = PlaceCoordinates(latitude: 0, longitude: 0);

      await expectLater(
        client.fetchPlaceById('p'),
        _unsupported(PlacesOperation.placeDetails),
      );
      await expectLater(
        client.fetchPhotoMedia(
          const PhotoMediaRequest(name: 'places/p/photos/x', maxWidthPx: 100),
        ),
        _unsupported(PlacesOperation.photoMedia),
      );
      await expectLater(
        client.fetchTimeZone(const TimeZoneRequest(location: at)),
        _unsupported(PlacesOperation.timeZone),
      );
      await expectLater(
        client.searchTextPage(const TextSearchRequest(textQuery: 'park')),
        _unsupported(PlacesOperation.textSearch),
      );
      await expectLater(
        client.searchText(const TextSearchRequest(textQuery: 'park')),
        _unsupported(PlacesOperation.textSearch),
      );
      await expectLater(
        client.searchNearby(
          NearbySearchRequest(
            locationRestriction: LocationRestriction.circle(
              center: at,
              radiusMeters: 100,
            ),
          ),
        ),
        _unsupported(PlacesOperation.nearbySearch),
      );
      // Session end and close default to doing nothing.
      await client.endAutocompleteSession(AutocompleteSessionToken.generate());
      await client.close();
    },
  );

  test(
    'a transport overriding nothing fails autocomplete as unsupported',
    () async {
      await expectLater(
        _clientFor(
          _RecordingTransport(),
        ).autocomplete(const AutocompleteRequest(input: 'park')),
        _unsupported(PlacesOperation.autocomplete),
      );
    },
  );
}
