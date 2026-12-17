# Security and transport configuration

Start with the transport that matches the application. Most widget usage does
not need custom transport settings.

| Application need | Recommended setup |
| --- | --- |
| Autocomplete and Place Details on web | Website-restricted Maps JavaScript key |
| REST-only operations on web | Maps JavaScript plus an authenticated proxy |
| An application that should carry no Google web-service key | `PlacesClient.proxy()` |
| Direct Android or iOS REST when a proxy is not practical | A mobile key per platform and `PlacesApplicationIdentity.app` |
| Routing requests through your own stack, or tests | `PlacesTransport` with `PlacesClient.custom`, or `PlacesClient.fake` |

Google Maps Platform web-service keys are server credentials. Do not place an
unrestricted Places API or Time Zone API key in a browser bundle or untrusted
client. Google recommends an authenticated proxy for client-side web-service
calls when a client SDK cannot perform the operation.

Official guidance:

- [Google Maps Platform security guidance](https://developers.google.com/maps/api-security-best-practices)
- [Maps JavaScript loading parameters](https://developers.google.com/maps/documentation/javascript/load-maps-js-api)
- [Maps JavaScript version channels](https://developers.google.com/maps/documentation/javascript/versions)

## Keyless proxy client

Use `PlacesClient.proxy()` when every supported operation should go through an
authenticated server:

```dart
final client = PlacesClient.proxy(
  placesEndpoint: Uri.parse('https://api.example.com/maps/places/v1'),
  timeZoneEndpoint: Uri.parse('https://api.example.com/maps/timezone'),
  authentication: (_) async => <String, String>{
    'Authorization': 'Bearer ${await session.currentAccessToken()}',
  },
);
```

The application sends its own short-lived authentication to the proxy. The
proxy verifies that authentication and adds the restricted Google credential
only when it calls Google.

### What the authentication callback receives

`authentication` is called before **every** proxy request, so it can return a
fresh or rotated token each time. It receives a `PlacesProxyRequest`:

| Field | Type | Meaning |
| --- | --- | --- |
| `operation` | `PlacesOperation` | Which call this is — `autocomplete`, `placeDetails`, `photoMedia`, `timeZone`, `textSearch`, or `nearbySearch`. |
| `method` | `String` | The HTTP method, uppercase. |
| `uri` | `Uri` | The final proxy URI. It can contain request parameters, so do not log it. |

Return the headers to add, for example to scope a token by operation:

```dart
authentication: (request) async => <String, String>{
  'Authorization': 'Bearer ${await tokens.forOperation(request.operation)}',
},
```

The callback is subject to `requestTimeout` and to cancellation. If it throws,
the request fails with a `PlacesException` of kind `proxy`. Returning `Content-Type`,
`Content-Length`, `Host`, `X-Goog-Api-Key`, `X-Goog-FieldMask`, or
`X-Goog-User-Project` — or a header with a line break — fails the request with
a `configuration` error instead of sending it. `PlacesProxyRequest.toString()`
redacts the URI.

The package never adds `key` or `X-Goog-Api-Key` to a proxy request. Endpoints
must use HTTPS, except for loopback development, and cannot contain credentials,
query parameters, or fragments.

### Credentials are never placed in a URL

Every Places operation authenticates with the `X-Goog-Api-Key` header. No API
key is ever added to a request path or query string, and a regression test
asserts this across every operation.

There are two exceptions, both because Google offers no other way, and the
tests assert each one so they stay visible:

- The Google Time Zone API has no header authentication and requires `key` as
  a query parameter. Applications that treat URLs as sensitive should route
  Time Zone through a proxy `timeZoneEndpoint`, which removes the key from the
  client entirely.
- On web, the Maps JavaScript API loads from a script address that carries
  the key. Use a browser key restricted to your app's websites, as Google
  recommends for that API; a keyless proxy client never loads it.

> **Fixed in 0.6.1.** Versions `0.5.0`–`0.6.0` also appended `key` to the photo
> media URL, where proxy logs, CDN logs, and browser history could record it. If
> an application called `fetchPhotoMedia` on those versions, rotate that API key.

### Photo images do not pass through the proxy

`fetchPhotoMedia` — and `PlacePhotoView`, which calls it — goes through the
proxy like every other operation, and returns the photo's address. The image
itself is then downloaded by Flutter's image loader directly from that address,
with no API key and without passing through the proxy. An application that uses the proxy to control where its traffic goes
should allow that host, or not show photos.

### Proxy responsibilities

The proxy should:

- Authenticate and authorize every request.
- Allowlist operations, methods, headers, field masks, and upstream paths.
- Apply per-user or per-application rate limits and quotas.
- Add a server-held, API-restricted Google credential only upstream.
- Restrict that credential to the proxy's server IPs where practical.
- Return only fields needed by the application.
- Use narrow CORS origins.
- Avoid logging credentials, tokens, queries, coordinates, or response bodies.

The package authentication callback cannot override Google credential headers,
the host, field masks, or package-managed content headers. Package diagnostics
omit endpoints, authentication headers, CSP nonces, session tokens, and response
bodies.

## Web with proxy fallback

For a normal web autocomplete experience, use a website-restricted Maps
JavaScript key and add a proxy only for REST-only operations such as Place
Photos, Time Zone, and paged Text Search:

```dart
final client = PlacesClient(
  apiKey: const String.fromEnvironment('MAPS_JAVASCRIPT_API_KEY'),
  proxyConfiguration: PlacesProxyConfiguration(
    placesEndpoint: Uri.parse('https://api.example.com/maps/places/v1'),
    timeZoneEndpoint: Uri.parse('https://api.example.com/maps/timezone'),
    authentication: (_) async => <String, String>{
      'Authorization': 'Bearer ${await session.currentAccessToken()}',
    },
  ),
  options: const PlacesClientOptions(
    web: PlacesWebOptions(
      fallbackPolicy: PlacesWebFallbackPolicy.proxyOnly,
    ),
  ),
);
```

`proxyOnly` allows Maps JavaScript operations and requires the configured proxy
for HTTP work. `disabled` turns off direct and proxy HTTP operations.

Direct browser REST fallback is deprecated because a browser cannot keep a
web-service key secret. It remains the `0.x` compatibility default and is
scheduled to stop being the default in `1.0.0`.

## Direct Android and iOS REST fallback

When a proxy is not practical, restrict a key to your app in Google Cloud and
send the app's identity with it. A key carries one application restriction
([Google Cloud](https://docs.cloud.google.com/docs/authentication/api-keys)):
Google says a key restricted to Android apps cannot be used with iOS, web
services or JavaScript APIs, and recommends [separate keys per app](https://developers.google.com/maps/api-security-best-practices).
So each platform's build passes its own key with `--dart-define`, and the
identity is the one value that stays the same:

```dart
PlacesAutocompleteField(
  apiKey: const String.fromEnvironment('GOOGLE_MAPS_API_KEY'),
  applicationIdentity: const PlacesApplicationIdentity.app(
    android: (
      packageName: 'com.example.app',
      certificateSha1:
          'BB:0D:AC:74:D3:21:E1:43:67:71:9B:62:91:AF:A1:66:6E:44:5D:75',
    ),
    iosBundleId: 'com.example.app',
  ),
  onSelection: (selection) => debugPrint(selection.displayText),
)
```

Build each platform with its own key, for example
`flutter build apk --dart-define=GOOGLE_MAPS_API_KEY=<android key>` and
`flutter build ios --dart-define=GOOGLE_MAPS_API_KEY=<ios key>`. When several screens
share one client, put the same identity in its
`PlacesClientOptions(applicationIdentity: ...)` and pass `client:` instead.

### Application identity

`PlacesApplicationIdentity.app` sends only what the running platform needs, so
there is no platform switch in your code:

| Platform | Headers sent |
| --- | --- |
| Android | `X-Android-Package` and `X-Android-Cert` (the fingerprint, uppercased) |
| iOS | `X-Ios-Bundle-Identifier` |
| Web, including a phone's browser | None, and no error |
| macOS, Windows, Linux | None |

Supply at least one half; a platform whose half is absent sends nothing. Every
half you supply is validated before the first request, on every platform.
`PlacesApplicationIdentity.android(...)` and `.ios(...)` always send their
header and are rejected on web with `unsupported_web_application_identity`; use
them only in code that never runs on web. The identity is never sent to a
proxy, and neither `toString` nor an error shows its values.

The package cannot infer your Android signing certificate or iOS bundle
identifier. Configure matching application and API restrictions in Google Cloud,
and verify that deliberately incorrect identities are rejected by every endpoint
the application calls. Prefer a proxy if an endpoint does not enforce the
expected mobile restriction.

## Custom transports (`PlacesTransport`)

A `PlacesTransport` is the seam under `PlacesClient`: every operation the client
performs goes through one. Use it to route requests through your own networking
stack, cache or backend, or to test code that uses the package. For tests,
[`PlacesClient.fake`](recipes.md#test-code-that-uses-the-widgets) needs no
transport at all.

Extend the class, override the operations you serve, and pass an instance to
`PlacesClient.custom`. `PlacesTransport` is a `base` class, so the subclass is
`final class` (or `base class`) and cannot use `implements`: an operation added
in a later version then arrives with its default instead of breaking your
transport.

```dart
final class MyTransport extends PlacesTransport {
  @override
  Future<List<AutocompleteSuggestion>> autocompleteSuggestions(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => myBackend.suggest(request.input);

  @override
  Future<PlaceData> fetchPlace(
    PlaceDetailsRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => myBackend.place(request.placeId);
}

final client = PlacesClient.custom(transport: MyTransport());
```

- **Two methods are enough for the widgets:** `autocompleteSuggestions` and
  `fetchPlace`. `autocomplete` and `searchText` default to the results of
  `autocompleteSuggestions` and `searchTextPage`; `endAutocompleteSession` and
  `close` do nothing unless you override them.
- **Operations you do not override fail clearly.** They throw a
  `PlacesException` of kind `configuration` with code
  `PlacesTransport.unsupportedOperationCode` (`'unsupported_operation'`) and
  `operation` set, so a widget option that needs one (such as
  `fetchTimeZoneOnSelection`) reports the error instead of looking like it
  worked.
- **Ownership.** By default you close the transport. Pass
  `ownership: PlacesTransportOwnership.placesClient` to have
  `PlacesClient.close()` close it.
- **Cancellation.** Honour the `cancellationToken` where your stack can, for
  example with `cancellationToken?.throwIfCancelled(PlacesOperation.autocomplete)`.
- **Web.** A custom transport replaces the Maps JavaScript API as well as
  HTTP: the package loads no script and sends no request of its own.
- **Credentials are the transport's job.** The package adds no key, proxy
  settings or application identity to a custom transport. Keep to the same
  rule as the package: no credential in a request URI; send it in a header.

Do not fake the package by injecting an `http.Client`: that is unsupported on web.

## App Check

Firebase App Check lets your own server accept calls only from genuine
installs of your app. This package has no Firebase dependency; the application
gets the App Check token and passes it to its own proxy through the proxy's
`authentication` callback:

```dart
final client = PlacesClient.proxy(
  placesEndpoint: Uri.parse('https://api.example.com/maps/places/v1'),
  authentication: (_) async => <String, String>{
    'X-Firebase-AppCheck': await appCheckToken(),
  },
);
```

`appCheckToken` is your own function, for example one that calls
`FirebaseAppCheck.instance.getToken()`. The proxy verifies the token with the
Firebase Admin SDK and then calls Google with its own server-side credential,
as in
[Google's codelab](https://codelabs.developers.google.com/devsite/codelabs/maps-platform/places-firebase-appcheck).

**Do not enforce App Check on the Places API (New) in your Cloud project if the
application calls Google directly.** Google documents no App Check header for
REST calls, and tells you to move web-service calls to OAuth before enforcing
([Maps JavaScript App Check](https://developers.google.com/maps/documentation/javascript/places-app-check)).
With enforcement on, this package's API-key calls to Google are rejected: the
HTTP calls on Android, iOS and desktop, the HTTP-only operations on web, and web
requests for the fields Maps JavaScript lacks.

## Trying it without billing

For a first local run, Google's
[Maps Demo Key](https://developers.google.com/maps/demo-key) needs no billing
account. It is for evaluation only and production use is prohibited, it allows
100 requests a day per API, and it returns no photos or reviews and does not
cover the Time Zone API. Google may change these limits. Use a restricted key of
your own for anything you ship.

## Google terms in the EEA

For a billing account with an address in the European Economic Area, Google's
terms do not allow showing Places content other than latitude, longitude and
place ID on or beside any map, a Google map included.
If you plot a picked place on a map, check
[Google's EEA terms for Places](https://developers.google.com/maps/comms/eea/places).

## Photos and Time Zone

Place Photos and Time Zone are HTTP operations on every platform. Prefer the
authenticated proxy path when an untrusted client would otherwise carry a
web-service key.

When displaying a photo, render every returned author attribution.
`PlacePhotoView` does this for you; for an image you show yourself, use:

```dart
PlacesPhotoAttribution(photo: photo)
```

`PlacePhoto.authors` provides the typed immutable values for a custom layout.

## Advanced web settings

Set `PlacesWebOptions.cspNonce` to the nonce from the current HTML response when
the package injects Maps JavaScript. The nonce is copied to the script element.

Choose the `weekly` Maps JavaScript channel for Google's current release or
`quarterly` for a more predictable update cadence. Configure an initialization
timeout when the application needs a value other than the package default.

```dart
const options = PlacesClientOptions(
  web: PlacesWebOptions(
    versionChannel: PlacesWebVersionChannel.quarterly,
    initializationTimeout: Duration(seconds: 10),
    fallbackPolicy: PlacesWebFallbackPolicy.proxyOnly,
  ),
);
```

## Transport matrix

| Operation | IO direct | Web JavaScript | Direct web HTTP | Keyless proxy |
| --- | --- | --- | --- | --- |
| Autocomplete | Places REST | Primary | Available | Available |
| Place Details | Places REST | Primary | Field fallback | Available |
| Text Search list | Places REST | Primary | Fallback | Available |
| Paged Text Search | Places REST | Not exposed | Required without proxy | Available |
| Nearby Search | Places REST | Primary | Fallback | Available |
| Place Photo media | Places REST | Not exposed | Required without proxy | Available |
| Time Zone | Time Zone REST | Not exposed | Required without proxy | With `timeZoneEndpoint` |

The web columns apply to JavaScript and Wasm builds alike.

## Version 0.7 compatibility notices

- **0.7.0:** Wasm web builds (`flutter build web --wasm`) use the web backend
  and follow `PlacesWebOptions.fallbackPolicy`. Through `0.6.x` they used the
  REST backend instead, so a client with an `apiKey` called Google's REST API
  from the browser with the key, even under `disabled` or `proxyOnly`. `0.6.x`
  will not be patched. A Wasm app now needs the Maps JavaScript API enabled
  for its key; see
  [step 13 of the migration guide](../MIGRATION.md#13-wasm-web-builds-use-the-maps-javascript-api).

## Version 0.6 compatibility notices

- **0.6.1:** photo media no longer sends the API key as a URL query parameter.
  Rotate any key used with `fetchPhotoMedia` on `0.5.0`–`0.6.0`.
- String `PlacesClient.proxyBaseUrl` is deprecated. Use
  `PlacesProxyConfiguration` or `PlacesClient.proxy()`.
- Proxy requests no longer receive a Google API key from the application. An
  existing proxy that expected `key` or `X-Goog-Api-Key` must add its own
  server-side credential.
- Direct browser REST fallback is deprecated but remains the `0.x` default.

See [What's new in 0.6.0](whats_new_0_6_0.md) for replacement examples and the
complete release summary, and [What's new in 0.6.1](whats_new_0_6_1.md) for the
photo media credential fix.
