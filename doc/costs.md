# Costs

This package calls Google Maps Platform, and Google bills those calls to your
Cloud project. The package itself is free. This page lists what can be billed,
what triggers it, and which options change it.

Prices below are Google's list prices per 1,000 requests in the first
100,000 requests a month, **at the time of writing (December 2026)**, and each
SKU has a monthly free allowance. They change; check
[Google's pricing page](https://developers.google.com/maps/billing-and-pricing/pricing)
for current numbers.

## The default field

One search and one pick in `PlacesAutocompleteField` bills:

| Step | SKU | Price per 1,000 | Free per month |
| --- | --- | --- | --- |
| Each autocomplete request while typing, up to 12 per session | Autocomplete Requests | $2.83 | 10,000 |
| Autocomplete requests 13 and later in the same session | Autocomplete Session Usage | free | unlimited |
| The details request when the user picks a place | Place Details Essentials | $5.00 | 10,000 |

The widgets group each search and its pick into one Google
[session](https://developers.google.com/maps/documentation/places/web-service/session-pricing)
with no setup. The default `selectionFields`, `PlaceFieldPresets.address`,
returns coordinates and the parsed address, all Essentials fields, so this is
the cheapest session that returns an address.

A search the user abandons without picking is billed for its autocomplete
requests only, each at the Autocomplete Requests rate.

## Place Details tiers

Google bills a details request at the tier of its most expensive field. The
[field table](api_reference.md#place-field-presets) gives every field's tier.

| Highest tier in `selectionFields` | Details SKU, per 1,000 | Free per month |
| --- | --- | --- |
| Essentials (the default) | Essentials, $5.00 | 10,000 |
| Pro | Pro, $17.00 | 5,000 |
| Enterprise | Enterprise, $20.00 | 1,000 |
| Enterprise + Atmosphere | Enterprise + Atmosphere, $25.00 | 1,000 |
| Only IDs Only fields (for example just `PlaceField.id`) | free | unlimited |

The request that ends a session changes the session's bill. With one Pro,
Enterprise or Atmosphere field, Google bills the details request at Enterprise +
Atmosphere "regardless of the fields requested", and every autocomplete request
in that session is free. With only IDs Only fields, the details request is free
but every autocomplete request is billed at the full per-request rate, as if
there were no session.

Adding a single field such as `PlaceField.displayName` (Pro) therefore moves a
pick from $5.00 to $25.00 per 1,000 picks, though it makes the typing free.
Keep the default and spread it when you add fields:
`{...PlaceFieldPresets.address, PlaceField.photos}`.

## Options that lower the bill

- **`minInputLength`** (default `1`): the characters the user types before the
  field searches. Raising it sends fewer autocomplete requests.
- **`debounceDuration`** (default 300 ms, from
  `PlacesAutocompleteController.debounceDuration`): how long the field waits
  after the last keystroke. A longer wait sends fewer requests.
- **`fetchPlaceDetailsOnSelection: false`** skips the details request and
  returns only the suggestion, with its place id and text. It is not
  automatically cheaper: with no details request ending the session, Google bills
  every autocomplete request at the per-request rate. It pays off only when you
  rarely need the details, or fetch them later yourself.
- **`fetchTimeZoneOnSelection: true`** adds a Time Zone request (below), and it
  makes the details request even when `fetchPlaceDetailsOnSelection` is `false`.

## Calls without a widget

| `PlacesClient` call | Default fields | Default bills as | Price per 1,000 | Free per month |
| --- | --- | --- | --- | --- |
| `autocomplete()`, `autocompleteSuggestions()` | | Autocomplete Requests, or Session Usage inside a session | $2.83 | 10,000 |
| `fetchPlace()`, `fetchPlaceById()` | `PlaceFieldPresets.address` | Place Details Essentials | $5.00 | 10,000 |
| `searchText()`, `searchTextPage()` | `PlaceFieldPresets.minimal` | Text Search Pro | $32.00 | 5,000 |
| `searchNearby()` | `PlaceFieldPresets.minimal` | Nearby Search Pro | $32.00 | 5,000 |
| `fetchPhotoMedia()`, `PlacePhotoView` | | Place Details Photos | $7.00 | 1,000 |
| `fetchTimeZone()`, `fetchTimeZoneForPlace()` | | Time Zone | $5.00 | 10,000 |

- **Text Search and Nearby Search** are billed per request, by the tier of the
  fields you ask for: `minimal` is Pro, `recommended` is Enterprise ($35.00 per
  1,000), and `rich` and `all` are Enterprise + Atmosphere ($40.00 per 1,000).
  Every call to `searchTextPage()` is one request. Text Search with only IDs
  Only fields is free.
- **Photos:** `PlaceField.photos` is an IDs Only field and adds nothing to the
  details request, but each photo `PlacePhotoView` loads is one Place Photos
  request. Request the size you display (`width` or `height`) and show a
  thumbnail strip rather than every photo.
- **Time Zone** is a separate API, billed per request, and must be enabled for
  the key. `PlaceField.timeZone` returns the zone with the place details
  instead, at the Pro tier.
- A headless autocomplete flow ends its session with `fetchPlace()` given the
  same `sessionToken`; without it, every request is billed on its own. See
  [Autocomplete sessions](api_reference.md#autocomplete-sessions).

## On web

On web the package uses the Maps JavaScript API for autocomplete, details and
the search calls. Google's documentation describes the same session model for it:
a session ends when the place's fields are fetched, and the pick's field request
is priced by its fields. Place Photos and Time Zone have no Maps JavaScript
equivalent here and go over HTTP, billed as above (see the
[transport matrix](security_and_transports.md#transport-matrix)). The package
loads the script for the Places library and never creates a map.

## Keep spending in check

Google's [pricing page](https://developers.google.com/maps/billing-and-pricing/pricing)
shows the free allowances. In the Cloud console, set a per-day quota on the
Places API (New) and a budget alert on the billing account, so a bug or an abusive
client cannot run up a large bill. An application that ships a key in its
client can route calls through an authenticated proxy with
per-user limits; see [Security and transports](security_and_transports.md).
