# Coming from the legacy Places API

Google's legacy Places API (`maps.googleapis.com/maps/api/place/...`) cannot be
enabled on new Google Cloud projects. This package uses **Places API (New)**, so
code written for the legacy API needs its requests and its response names
mapped. This page does that mapping.

## The smallest working version

A legacy autocomplete setup is usually a text field, a request on every
keystroke, a second request for the picked place's details, and a session token
you generate yourself. Here it is in one widget, with the session handled for
you:

```dart
PlacesAutocompleteField(
  apiKey: const String.fromEnvironment('GOOGLE_MAPS_API_KEY'),
  includedRegionCodes: const ['us'],
  onSelection: (selection) {
    final place = selection.place!;
    debugPrint('${place.location}'); // was geometry.location
    debugPrint(place.formattedAddress); // was formatted_address
  },
)
```

In the Google Cloud console, enable **Places API (New)** for the key's project;
for web, also enable the **Maps JavaScript API**. See
[Quick start](../README.md#quick-start).

## Requests

| Legacy | This package |
| --- | --- |
| Place Autocomplete (`/place/autocomplete/json`) | The widgets, or `client.autocomplete(AutocompleteRequest(input: ...))` |
| `input` | `AutocompleteRequest.input` |
| `sessiontoken` | Automatic in the widgets. Headless: one `AutocompleteSessionToken.generate()` for the whole flow, passed to the details request; see [Autocomplete sessions](api_reference.md#autocomplete-sessions) |
| `components=country:us` | `includedRegionCodes: ['us']` |
| `types=(cities)`, `types=(regions)` | `includedPrimaryTypes: PlaceTypePresets.cities` / `.regions` |
| `types=establishment`, `geocode`, `address` | A list of [place types](https://developers.google.com/maps/documentation/places/web-service/place-types) in `includedPrimaryTypes`, or the other `PlaceTypePresets` |
| `location` + `radius` | `locationBias: LocationBias.circle(...)` |
| `strictbounds` | `locationRestriction:` instead of `locationBias:` |
| `language` | `languageCode` |
| `region` | `regionCode` |
| `offset` | `inputOffset` |
| `origin` (distances) | `origin:`; each suggestion's `distanceMeters` |
| Query Autocomplete | `includeQueryPredictions: true` with `client.autocompleteSuggestions()` |
| Place Details (`/place/details/json`) | `client.fetchPlace(PlaceDetailsRequest(placeId: ...))`, or `client.fetchPlaceById(id)` |
| `fields=` | `fields:` on the request, or `selectionFields:` on a widget; see below |
| Text Search (`/place/textsearch/json`) | `client.searchText(TextSearchRequest(textQuery: ...))` |
| Find Place from Text | `client.searchText()` with a small `pageSize` |
| Nearby Search (`/place/nearbysearch/json`) | `client.searchNearby(NearbySearchRequest(...))` |
| `location` + `radius` on Nearby Search | `locationRestriction: LocationRestriction.circle(...)`, required |
| `type` | `includedTypes` (also `excludedTypes`, `includedPrimaryTypes`) |
| `rankby=distance` | `rankPreference: SearchNearbyRankPreference.distance` (Text Search: `SearchByTextRankPreference.distance`) |
| `opennow`, `minprice`/`maxprice`, `pagetoken` (Text Search) | `openNow`, `priceLevels`, `pageToken` with `searchTextPage()` |
| Place Photos (`/place/photo`) | `PlacePhotoView(photo: ..., apiKey: ...)`, or `client.fetchPhotoMedia(PhotoMediaRequest(name: ..., maxWidthPx: ...))` |
| Time Zone API | `client.fetchTimeZone(TimeZoneRequest(location: ...))`, or `fetchTimeZoneOnSelection: true`; the API itself is unchanged |

## Response names

| Legacy | This package (`PlaceData`) |
| --- | --- |
| `place_id` | `place.id`; on a suggestion, `suggestion.placeId` |
| `name` | `place.displayName?.text` (a Pro field; the picked suggestion's `primaryText.text` is free) |
| `formatted_address` | `place.formattedAddress` |
| `geometry.location.lat` / `.lng` | `place.location?.latitude` / `.longitude` |
| `geometry.viewport` | `place.viewport` |
| `address_components` | `place.addressComponents`, or the getters `streetAddress`, `city`, `postalCode`, `country`, `countryShort`, `administrativeArea` |
| `long_name` / `short_name` / `types` (in a component) | `longText` / `shortText` / `types` |
| `types` | `place.types`, `place.primaryType` |
| `formatted_phone_number`, `international_phone_number` | `place.nationalPhoneNumber`, `place.internationalPhoneNumber` |
| `website` | `place.websiteUri` |
| `url` | `place.googleMapsUri` |
| `photos[].photo_reference` | `place.photos[i].name`, the photo resource name |
| `predictions[].description` | `suggestion.primaryText.text` and `suggestion.secondaryText?.text` |
| `status`, `error_message` | A thrown `PlacesException` with a typed `kind` |

### Fields

The legacy `fields` parameter chose what Place Details returned. Here it is a
set of `PlaceField` values, and Google bills the request at the tier of the most
expensive one. The default, `PlaceFieldPresets.address`, returns coordinates and
the address with its parsed parts at the lowest tier. To add fields, spread it:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  selectionFields: {...PlaceFieldPresets.address, PlaceField.websiteUri},
)
```

The [field table](api_reference.md#place-field-presets) lists every field with
its tier, and [Costs](costs.md) explains how the tier affects a session.

## No direct equivalent

- **Nearby Search `keyword` and `name`.** `NearbySearchRequest` filters by place
  type only. Use `searchText()` with a `textQuery` when you need a word.
- **Geocoding.** Address-to-coordinates and coordinates-to-address calls belong
  to a different Google API, which this package does not call. A picked place
  already carries its coordinates and parsed address.
