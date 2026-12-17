@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

/// Resource URLs the page has requested that point at a Google Maps Platform
/// host — scripts, `fetch` and XHR alike.
List<String> _googleRequests() => [
  for (final entry
      in web.window.performance.getEntriesByType('resource').toDart)
    if (Uri.tryParse(entry.name)?.host case final host?
        when host == 'maps.googleapis.com' || host == 'places.googleapis.com')
      entry.name,
];

void main() {
  testWidgets('on web the fake loads no Maps script and sends no request', (
    tester,
  ) async {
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
    // The id the Maps JavaScript loader gives its script element.
    expect(
      web.document.getElementById('google_places_sdk_flutter_maps_js'),
      isNull,
    );
    expect(web.window.has('google'), isFalse);
    expect(_googleRequests(), isEmpty);
  });
}
