# What's new in 0.9.0

`0.9.0` makes restricted keys work with one line, returns results in your users' language on every
platform, lets you test without a network or a key, and adds screen-reader announcements. It also
adopts Google's new "Google Maps" attribution and types the opening hours and business status. Most
apps need no source change to upgrade. Read [Compatibility notes](#compatibility-notes) for the
behaviour that changes.

- [Restricted keys in one line](#restricted-keys-in-one-line)
- [Results in your users' language](#results-in-your-users-language)
- [Test without a network or a key](#test-without-a-network-or-a-key)
- [Route requests through your own stack](#route-requests-through-your-own-stack)
- [Screen-reader announcements](#screen-reader-announcements)
- [The "Google Maps" attribution](#the-google-maps-attribution)
- [Opening hours and business status](#opening-hours-and-business-status)
- [Models compare by value](#models-compare-by-value)
- [New guides](#new-guides)
- [Fixes](#fixes)
- [Deprecations](#deprecations)
- [Compatibility notes](#compatibility-notes)

## Restricted keys in one line

A key restricted to your Android or iOS app needs the app's identity on every request. Pass it next
to `apiKey:`, with no client to build, close or switch per platform:

```dart
PlacesAutocompleteField(
  apiKey: const String.fromEnvironment('GOOGLE_MAPS_API_KEY'),
  applicationIdentity: const PlacesApplicationIdentity.app(
    android: (packageName: 'com.example.app', certificateSha1: 'AA:BB:CC:…'),
    iosBundleId: 'com.example.app',
  ),
)
```

`applicationIdentity:` works wherever `apiKey:` does: the field, the form field, `show()`, the
controller and `PlacePhotoView`.

| Platform | What `.app` sends |
| --- | --- |
| Android | `X-Android-Package` and `X-Android-Cert` |
| iOS | `X-Ios-Bundle-Identifier` |
| Web, including a phone's browser | Nothing, and no error |
| Desktop | Nothing, and no error |

Google allows one application restriction per key, so Android and iOS each need their own key. Pass
each platform's key with `--dart-define` in its build. The identity stays the same in code.

- The identity is checked before the first request, on every platform, so a malformed iOS value
  shows up on Android too.
- It is never sent to a proxy.
- With `client:`, set it in that client's `PlacesClientOptions(applicationIdentity: ...)` instead.
  Passing both asserts.
- The existing `.android(...)` and `.ios(...)` forms behave as before. `androidPackageName` and
  `androidCertificateFingerprint` are now getters, and code that reads them is unchanged.

## Results in your users' language

With `languageCode` unset, the field, the form field and `show()` now ask Google for results in the
app's language, region included. Before, web got the browser's language and every other platform
got English.

| The app's locale | Sent to Google |
| --- | --- |
| `pt_PT` | `pt-PT` |
| `en_GB` | `en-GB` |
| `ja_JP` | `ja-JP` (even though the widgets' own text has no Japanese) |
| `zh_Hant_TW` | `zh-Hant-TW` (Google answers in Traditional characters) |

`PlacesStrings.locale`, when set, is used instead of the app's locale. An explicit `languageCode`
still wins over both:

```dart
PlacesAutocompleteField(apiKey: apiKey, languageCode: 'en')
```

- A change of the app's locale applies from the next request. Changing `PlacesStrings.locale` on a
  mounted widget starts a new search, and with it a new billing session.
- A headless `PlacesAutocompleteController` and `PlacesClient` are unchanged: they send only the
  `languageCode` you give them.
- On web, the details fetched on a pick reuse Google's prediction to stay in the billing session, so
  a `selectionLanguageCode` or `selectionRegionCode` different from the search's is not applied
  there.

## Test without a network or a key

`PlacesClient.fake` answers from the places you give it, on every platform including web and Wasm:

```dart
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
```

- Typing lists the places whose text contains the input, so a test can watch the rows narrow.
  `suggestions:` supplies your own rows.
- A pick returns the whole place. An unknown id fails as Google does: a `PlacesException` with
  status 404 and `NOT_FOUND`.
- Photos, time zones and searches fail with a typed "unsupported" error rather than made-up data.

## Route requests through your own stack

To send requests through your app's own networking, extend `PlacesTransport` and pass it to
`PlacesClient.custom`:

```dart
final class MyTransport extends PlacesTransport {
  // Override autocompleteSuggestions and fetchPlace for the widgets.
}

final client = PlacesClient.custom(transport: MyTransport());
```

- The widgets need two methods: `autocompleteSuggestions` and `fetchPlace`. Anything you don't
  override fails with `unsupported_operation`, so operations added later won't break your transport.
- `PlacesTransport` is a `base` class. Extend it, because `implements` and mocking it don't compile.
- `ownership:` says who closes the transport: `PlacesTransportOwnership.caller` (the default) or
  `.placesClient`.
- On web a custom transport replaces Maps JavaScript too. It adds no credential of its own.

## Screen-reader announcements

When suggestions arrive, screen readers say "Search results available", or the no-results text when
there are none. There is no code to write. It speaks when the list changes between results and no
results, as Flutter's own `Autocomplete` does, not on every keystroke.

The message is translated in all eight bundled languages. To change it:

```dart
strings: const PlacesStrings(resultsAvailableLabel: 'Places found')
```

The row the keyboard highlights is reported as selected, and the other rows carry no selected state.

## The "Google Maps" attribution

Google now requires its "Google Maps" logo next to a suggestion list shown without a map. The list
shows Google's official logo files, unmodified, instead of "powered by Google":

- 18 dp tall, with Google's clear space built into the logo.
- Dark or white, picked from the colour of the surface behind it, so it reads in light and dark
  themes.
- Screen readers say "Google Maps" in every language.

`showPoweredByGoogle: false` and a custom `poweredByGoogleLabel` are still honoured. If you hide the
logo or change its label, showing Google's attribution in another way is up to you under Google's
terms.

A custom `suggestionsViewBuilder` gets the logo with its spacing in `view.attribution`, so remove any
padding you added around it yourself.

## Opening hours and business status

Opening hours are now typed. Request `PlaceField.regularOpeningHours` or
`PlaceField.currentOpeningHours`, then read:

```dart
final hours = place.currentHours;
if (hours?.openNow == true) {
  print('Open until ${hours?.nextCloseTime}');
}
```

`PlaceOpeningHours` has `openNow`, `periods`, `weekdayDescriptions`, `specialDays`, and
`nextOpenTime` and `nextCloseTime` in UTC. `regularHours`, `regularSecondaryHours` and
`currentSecondaryHours` work the same way. The raw maps stay available.

On web, Maps JavaScript returns only `periods` and `weekdayDescriptions`. "Open now", the next open
and close times, and special days come only over HTTP.

`PlaceData.businessStatusValue` is a `PlaceBusinessStatus`: `operational`, `closedTemporarily`,
`closedPermanently`, `futureOpening` or `unspecified`. Request `PlaceField.businessStatus`.

`PlaceField.darkIconBackgroundColor` is new: a Pro field, available only over HTTP. It is in
`PlaceFieldPresets.all` and not in `recommended`.

## Models compare by value

Selections, suggestions, `PlaceData` and the address types now have value `==`, `hashCode` and a
readable `toString`, so two equal results compare equal and a `Set` removes duplicates.

The request types have `copyWith`. Leave a parameter out to keep it, or pass `null` to clear it:

```dart
final next = request.copyWith(pageToken: page.nextPageToken);
final unbiased = request.copyWith(locationBias: null);
```

Data parsed from Google is now fully unmodifiable.

## New guides

- [Costs](costs.md): what each option bills, and how to lower it.
- [Coming from the legacy Places API](coming_from_legacy_places_api.md): legacy names mapped to this
  package's.
- [Security and transports](security_and_transports.md): App Check through a proxy, a Demo Key line
  for first runs, and the EEA terms.
- The README's "Using with AI coding assistants" section, and issue forms for bugs, feature requests
  and questions.

## Fixes

- Screen readers no longer hear "not selected" on every suggestion row. Each default row is one
  element with its text, its distance and a tap action.
- `PlacesApplicationIdentity`'s `toString()` and error messages no longer print the package name or
  bundle ID.

## Deprecations

`PlacesClient.testing` is deprecated and will be removed in `1.0.0`. Use `PlacesClient.fake` for
tests, or `PlacesClient.custom` with your own `PlacesTransport`.

## Compatibility notes

- **Results language.** With `languageCode` unset, results follow the app's language. On web they no
  longer follow the browser's language, and an app with no `supportedLocales` now gets `en-US` results.
  Set `languageCode` to keep a fixed language.
- **Attribution.** The suggestion list shows the "Google Maps" logo, slightly taller than the old
  image because the clear space is built in.
- **Dialog backdrop.** On Material 3 the dialog's backdrop is the theme's scrim at 32 %, lighter than
  the old black at 54 %. Set `DialogTheme.barrierColor` for the old look. On `material_ui` before
  1.12, the app's own dialogs still use black at 54 %.
- **Equality.** Response models compare by value, and their `toString` changed. `rawData`, nested
  maps and lists, photo author attributions and suggestion `types` are unmodifiable, and changing them
  throws `UnsupportedError`.
- **Web routing.** On web, a request with any of the seven fields Maps JavaScript lacks (`name`,
  `googleMapsTypeLabel`, `movedPlace`, `movedPlaceId`, `entrances`, `navigationPoints`,
  `darkIconBackgroundColor`) goes straight to HTTP and follows `PlacesWebFallbackPolicy`.
  `PlaceFieldPresets.all` includes them. With HTTP forbidden by the policy, such a request fails as
  `web_http_disabled` or `web_proxy_required`.
- **New enum value.** An exhaustive `switch` over `PlaceField` needs a case for
  `darkIconBackgroundColor`.
