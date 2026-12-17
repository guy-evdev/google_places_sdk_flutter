# API Reference

Detailed defaults and field-mask preset reference for
`google_places_sdk_flutter`. For task-by-task guides, see [Recipes](recipes.md).
Every class and member, with its documentation, is in the
[generated API docs](https://pub.dev/documentation/google_places_sdk_flutter/latest/)
on pub.dev.

## Contents

- [Widget Defaults](#widget-defaults)
- [Display Strings](#display-strings)
- [Builders](#builders)
- [Place Photos](#place-photos)
- [Client and Request Defaults](#client-and-request-defaults)
- [Autocomplete Sessions](#autocomplete-sessions)
- [Errors, Validation, and Ownership](#errors-validation-and-ownership)
- [Security and Transports](#security-and-transports)
- [Text Search Pagination](#text-search-pagination)
- [Testing and custom transports](#testing-and-custom-transports)
- [Place Response Accessors](#place-response-accessors)
- [Version 0.6 release notes](#version-06-release-notes)
- [Place Field Presets](#place-field-presets)
- [Place Type Presets](#place-type-presets)

## Widget Defaults

`PlacesAutocompleteField` and `PlacesAutocompleteFormField` share the same
autocomplete options. The form field also adds the standard `FormField`
callbacks and validation options.

As of `0.7.0` the widget layer is built on
[`material_ui`](https://pub.dev/packages/material_ui), so the `InputDecoration` below — and the one
on `PlacesAutocompleteOverlay` and `PlacesAutocompleteOverlay.show()` — is
`material_ui`'s type, not `package:flutter/material.dart`'s. The name and every field on it are
unchanged; only the library it is imported from moved. See
[MIGRATION.md](../MIGRATION.md#070). Every other type in these tables comes from
`package:flutter/widgets.dart`, `painting`, `services`, or `foundation` and is unaffected.

| Field | Type | Default | Notes |
| --- | --- | --- | --- |
| `client` | `PlacesClient?` | `null` | Caller-owned client used for every request. Pass exactly one of `client` and `apiKey`. |
| `apiKey` | `String?` | `null` | The widget creates its own client from this key, closes it on dispose, and replaces it when the key changes. |
| `applicationIdentity` | `PlacesApplicationIdentity?` | `null` | Only with `apiKey`: sends the headers an app-restricted key needs. See [Application identity](#application-identity). With `client`, set it in that client's `PlacesClientOptions`. |
| `controller` | `PlacesAutocompleteController?` | `null` | When omitted, the widget owns an internal controller. |
| `decoration` | `InputDecoration?` | `null` | Falls back to `InputDecoration()` and preserves user styling. In the fullscreen search, where the field sits in the top bar, it has no border unless the decoration sets one. |
| `strings` | `PlacesStrings` | `const PlacesStrings()` | The widget's own text. Follows the app's language by default; see [Display Strings](#display-strings). |
| `languageCode` | `String?` | The app's `Locale` | Result language. Unset, the field, form field and `show()` send the app's language-region tag (`PlacesStrings.locale`, else the app's `Localizations`; a script subtag such as `zh-Hant` is kept). A controller used without a widget and `PlacesClient` send nothing unless given. |
| `regionCode` | `String?` | `null` | Preferred CLDR region code for autocomplete. |
| `origin` | `PlaceCoordinates?` | `null` | Makes Google return a straight-line distance for each suggestion, which the widget then renders. Does not bias or restrict results. For device location, see the [recipe](recipes.md#using-the-devices-location-as-the-origin) — the package never requests location permission. |
| `locationBias` | `LocationBias?` | `null` | Soft geographic preference. Cannot be combined with `locationRestriction`. |
| `locationRestriction` | `LocationRestriction?` | `null` | Hard geographic restriction. Cannot be combined with `locationBias`. |
| `includedPrimaryTypes` | `List<String>` | `const <String>[]` | Google primary type filters, such as `restaurant`, `cafe`, or `(cities)`. [`PlaceTypePresets`](#place-type-presets) has common ones. |
| `includedRegionCodes` | `List<String>` | `const <String>[]` | CLDR region-code filters. |
| `includePureServiceAreaBusinesses` | `bool` | `false` | Includes pure service-area businesses in autocomplete. |
| `includeFutureOpeningBusinesses` | `bool` | `false` | Includes businesses that have not opened yet in autocomplete. |
| `fetchPlaceDetailsOnSelection` | `bool` | `true` | Resolves the selected place before `onSelection`, ending the autocomplete session with one Place Details request. `false` skips it. |
| `fetchTimeZoneOnSelection` | `bool` | `false` | Resolves details and then Google Time Zone data. |
| `selectionFields` | `Set<PlaceField>` | `PlaceFieldPresets.address` | Details fields used when selection details are fetched. The default is all Essentials. Because this request ends the autocomplete session, one Pro or Enterprise field bills it at Enterprise + Atmosphere. |
| `selectionLanguageCode` | `String?` | resolved `languageCode` | Overrides the autocomplete language for follow-up details. On web the details reuse the Maps JavaScript prediction to keep the billing session, so a value that differs from the autocomplete one is not applied. |
| `selectionRegionCode` | `String?` | `null` | Overrides `regionCode` for follow-up details. Same web limit as `selectionLanguageCode`. |
| `selectionTimeZoneAt` | `DateTime?` | `null` | Time-zone timestamp; when omitted, the backend uses now. |
| `selectionTimeZoneLanguageCode` | `String?` | `null` | Time-zone language; falls back to selection language, then autocomplete language. |
| `fieldMode` | `PlacesAutocompleteFieldMode` | `PlacesAutocompleteFieldMode.inline` | `inline`, `dialog`, or `fullscreen`. |
| `onSelection` | `ValueChanged<PlaceSelection>?` | `null` | Called for selected place suggestions. |
| `onClearField` | `VoidCallback?` | `null` | Called when the user presses the clear button — inside the dialog or fullscreen search too, which clears the field as well — or types over a picked place. Not called by `FormState.reset()`. |
| `onError` | `ValueChanged<Object>?` | `null` | Called for autocomplete/details/time-zone errors. |
| `maxSuggestions` | `int` | `5` | Clamped to Google Autocomplete's five-suggestion response limit. |
| `minInputLength` | `int` | `1` | The fewest characters, as the user sees them and after trimming spaces, before the field searches. Shorter input sends no billed request. |
| `debounceDuration` | `Duration?` | `null` | How long typing must pause before a search. `null` uses the controller's `debounceDuration`, 300 milliseconds by default. |
| `enabled` | `bool` | `true` | Enables text field interaction. |
| `autofocus` | `bool` | `false` | Requests focus when built. |
| `unfocusOnSelection` | `bool` | `true` | Whether picking a place takes focus from the field, which on a phone hides the keyboard. Inline mode only; the dialog and fullscreen search close on a pick. |
| `suggestionsViewOpenDirection` | `OptionsViewOpenDirection` | `OptionsViewOpenDirection.mostSpace` | Which side of the field the suggestions open on: the one with more room, or always `down` or `up`. Inline mode only; the dialog and fullscreen search show them below the field. |
| `showPoweredByGoogle` | `bool` | `true` | Shows the Google Maps logo Google requires beside suggestions shown without a Google map. Turning it off leaves meeting Google's terms to you. |
| `includeQueryPredictions` | `bool` | `false` | Adds query suggestions alongside place suggestions. Ignored on web through Maps JavaScript, which has none. |
| `onQuerySelection` | `ValueChanged<QuerySuggestion>?` | `null` | Called when a query suggestion is selected. |
| `searchOnQuerySelection` | `bool` | `false` | Whether picking a query suggestion searches for its text at once, in a new billing session. Every field mode. |
| `fieldBuilder` | `PlacesFieldBuilder?` | `null` | Builds the text field instead of the default one; see [Builders](#builders). Only `decoration`'s `errorText` is then used. |
| `suggestionItemBuilder` | `PlacesSuggestionItemBuilder?` | `null` | Builds each suggestion row, place or query. |
| `suggestionsViewBuilder` | `PlacesSuggestionsViewBuilder?` | `null` | Builds the suggestion area in each state: loading, results, empty, error. |
| `suggestionBuilder` | `Widget Function(BuildContext, PlaceSuggestion)?` | `null` | **Deprecated in `0.7.0`, removed in `1.0.0`** — use `suggestionItemBuilder`. Builds only the title of a place row. Cannot be combined with `suggestionItemBuilder`. |

The widgets also take `TextField`'s own options, under the same names and with the same
defaults, and pass them to the default field — in the dialog and fullscreen search too. With a
`fieldBuilder`, set them on your own field instead.

| Field | Default | Notes |
| --- | --- | --- |
| Every `TextField` option except `controller`, `focusNode`, `decoration`, `enabled`, `autofocus` (the widget's own), `readOnly`, `canRequestFocus`, `obscureText`, `obscuringCharacter`, `maxLines`, `minLines`, `expands`, `restorationId`, and the deprecated `toolbarOptions` and `scribbleEnabled` (not possible in a one-line search field) | `TextField`'s, except `keyboardType`: `TextInputType.streetAddress` — a keyboard suited to addresses on Android, and a capitalize-words hint to Linux input methods; the usual text keyboard on iOS, the web, macOS, and Windows | `onChanged`, `onTap`, `onTapOutside`, and `onTapUpOutside` are called as well as the widget's own handling. `contextMenuBuilder`'s menu also works in apps on `package:flutter/material.dart`; `null` turns it off. `scrollController`, `undoController`, and `statesController` attach to the field the user types in — in dialog and fullscreen modes the search field, not the launcher. `groupId` also covers the suggestions. `autofillHints: null` turns autofill off. `PlacesAutocompleteFormField`'s `restorationId` is the form field's own. |

Additional `PlacesAutocompleteFormField` defaults:

| Field | Type | Default | Notes |
| --- | --- | --- | --- |
| `validator` | `FormFieldValidator<PlaceSelection?>?` | `null` | Standard form validation callback. |
| `onSaved` | `FormFieldSetter<PlaceSelection?>?` | `null` | Standard form save callback. |
| `onReset` | `VoidCallback?` | `null` | Called after the initial selection is restored. |
| `forceErrorText` | `String?` | `null` | Forces the standard FormField error state. |
| `errorBuilder` | `FormFieldErrorBuilder?` | `null` | Builds custom error presentation for the default field. With `fieldBuilder`, the message reaches your field as `PlacesFieldData.errorText` instead. |
| `restorationId` | `String?` | `null` | Enables FormField state restoration. |
| `initialValue` | `PlaceSelection?` | `null` | Initial form value. `PlaceSelection.fromPlace(place)` builds one from a place fetched by its saved ID; see the [recipe](recipes.md#start-from-a-saved-place). |
| `autovalidateMode` | `AutovalidateMode` | `AutovalidateMode.disabled` | Standard form autovalidation mode. |

`PlacesAutocompleteController` — passed to a widget as `controller:`, or used on its own to run
the search for your own UI (see [the recipe](recipes.md#build-your-own-autocomplete-ui)):

| Field | Type | Default | Notes |
| --- | --- | --- | --- |
| `initialText` | `String` | `''` | Text the field starts with. Not with `textController`. |
| `debounceDuration` | `Duration` | 300 milliseconds | How long typing must pause before an autocomplete request is sent. A longer pause sends fewer billed requests. A widget's own `debounceDuration`, when set, takes precedence. |
| `textController` | `TextEditingController?` | `null` | Your own; the controller creates one when omitted, and disposes only that one. |
| `focusNode` | `FocusNode?` | `null` | Your own; the controller creates one when omitted, and disposes only that one. |
| `apiKey` | `String?` | `null` | For use without a widget: the controller creates a client and closes it in `dispose()`. |
| `applicationIdentity` | `PlacesApplicationIdentity?` | `null` | Only with `apiKey`; see [Application identity](#application-identity). |
| `client` | `PlacesClient?` | `null` | For use without a widget: a client you own, never closed by the controller. Not with `apiKey`. |
| `options` | `PlacesAutocompleteOptions` | `const PlacesAutocompleteOptions()` | What it searches for and what a pick returns, used without a widget. The fields have the widgets' names and defaults: `languageCode` through `selectionTimeZoneLanguageCode`, `maxSuggestions` 5, `minInputLength` 1, `fetchPlaceDetailsOnSelection` `true`, `selectionFields` `PlaceFieldPresets.address`. Changing what it searches for ends the session; `maxSuggestions`, `minInputLength`, and the selection settings apply from the next search or pick. |

While a widget uses the controller, the widget's own parameters and client apply instead of
`options` and `client`. The controller's state — `suggestions`, `status`, `error`,
`highlightIndex`, `selectionLoading`, `selectedSelection`, `sessionToken` — is read-only, and it
notifies its listeners when any of it changes. `search()`, `retry()`, `select()`,
`moveHighlight()`, `clear()`, and `resetSession()` drive it; `select()`, `clear()`,
`resetSession()`, and `dispose()` each end the billing session.

`PlacesAutocompleteOverlay.show()` accepts the same autocomplete options as the
field widgets, including `decoration`, `origin`, `enabled`,
`showPoweredByGoogle`, `minInputLength`, `debounceDuration`, the `TextField`
options, the three builders, and `onClearField`, plus these overlay-specific
fields:

| Field | Type | Default | Notes |
| --- | --- | --- | --- |
| `context` | `BuildContext` | Required | Context used for dialog or route presentation. |
| `client` / `apiKey` | `PlacesClient?` / `String?` | `null` | Exactly one. Given a key, the overlay creates a client and closes it once the overlay has closed. |
| `applicationIdentity` | `PlacesApplicationIdentity?` | `null` | Only with `apiKey`; see [Application identity](#application-identity). |
| `controller` | `PlacesAutocompleteController?` | `null` | When omitted, the overlay creates and disposes one. |
| `initialText` | `String` | `''` | Initial text for an internally owned controller. |
| `mode` | `PlacesAutocompleteOverlayMode` | `PlacesAutocompleteOverlayMode.dialog` | `dialog` or `fullscreen`. A dialog's barrier is the app's `DialogTheme.barrierColor` if set, else the colour scheme's `scrim` at 32 % on Material 3 (black at 54 % on Material 2). Set `DialogTheme.barrierColor` for a different barrier. |
| `useRootNavigator` | `bool` | `true` | Presents and dismisses with the root navigator. |
| `title` | `String?` | `null` | Falls back to `strings.overlayTitle`. Shown above the field in `dialog` mode; in `fullscreen` mode the field takes the top bar, so screen readers announce the title as the screen's name instead. |

When a `PlacesAutocompleteField` in `dialog` or `fullscreen` mode opens an
overlay, it forwards every option except `controller` and `autofocus` — the
overlay has its own controller, seeded with the field's text and
`debounceDuration`, and always takes focus — and the inline-only
`unfocusOnSelection` and `suggestionsViewOpenDirection`. The field calls its
own `onSelection` once the overlay returns a place, and clears itself when the
user clears the overlay's field. Before `0.6.1` it
dropped `decoration`, `suggestionBuilder`, `showPoweredByGoogle`,
`onClearField`, and `enabled`.

## Display Strings

`PlacesStrings` holds every piece of text the package's widgets show. By
default the widgets follow the app's language (English, Hebrew, Arabic,
Russian, French, German, Spanish, Portuguese); set a value to replace that one
string, and every other string stays in the widgets' language. See the
[recipe](recipes.md#change-or-translate-the-widgets-text).

| Option | Type | Default | Meaning |
| --- | --- | --- | --- |
| `locale` | `Locale?` | `null` | Language of the widgets' text. `null` uses the app's active locale. A regional tag uses its base language; an unbundled language gets English. With `languageCode` unset, the field, form field and `show()` also get results in this language. |
| `distanceUnits` | `PlacesDistanceUnits?` | `null` | `metric` or `imperial`. `null` follows the device region: imperial in US, GB, LR and MM, otherwise metric. On web the region comes from the browser language, which often has none (metric). |

The English defaults below are what an English or unbundled-language app sees.

| Field | Default | Where it appears |
| --- | --- | --- |
| `searchHint` | `'Search places'` | Placeholder in an empty field, unless `decoration` sets `hintText`. |
| `loadingText` | `'Loading places…'` | While suggestions load. |
| `noResultsText` | `'No matching places found.'` | When Google returns no suggestions; also what a screen reader announces then. |
| `resultsAvailableLabel` | `'Search results available'` | What a screen reader announces once when a new set of suggestions arrives, with no count and never for a stale response. Same in inline, dialog, fullscreen and the form field. The keyboard-highlighted row is exposed as selected, in custom `suggestionItemBuilder` rows too. |
| `errorText` | `'Unable to load places.'` | When a request fails. |
| `retryText` | `'Retry'` | The retry button beside `errorText`. |
| `poweredByGoogleLabel` | `'Google Maps'` | Screen-reader label of the Google Maps logo; Google requires "Google Maps". An override is honoured, under your own responsibility for Google's terms. |
| `overlayTitle` | `'Search places'` | Dialog title; the fullscreen search's screen name for screen readers. Overridden by `title`. |
| `closeLabel` | `'Close'` | The dialog's close button and the fullscreen back button. |
| `clearLabel` | `'Clear search'` | Tooltip and screen-reader label of the clear button. |
| `placeSuggestionLabel` | `'Place suggestion'` | Screen-reader prefix for a place suggestion. |
| `querySuggestionLabel` | `'Query suggestion'` | Screen-reader prefix for a query suggestion. |
| `distanceUnitMeters` | `'m'` | Unit after a metric distance under 1 km, beside a suggestion when `origin` is set. |
| `distanceUnitKilometers` | `'km'` | Unit after a metric distance of 1 km or more. |
| `distanceUnitFeet` | `'ft'` | Unit after an imperial distance under 0.1 mi. |
| `distanceUnitMiles` | `'mi'` | Unit after an imperial distance of 0.1 mi or more. |
| `selectionLoadingLabel` | `'Loading place details'` | Screen-reader label of the progress bar while a picked place's details load. |
| `photoAttributionPrefix` | `'Photo by'` | Before the author names that `PlacePhotoView` and `PlacesPhotoAttribution` show. |
| `viewOnGoogleMapsText` | `'View on Google Maps'` | The link to the photo on Google Maps, after the author names. |

Distance format (only with `origin`; the number comes first, then a no-break space and the unit):

| Units | Range | Shown as |
| --- | --- | --- |
| metric | under 1 km | whole metres, `850 m` |
| metric | 1 km to under 10 km | one decimal, `1.2 km` |
| metric | 10 km and over | whole kilometres, `12 km` |
| imperial | under 0.1 mi | feet to the nearest 10, `500 ft` |
| imperial | 0.1 mi to under 10 mi | one decimal, `0.8 mi` |
| imperial | 10 mi and over | whole miles, `12 mi` |

The decimal separator and digits follow the locale, for example `1,2 km` in
German and Arabic-Indic digits in Egyptian Arabic. Ranges are decided on the
rounded value, so `10.0 km` never appears.

`PlacePhotoView` also uses `retryText`, on its retry button.
`PlacesPhotoAttribution`'s own `prefix` is deprecated; when set, it still wins
over `photoAttributionPrefix`.

## Builders

Three builders replace parts of the default UI. Each receives one data object,
so new fields can be added later without breaking your builder. They reach the
field, the form field, the overlay, and `show()`, in every mode. For worked
examples, including a Cupertino-style search, see the
[recipe](recipes.md#customize-the-field-and-the-suggestions).

`fieldBuilder` receives a `PlacesFieldData`:

| Field | Type | Meaning |
| --- | --- | --- |
| `controller` | `TextEditingController` | The text controller your field must use. |
| `focusNode` | `FocusNode` | The focus node your field must use. |
| `onChanged` | `ValueChanged<String>` | Call it when the user edits the text; it starts the search. |
| `onTap` | `VoidCallback?` | Opens the dialog or fullscreen search in those field modes; otherwise `null`. |
| `onClear` | `VoidCallback?` | Clears the text, the selection, and the search; `null` while there is nothing to clear. |
| `enabled` | `bool` | Whether the field accepts input. |
| `readOnly` | `bool` | `true` in the launcher field modes and while a selection loads. A field that ignores it still behaves: launcher edits are ignored, and typing over a loading pick abandons it. |
| `autofocus` | `bool` | Whether to take focus when first built. |
| `selectionLoading` | `bool` | The picked place's details are loading. A custom field shows this itself. |
| `errorText` | `String?` | The decoration's `errorText` — the form field's validation message. |
| `strings` | `PlacesStrings` | The widget's strings, already in the widget's language (`locale` and `distanceUnits` filled in), such as `searchHint`. |

`suggestionItemBuilder` receives a `PlacesSuggestionItemData`:

| Field | Type | Meaning |
| --- | --- | --- |
| `suggestion` | `AutocompleteSuggestion` | A `PlaceSuggestion` or a `QuerySuggestion`; the type is sealed. |
| `highlighted` | `bool` | Highlighted from the keyboard. The first row is highlighted when results arrive. |
| `onSelected` | `VoidCallback` | Selects the suggestion, exactly as a tap on a default row does. |
| `strings` | `PlacesStrings` | The widget's strings, resolved as above, such as `placeSuggestionLabel`. |
| `distanceText` | `String?` | The distance as the default row shows it, such as "1.2 km"; `null` without `origin` or for a `QuerySuggestion`. |

`suggestionsViewBuilder` receives a `PlacesSuggestionsViewData`:

| Field | Type | Meaning |
| --- | --- | --- |
| `status` | `PlacesSuggestionsStatus` | `loading`, `results`, `empty`, or `error`. `loading` covers the debounce too when no earlier results are on screen; over earlier results the debounce keeps `results`. |
| `suggestions` | `List<AutocompleteSuggestion>` | The suggestions, in Google's order. |
| `items` | `List<Widget>` | One built row per suggestion. Use these, so the highlighted row stays in view. |
| `error` | `PlacesException?` | Why the search failed, with its `kind`, `code`, and `retryable`. |
| `onRetry` | `VoidCallback` | Runs the failed search again. |
| `attribution` | `Widget?` | The Google Maps logo, with its clear space; `null` with `showPoweredByGoogle: false`. |
| `defaultView` | `Widget` | The package's own view for this state. |
| `strings` | `PlacesStrings` | The widget's strings, resolved as above, such as `retryText`. |

The suggestions themselves:

| Type | Fields |
| --- | --- |
| `AutocompleteSuggestion` | `fullText` (`StructuredText`), `displayText` (its text), `rawData` |
| `PlaceSuggestion` | `placeId`, `placeResourceName`, `primaryText` (the name), `secondaryText` (the rest of the address), `distanceMeters` (only with `origin`), `types` |
| `QuerySuggestion` | `matches` — a suggested search phrase, not a place. Arrives only with `includeQueryPredictions: true` |
| `StructuredText` | `text` and `matches`, the `TextMatch` ranges that match what the user typed |

## Place Photos

`PlacePhotoView` shows one `PlacePhoto` from `PlaceData.photos`, which arrives
only when `PlaceField.photos` was requested. For worked examples, including
strips and galleries, see the [recipe](recipes.md#show-place-photos).

| Option | Type | Default | Notes |
| --- | --- | --- | --- |
| `photo` | `PlacePhoto` | required | The photo to show. Changing its `name` fetches again. |
| `apiKey` / `client` | `String?` / `PlacesClient?` | one required | Exactly one. A client made from `apiKey` is owned and closed by the widget; a `client` passed in is never closed. |
| `applicationIdentity` | `PlacesApplicationIdentity?` | `null` | Only with `apiKey`; see [Application identity](#application-identity). |
| `width`, `height` | `double?` | `null` | The image's size in logical pixels. Also the size requested from Google: times the device pixel ratio, rounded up, at most 4800. |
| `maxWidthPx`, `maxHeightPx` | `int?` | `null` | Physical pixels to request, 1–4800. When either is set, they replace the size worked out from `width` and `height`. |
| `fit` | `BoxFit` | `BoxFit.cover` | How the image fills `width` and `height`. |
| `builder` | `PlacePhotoViewBuilder?` | `null` | Builds every state in place of the default look. |
| `strings` | `PlacesStrings` | `PlacesStrings()` | `photoAttributionPrefix`, `viewOnGoogleMapsText`, and `retryText`. |
| `onOpenLink` | `ValueChanged<Uri>?` | `null` | Opens the attribution's links: the photo on Google Maps, and an author's profile. Only `https` and `http` links. When `null`, a link opens in a new tab on web; on other platforms no link is shown and a debug notice prints once per run. `PlacesPhotoAttribution` takes the same option. |

With no size at all, the widget requests the photo's own width (`widthPx`),
or 4800 when that is unknown; Google returns the original when it is smaller.
It fetches again when `photo.name`, the client, or the requested size changes —
including the device pixel ratio — and cancels a running fetch when disposed.
The default look shows a progress indicator while loading, a retry button on
failure, and the image with the author names on a dark band across its bottom.

`builder` receives a `PlacePhotoViewData`:

| Field | Type | Meaning |
| --- | --- | --- |
| `status` | `PlacePhotoStatus` | `loading` (fetching the address or downloading the image), `loaded`, or `error`. |
| `photo` | `PlacePhoto` | The photo, with its `authors` and `googleMapsUri`. |
| `image` | `Widget?` | The image, sized and fitted; only when `loaded`. |
| `error` | `PlacesException?` | Why it failed. A failed image download is kind `network` with the HTTP `statusCode`; an image that cannot be decoded is kind `unknown` with its type in `metadata`. |
| `onRetry` | `VoidCallback` | Fetches the photo again. Call it from an event handler, not while building. |
| `attribution` | `Widget?` | The author names and the "View on Google Maps" link; `null` when there is neither. Place it with the image. |
| `defaultView` | `Widget` | The package's own view for this state. |
| `strings` | `PlacesStrings` | The widget's strings, resolved as above. |

There is no option to hide the attribution: Google requires the author to be
credited wherever a photo is shown, and allows leaving the names out only on a
small thumbnail whose larger version carries them. Google's
[policies](https://developers.google.com/maps/documentation/places/web-service/policies)
also require that users can always open the photo on Google Maps through
`PlacePhoto.googleMapsUri`, which the attribution's link does — pass
`onOpenLink` so it works outside the browser.

Each fetch is one billed Place Photos request. The image itself is
downloaded by Flutter's image loader directly from the returned address, so it
does not pass through a `PlacesClient.proxy()` proxy. On web the address
lookup is a REST request on every client, so it follows
`PlacesWebOptions.fallbackPolicy`: with `apiKey:` the key is sent from the
browser, and `proxyOnly` needs a proxy client.

## Client and Request Defaults

| API | Field | Type | Default | Notes |
| --- | --- | --- | --- | --- |
| `PlacesClient` | `apiKey` | `String` | Required | Google Maps Platform API key. |
| `PlacesClient` | `proxyConfiguration` | `PlacesProxyConfiguration?` | `null` | Typed keyless proxy endpoint and authentication configuration. |
| `PlacesClient` | `proxyBaseUrl` | `String?` | `null` | Deprecated in `0.6.0`; use `proxyConfiguration` or `PlacesClient.proxy()`. Removed in `1.0.0`. |
| `PlacesClient` | `timeZoneBaseUrl` | `String?` | `null` | Optional Time Zone API base URL. |
| `PlacesClient` | `httpClient` | `http.Client?` | `null` | IO backend override; unsupported on web. To fake a client in tests, use `PlacesClient.fake()` instead. |
| `PlacesClient.fake()` | `places`, `suggestions` | `List<PlaceData>`, `List<AutocompleteSuggestion>?` | `const []`, `null` | A client that answers from this data, offline. See [Testing and custom transports](#testing-and-custom-transports). |
| `PlacesClient.custom()` | `transport` | `PlacesTransport` | Required | Routes every operation through your own `PlacesTransport`. |
| `PlacesClient.custom()` | `ownership` | `PlacesTransportOwnership` | `caller` | Whether the caller or `PlacesClient.close()` closes the transport. |
| `PlacesClient.proxy()` | `placesEndpoint` | `Uri` | Required | Keyless Places proxy base endpoint. |
| `PlacesClient.proxy()` | `timeZoneEndpoint` | `Uri?` | `null` | Exact keyless Time Zone proxy endpoint. |
| `PlacesClient.proxy()` | `authentication` | `PlacesProxyAuthenticationProvider?` | `null` | Fresh client-to-proxy headers for each request. |
| `PlacesClient` | `options` | `PlacesClientOptions` | `const PlacesClientOptions()` | Request deadline, ownership, application identity, and web behavior. |
| `PlacesClientOptions` | `requestTimeout` | `Duration` | 15 seconds | Positive per-operation HTTP or JavaScript deadline. |
| `PlacesClientOptions` | `httpClientOwnership` | `PlacesHttpClientOwnership` | `caller` | Whether the caller or `PlacesClient` closes an injected client. |
| `PlacesClientOptions` | `applicationIdentity` | `PlacesApplicationIdentity?` | `null` | Application-restriction headers for an app-restricted key; never sent to a proxy. See [Application identity](#application-identity). |
| `PlacesClientOptions` | `web` | `PlacesWebOptions` | `const PlacesWebOptions()` | Browser script loading and HTTP fallback policy. |
| `PlacesWebOptions` | `versionChannel` | `PlacesWebVersionChannel` | `weekly` | Injected Maps JavaScript weekly or quarterly channel. |
| `PlacesWebOptions` | `cspNonce` | `String?` | `null` | Nonce copied to the injected Maps JavaScript element and redacted from diagnostics. |
| `PlacesWebOptions` | `initializationTimeout` | `Duration` | 10 seconds | Positive script loading/initialization deadline. |
| `PlacesWebOptions` | `fallbackPolicy` | `PlacesWebFallbackPolicy` | `direct` | `direct` is deprecated in `0.6.0`; prefer `proxyOnly`. `disabled` rejects all HTTP operations. |
| `PlacesClient.endAutocompleteSession` | `token` | `AutocompleteSessionToken` | Required | Releases transport state for an abandoned or otherwise concluded headless session. |
| `AutocompleteRequest` | `input` | `String` | Required | User-entered query text. |
| `AutocompleteRequest` | `sessionToken` | `AutocompleteSessionToken?` | `null` | Groups autocomplete and details billing sessions. |
| `AutocompleteRequest` | `languageCode` | `String?` | `null` | Preferred result language. |
| `AutocompleteRequest` | `regionCode` | `String?` | `null` | Preferred result region. |
| `AutocompleteRequest` | `inputOffset` | `int?` | `null` | Cursor offset inside `input`. |
| `AutocompleteRequest` | `origin` | `PlaceCoordinates?` | `null` | Origin used for distance calculations. |
| `AutocompleteRequest` | `locationBias` | `LocationBias?` | `null` | Soft geographic preference. |
| `AutocompleteRequest` | `locationRestriction` | `LocationRestriction?` | `null` | Hard geographic restriction. |
| `AutocompleteRequest` | `includedPrimaryTypes` | `List<String>` | `const <String>[]` | Primary type filters. |
| `AutocompleteRequest` | `includedRegionCodes` | `List<String>` | `const <String>[]` | Region-code filters. |
| `AutocompleteRequest` | `includePureServiceAreaBusinesses` | `bool` | `false` | Includes service-area businesses. |
| `AutocompleteRequest` | `includeFutureOpeningBusinesses` | `bool` | `false` | Includes businesses expected to open in the future. |
| `AutocompleteRequest` | `includeQueryPredictions` | `bool` | `false` | Enables `QuerySuggestion` results in `autocompleteSuggestions()`. Ignored on web through Maps JavaScript, which has none. |
| `PlacesClient.fetchPlaceById` | `fields` | `Set<PlaceField>` | `PlaceFieldPresets.address` | Same default as `PlaceDetailsRequest`. |
| `PlaceDetailsRequest` | `placeId` | `String` | Required | Place id or `places/{id}` resource name. |
| `PlaceDetailsRequest` | `fields` | `Set<PlaceField>` | `PlaceFieldPresets.address` | Place Details field mask. The default bills as Essentials. |
| `PlaceDetailsRequest` | `languageCode` | `String?` | `null` | Preferred details language. |
| `PlaceDetailsRequest` | `regionCode` | `String?` | `null` | Preferred details region. |
| `PlaceDetailsRequest` | `sessionToken` | `AutocompleteSessionToken?` | `null` | Autocomplete session token for selected place. |
| `PlaceSelection` | `sessionToken` | `AutocompleteSessionToken?` | `null` | Session active when the suggestion was selected. |
| `PhotoMediaRequest` | `name` | `String` | Required | Photo resource name from `PlacePhoto.name`. |
| `PhotoMediaRequest` | `maxWidthPx` | `int?` | `null` | At least one of width or height is required. |
| `PhotoMediaRequest` | `maxHeightPx` | `int?` | `null` | At least one of width or height is required. |
| `TimeZoneRequest` | `location` | `PlaceCoordinates` | Required | Coordinates to resolve. |
| `TimeZoneRequest` | `timestamp` | `DateTime?` | `null` | When omitted, the backend uses the current time. |
| `TimeZoneRequest` | `languageCode` | `String?` | `null` | Localized time-zone names. |
| `TextSearchRequest` | `textQuery` | `String` | Required | Free-text search query. |
| `TextSearchRequest` | `fields` | `Set<PlaceField>` | `PlaceFieldPresets.minimal` | Search result field mask. The default bills as Text Search Pro. |
| `TextSearchRequest` | `languageCode` | `String?` | `null` | Preferred result language. |
| `TextSearchRequest` | `regionCode` | `String?` | `null` | Preferred result region. |
| `TextSearchRequest` | `includedType` | `String?` | `null` | Optional type filter. |
| `TextSearchRequest` | `strictTypeFiltering` | `bool` | `false` | Applies `includedType` strictly. |
| `TextSearchRequest` | `locationBias` | `LocationBias?` | `null` | Soft geographic preference. |
| `TextSearchRequest` | `locationRestriction` | `LocationRestriction?` | `null` | Hard geographic restriction. |
| `TextSearchRequest` | `pageSize` | `int?` | `null` | Requested results per page; Google defaults and caps this at 20. |
| `TextSearchRequest` | `pageToken` | `String?` | `null` | Token from the preceding `TextSearchPage`. |
| `TextSearchRequest` | `priceLevels` | `List<PlacePriceLevel>` | `const <PlacePriceLevel>[]` | Price-level filters; `free` and `unspecified` are response-only. |
| `TextSearchRequest` | `includePureServiceAreaBusinesses` | `bool` | `false` | Includes businesses without a customer-facing physical location. |
| `TextSearchRequest` | `includeFutureOpeningBusinesses` | `bool` | `false` | Includes businesses expected to open in the future. |
| `TextSearchRequest` | `maxResultCount` | `int?` | `null` | Deprecated in `0.6.0`; use `pageSize`. Removed in `1.0.0`. |
| `TextSearchRequest` | `minRating` | `double?` | `null` | Minimum rating filter. |
| `TextSearchRequest` | `openNow` | `bool?` | `null` | Restricts results to currently open places. |
| `TextSearchRequest` | `rankPreference` | `SearchByTextRankPreference` | `SearchByTextRankPreference.relevance` | Text-search ranking behavior. |
| `NearbySearchRequest` | `locationRestriction` | `LocationRestriction` | Required | Required nearby search area. |
| `NearbySearchRequest` | `fields` | `Set<PlaceField>` | `PlaceFieldPresets.minimal` | Search result field mask. The default bills as Nearby Search Pro. |
| `NearbySearchRequest` | `languageCode` | `String?` | `null` | Preferred result language. |
| `NearbySearchRequest` | `regionCode` | `String?` | `null` | Preferred result region. |
| `NearbySearchRequest` | `includedTypes` | `List<String>` | `const <String>[]` | Included place types. |
| `NearbySearchRequest` | `excludedTypes` | `List<String>` | `const <String>[]` | Excluded place types. |
| `NearbySearchRequest` | `includedPrimaryTypes` | `List<String>` | `const <String>[]` | Included primary place types. |
| `NearbySearchRequest` | `excludedPrimaryTypes` | `List<String>` | `const <String>[]` | Excluded primary place types. |
| `NearbySearchRequest` | `maxResultCount` | `int?` | `null` | Requested result cap. |
| `NearbySearchRequest` | `includeFutureOpeningBusinesses` | `bool` | `false` | Includes businesses expected to open in the future. |
| `NearbySearchRequest` | `rankPreference` | `SearchNearbyRankPreference` | `SearchNearbyRankPreference.popularity` | Nearby-search ranking behavior. |

Every asynchronous `PlacesClient` operation accepts an optional
`PlacesCancellationToken`. Cancellation is reported as
`PlacesErrorKind.cancellation`; HTTP transports also abort the underlying
request. `PlacePhoto.authors` provides typed required author attribution.
`PlacePhotoView` shows a photo with it; `PlacesPhotoAttribution` renders it next
to an image you show yourself.

## Autocomplete Sessions

Use one `AutocompleteSessionToken` for all requests in a headless autocomplete
flow and pass that same token to Place Details for the selected suggestion.
Call `PlacesClient.endAutocompleteSession(token)` when the flow is abandoned
without details. The field, form field, and overlay widgets perform session
cleanup automatically.

With `languageCode` unset, changing `PlacesStrings.locale` on a mounted widget
ends its session, as any change to what it searches for does; a change of the
app's `Locale` applies from the next request and keeps the session.

`PlaceSelection.sessionToken` records the token active at selection time. On
web, the backend retains the matching JavaScript prediction and resolves it
with `toPlace().fetchFields()` so the session association is preserved. Cached
transport state is bounded and expires after inactivity.

## Errors, Validation, and Ownership

Every package-generated failure is a `PlacesException`. Its public diagnostic
contract includes:

| Field | Type | Meaning |
| --- | --- | --- |
| `kind` | `PlacesErrorKind` | Validation, configuration, network, timeout, cancellation, HTTP, Google API, proxy, JavaScript, or unknown. |
| `operation` | `PlacesOperation?` | Autocomplete, details, photo, Time Zone, text search, nearby search, or client initialization. |
| `code` | `String?` | Stable package code or Google status/code when available. |
| `statusCode` | `int?` | HTTP response status when applicable. |
| `retryable` | `bool` | Whether retrying later may reasonably succeed. |
| `message` | `String` | Safe human-readable description. |
| `metadata` | `Map<String, Object?>` | Redacted context without request credentials or session values. |

Validation runs before transport work. It covers coordinate and area bounds,
endpoint-specific area shapes, non-empty IDs and masks, URL-safe session
tokens, Unicode cursor offsets, type/region limits and conflicts, pagination,
ratings, result counts, and Place Photo dimensions in `1...4800`.

Injected HTTP clients are caller-owned unless
`PlacesHttpClientOwnership.placesClient` is selected. Internally created clients
are always package-owned. Injection is unsupported on web and produces a typed
configuration error rather than being ignored. A transport passed to
`PlacesClient.custom()` follows `PlacesTransportOwnership` the same way.

## Security and Transports

`PlacesClient.proxy()` never accepts or forwards a Google API key.
`PlacesProxyConfiguration` can also be attached to a standard client when Maps
JavaScript should remain primary and REST-only operations should use an
authenticated proxy. Endpoint URIs are validated and authentication providers
cannot override `key`, `X-Goog-Api-Key`, field masks, content headers, or host
headers.

### Application identity

Google's application restrictions for an Android or iOS key need the app's
identity on each request. `PlacesApplicationIdentity.app(android: (packageName:
..., certificateSha1: ...), iosBundleId: ...)` holds both halves, supplies at
least one, and sends only what the running platform needs:

| Platform | Headers sent by `.app` |
| --- | --- |
| Android | `X-Android-Package` and `X-Android-Cert` (the fingerprint, uppercased) |
| iOS | `X-Ios-Bundle-Identifier` |
| Web, including a phone's browser | None, and no error |
| macOS, Windows, Linux | None |

No header is sent for a platform whose half is absent. Every supplied half is
validated before the first request, on every platform. `.android(packageName,
sha1)` and `.ios(bundleIdentifier)` always send their header and are rejected on
web (`unsupported_web_application_identity`). The identity is never sent to a
proxy, and neither `toString` nor an error shows its values.

A key carries one application restriction, so use one key per platform; the
identity stays the same ([Google](https://developers.google.com/maps/api-security-best-practices)).

Pass it as `applicationIdentity:` to a widget, the overlay, a
`PlacesAutocompleteController` or a `PlacePhotoView` that has an `apiKey:`; with a
`client:`, set `PlacesClientOptions.applicationIdentity` on that client.

On web, `PlacesWebFallbackPolicy.proxyOnly` requires a proxy for HTTP work and
`disabled` rejects HTTP work. Deprecated `direct` remains the `0.x`
compatibility default and is scheduled to stop being the default in `1.0.0`.
See [Security and transport configuration](security_and_transports.md) for the
deployment matrix and server responsibilities.

## Text Search Pagination

`PlacesClient.searchTextPage()` returns an immutable `TextSearchPage` with
`results`, `nextPageToken`, `searchUri`, and `hasNextPage`. When requesting a
later page, keep every filter from the initial request unchanged and only set
the returned `pageToken` (and, if needed, `pageSize`).

`PlacesClient.searchText()` remains available for callers that only need a
`List<PlaceData>` and intentionally discards the pagination metadata. On web,
`searchTextPage()` uses the configured HTTP or proxy path because Maps
JavaScript does not expose REST `nextPageToken` and `searchUri` metadata.

## Testing and custom transports

`PlacesClient.fake()` needs no network, key or transport and works on every
platform, including web and Wasm: the package loads no Maps script and makes no
request.

| Operation | Result |
| --- | --- |
| Autocomplete | The suggestions whose text contains the typed input, ignoring case. Without `suggestions`, one per place: `displayName` as the main text, `formattedAddress` as the secondary. |
| `fetchPlace`, `fetchPlaceById` | The whole place with that `id` (`id` or `places/id`). An unknown id is a `PlacesException` of kind `googleApi`, status 404, code `NOT_FOUND`. |
| Photos, time zones, Text Search, Nearby Search | An unsupported-operation error, so `fetchTimeZoneOnSelection: true` errors on selection. |

Requests are validated like the real client's. For anything else,
`PlacesClient.custom(transport: ..., ownership: ...)` routes every operation
through a `PlacesTransport` you extend. It is a `base` class: declare the
subclass `final class` (or `base class`); `implements` is not allowed, so an
operation added later reaches your transport with its default.

| `PlacesTransport` method | Default |
| --- | --- |
| `autocompleteSuggestions`, `fetchPlace`, `fetchPhotoMedia`, `fetchTimeZone`, `searchTextPage`, `searchNearby` | Unsupported: a `PlacesException` of kind `configuration`, code `PlacesTransport.unsupportedOperationCode` (`'unsupported_operation'`), with `operation` set. |
| `autocomplete` | The place suggestions of `autocompleteSuggestions`. |
| `searchText` | The `results` of `searchTextPage`. |
| `endAutocompleteSession`, `close` | Do nothing. |

The autocomplete widgets need `autocompleteSuggestions` and `fetchPlace`.
`PlacesTransportOwnership` is `caller` (default; you close the transport) or
`placesClient` (`PlacesClient.close()` closes it). `PlacesClient.testing` is
deprecated and removed in `1.0.0`. See [the transport guide](security_and_transports.md#custom-transports-placestransport)
and [the testing recipe](recipes.md#test-code-that-uses-the-widgets).

## Place Response Accessors

Every `PlaceField` has a matching `PlaceData` property. Stable, bounded
structures use typed models: `PlaceDate`, `PlacePlusCode`, `PlaceTimeZone`,
`PlaceGoogleMapsLinks`, `PlacePriceRange`/`PlaceMoney`, `PlaceAttribution`,
`PlaceResourceReference`, `PlacePaymentOptions`, `PlaceParkingOptions`,
`PlaceAccessibilityOptions`, and the `PlaceTransit*` models.

The REST resource's `name` field is exposed as `PlaceData.resourceName` to
distinguish it from the human-readable `displayName`.

The address getters (`city`, `postalCode`, `streetAddress`, …) read
`PlaceData.addressComponents`, a list of `PlaceAddressComponent` values each
with `longText`, `shortText`, and Google's address `types`. Read the list
directly for an address format the getters do not cover. `PlaceField.postalAddress`
returns a `PlacePostalAddress` — `regionCode`, `postalCode`,
`administrativeArea`, `locality`, `addressLines`, and more — and is not in the
default fields.

Time zone comes back in two shapes. `PlaceField.timeZone` gives
`PlaceData.timeZone`, a `PlaceTimeZone` with the IANA `id` (such as
`America/New_York`), and `PlaceField.utcOffsetMinutes` gives the place's current
offset in minutes. `fetchTimeZoneOnSelection` and `PlacesClient.fetchTimeZone()`
return a `PlaceTimeZoneData` from the Time Zone API: `timeZoneId`,
`timeZoneName`, and the `rawOffset` and `dstOffset` that apply at its
`timestamp`.

Opening hours are typed: `PlaceData.regularHours` and `currentHours`, with
`regularSecondaryHours` and `currentSecondaryHours`, return `PlaceOpeningHours`
beside the raw maps. It carries `openNow`, `periods`, `weekdayDescriptions`,
`secondaryHoursType` (Google's raw string), `specialDays` (`PlaceDate`) and
`nextOpenTime` / `nextCloseTime` in UTC. A `PlaceOpeningHoursPeriod` has `open`
and `close`; a `null` `close` means always open. A `PlaceOpeningHoursPoint` has
`day` (0 is Sunday), `hour`, `minute`, `date` and `truncated`. On web, Maps
JavaScript returns only `periods` and `weekdayDescriptions`; `openNow`, the
next times and special days come over HTTP.

`PlaceData.businessStatusValue` is a `PlaceBusinessStatus` (`unspecified`,
`operational`, `closedTemporarily`, `closedPermanently`, `futureOpening`), or
`null` for a value the package does not know yet; `businessStatus` keeps the raw
string.

Response models have value equality: `==`, `hashCode` and a short
`toString` on `PlaceSelection`, the suggestion types, `PlaceData`, the address
types and everything `PlaceData` contains. Requests have `copyWith`, on `AutocompleteRequest`,
`PlaceDetailsRequest`, `TextSearchRequest`, `NearbySearchRequest`,
`TimeZoneRequest` and `PhotoMediaRequest` keeps a parameter you omit and clears
a nullable one you pass as `null`. Parsed models, and `rawData`, are deeply
immutable.

Large or evolving payloads—including address descriptors, EV
and fuel options, generative/review/area summaries, and consumer alerts—are
exposed as deeply immutable JSON maps or lists. `PlaceData.rawData` is also a
deeply immutable view of the full response.

`PlaceData.priceLevel` retains Google's raw string. Use
`PlaceData.priceLevelValue` for a typed `PlacePriceLevel`; it returns `null`
when Google introduces a value the installed package does not yet know.

## Version 0.6 release notes

For the `0.5.x` to `0.6.0` Text Search deprecation and replacement examples,
see [What's new in 0.6.0](whats_new_0_6_0.md). `maxResultCount` remains a
compatibility API until its planned removal in `1.0.0`. As of `0.6.1` it is
omitted from the request whenever `pageSize` is set, matching what Google does
and what the Maps JavaScript path already did.

For the `0.6.1` security fix, the launcher-mode customization fixes, and
`origin`, see [What's new in 0.6.1](whats_new_0_6_1.md).

## Place Field Presets

`PlaceField` values are used by Place Details, Text Search, and Nearby Search
field masks. The table shows each field's Place Details billing tier, as
published in Google's
[data fields](https://developers.google.com/maps/documentation/places/web-service/data-fields)
table (checked 2026-10-20), and which of the package's presets include it.
Seven fields are not on the Maps JavaScript `Place` class — `name`,
`googleMapsTypeLabel`, `movedPlace`, `movedPlaceId`, `entrances`,
`navigationPoints` and `darkIconBackgroundColor`. On web a request that includes
one goes straight to HTTP, under the fallback policy, and its Place Details
request is not part of the autocomplete session. `PlaceFieldPresets.all`
includes `darkIconBackgroundColor`; `recommended` does not.

Google bills a request at the tier of its most expensive field, so the presets
bill as:

| Preset | Place Details | Text Search | Nearby Search | Default for |
| --- | --- | --- | --- | --- |
| `address` | Essentials | Pro | Pro | widget `selectionFields`, `PlaceDetailsRequest`, `fetchPlaceById` |
| `minimal` | Pro | Pro | Pro | `TextSearchRequest`, `NearbySearchRequest` |
| `recommended` | Enterprise | Enterprise | Enterprise | — |
| `rich` | Enterprise + Atmosphere | Enterprise + Atmosphere | Enterprise + Atmosphere | — |
| `all` | Enterprise + Atmosphere | Enterprise + Atmosphere | Enterprise + Atmosphere | — |

`all` is every `PlaceField`, built from `PlaceField.values`: it is for exploring the data and for
admin tools, not for production autocomplete. It always bills at the highest tier, returns the
largest responses, and grows between package versions as fields are added, so a request that uses
it can bill differently after an upgrade. Seven of its fields — `name`, `googleMapsTypeLabel`,
`movedPlace`, `movedPlaceId`, `entrances`, `navigationPoints` and `darkIconBackgroundColor` — are not on the Maps JavaScript
`Place` class, so on web a request that uses `all` takes the HTTP path, which
`PlacesWebFallbackPolicy` must allow; a Place Details request on that path is not part of the
autocomplete session. The field table below omits an `All` column: every row is in it.

Text Search and Nearby Search bill address and location fields as Pro, and
Nearby Search has no tier below Pro. When a Place Details request above
Essentials ends an autocomplete session, Google bills it at Enterprise +
Atmosphere regardless of its fields; see
[session pricing](https://developers.google.com/maps/documentation/places/web-service/session-pricing).

| Field | API field name | Place Details tier | Address | Minimal | Recommended | Rich |
| --- | --- | --- | --- | --- | --- | --- |
| `PlaceField.id` | `id` | Essentials (IDs Only) | Yes | Yes | Yes | Yes |
| `PlaceField.name` | `name` | Essentials (IDs Only) | No | No | No | No |
| `PlaceField.displayName` | `displayName` | Pro | No | Yes | Yes | Yes |
| `PlaceField.formattedAddress` | `formattedAddress` | Essentials | Yes | Yes | Yes | Yes |
| `PlaceField.shortFormattedAddress` | `shortFormattedAddress` | Essentials | Yes | No | No | No |
| `PlaceField.adrFormatAddress` | `adrFormatAddress` | Essentials | No | No | No | No |
| `PlaceField.postalAddress` | `postalAddress` | Essentials | No | No | No | Yes |
| `PlaceField.location` | `location` | Essentials | Yes | Yes | Yes | Yes |
| `PlaceField.viewport` | `viewport` | Essentials | No | No | No | Yes |
| `PlaceField.types` | `types` | Essentials | No | No | No | No |
| `PlaceField.primaryType` | `primaryType` | Pro | No | No | Yes | Yes |
| `PlaceField.primaryTypeDisplayName` | `primaryTypeDisplayName` | Pro | No | No | Yes | Yes |
| `PlaceField.googleMapsTypeLabel` | `googleMapsTypeLabel` | Pro | No | No | No | No |
| `PlaceField.businessStatus` | `businessStatus` | Pro | No | No | No | Yes |
| `PlaceField.openingDate` | `openingDate` | Pro | No | No | No | No |
| `PlaceField.googleMapsUri` | `googleMapsUri` | Pro | No | No | Yes | Yes |
| `PlaceField.googleMapsLinks` | `googleMapsLinks` | Pro | No | No | No | No |
| `PlaceField.websiteUri` | `websiteUri` | Enterprise | No | No | No | Yes |
| `PlaceField.nationalPhoneNumber` | `nationalPhoneNumber` | Enterprise | No | No | No | Yes |
| `PlaceField.internationalPhoneNumber` | `internationalPhoneNumber` | Enterprise | No | No | No | Yes |
| `PlaceField.rating` | `rating` | Enterprise | No | No | Yes | Yes |
| `PlaceField.userRatingCount` | `userRatingCount` | Enterprise | No | No | Yes | Yes |
| `PlaceField.priceLevel` | `priceLevel` | Enterprise | No | No | No | Yes |
| `PlaceField.priceRange` | `priceRange` | Enterprise | No | No | No | No |
| `PlaceField.plusCode` | `plusCode` | Essentials | No | No | No | No |
| `PlaceField.attributions` | `attributions` | Essentials (IDs Only) | No | No | No | No |
| `PlaceField.iconMaskBaseUri` | `iconMaskBaseUri` | Pro | No | No | Yes | Yes |
| `PlaceField.iconBackgroundColor` | `iconBackgroundColor` | Pro | No | No | Yes | Yes |
| `PlaceField.darkIconBackgroundColor` | `darkIconBackgroundColor` | Pro | No | No | No | No |
| `PlaceField.utcOffsetMinutes` | `utcOffsetMinutes` | Pro | No | No | No | No |
| `PlaceField.timeZone` | `timeZone` | Pro | No | No | No | No |
| `PlaceField.editorialSummary` | `editorialSummary` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.currentOpeningHours` | `currentOpeningHours` | Enterprise | No | No | No | Yes |
| `PlaceField.regularOpeningHours` | `regularOpeningHours` | Enterprise | No | No | No | Yes |
| `PlaceField.currentSecondaryOpeningHours` | `currentSecondaryOpeningHours` | Enterprise | No | No | No | No |
| `PlaceField.regularSecondaryOpeningHours` | `regularSecondaryOpeningHours` | Enterprise | No | No | No | No |
| `PlaceField.photos` | `photos` | Essentials (IDs Only) | No | No | No | Yes |
| `PlaceField.reviews` | `reviews` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.addressComponents` | `addressComponents` | Essentials | Yes | No | No | Yes |
| `PlaceField.containingPlaces` | `containingPlaces` | Pro | No | No | No | No |
| `PlaceField.subDestinations` | `subDestinations` | Pro | No | No | No | No |
| `PlaceField.delivery` | `delivery` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.dineIn` | `dineIn` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.takeout` | `takeout` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.curbsidePickup` | `curbsidePickup` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.reservable` | `reservable` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.servesBreakfast` | `servesBreakfast` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.servesLunch` | `servesLunch` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.servesDinner` | `servesDinner` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.servesBeer` | `servesBeer` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.servesWine` | `servesWine` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.servesBrunch` | `servesBrunch` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.servesVegetarianFood` | `servesVegetarianFood` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.servesCocktails` | `servesCocktails` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.servesDessert` | `servesDessert` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.servesCoffee` | `servesCoffee` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.outdoorSeating` | `outdoorSeating` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.liveMusic` | `liveMusic` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.menuForChildren` | `menuForChildren` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.allowsDogs` | `allowsDogs` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.restroom` | `restroom` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.goodForChildren` | `goodForChildren` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.goodForGroups` | `goodForGroups` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.goodForWatchingSports` | `goodForWatchingSports` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.paymentOptions` | `paymentOptions` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.parkingOptions` | `parkingOptions` | Enterprise + Atmosphere | No | No | No | Yes |
| `PlaceField.accessibilityOptions` | `accessibilityOptions` | Pro | No | No | No | Yes |
| `PlaceField.addressDescriptor` | `addressDescriptor` | Essentials | No | No | No | No |
| `PlaceField.evChargeOptions` | `evChargeOptions` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.fuelOptions` | `fuelOptions` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.generativeSummary` | `generativeSummary` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.reviewSummary` | `reviewSummary` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.evChargeAmenitySummary` | `evChargeAmenitySummary` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.neighborhoodSummary` | `neighborhoodSummary` | Enterprise + Atmosphere | No | No | No | No |
| `PlaceField.consumerAlert` | `consumerAlert` | Essentials (IDs Only) | No | No | No | No |
| `PlaceField.transitStation` | `transitStation` | Enterprise | No | No | No | No |
| `PlaceField.pureServiceAreaBusiness` | `pureServiceAreaBusiness` | Pro | No | No | No | No |
| `PlaceField.movedPlace` | `movedPlace` | Essentials (IDs Only) | No | No | No | No |
| `PlaceField.movedPlaceId` | `movedPlaceId` | Essentials (IDs Only) | No | No | No | No |
| `PlaceField.entrances` | `entrances` | Pro | No | No | No | No |
| `PlaceField.navigationPoints` | `navigationPoints` | Pro | No | No | No | No |

## Place Type Presets

`PlaceTypePresets` holds ready-made `includedPrimaryTypes` values for
autocomplete, from Google's
[place types](https://developers.google.com/maps/documentation/places/web-service/place-types)
(checked 2026-10-21).

| Preset | Sends | Returns |
| --- | --- | --- |
| `cities` | `(cities)` | Places Google identifies as cities. Use on its own. |
| `regions` | `(regions)` | Areas and divisions, such as neighborhoods and postal codes. Use on its own. |
| `postalCode` | `postal_code` | Postal codes. |
| `address` | `street_address`, `premise`, `subpremise` | Precise addresses: a street address, a building, or a unit in one. |
| `establishment` | `establishment` | Businesses and other establishments. |

All but `cities` and `regions` combine with each other and with your own
types, up to Google's limit of five.
