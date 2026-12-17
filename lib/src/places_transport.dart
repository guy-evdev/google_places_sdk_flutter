/// @docImport 'places_client.dart';
library;

import 'models/place_models.dart';
import 'places_cancellation_token.dart';

/// Determines who closes a transport passed to [PlacesClient.custom].
enum PlacesTransportOwnership {
  /// The caller keeps ownership and closes the transport itself.
  caller,

  /// [PlacesClient.close] closes the transport.
  placesClient,
}

/// The operations a [PlacesClient] performs, for routing them through your
/// own stack.
///
/// Extend this class, override the operations your stack serves, and pass an
/// instance to [PlacesClient.custom]. It is a `base` class: a subclass is
/// declared `final class` (or `base class`), and the class cannot be
/// implemented or mocked with `implements`, so an operation added in a later
/// version arrives with its default instead of breaking your transport. For widget tests, [PlacesClient.fake]
/// needs no transport at all.
///
/// ```dart
/// final class MyTransport extends PlacesTransport {
///   @override
///   Future<List<AutocompleteSuggestion>> autocompleteSuggestions(
///     AutocompleteRequest request, {
///     PlacesCancellationToken? cancellationToken,
///   }) async => myBackend.suggest(request.input);
///
///   @override
///   Future<PlaceData> fetchPlace(
///     PlaceDetailsRequest request, {
///     PlacesCancellationToken? cancellationToken,
///   }) async => myBackend.place(request.placeId);
/// }
/// ```
///
/// Those two operations are what the autocomplete widgets need with their
/// default settings.
///
/// **Unsupported operations.** Every operation you do not override fails with
/// a [PlacesException] whose [PlacesException.kind] is
/// [PlacesErrorKind.configuration], whose [PlacesException.code] is
/// [unsupportedOperationCode], and whose [PlacesException.operation] names the
/// operation. [endAutocompleteSession] and [close] default to doing nothing.
/// [autocomplete] and [searchText] default to the results of
/// [autocompleteSuggestions] and [searchTextPage], so override those two.
///
/// **Cancellation.** Methods taking a cancellation token should honour it, for
/// example with [PlacesCancellationToken.throwIfCancelled].
///
/// **Platforms.** A custom transport is used as-is on every platform. On web it
/// replaces the Maps JavaScript API as well as HTTP: the package loads no
/// script and sends no request of its own.
abstract base class PlacesTransport {
  /// Creates a transport. Subclasses override the operations they serve.
  const PlacesTransport();

  /// The [PlacesException.code] of an operation a transport does not support.
  static const String unsupportedOperationCode = 'unsupported_operation';

  /// Returns the place suggestions of [autocompleteSuggestions].
  Future<List<PlaceSuggestion>> autocomplete(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => (await autocompleteSuggestions(
    request,
    cancellationToken: cancellationToken,
  )).whereType<PlaceSuggestion>().toList(growable: false);

  /// Returns place suggestions, and query suggestions when
  /// [AutocompleteRequest.includeQueryPredictions] is set, for
  /// [AutocompleteRequest.input].
  Future<List<AutocompleteSuggestion>> autocompleteSuggestions(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _unsupported(PlacesOperation.autocomplete);

  /// Discards any state kept for the autocomplete session [token].
  ///
  /// Called when a session ends without a Place Details request. Does nothing
  /// by default.
  Future<void> endAutocompleteSession(AutocompleteSessionToken token) async {}

  /// Returns the details of the place [PlaceDetailsRequest.placeId].
  Future<PlaceData> fetchPlace(
    PlaceDetailsRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _unsupported(PlacesOperation.placeDetails);

  /// Returns the media for one place photo.
  Future<PlacePhotoMedia> fetchPhotoMedia(
    PhotoMediaRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _unsupported(PlacesOperation.photoMedia);

  /// Returns the time zone at a location.
  Future<PlaceTimeZoneData> fetchTimeZone(
    TimeZoneRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _unsupported(PlacesOperation.timeZone);

  /// Returns the places of [searchTextPage].
  Future<List<PlaceData>> searchText(
    TextSearchRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => (await searchTextPage(
    request,
    cancellationToken: cancellationToken,
  )).results;

  /// Returns one page of text search results.
  Future<TextSearchPage> searchTextPage(
    TextSearchRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _unsupported(PlacesOperation.textSearch);

  /// Returns the places near a location.
  Future<List<PlaceData>> searchNearby(
    NearbySearchRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) => _unsupported(PlacesOperation.nearbySearch);

  /// Releases resources held by the transport. Does nothing by default.
  ///
  /// [PlacesClient.close] calls this only when the client owns the transport;
  /// see [PlacesTransportOwnership].
  Future<void> close() async {}
}

Future<Never> _unsupported(PlacesOperation operation) async {
  throw PlacesException.configuration(
    'This PlacesTransport does not support ${operation.name}.',
    operation: operation,
    code: PlacesTransport.unsupportedOperationCode,
  );
}
