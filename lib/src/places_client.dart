import 'package:http/http.dart' as http;

import 'internal/create_backend.dart';
import 'internal/fake_places_transport.dart';
import 'models/place_models.dart';
import 'places_cancellation_token.dart';
import 'places_client_options.dart';
import 'places_transport.dart';

/// Cross-platform client for Google Places API (New).
///
/// On Android, iOS, macOS, Windows, and Linux this uses HTTP requests to the
/// Places API (New). On web it uses the Google Maps JavaScript Places library.
///
/// Example:
/// ```dart
/// final client = PlacesClient(apiKey: 'your-key');
/// final suggestions = await client.autocomplete(
///   const AutocompleteRequest(input: 'coffee'),
/// );
/// ```
///
/// For tests, [PlacesClient.fake] answers from data you give it. To route
/// requests through your own stack, use [PlacesClient.custom].
class PlacesClient {
  /// Creates a production client that talks to Google Places services.
  PlacesClient({
    required this.apiKey,
    this.proxyConfiguration,
    @Deprecated(
      'Use proxyConfiguration with Uri endpoints, or PlacesClient.proxy(). '
      'The string proxyBaseUrl parameter is deprecated in 0.6.0 and will be '
      'removed in 1.0.0.',
    )
    this.proxyBaseUrl,
    this.timeZoneBaseUrl,
    this.options = const PlacesClientOptions(),
    http.Client? httpClient,
  }) : _ownsBackend = true,
       _backend = createPlacesBackend(
         apiKey: apiKey,
         proxyConfiguration: proxyConfiguration,
         proxyBaseUrl: proxyBaseUrl,
         timeZoneBaseUrl: timeZoneBaseUrl,
         options: options,
         httpClient: httpClient,
       );

  /// Creates a keyless client that sends all supported operations to a proxy.
  ///
  /// The proxy must add its Google Maps Platform credentials server-side. This
  /// client never accepts, appends, or forwards a Google API key. Google
  /// recommends authenticating every client request to the proxy.
  PlacesClient.proxy({
    required Uri placesEndpoint,
    Uri? timeZoneEndpoint,
    PlacesProxyAuthenticationProvider? authentication,
    this.options = const PlacesClientOptions(
      web: PlacesWebOptions(fallbackPolicy: PlacesWebFallbackPolicy.proxyOnly),
    ),
    http.Client? httpClient,
  }) : apiKey = '',
       proxyConfiguration = PlacesProxyConfiguration(
         placesEndpoint: placesEndpoint,
         timeZoneEndpoint: timeZoneEndpoint,
         authentication: authentication,
       ),
       proxyBaseUrl = null,
       timeZoneBaseUrl = null,
       _ownsBackend = true,
       _backend = createPlacesBackend(
         apiKey: '',
         proxyConfiguration: PlacesProxyConfiguration(
           placesEndpoint: placesEndpoint,
           timeZoneEndpoint: timeZoneEndpoint,
           authentication: authentication,
         ),
         options: options,
         httpClient: httpClient,
       );

  /// Creates a client that answers from [places] and [suggestions], with no
  /// network and no API key — for widget and unit tests on every platform,
  /// web included.
  ///
  /// ```dart
  /// PlacesAutocompleteField(
  ///   client: PlacesClient.fake(
  ///     places: const [
  ///       PlaceData(
  ///         id: 'central-park',
  ///         displayName: LocalizedText(text: 'Central Park'),
  ///         formattedAddress: 'New York, NY, USA',
  ///       ),
  ///     ],
  ///   ),
  /// )
  /// ```
  ///
  /// - **Autocomplete** returns, in order, each suggestion whose text contains
  ///   the typed input, ignoring case, so a test can type a prefix and see
  ///   rows narrow, or type anything else and see no results. Query
  ///   suggestions are returned only when the request asks for them.
  /// - [suggestions] defaults to one suggestion per place: the place's
  ///   `displayName` as its main text and its `formattedAddress` as its
  ///   secondary text. Pass [suggestions] to control the rows exactly.
  /// - **Place details** ([fetchPlace], [fetchPlaceById], and widget
  ///   selection) returns the place in [places] with the requested id, whole,
  ///   whatever fields were requested. An unknown id fails the way Google
  ///   does: a [PlacesException] of kind [PlacesErrorKind.googleApi], status
  ///   code 404, code `NOT_FOUND`.
  /// - Photos, time zones and searches have no fake data, so they fail with
  ///   [PlacesTransport.unsupportedOperationCode] rather than invent any. A
  ///   widget with `fetchTimeZoneOnSelection: true` therefore reports an error
  ///   on selection. For those, use [PlacesClient.custom].
  /// - Requests are validated as the real client validates them.
  ///
  /// On web this replaces the Maps JavaScript API as well as HTTP: no script
  /// is loaded and no request is sent.
  PlacesClient.fake({
    List<PlaceData> places = const <PlaceData>[],
    List<AutocompleteSuggestion>? suggestions,
  }) : this.custom(
         transport: FakePlacesTransport(
           places: places,
           suggestions: suggestions,
         ),
       );

  /// Creates a client that sends every operation to [transport], for routing
  /// requests through your own networking, cache, or backend.
  ///
  /// See [PlacesTransport] for how to write one and how it reports an
  /// operation it does not support. The client adds no API key, proxy, or
  /// deadline of its own, and on web it loads no Maps JavaScript script.
  ///
  /// [ownership] decides who closes [transport]: by default the caller does,
  /// and [close] leaves it open. Pass [PlacesTransportOwnership.placesClient]
  /// to have [close] close it too.
  PlacesClient.custom({
    required PlacesTransport transport,
    PlacesTransportOwnership ownership = PlacesTransportOwnership.caller,
  }) : apiKey = '',
       proxyConfiguration = null,
       proxyBaseUrl = null,
       timeZoneBaseUrl = null,
       options = const PlacesClientOptions(),
       _backend = transport,
       _ownsBackend = ownership == PlacesTransportOwnership.placesClient;

  /// Creates a client wired to a `backend` transport, which [close] also
  /// closes.
  @Deprecated(
    'Use PlacesClient.fake() for tests, or PlacesClient.custom() with a '
    'PlacesTransport. PlacesClient.testing is deprecated in 0.9.0 and will be '
    'removed in 1.0.0.',
  )
  PlacesClient.testing({
    required this.apiKey,
    required this._backend,
    this.proxyConfiguration,
    this.proxyBaseUrl,
    this.timeZoneBaseUrl,
    this.options = const PlacesClientOptions(),
  }) : _ownsBackend = true;

  /// Google Maps Platform API key used for Places and Time Zone requests.
  final String apiKey;

  /// Optional authenticated, keyless proxy configuration.
  final PlacesProxyConfiguration? proxyConfiguration;

  /// Optional legacy proxy base URL for Places HTTP requests.
  ///
  /// New code should use [proxyConfiguration] or [PlacesClient.proxy]. Google
  /// credentials are never forwarded to this endpoint.
  @Deprecated(
    'Use proxyConfiguration with Uri endpoints, or PlacesClient.proxy(). '
    'This string property is deprecated in 0.6.0 and will be removed in '
    '1.0.0.',
  )
  final String? proxyBaseUrl;

  /// Optional override for the Time Zone API base URL.
  final String? timeZoneBaseUrl;

  /// Request deadlines, application identity, web behavior, and ownership.
  final PlacesClientOptions options;
  final PlacesTransport _backend;
  final bool _ownsBackend;

  /// Fetches autocomplete suggestions for the supplied request.
  Future<List<PlaceSuggestion>> autocomplete(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _backend.autocomplete(request, cancellationToken: cancellationToken);

  /// Fetches autocomplete place and query suggestions for the supplied request.
  ///
  /// To receive [QuerySuggestion] values, set
  /// [AutocompleteRequest.includeQueryPredictions] to `true`. On web through
  /// the Maps JavaScript API there are none; see that flag.
  Future<List<AutocompleteSuggestion>> autocompleteSuggestions(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _backend.autocompleteSuggestions(
    request,
    cancellationToken: cancellationToken,
  );

  /// Discards transport state for a concluded or abandoned autocomplete
  /// session.
  ///
  /// Widget flows call this automatically on selection, clearing, abandonment,
  /// replacement, and disposal. Headless flows should call it when a session
  /// ends without a Place Details request.
  Future<void> endAutocompleteSession(AutocompleteSessionToken token) =>
      _backend.endAutocompleteSession(token);

  /// Resolves a place id into place details.
  ///
  /// This is the canonical standalone place-details API for the package.
  Future<PlaceData> fetchPlace(
    PlaceDetailsRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _backend.fetchPlace(request, cancellationToken: cancellationToken);

  /// Resolves a Places photo resource into a media URI.
  Future<PlacePhotoMedia> fetchPhotoMedia(
    PhotoMediaRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _backend.fetchPhotoMedia(request, cancellationToken: cancellationToken);

  /// Resolves a place id into place details without requiring a suggestion.
  ///
  /// This is a convenience wrapper around [fetchPlace] for place-id-first
  /// workflows. [fields] defaults to [PlaceFieldPresets.address], billed as
  /// Place Details Essentials.
  Future<PlaceData> fetchPlaceById(
    String placeId, {
    Set<PlaceField> fields = PlaceFieldPresets.address,
    String? languageCode,
    String? regionCode,
    AutocompleteSessionToken? sessionToken,
    PlacesCancellationToken? cancellationToken,
  }) => _backend.fetchPlace(
    PlaceDetailsRequest(
      placeId: placeId,
      fields: fields,
      languageCode: languageCode,
      regionCode: regionCode,
      sessionToken: sessionToken,
    ),
    cancellationToken: cancellationToken,
  );

  /// Resolves time-zone metadata for geographic coordinates.
  ///
  /// This uses Google Time Zone API, which is separate from Places API and may
  /// be billed separately.
  Future<PlaceTimeZoneData> fetchTimeZone(
    TimeZoneRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _backend.fetchTimeZone(request, cancellationToken: cancellationToken);

  /// Resolves time-zone metadata from [place] coordinates.
  ///
  /// Throws [PlacesException] if [place] does not include coordinates.
  Future<PlaceTimeZoneData> fetchTimeZoneForPlace(
    PlaceData place, {
    DateTime? timestamp,
    String? languageCode,
    PlacesCancellationToken? cancellationToken,
  }) => _backend.fetchTimeZone(
    TimeZoneRequest.fromPlace(
      place,
      timestamp: timestamp,
      languageCode: languageCode,
    ),
    cancellationToken: cancellationToken,
  );

  /// Searches for places by free-text query.
  Future<List<PlaceData>> searchText(
    TextSearchRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _backend.searchText(request, cancellationToken: cancellationToken);

  /// Searches for places and preserves Text Search pagination metadata.
  ///
  /// Pass [TextSearchPage.nextPageToken] to a subsequent
  /// [TextSearchRequest.pageToken] while keeping the original request filters
  /// unchanged. On web, this operation uses the configured HTTP/proxy path
  /// because Maps JavaScript does not expose REST pagination metadata.
  ///
  /// Because of that, on web this method throws under
  /// [PlacesWebFallbackPolicy.disabled] even though [searchText] succeeds:
  /// there is no JavaScript route to fall back to. Configure a proxy, or use
  /// [searchText] when pagination metadata is not needed.
  Future<TextSearchPage> searchTextPage(
    TextSearchRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _backend.searchTextPage(request, cancellationToken: cancellationToken);

  /// Searches for places near a geographic restriction.
  Future<List<PlaceData>> searchNearby(
    NearbySearchRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _backend.searchNearby(request, cancellationToken: cancellationToken);

  /// Releases resources held by this client.
  ///
  /// A transport passed to [PlacesClient.custom] is closed only when the
  /// client owns it; see [PlacesTransportOwnership].
  Future<void> close() async {
    if (_ownsBackend) {
      await _backend.close();
    }
  }
}
