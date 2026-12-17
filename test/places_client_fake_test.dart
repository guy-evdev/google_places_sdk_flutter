import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';
import 'package:material_ui/material_ui.dart';

const _park = PlaceData(
  id: 'central-park',
  displayName: LocalizedText(text: 'Central Park'),
  formattedAddress: 'New York, NY, USA',
);
const _library = PlaceData(
  id: 'city-library',
  displayName: LocalizedText(text: 'City Library'),
  formattedAddress: 'Boston, MA, USA',
);

Matcher _failsWith(String code, PlacesOperation operation) => throwsA(
  isA<PlacesException>()
      .having((e) => e.code, 'code', code)
      .having((e) => e.operation, 'operation', operation),
);

/// Types [input] into the last visible text field and taps the row [row].
Future<void> _search(WidgetTester tester, String input, String row) async {
  await tester.enterText(find.byType(TextField).last, input);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
  await tester.tap(find.text(row));
  await tester.pumpAndSettle();
}

void main() {
  // The worked consumer test: the docs quote it as an app developer's example.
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

  group('PlacesClient.fake drives', () {
    for (final mode in PlacesAutocompleteFieldMode.values) {
      testWidgets('the field in ${mode.name} mode', (tester) async {
        PlaceSelection? picked;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PlacesAutocompleteField(
                client: PlacesClient.fake(places: const [_park, _library]),
                fieldMode: mode,
                onSelection: (selection) => picked = selection,
              ),
            ),
          ),
        );
        if (mode != PlacesAutocompleteFieldMode.inline) {
          await tester.tap(find.byType(TextField));
          await tester.pumpAndSettle();
          expect(find.byType(PlacesAutocompleteOverlay), findsOneWidget);
        }

        await _search(tester, 'LIB', 'City Library');

        expect(picked?.place, same(_library));
        expect(picked?.suggestion.placeId, 'city-library');
        expect(find.byType(PlacesAutocompleteOverlay), findsNothing);
      });
    }

    testWidgets('the form field', (tester) async {
      final formKey = GlobalKey<FormState>();
      PlaceSelection? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              key: formKey,
              child: PlacesAutocompleteFormField(
                client: PlacesClient.fake(places: const [_park, _library]),
                validator: (value) => value == null ? 'Pick a place' : null,
                onSaved: (value) => saved = value,
              ),
            ),
          ),
        ),
      );

      expect(formKey.currentState!.validate(), isFalse);
      await _search(tester, 'park', 'Central Park');
      expect(formKey.currentState!.validate(), isTrue);
      formKey.currentState!.save();

      expect(saved?.place, same(_park));
    });

    for (final mode in PlacesAutocompleteOverlayMode.values) {
      testWidgets('PlacesAutocompleteOverlay.show in ${mode.name} mode', (
        tester,
      ) async {
        final client = PlacesClient.fake(places: const [_park, _library]);
        Future<PlaceSelection?>? result;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: FilledButton(
                  onPressed: () => result = PlacesAutocompleteOverlay.show(
                    context,
                    client: client,
                    mode: mode,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await _search(tester, 'central', 'Central Park');

        expect((await result)?.place, same(_park));
      });
    }

    testWidgets('a no-results state for input nothing matches', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlacesAutocompleteField(
              client: PlacesClient.fake(places: const [_park]),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'museum');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text(const PlacesStrings().noResultsText), findsOneWidget);
      expect(find.text('Central Park'), findsNothing);
    });
  });

  group('PlacesClient.fake answers', () {
    final client = PlacesClient.fake(places: const [_park, _library]);

    test(
      'autocomplete with the places whose text contains the input',
      () async {
        final suggestions = await client.autocomplete(
          const AutocompleteRequest(input: ' usa '),
        );
        expect(suggestions.map((s) => s.placeId), [
          'central-park',
          'city-library',
        ]);
        final park = suggestions.first;
        expect(park.primaryText.text, 'Central Park');
        expect(park.secondaryText?.text, 'New York, NY, USA');
        expect(park.displayText, 'Central Park, New York, NY, USA');
        expect(park.placeResourceName, 'places/central-park');

        expect(
          await client.autocomplete(const AutocompleteRequest(input: 'boston')),
          hasLength(1),
        );
      },
    );

    test('the suggestions it is given, query suggestions on request', () async {
      final custom = PlacesClient.fake(
        suggestions: const [
          QuerySuggestion(fullText: StructuredText(text: 'parks nearby')),
          PlaceSuggestion(
            placeId: 'central-park',
            placeResourceName: 'places/central-park',
            fullText: StructuredText(text: 'Central Park'),
            primaryText: StructuredText(text: 'Central Park'),
          ),
        ],
      );
      const request = AutocompleteRequest(input: 'park');
      expect(await custom.autocompleteSuggestions(request), hasLength(1));
      expect(
        await custom.autocompleteSuggestions(
          const AutocompleteRequest(
            input: 'park',
            includeQueryPredictions: true,
          ),
        ),
        hasLength(2),
      );
    });

    test('place details by id or resource name', () async {
      expect(await client.fetchPlaceById('central-park'), same(_park));
      expect(
        await client.fetchPlaceById('places/city-library'),
        same(_library),
      );
    });

    test('an unknown id the way Google does', () async {
      await expectLater(
        client.fetchPlaceById('missing'),
        throwsA(
          isA<PlacesException>()
              .having((e) => e.kind, 'kind', PlacesErrorKind.googleApi)
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.code, 'code', 'NOT_FOUND'),
        ),
      );
    });

    // The defaults behind this are covered in places_client_test.dart.
    test('time zones, which it has no data for, as unsupported', () async {
      await expectLater(
        client.fetchTimeZoneForPlace(
          const PlaceData(
            id: 'x',
            location: PlaceCoordinates(latitude: 0, longitude: 0),
          ),
        ),
        _failsWith(
          PlacesTransport.unsupportedOperationCode,
          PlacesOperation.timeZone,
        ),
      );
    });

    test('invalid requests as the real client does', () async {
      await expectLater(
        client.autocomplete(const AutocompleteRequest(input: ' ')),
        _failsWith('empty_autocomplete_input', PlacesOperation.autocomplete),
      );
    });

    test('a cancelled request with a cancellation error', () async {
      final token = PlacesCancellationToken()..cancel();
      await expectLater(
        client.autocomplete(
          const AutocompleteRequest(input: 'park'),
          cancellationToken: token,
        ),
        throwsA(
          isA<PlacesException>().having(
            (e) => e.kind,
            'kind',
            PlacesErrorKind.cancellation,
          ),
        ),
      );
    });

    test('session end and close as no-ops', () async {
      await client.endAutocompleteSession(AutocompleteSessionToken.generate());
      await client.close();
      expect(await client.fetchPlaceById('central-park'), same(_park));
    });
  });
}
