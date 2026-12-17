// F7: what a screen reader hears when suggestions arrive, and which row it
// hears as selected, in the three modes and the form field.
import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Answers each search with [count] places, or holds it while [hold] is set.
final class _Backend extends PlacesTransport {
  _Backend(this.count);

  int count;
  final List<Completer<List<PlaceSuggestion>>> held =
      <Completer<List<PlaceSuggestion>>>[];
  bool hold = false;
  int? distanceMeters;

  List<PlaceSuggestion> get _places => <PlaceSuggestion>[
    for (var i = 1; i <= count; i++)
      PlaceSuggestion(
        placeId: 'p$i',
        placeResourceName: 'places/p$i',
        fullText: StructuredText(text: 'Coffee Lab $i'),
        primaryText: StructuredText(text: 'Coffee Lab $i'),
        distanceMeters: distanceMeters,
      ),
  ];

  @override
  Future<List<PlaceSuggestion>> autocomplete(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) {
    if (!hold) {
      return Future<List<PlaceSuggestion>>.value(_places);
    }
    final completer = Completer<List<PlaceSuggestion>>();
    held.add(completer);
    return completer.future;
  }

  @override
  Future<void> close() async {}

  @override
  Future<void> endAutocompleteSession(AutocompleteSessionToken token) async {}
}

enum _Surface { inline, dialog, fullscreen, form }

const _english = PlacesStrings();

Future<void> _open(
  WidgetTester tester,
  _Surface surface,
  _Backend backend, {
  PlacesStrings strings = const PlacesStrings(),
}) async {
  final client = PlacesClient.custom(transport: backend);
  final field = switch (surface) {
    _Surface.form => PlacesAutocompleteFormField(
      client: client,
      strings: strings,
    ),
    _ => PlacesAutocompleteField(
      client: client,
      strings: strings,
      fieldMode: switch (surface) {
        _Surface.dialog => PlacesAutocompleteFieldMode.dialog,
        _Surface.fullscreen => PlacesAutocompleteFieldMode.fullscreen,
        _ => PlacesAutocompleteFieldMode.inline,
      },
    ),
  };
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: surface == _Surface.form ? Form(child: field) : field,
      ),
    ),
  );
  if (surface == _Surface.dialog || surface == _Surface.fullscreen) {
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
  }
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).last, text);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

/// Every node in the semantics tree that has a selected state, by label —
/// inner nodes too, so a row's own widgets cannot add "not selected".
Map<String, bool> _selectedStates(WidgetTester tester) {
  final states = <String, bool>{};
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    final selected = data.flagsCollection.isSelected;
    if (selected != Tristate.none) {
      states[data.label] = selected == Tristate.isTrue;
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return states;
}

List<String> _heard(WidgetTester tester) => tester
    .takeAnnouncements()
    .map((announcement) => announcement.message)
    .toList();

void main() {
  for (final surface in _Surface.values) {
    group(surface.name, () {
      testWidgets('announces when the list turns to results or to none', (
        tester,
      ) async {
        final backend = _Backend(3);
        await _open(tester, surface, backend);
        await _type(tester, 'cof');
        expect(_heard(tester), <String>[_english.resultsAvailableLabel]);

        // A highlight move, and more typing while results stay, are silent.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await _type(tester, 'coff');
        expect(_heard(tester), isEmpty);

        backend.count = 0;
        await _type(tester, 'coffz');
        expect(_heard(tester), <String>[_english.noResultsText]);

        backend.count = 2;
        await _type(tester, 'coff');
        expect(_heard(tester), <String>[_english.resultsAvailableLabel]);

        // Clearing the field resets it: the next results are announced.
        await _type(tester, '');
        await _type(tester, 'cof');
        expect(_heard(tester), <String>[_english.resultsAvailableLabel]);
      });

      testWidgets('announces noResultsText when there are none', (
        tester,
      ) async {
        await _open(tester, surface, _Backend(0));
        await _type(tester, 'zzz');
        expect(_heard(tester), <String>[_english.noResultsText]);
      });

      testWidgets('marks only the highlighted row selected', (tester) async {
        final semantics = tester.ensureSemantics();
        await _open(tester, surface, _Backend(3));
        await _type(tester, 'cof');

        // Only the highlighted row has a selected state: no node anywhere
        // says "not selected", so a screen reader does not read it per row.
        expect(_selectedStates(tester), <String, bool>{
          'Place suggestion: Coffee Lab 1': true,
        });

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(_selectedStates(tester), <String, bool>{
          'Place suggestion: Coffee Lab 2': true,
        });
        semantics.dispose();
      });
    });
  }

  testWidgets('no count reaches the announcement', (tester) async {
    final backend = _Backend(3);
    await _open(tester, _Surface.inline, backend);
    await _type(tester, 'cof');
    final three = _heard(tester);
    backend.count = 0;
    await _type(tester, 'cofz');
    _heard(tester);
    backend.count = 1;
    await _type(tester, 'coff');
    expect(_heard(tester), three);
    expect(three.single, isNot(contains(RegExp(r'\d'))));
  });

  testWidgets('honours an override, in the app language otherwise', (
    tester,
  ) async {
    await _open(
      tester,
      _Surface.inline,
      _Backend(2),
      strings: const PlacesStrings(resultsAvailableLabel: 'Ready'),
    );
    await _type(tester, 'cof');
    expect(_heard(tester), <String>['Ready']);

    await _open(
      tester,
      _Surface.inline,
      _Backend(2),
      strings: const PlacesStrings(locale: Locale('de')),
    );
    await _type(tester, 'cafe');
    expect(_heard(tester), <String>['Suchergebnisse verfügbar']);
  });

  testWidgets('a superseded response is not announced', (tester) async {
    final backend = _Backend(2)..hold = true;
    await _open(tester, _Surface.inline, backend);
    for (final text in <String>['co', 'cof']) {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump(const Duration(milliseconds: 350));
    }
    expect(backend.held, hasLength(2));
    backend.held.first.complete(<PlaceSuggestion>[]);
    await tester.pump();
    expect(_heard(tester), isEmpty);
    backend.held.last.complete(backend._places);
    await tester.pump();
    expect(_heard(tester), <String>[_english.resultsAvailableLabel]);
  });

  testWidgets('a custom row builder gets the selected state too', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final client = PlacesClient.custom(transport: _Backend(2));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: client,
            suggestionItemBuilder: (context, item) =>
                Text('Row ${(item.suggestion as PlaceSuggestion).placeId}'),
          ),
        ),
      ),
    );
    await _type(tester, 'cof');
    expect(_selectedStates(tester), <String, bool>{'Row p1': true});
    semantics.dispose();
  });

  testWidgets('a default row is one node: its label, distance and tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    PlaceSelection? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: PlacesClient.custom(
              transport: _Backend(2)..distanceMeters = 850, // 0.5 mi in en-US,
            ),
            fetchPlaceDetailsOnSelection: false,
            onSelection: (selection) => picked = selection,
          ),
        ),
      ),
    );
    await _type(tester, 'cof');
    final row = find.bySemanticsLabel(
      RegExp(r'^Place suggestion: Coffee Lab 2, 0\.5\s+mi$'),
    );
    expect(row, findsOneWidget);
    expect(
      tester.getSemantics(row),
      isSemantics(isButton: true, hasTapAction: true),
    );
    // ListTile's own node is excluded: its text is not a second node.
    expect(find.bySemanticsLabel('Coffee Lab 2'), findsNothing);

    tester.semantics.tap(
      find.semantics.byLabel(RegExp(r'^Place suggestion: Coffee Lab 2')),
    );
    await tester.pumpAndSettle();
    expect(
      picked?.suggestion,
      isA<PlaceSuggestion>().having((s) => s.placeId, 'placeId', 'p2'),
    );
    semantics.dispose();
  });
}
