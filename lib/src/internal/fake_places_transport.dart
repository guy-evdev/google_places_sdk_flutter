import '../models/place_models.dart';
import '../places_cancellation_token.dart';
import '../places_transport.dart';

/// The transport behind `PlacesClient.fake`: answers from in-memory data and
/// never touches the network.
final class FakePlacesTransport extends PlacesTransport {
  /// Serves [places] by id, and [suggestions] — by default one per place.
  FakePlacesTransport({
    required List<PlaceData> places,
    List<AutocompleteSuggestion>? suggestions,
  }) : _places = <String, PlaceData>{
         for (final place in places) place.id: place,
       },
       _suggestions = List<AutocompleteSuggestion>.unmodifiable(
         suggestions ?? places.map(_suggestionFor),
       );

  final Map<String, PlaceData> _places;
  final List<AutocompleteSuggestion> _suggestions;

  @override
  Future<List<AutocompleteSuggestion>> autocompleteSuggestions(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async {
    request.validate();
    cancellationToken?.throwIfCancelled(PlacesOperation.autocomplete);
    final input = request.input.trim().toLowerCase();
    return _suggestions
        .where(
          (suggestion) =>
              (suggestion is PlaceSuggestion ||
                  request.includeQueryPredictions) &&
              suggestion.displayText.toLowerCase().contains(input),
        )
        .toList(growable: false);
  }

  @override
  Future<PlaceData> fetchPlace(
    PlaceDetailsRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async {
    request.validate();
    cancellationToken?.throwIfCancelled(PlacesOperation.placeDetails);
    final id = request.placeId.startsWith('places/')
        ? request.placeId.substring('places/'.length)
        : request.placeId;
    final place = _places[id];
    if (place == null) {
      // The answer Google gives for an unknown id, so app error paths match.
      throw PlacesException(
        'PlacesClient.fake has no place with id "$id".',
        kind: PlacesErrorKind.googleApi,
        statusCode: 404,
        code: 'NOT_FOUND',
        operation: PlacesOperation.placeDetails,
      );
    }
    return place;
  }

  static PlaceSuggestion _suggestionFor(PlaceData place) {
    final name = place.displayName?.text;
    final address = place.formattedAddress;
    final primary = name ?? address ?? place.id;
    final secondary = name == null ? null : address;
    return PlaceSuggestion(
      placeId: place.id,
      placeResourceName: place.resourceName ?? 'places/${place.id}',
      fullText: StructuredText(
        text: secondary == null ? primary : '$primary, $secondary',
      ),
      primaryText: StructuredText(text: primary),
      secondaryText: secondary == null ? null : StructuredText(text: secondary),
      types: place.types,
    );
  }
}
