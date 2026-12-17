# Recipes

Task-by-task guides for `google_places_sdk_flutter`, beyond the
[README](../README.md)'s quick start. Every option and default is in the
[API reference](api_reference.md).

- [Use the field inside a Form](#use-the-field-inside-a-form)
- [Fill an address form](#fill-an-address-form)
- [Search in a dialog or on a full screen](#search-in-a-dialog-or-on-a-full-screen)
- [Change or translate the widget's text](#change-or-translate-the-widgets-text)
- [Limit results to an area](#limit-results-to-an-area)
- [Get a place's time zone](#get-a-places-time-zone)
- [Customize the field and the suggestions](#customize-the-field-and-the-suggestions)
- [Search without a widget](#search-without-a-widget)
- [Build your own autocomplete UI](#build-your-own-autocomplete-ui)
- [Show the distance from the user's location](#show-the-distance-from-the-users-location)
- [Show place photos](#show-place-photos)
- [Know whether a place is open](#know-whether-a-place-is-open)
- [Test code that uses the widgets](#test-code-that-uses-the-widgets)
- [Cancel work that is no longer needed](#cancel-work-that-is-no-longer-needed)
- [Secure proxy and platform identity](#secure-proxy-and-platform-identity)
- [Typed errors and HTTP ownership](#typed-errors-and-http-ownership)
- [Common widget options](#common-widget-options)
- [Troubleshooting](#troubleshooting)

## Use the field inside a Form

`PlacesAutocompleteFormField` supports normal Flutter validation and reset
behavior:

```dart
final formKey = GlobalKey<FormState>();

Form(
  key: formKey,
  child: PlacesAutocompleteFormField(
    apiKey: apiKey,
    validator: (selection) =>
        selection == null ? 'Choose a place.' : null,
  ),
);

formKey.currentState!.reset();
```

It also takes `onSaved`, `initialValue`, `autovalidateMode`, `forceErrorText`,
`errorBuilder`, and `restorationId`, as other form fields do.

### Start from a saved place

To show a place the user picked earlier, in an edit form for example, keep its
place ID, which
[Google lets you store](https://developers.google.com/maps/documentation/places/web-service/place-id),
and fetch the place again when the form opens:

```dart
final place = await client.fetchPlaceById(savedPlaceId);

PlacesAutocompleteFormField(
  client: client,
  initialValue: PlaceSelection.fromPlace(place),
);
```

The field shows the place's formatted address. `fetchPlaceById` asks for
`PlaceFieldPresets.address` by default: one Place Details Essentials request,
outside any autocomplete session. Outside a form, give the selection to the
controller instead:

```dart
final controller = PlacesAutocompleteController()
  ..restoreSelection(PlaceSelection.fromPlace(place));
```

## Fill an address form

One pick can fill the rest of an address form. Set your other fields from the place in
`onSelection`, and empty them in `onClearField`, which is called when the user clears the field or
types over the pick:

```dart
final street = TextEditingController();
final city = TextEditingController();
final region = TextEditingController();
final postalCode = TextEditingController();
final country = TextEditingController();

void fill(PlaceData? place) {
  street.text = place?.streetAddress ?? '';
  city.text = place?.city ?? '';
  region.text = place?.administrativeArea ?? '';
  postalCode.text = place?.postalCode ?? '';
  country.text = place?.country ?? '';
}

PlacesAutocompleteFormField(
  apiKey: apiKey,
  includedPrimaryTypes: PlaceTypePresets.address,
  onSelection: (selection) => fill(selection.place),
  onClearField: () => fill(null),
);
```

The default `selectionFields`, `PlaceFieldPresets.address`, returns every part these getters read,
so each pick costs one Place Details Essentials request. It works the same in dialog and
fullscreen field modes, where clearing inside the search clears the field too.
`FormState.reset()` does not call `onClearField`.

`PlaceTypePresets.address` limits the suggestions to precise addresses: a street address, a
building, or a unit in one. The other presets are `cities`, `regions`, `postalCode`, and
`establishment`. `cities` and `regions` must be used on their own; the others combine with each
other and with your own types, up to five:
`includedPrimaryTypes: [...PlaceTypePresets.address, ...PlaceTypePresets.postalCode]`.

## Search in a dialog or on a full screen

`PlacesAutocompleteOverlay.show()` opens the search and returns the pick, or
`null` if the user dismisses it:

```dart
final selection = await PlacesAutocompleteOverlay.show(
  context,
  apiKey: apiKey,
  mode: PlacesAutocompleteOverlayMode.fullscreen,
);
```

`mode` defaults to `dialog`. To open the search from a field the user taps
instead, give the field a `fieldMode`:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  fieldMode: PlacesAutocompleteFieldMode.dialog,
  onSelection: (selection) => debugPrint(selection.displayText),
)
```

Every search option on the field — `decoration`, `origin`, `selectionFields`,
and the rest — reaches the dialog and fullscreen search too.

In both, the field stays in place and only the results scroll. The fullscreen
search puts the field in the top bar with a back button, as platform search
screens do, and opens as a regular page, so the system back gesture closes it.

## Change or translate the widget's text

The widgets' text follows your app's language in English, Hebrew, Arabic,
Russian, French, German, Spanish and Portuguese. If your app lists the
language in `supportedLocales`, there is nothing to do. A
regional locale uses its language (`fr-CA` gets French) and any other language
gets English. Hebrew and Arabic read right-to-left because your app does.

To show the widgets in a language other than the app's:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  strings: const PlacesStrings(locale: Locale('he')),
)
```

`PlacesAutocompleteController` used without a widget and `PlacesClient` send only
what they are given; unset, Google picks (the browser's language on web, English
elsewhere). Pass `PlacesAutocompleteOptions(languageCode: 'he')` there.

To change one string, set only that one; the rest stay in the same language:

```dart
strings: const PlacesStrings(searchHint: 'חפשו מסעדה'),
```

Portuguese is one bundle with Brazilian wording. A European Portuguese app can
override the two strings that differ, only when its locale is `pt-PT`:

```dart
strings: Localizations.localeOf(context) == const Locale('pt', 'PT')
    ? const PlacesStrings(
        loadingText: 'A carregar locais…',
        selectionLoadingLabel: 'A carregar detalhes do local',
      )
    : const PlacesStrings(),
```

The [API reference](api_reference.md#display-strings) lists every string.

`PlacePhotoView` and `PlacesPhotoAttribution` use the same `strings:` for their
"Photo by" text, the "View on Google Maps" link, and the retry button.

### Distance units

With `origin` set, distances read "850 m" or "1.2 km", and "500 ft" or "0.8 mi"
on devices whose region is the United States, United Kingdom, Liberia or
Myanmar. Numbers use the language's decimal separator and digits ("1,2 km" in
German). On web, the region comes from the browser's language setting, and a
language with no region gets metric. To force a system:

```dart
strings: const PlacesStrings(distanceUnits: PlacesDistanceUnits.metric),
```

### The result language is separate

This is only the widgets' own text. The language of place names and addresses
Google returns is `languageCode`. Leave it unset and the field, form field and
`show()` send the app's language with its region (`pt-PT`, `en-GB`, `ja-JP`
even where no labels exist), from `PlacesStrings.locale` if set, else the app's
`Localizations`; the script subtag is kept, so `zh_Hant` asks for Traditional characters. A
locale switch applies from the next request, and `selectionLanguageCode` follows
the resolved value. Set `languageCode` only to override it:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  // Hebrew labels, English place names and addresses.
  languageCode: 'en',
  strings: const PlacesStrings(locale: Locale('he')),
)
```

## Limit results to an area

`locationBias` prefers places in an area but can still return others.
`locationRestriction` returns only places inside it. Both take a circle or a
rectangle:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  locationBias: LocationBias.circle(
    center: const PlaceCoordinates(latitude: 51.5074, longitude: -0.1278),
    radiusMeters: 20000,
  ),
)
```

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  locationRestriction: LocationRestriction.rectangle(
    low: const PlaceCoordinates(latitude: 51.28, longitude: -0.51),
    high: const PlaceCoordinates(latitude: 51.69, longitude: 0.33),
  ),
)
```

`low` is the south-west corner and `high` the north-east one. Use one of the
two options, not both. A circle's radius can be at most 50,000 meters.

Some calls accept only one shape:

| Call | `locationBias` | `locationRestriction` |
| --- | --- | --- |
| Autocomplete (the widgets, `autocomplete()`) | circle or rectangle | circle or rectangle |
| Autocomplete through Maps JavaScript — the web default | circle or rectangle | rectangle only; a circle fails with a `validation` error |
| `searchText()` | circle or rectangle | rectangle only |
| `searchNearby()` | — | circle only, and required |

To limit results to whole countries rather than an area, use
`includedRegionCodes` instead.

## Get a place's time zone

There are two ways, and they return different things.

Add `PlaceField.timeZone` or `PlaceField.utcOffsetMinutes` to the details
request. They come back on the place, with no second API:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  selectionFields: {
    ...PlaceFieldPresets.address,
    PlaceField.timeZone,
    PlaceField.utcOffsetMinutes,
  },
  onSelection: (selection) {
    final place = selection.place!;
    debugPrint(place.timeZone?.id); // America/New_York
    debugPrint('${place.utcOffsetMinutes}'); // -240, the offset now
  },
)
```

Both are Pro fields, so the details request is no longer billed as Essentials.

Or set `fetchTimeZoneOnSelection: true`. After the details request, the widget
calls Google's Time Zone API and puts a `PlaceTimeZoneData` on the selection:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  fetchTimeZoneOnSelection: true,
  selectionTimeZoneAt: DateTime.utc(2026, 12, 25, 12),
  onSelection: (selection) {
    final zone = selection.timeZone!;
    debugPrint(zone.timeZoneId); // America/New_York
    debugPrint(zone.timeZoneName); // Eastern Standard Time
    debugPrint('${zone.rawOffset + zone.dstOffset}'); // -5:00:00.000000
  },
)
```

`rawOffset` is the standard offset and `dstOffset` the daylight-saving part, at
`selectionTimeZoneAt` (now, when unset). The Time Zone API is billed separately
and must be enabled for the key. This option always makes the details request,
even with `fetchPlaceDetailsOnSelection: false`, and adds `PlaceField.location`
to it, which is Essentials.

Without a widget, `client.fetchTimeZoneForPlace(place)` and
`client.fetchTimeZone(TimeZoneRequest(location: coordinates))` return the same
`PlaceTimeZoneData`.

## Customize the field and the suggestions

Four steps, lightest first. Stop at the first one that does what you need.

**1. Restyle the default rows with a theme.** The suggestion rows are
`ListTile`s, so the `listTileTheme` of a `Theme` around the field — or of your
app's `ThemeData` — changes their text, colours, and padding:

```dart
Theme(
  data: Theme.of(context).copyWith(
    listTileTheme: const ListTileThemeData(
      titleTextStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      subtitleTextStyle: TextStyle(fontSize: 13),
    ),
  ),
  child: PlacesAutocompleteField(apiKey: apiKey),
)
```

The characters that match the typed text stay bold. Use a `Theme` rather than a
`ListTileTheme` widget: the dialog and fullscreen search get the `Theme`, but
Flutter does not carry a `ListTileTheme`'s text styles into them.

**2. Build each row.** `suggestionItemBuilder` replaces the whole row. It gets
the suggestion, whether the keyboard has highlighted it, and `onSelected`,
which selects it as a tap on a default row does:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  suggestionItemBuilder: (context, item) => switch (item.suggestion) {
    final PlaceSuggestion place => ListTile(
      tileColor: item.highlighted ? Theme.of(context).focusColor : null,
      leading: const Icon(Icons.place_outlined),
      title: Text(place.primaryText.text),
      subtitle: Text(place.secondaryText?.text ?? ''),
      onTap: item.onSelected,
    ),
    final QuerySuggestion query => ListTile(
      leading: const Icon(Icons.search),
      title: Text(query.displayText),
      onTap: item.onSelected,
    ),
  },
)
```

`item.distanceText` is the formatted distance for a row, or `null` without `origin`.

A `QuerySuggestion` only arrives with `includeQueryPredictions: true`. The
default rows carry a screen-reader label; give your rows one too, for example
with `Semantics`.

**3. Build the whole suggestion area.** `suggestionsViewBuilder` gets the
area's `status` — `loading`, `results`, `empty`, or `error` — the built rows as
`items`, the typed `error`, `onRetry`, Google's `attribution`, and
`defaultView`, the package's own view for the current state. Change only the
states you care about:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  suggestionsViewBuilder: (context, view) => switch (view.status) {
    PlacesSuggestionsStatus.error
        when view.error?.kind == PlacesErrorKind.network =>
      Card(
        child: ListTile(
          title: const Text('You are offline.'),
          trailing: TextButton(
            onPressed: view.onRetry,
            child: const Text('Try again'),
          ),
        ),
      ),
    _ => view.defaultView,
  },
)
```

The same builder caps the area's height, or adds dividers between rows:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  suggestionsViewBuilder: (context, view) => ConstrainedBox(
    constraints: const BoxConstraints(maxHeight: 240),
    child: view.status == PlacesSuggestionsStatus.results
        ? Card(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: view.items.length,
                    itemBuilder: (context, index) => view.items[index],
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1),
                  ),
                ),
                ?view.attribution,
              ],
            ),
          )
        : view.defaultView,
  ),
)
```

Put `view.items` in your list rather than building rows yourself, so arrow
keys keep the highlighted row in view. Inline, the area floats over the page
with the field's width and whatever height is left above the keyboard, so make
it scroll. Keep `view.attribution` — the Google Maps logo, which carries its own clear
space — in the same container as the results: Google requires it beside its
data when no Google map is shown
([attribution](https://developers.google.com/maps/documentation/places/web-service/place-autocomplete#attribution),
[logo rules](https://developers.google.com/maps/documentation/places/web-service/policies#logo)).

**4. Build the field.** `fieldBuilder` replaces the text field. It must use the
`controller` and `focusNode` it is given and call `onChanged` when the user
types — that call starts the search. `onTap` opens the dialog or fullscreen
search in those field modes, `onClear` clears everything, and
`selectionLoading` is `true` while the picked place's details load. The
default field draws a progress bar meanwhile; a custom one shows its own.
Honour `readOnly` and `enabled` where your field can. `decoration` is not used;
in a form, the validation message arrives as `errorText`, and the form field's
`errorBuilder` is not used.

Every builder reaches the dialog and fullscreen search too.

### A Cupertino-style search

The three builders together give a search that uses no Material widget. This
uses `package:cupertino_ui`, which your app adds itself:

```dart
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';

PlacesAutocompleteField(
  apiKey: apiKey,
  fieldBuilder: (context, field) => CupertinoSearchTextField(
    controller: field.controller,
    focusNode: field.focusNode,
    placeholder: field.strings.searchHint,
    onChanged: field.onChanged,
    onTap: field.onTap,
    onSuffixTap: field.onClear ?? () {},
    enabled: field.enabled,
    autofocus: field.autofocus,
  ),
  suggestionItemBuilder: (context, item) {
    final background = item.highlighted
        ? CupertinoColors.systemFill.resolveFrom(context)
        : null;
    return switch (item.suggestion) {
      final PlaceSuggestion place => CupertinoListTile(
        onTap: item.onSelected,
        backgroundColor: background,
        title: Text(place.primaryText.text),
        subtitle: place.secondaryText == null
            ? null
            : Text(place.secondaryText!.text),
      ),
      final QuerySuggestion query => CupertinoListTile(
        onTap: item.onSelected,
        backgroundColor: background,
        leading: const Icon(CupertinoIcons.search),
        title: Text(query.displayText),
      ),
    };
  },
  suggestionsViewBuilder: (context, view) => SingleChildScrollView(
    child: CupertinoListSection.insetGrouped(
      footer: view.status == PlacesSuggestionsStatus.results
          ? view.attribution
          : null,
      children: switch (view.status) {
        PlacesSuggestionsStatus.results => view.items,
        PlacesSuggestionsStatus.loading => <Widget>[
          CupertinoListTile(
            leading: const CupertinoActivityIndicator(),
            title: Text(view.strings.loadingText),
          ),
        ],
        PlacesSuggestionsStatus.empty => <Widget>[
          CupertinoListTile(title: Text(view.strings.noResultsText)),
        ],
        PlacesSuggestionsStatus.error => <Widget>[
          CupertinoListTile(
            title: Text(view.strings.errorText),
            trailing: CupertinoButton(
              onPressed: view.onRetry,
              child: Text(view.strings.retryText),
            ),
          ),
        ],
      },
    ),
  ),
)
```

Outside a coloured `Material`, as in this footer, the logo follows the theme's brightness.

`onSuffixTap: field.onClear ?? () {}` matters. Without a callback,
`CupertinoSearchTextField` clears the text itself and reports it as an edit,
which the widget ignores in the dialog and fullscreen field modes, so the
selection would survive the clear. `CupertinoSearchTextField` has no read-only
option; typing into it while a picked place's details load simply abandons that
pick and searches again.
The same field works inside a `CupertinoApp`; the package then prints a one-time
note in debug builds and needs nothing else. The dialog and fullscreen search
keep their own Material top bar and dialog frame.

### Your own field in an app on `package:flutter/material.dart`

An app that has not moved to `material_ui` can return its own `TextField` and
keep its own theme. Wrap it in a `Material`, which the dialog and fullscreen
search need:

```dart
import 'package:flutter/material.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';

PlacesAutocompleteField(
  apiKey: apiKey,
  fieldBuilder: (context, field) => Material(
    type: MaterialType.transparency,
    child: TextField(
      controller: field.controller,
      focusNode: field.focusNode,
      onChanged: field.onChanged,
      onTap: field.onTap,
      readOnly: field.readOnly,
      enabled: field.enabled,
      autofocus: field.autofocus,
      decoration: InputDecoration(
        hintText: field.strings.searchHint,
        errorText: field.errorText,
      ),
    ),
  ),
)
```

Here `Material`, `TextField`, and `InputDecoration` are the app's own,
from `package:flutter/material.dart`.

## Search without a widget

`PlacesClient` makes the same calls the widgets make, plus Text Search, Nearby
Search, Place Photos, and Time Zone. Create one client, share it, and close it
when you are done:

```dart
final client = PlacesClient(apiKey: apiKey);

final results = await client.searchText(
  const TextSearchRequest(
    textQuery: 'coffee near me',
    pageSize: 10,
  ),
);

for (final place in results) {
  debugPrint(place.displayName?.text);
}

await client.close();
```

Text Search and Nearby Search return `PlaceFieldPresets.minimal` by default —
a name, an address, and coordinates — and Place Details returns
`PlaceFieldPresets.address`. Pass `fields:` to ask for more.

Use `searchTextPage()` only when pagination metadata is needed:

```dart
final page = await client.searchTextPage(
  const TextSearchRequest(
    textQuery: 'coffee near me',
    pageSize: 10,
  ),
);

if (page.nextPageToken case final token?) {
  final nextPage = await client.searchTextPage(
    TextSearchRequest(
      textQuery: 'coffee near me',
      pageSize: 10,
      pageToken: token,
    ),
  );
  debugPrint('${nextPage.results.length} more places');
}
```

When requesting a later page, keep every other value from the first request
unchanged.

Nearby Search finds places of a type around a point, with no text query. Its
area is required and must be a circle:

```dart
final cafes = await client.searchNearby(
  NearbySearchRequest(
    locationRestriction: LocationRestriction.circle(
      center: const PlaceCoordinates(latitude: 40.7580, longitude: -73.9855),
      radiusMeters: 500,
    ),
    includedTypes: const ['cafe'],
  ),
);
```

## Build your own autocomplete UI

`PlacesAutocompleteController` runs the search for your own UI: you draw the field and the
suggestions, and it sends the requests, waits between keystrokes, and keeps every search and the
pick in one billing session.

```dart
class PlaceSearch extends StatefulWidget {
  const PlaceSearch({super.key});

  @override
  State<PlaceSearch> createState() => _PlaceSearchState();
}

class _PlaceSearchState extends State<PlaceSearch> {
  final controller = PlacesAutocompleteController(apiKey: 'YOUR_API_KEY');

  @override
  void dispose() {
    controller.dispose(); // Ends the session and closes the client.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: controller.textController,
          focusNode: controller.focusNode,
          onChanged: (_) => controller.search(),
        ),
        ListenableBuilder(
          listenable: controller,
          builder: (context, _) => switch (controller.status) {
            PlacesSuggestionsStatus.loading => const LinearProgressIndicator(),
            PlacesSuggestionsStatus.error => TextButton(
              onPressed: controller.retry,
              child: const Text('Try again'),
            ),
            _ => Column(
              children: [
                for (final suggestion in controller.suggestions)
                  ListTile(
                    title: Text(suggestion.displayText),
                    onTap: () async {
                      final selection = await controller.select(suggestion);
                      debugPrint('${selection?.place?.location}');
                    },
                  ),
              ],
            ),
          },
        ),
      ],
    );
  }
}
```

- `search()` follows the widget's rules: it waits `debounceDuration` (300 ms), sends nothing for
  text shorter than `minInputLength`, and replaces an earlier search.
- `select()` loads the place's coordinates and address — `PlaceFieldPresets.address`, as the
  widgets do — and ends the session with that request. It completes with the error if a request
  fails.
- When the user leaves your search without picking, call `controller.resetSession()` to end the
  session; `dispose()` does it too.
- Search and selection settings go in `options`, under the widgets' names:
  `PlacesAutocompleteController(apiKey: key, options: PlacesAutocompleteOptions(regionCode: 'us'))`.
- Google's policies require its Google Maps logo where you show its suggestions without a Google map;
  see [Places policies](https://developers.google.com/maps/documentation/places/web-service/policies).

Pass `client:` instead of `apiKey:` to share a client; the controller never closes one it was
given. Pass your own `textController` or `focusNode` to share them with the rest of your UI.

### Search again with a picked query suggestion

With `includeQueryPredictions: true` the suggestions include phrases such as "coffee near me".
They are not available on web through Maps JavaScript, the web default: there the option is
ignored and only places are suggested. A web client with a proxy and no API key gets them, because
its requests go over REST.

Picking a query suggestion fills the field and ends the session. To search for it straight away, so the user can
pick a place from the results, set `searchOnQuerySelection`:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  includeQueryPredictions: true,
  searchOnQuerySelection: true,
)
```

It works in every field mode, on `PlacesAutocompleteFormField`, and on
`PlacesAutocompleteOverlay.show()`. The search runs in a new billing session.

For something else — searching for different text, say — pass a controller and do it in
`onQuerySelection`, which is called first:

```dart
final controller = PlacesAutocompleteController();

PlacesAutocompleteField(
  apiKey: apiKey,
  controller: controller,
  includeQueryPredictions: true,
  onQuerySelection: (query) {
    controller.textController.text = '${query.displayText} open now';
    controller.search();
  },
)
```

A field in dialog or fullscreen mode opens its search with a controller of its own, so for those
pass the controller to `PlacesAutocompleteOverlay.show()` instead.

### A controller passed to a widget

While a widget uses a controller, the widget's own search parameters and client apply, not the
controller's `options` and client, and the widget's `debounceDuration`, when set, replaces the
controller's. The controller's own apply again once no widget uses it. One widget uses a
controller at a time.

### Without the controller

`PlacesClient` takes the session token directly. Reuse one token for the whole search, pass it to
Place Details, and end an abandoned session explicitly:

```dart
final sessionToken = AutocompleteSessionToken.generate();

final suggestions = await client.autocomplete(
  AutocompleteRequest(
    input: 'coffee',
    sessionToken: sessionToken,
  ),
);

if (suggestions.isEmpty) {
  await client.endAutocompleteSession(sessionToken);
} else {
  final place = await client.fetchPlace(
    PlaceDetailsRequest(
      placeId: suggestions.first.placeId,
      sessionToken: sessionToken,
    ),
  );
  debugPrint(place.formattedAddress);
}
```

Use `autocompleteSuggestions()` with `includeQueryPredictions: true` when the
application also accepts suggested search phrases instead of only places.

## Show the distance from the user's location

Set `origin` and Google returns a distance for every suggestion, which the field
renders beside it:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  origin: const PlaceCoordinates(latitude: 40.7580, longitude: -73.9855),
)
```

Two things to know before you use it:

- Distances are **straight-line**, not driving or walking distance. They will
  not match what a maps app shows for the same pair.
- `origin` only computes the number. It does not change which places are
  returned — use `locationBias` or `locationRestriction` for that.

Without `origin`, no distance is requested and none is rendered. That is the
default.

In a custom row, `item.distanceText` is the distance as the default row shows it
("1.2 km"), or `null` when there is none; see [Distance units](#distance-units).

### Using the device's location as the origin

**This package never requests location permission, and does not depend on any
location library.** Your app fetches the coordinates and passes them in. Any
package works; the example below uses
[`geolocator`](https://pub.dev/packages/geolocator).

Add the platform configuration first, or the request fails at runtime:

`android/app/src/main/AndroidManifest.xml`, inside `<manifest>`:

```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
```

`ios/Runner/Info.plist`, inside the top-level `<dict>`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Used to show how far each place is from you.</string>
```

On web the browser prompts on its own, but the page must be served over HTTPS
(or `localhost`). macOS needs a location entitlement in both
`macos/Runner/DebugProfile.entitlements` and `Release.entitlements`. Desktop
support otherwise depends on the location package you choose, not on this one.

Then resolve the coordinates and hand them to the field:

```dart
class _SearchPageState extends State<SearchPage> {
  PlaceCoordinates? _origin;

  @override
  void initState() {
    super.initState();
    _loadOrigin();
  }

  Future<void> _loadOrigin() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }
    final position = await Geolocator.getCurrentPosition();
    if (!mounted) {
      return;
    }
    setState(() {
      _origin = PlaceCoordinates(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return PlacesAutocompleteField(client: widget.client, origin: _origin);
  }
}
```

Every early return leaves `_origin` as `null`, so search keeps working and
simply shows no distances. Denying permission degrades the feature rather than
breaking the field.

A first GPS fix can take several seconds. Resolving it in `initState` as above
means the field is usable immediately and distances appear once the fix lands —
do not block the search on it.

## Show place photos

Ask for `PlaceField.photos` — it is not in the default fields, so without it
`place.photos` comes back empty — then show a photo with `PlacePhotoView`:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  selectionFields: {...PlaceFieldPresets.address, PlaceField.photos},
  onSelection: (selection) => setState(() => place = selection.place),
)
```

```dart
// import 'package:url_launcher/url_launcher.dart';
if (place?.photos case [final photo, ...])
  PlacePhotoView(
    photo: photo,
    apiKey: apiKey,
    height: 200,
    onOpenLink: (uri) => launchUrl(uri),
  ),
```

The widget fetches the photo, shows a progress indicator meanwhile and a retry
button if it fails, and draws the author's name and a "View on Google Maps"
link over the bottom of the image. Google requires that link, and on mobile and
desktop `onOpenLink` is what shows it — see
[Link to the photo on Google Maps](#link-to-the-photo-on-google-maps).
`PlaceField.photos` is an Essentials (IDs Only) field, so it does not raise the
details tier; each photo shown is one billed Place Photos request.

Pass `width` or `height`: the widget requests the photo at that size times the
device pixel ratio, so a thumbnail does not download a full-size image. Each
change of size fetches again, so use a fixed size rather than one that follows
a resizing window. `maxWidthPx` / `maxHeightPx` set the requested pixels
directly.

### A strip or a gallery

There is no gallery widget; compose `PlacePhotoView`s. A horizontal strip:

```dart
SizedBox(
  height: 120,
  child: ListView.separated(
    scrollDirection: Axis.horizontal,
    itemCount: place.photos.length,
    separatorBuilder: (context, index) => const SizedBox(width: 8),
    itemBuilder: (context, index) => PlacePhotoView(
      photo: place.photos[index],
      client: client,
      width: 160,
      height: 120,
    ),
  ),
)
```

A swipeable gallery is the same with a `PageView.builder`. A list builds the
photos on screen and a little beyond, so only those are fetched and billed —
but a photo scrolled away and back is built, fetched, and billed again. Share
one `client` across many views rather than giving each its own `apiKey`.

### Your own look

`builder` receives every state, with the package's `defaultView` to return for
the states you keep:

```dart
PlacePhotoView(
  photo: photo,
  client: client,
  width: 300,
  height: 200,
  builder: (context, view) => switch (view.status) {
    PlacePhotoStatus.loaded => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(borderRadius: BorderRadius.circular(12), child: view.image),
        ?view.attribution,
      ],
    ),
    PlacePhotoStatus.error => TextButton(
      onPressed: view.onRetry,
      child: Text('Could not load the photo (${view.error?.kind.name})'),
    ),
    PlacePhotoStatus.loading => view.defaultView,
  },
)
```

Place `view.attribution` with the image: it carries the author names and the
Google Maps link. Google's
[policies](https://developers.google.com/maps/documentation/places/web-service/policies)
allow leaving the author names out only when space is limited — a thumbnail,
say — and the user can open a larger version of the photo that carries the
attribution. That larger version must carry the Google Maps link too, so give
it the same `onOpenLink`.

### Link to the photo on Google Maps

Google requires that users can always open a photo on Google Maps. The
attribution therefore ends with a "View on Google Maps" link
(`PlacesStrings.viewOnGoogleMapsText`), and an author's name links to their
profile when Google returned one.

On web, a link opens in a new browser tab. On Android, iOS, macOS, Windows and
Linux the package cannot open a link without a plugin, so pass `onOpenLink`
with your app's own way of opening a URL — usually `url_launcher`, added to
your app:

```dart
// import 'package:url_launcher/url_launcher.dart';

PlacePhotoView(
  photo: photo,
  client: client,
  height: 200,
  onOpenLink: (uri) => launchUrl(uri),
)
```

Without `onOpenLink` on those platforms, the link is not shown, the author
names are plain text, and a debug notice says so once per run. Only `https` and
`http` links are ever passed on. `PlacePhoto.authors` also carries each
author's avatar (`photoUri`), which the policies ask you to show when space
allows.

### A photo you show yourself

If you download the image another way, `client.fetchPhotoMedia()` returns its
address, and `PlacesPhotoAttribution` draws the attribution, with its links,
to put beside it:

```dart
PlacesPhotoAttribution(photo: photo, onOpenLink: (uri) => launchUrl(uri))
```

Google does not allow photo names to be cached, and they can expire: always
take them from a fresh place response.

### Where the image comes from

The photo's address comes through the client — through your proxy, with
`PlacesClient.proxy()`. The image itself is downloaded by Flutter's image
loader straight from that address, so that request does not pass through the
proxy.

On web, looking up the address is a REST request even though autocomplete uses
Maps JavaScript, so it follows the client's `PlacesWebOptions.fallbackPolicy`:
with `apiKey:` the key is sent from the browser, and under `proxyOnly` the
widget needs a proxy client. See the
[security guide](security_and_transports.md#photos-and-time-zone).

## Know whether a place is open

Add `PlaceField.currentOpeningHours` (Enterprise tier; see
[Costs](costs.md)) to the fields you request, then read the typed hours:

```dart
PlacesAutocompleteField(
  apiKey: apiKey,
  selectionFields: {
    ...PlaceFieldPresets.address,
    PlaceField.businessStatus,
    PlaceField.currentOpeningHours,
  },
  onSelection: (selection) {
    final place = selection.place;
    final hours = place?.currentHours;
    if (place?.businessStatusValue == PlaceBusinessStatus.closedPermanently) {
      debugPrint('Closed for good');
    } else if (hours?.openNow == true) {
      debugPrint('Open now');
    } else if (hours?.nextOpenTime case final next?) {
      debugPrint('Opens ${next.toLocal()}'); // nextOpenTime is UTC
    }
  },
)
```

`regularHours` is the usual weekly schedule (`PlaceField.regularOpeningHours`);
`currentHours` is the next seven days, with holidays applied. A period with no
`close` is open around the clock, and `day` counts from 0 for Sunday. On web,
Maps JavaScript returns only `periods` and `weekdayDescriptions`, so for
`openNow`, `nextOpenTime` and special days use a client that goes over HTTP.

## Test code that uses the widgets

`PlacesClient.fake` answers from data you give it: no network, no key, and it
works on every platform, including `flutter test --platform chrome`. Pass it as
`client:` and drive the widget as a user would:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('picking a place returns its details', (tester) async {
    PlaceSelection? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: PlacesClient.fake(
              places: const [
                PlaceData(
                  id: 'central-park',
                  displayName: LocalizedText(text: 'Central Park'),
                  formattedAddress: 'New York, NY, USA',
                ),
              ],
            ),
            onSelection: (selection) => picked = selection,
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'central');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Central Park'));
    await tester.pumpAndSettle();

    expect(picked?.place?.formattedAddress, 'New York, NY, USA');
  });
}
```

In an app still on `package:flutter/material.dart`, import that instead and find the
field with `find.byType(EditableText)`, because `find.byType(TextField)` matches
`material_ui`'s `TextField` only.

Typing `central` lists the places whose suggestion text contains it, ignoring
case. Give `suggestions:` to control the rows yourself, including query
suggestions:

```dart
final client = PlacesClient.fake(
  places: const [PlaceData(id: 'central-park')],
  suggestions: const [
    PlaceSuggestion(
      placeId: 'central-park',
      placeResourceName: 'places/central-park',
      fullText: StructuredText(text: 'Central Park'),
      primaryText: StructuredText(text: 'Central Park'),
    ),
  ],
);
```

A pick fetches the whole place by its id, so an id with no place behaves as it
does with Google: a `PlacesException` of kind `googleApi`, status 404, code
`NOT_FOUND`. That is how to test your error handling:

```dart
test('an unknown place is reported', () async {
  final client = PlacesClient.fake();
  await expectLater(
    client.fetchPlaceById('missing'),
    throwsA(
      isA<PlacesException>()
          .having((e) => e.kind, 'kind', PlacesErrorKind.googleApi)
          .having((e) => e.code, 'code', 'NOT_FOUND'),
    ),
  );
});
```

Photos, time zones and searches are not faked and fail with an
unsupported-operation error, so a test that turns on `fetchTimeZoneOnSelection`
sees that error on selection. When you need more, write a transport: extend
`PlacesTransport`, override only what your test touches, and pass it to
`PlacesClient.custom`:

```dart
final class _Transport extends PlacesTransport {
  @override
  Future<List<AutocompleteSuggestion>> autocompleteSuggestions(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => const [];

  @override
  Future<PlaceData> fetchPlace(
    PlaceDetailsRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => PlaceData(id: request.placeId);
}

final client = PlacesClient.custom(transport: _Transport());
```

Those two overrides are all the widgets need. The same class can route requests
through your own backend in production; see the
[transport guide](security_and_transports.md#custom-transports-placestransport).
Faking at the `http.Client` level does not work on web, so prefer these.

## Cancel work that is no longer needed

Every client operation accepts an optional cancellation token:

```dart
final cancellation = PlacesCancellationToken();

final request = client.searchText(
  const TextSearchRequest(textQuery: 'coffee'),
  cancellationToken: cancellation,
);

cancellation.cancel();
await request;
```

HTTP transports abort the request. Maps JavaScript safely ignores a late
completion and reports a typed cancellation error. The widgets cancel their own
work when they are disposed.

## Secure proxy and platform identity

Use a keyless authenticated proxy client when the application should not carry
a Google web-service key:

```dart
final client = PlacesClient.proxy(
  placesEndpoint: Uri.parse('https://api.example.com/maps/places/v1'),
  timeZoneEndpoint: Uri.parse('https://api.example.com/maps/timezone'),
  authentication: (_) async => <String, String>{
    'Authorization': 'Bearer ${await session.currentAccessToken()}',
  },
);
```

The proxy must authenticate clients, allowlist operations, enforce quotas, and
add its restricted Google credential server-side. The package never forwards a
Google key to configured proxy endpoints.

For a key restricted to your Android or iOS app, pass the app's identity next to
the key. A key carries one application restriction
([Google](https://docs.cloud.google.com/docs/authentication/api-keys)), so each
platform's build passes its own key with `--dart-define=GOOGLE_MAPS_API_KEY=...`; the
identity is the one value that stays the same, and web and desktop send nothing:

```dart
PlacesAutocompleteField(
  apiKey: const String.fromEnvironment('GOOGLE_MAPS_API_KEY'),
  applicationIdentity: const PlacesApplicationIdentity.app(
    android: (packageName: 'com.example.app', certificateSha1: 'AA:BB:CC:…'),
    iosBundleId: 'com.example.app',
  ),
)
```

The same parameter is on `PlacesAutocompleteFormField`, `PlacesAutocompleteOverlay`
and its `show()`, `PlacesAutocompleteController` and `PlacePhotoView`. When you
share one `client:`, set it on the client instead:

```dart
final client = PlacesClient(
  apiKey: const String.fromEnvironment('GOOGLE_MAPS_API_KEY'),
  options: const PlacesClientOptions(
    applicationIdentity: PlacesApplicationIdentity.app(
      android: (packageName: 'com.example.app', certificateSha1: 'AA:BB:CC:…'),
      iosBundleId: 'com.example.app',
    ),
  ),
);
```

`PlacesProxyConfiguration` can combine Maps JavaScript with a proxy fallback on
web. See [Security and transport configuration](security_and_transports.md) for
the setup guide, the platform table, the transport matrix, CSP options, and
direct-fallback risks.

## Typed errors and HTTP ownership

All package-generated failures are `PlacesException` values:

```dart
try {
  await client.searchText(
    const TextSearchRequest(textQuery: 'coffee'),
  );
} on PlacesException catch (error) {
  debugPrint('${error.kind.name}: ${error.message}');
  if (error.retryable) {
    // Offer a retry action.
  }
}
```

The widgets pass the same errors to `onError`.

`kind` is the value to `switch` on:

| `PlacesErrorKind` | Meaning |
| --- | --- |
| `validation` | The request broke a documented limit and was never sent. |
| `configuration` | The client or transport is set up wrongly. |
| `network` | No response arrived — offline, DNS, or a dropped connection. |
| `timeout` | The request took longer than `PlacesClientOptions.requestTimeout`. |
| `cancellation` | The caller or the widget cancelled the work. |
| `http` | A non-success HTTP response with no Google error in it. |
| `googleApi` | Google returned an error, such as `PERMISSION_DENIED`; `code` holds its status. |
| `proxy` | Your proxy returned an invalid or proxy-specific response. |
| `javascript` | Maps JavaScript failed to load or to run, on web. |
| `unknown` | Anything the package could not classify. |

An injected `http.Client` remains caller-owned by default. Transfer ownership
only when `PlacesClient.close()` should also close it:

```dart
final client = PlacesClient(
  apiKey: apiKey,
  httpClient: injectedClient,
  options: const PlacesClientOptions(
    httpClientOwnership: PlacesHttpClientOwnership.placesClient,
  ),
);
```

HTTP client injection is unsupported on web. To fake the package in tests, use
[`PlacesClient.fake`](#test-code-that-uses-the-widgets).

## Common widget options

The options most apps set. They work on `PlacesAutocompleteField`,
`PlacesAutocompleteFormField`, and `PlacesAutocompleteOverlay.show()`. The
[API reference](api_reference.md#widget-defaults) lists every option and its
default, including `TextField`'s own options, which are passed to the default
field.

| Option | Default | Use when |
| --- | --- | --- |
| `apiKey` / `client` | one required | The widget owns a client, or you share yours. |
| `fieldMode` | `inline` | You want inline, dialog, or fullscreen UI. |
| `languageCode` | `null` | You want localized Google results. |
| `regionCode` | `null` | You want region-aware ranking or formatting. |
| `includedRegionCodes` | empty | You only want results in some countries. |
| `includedPrimaryTypes` | empty | You want types such as `restaurant` or `PlaceTypePresets.cities`. |
| `locationBias` | `null` | You prefer results near an area. |
| `locationRestriction` | `null` | You only want results inside an area. |
| `fetchPlaceDetailsOnSelection` | `true` | Set `false` when only the place ID is needed. |
| `selectionFields` | `address` | You need more than coordinates and an address. |
| `minInputLength` | `1` | You want fewer billed requests: no search until this many characters. |
| `debounceDuration` | 300 ms | You want fewer billed requests: a longer pause before each search. |

`locationBias` and `locationRestriction` cannot be used together; see
[Limit results to an area](#limit-results-to-an-area). `strings` changes the
widget's own text; see
[Change or translate the widget's text](#change-or-translate-the-widgets-text).
`fieldMode` belongs to the field widgets; `show()` takes `mode` instead.

## Troubleshooting

The widget shows a short error message. Pass `onError: (error) => debugPrint('$error')` to see the
`PlacesException`, which carries Google's own explanation.

| Symptom | Fix |
| --- | --- |
| `HTTP 403, PERMISSION_DENIED`: "Places API (New) has not been used in project…" | Enable **Places API (New)** for the key's project. The legacy Places API is a different API and cannot be enabled on new projects. |
| `HTTP 403, PERMISSION_DENIED` mentioning billing | Enable billing on the Google Cloud project. |
| `HTTP 403, PERMISSION_DENIED`: "Requests from this Android client application…" or "…iOS client application… are blocked" | The key is restricted to your app but the request carried no identity. Pass `applicationIdentity:` — see [Restricted API keys](../README.md#restricted-api-keys). |
| On web, including `--wasm` builds, nothing loads and the browser console shows `ApiNotActivatedMapError` or `RefererNotAllowedMapError` | Enable the **Maps JavaScript API**, and add your site to the key's website restrictions. Wasm builds use it from `0.7.0` on. |
| `REQUEST_DENIED` from a time-zone lookup | Enable the **Time Zone API** for the key, or turn off `fetchTimeZoneOnSelection`. |
| `place.photos` is always empty | Photos are not in the default fields. Add `PlaceField.photos` to `selectionFields`, as shown in [Show place photos](#show-place-photos). |
| Coming from the legacy Places API | See [Coming from the legacy Places API](coming_from_legacy_places_api.md). |
| `place.displayName` is `null` | It is a Pro field, not in the default. Use `selection.suggestion.primaryText.text`, or add `PlaceField.displayName`. |
