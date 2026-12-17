// The 0.9.0 F5 gate: with languageCode unset, the widgets ask Google for
// results in the app's language, with its region, in every mode. Runs on the
// VM and on Chrome.
//
// package:flutter/material.dart is imported only to build a legacy host, as in
// legacy_host_test.dart.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart' as legacy;
import 'package:flutter_localizations/flutter_localizations.dart'
    as legacy_l10n;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';
import 'package:material_ui/material_ui.dart';

/// Records the language of every autocomplete and details request.
final class _Recorder extends PlacesTransport {
  final List<String?> searched = <String?>[];
  final List<String?> detailed = <String?>[];

  @override
  Future<List<AutocompleteSuggestion>> autocompleteSuggestions(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async {
    searched.add(request.languageCode);
    return const <AutocompleteSuggestion>[
      PlaceSuggestion(
        placeId: 'place-1',
        placeResourceName: 'places/place-1',
        fullText: StructuredText(text: 'Coffee Lab, Main Street'),
        primaryText: StructuredText(text: 'Coffee Lab'),
        secondaryText: StructuredText(text: 'Main Street'),
      ),
    ];
  }

  @override
  Future<PlaceData> fetchPlace(
    PlaceDetailsRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async {
    detailed.add(request.languageCode);
    return const PlaceData(id: 'place-1', formattedAddress: 'Main Street');
  }
}

const _ptPT = Locale('pt', 'PT');

/// An app on [locale]: material_ui, or a [legacyHost] on
/// package:flutter/material.dart, which gets the package's own localization
/// scope.
Widget _app(Locale locale, Widget body, {bool legacyHost = false}) {
  final supported = <Locale>[locale];
  if (legacyHost) {
    return legacy.MaterialApp(
      locale: locale,
      supportedLocales: supported,
      localizationsDelegates: legacy_l10n.GlobalMaterialLocalizations.delegates,
      home: legacy.Scaffold(body: body),
    );
  }
  return MaterialApp(
    locale: locale,
    supportedLocales: supported,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(body: body),
  );
}

/// Searches in [mode] and picks the suggestion, so both the autocomplete and
/// the details request go out.
Future<void> _searchAndPick(
  WidgetTester tester,
  PlacesAutocompleteFieldMode mode,
) async {
  var scope = find.byType(PlacesAutocompleteField);
  if (mode != PlacesAutocompleteFieldMode.inline) {
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    scope = find.byType(PlacesAutocompleteOverlay);
  }
  await tester.enterText(
    find.descendant(of: scope, matching: find.byType(TextField)),
    'cof',
  );
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Coffee Lab'));
  await tester.pumpAndSettle();
}

/// The languages one search and pick sent, from a field in [mode] in an app
/// on [locale].
Future<(String?, String?)> _languagesSent(
  WidgetTester tester,
  PlacesAutocompleteFieldMode mode,
  Locale locale, {
  String? languageCode,
  String? selectionLanguageCode,
  PlacesStrings strings = const PlacesStrings(),
  bool legacyHost = false,
}) async {
  final recorder = _Recorder();
  await tester.pumpWidget(
    _app(
      locale,
      PlacesAutocompleteField(
        client: PlacesClient.custom(transport: recorder),
        fieldMode: mode,
        languageCode: languageCode,
        selectionLanguageCode: selectionLanguageCode,
        strings: strings,
      ),
      legacyHost: legacyHost,
    ),
  );
  await _searchAndPick(tester, mode);
  return (recorder.searched.single, recorder.detailed.single);
}

void main() {
  for (final mode in PlacesAutocompleteFieldMode.values) {
    group('${mode.name} mode', () {
      for (final (locale, tag) in <(Locale, String)>[
        (_ptPT, 'pt-PT'),
        (const Locale('en', 'GB'), 'en-GB'),
        // No bundled strings: the labels fall back to English, the results
        // do not.
        (const Locale('ja', 'JP'), 'ja-JP'),
        (const Locale('de'), 'de'),
        // The script is kept: Google answers zh-Hant in Traditional
        // characters and plain zh in Simplified (live, 2026-12-17).
        (
          const Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hant',
            countryCode: 'TW',
          ),
          'zh-Hant-TW',
        ),
      ]) {
        testWidgets('an app on $locale sends $tag', (tester) async {
          expect(await _languagesSent(tester, mode, locale), (tag, tag));
        });
      }

      testWidgets('a legacy host on ja_JP sends ja-JP, not the scope '
          "English", (tester) async {
        expect(
          await _languagesSent(
            tester,
            mode,
            const Locale('ja', 'JP'),
            legacyHost: true,
          ),
          ('ja-JP', 'ja-JP'),
        );
      });

      testWidgets('PlacesStrings.locale wins over the app Locale', (
        tester,
      ) async {
        expect(
          await _languagesSent(
            tester,
            mode,
            _ptPT,
            strings: const PlacesStrings(locale: Locale('de', 'CH')),
          ),
          ('de-CH', 'de-CH'),
        );
      });

      testWidgets('an explicit languageCode wins over both', (tester) async {
        expect(
          await _languagesSent(
            tester,
            mode,
            _ptPT,
            languageCode: 'fr',
            strings: const PlacesStrings(locale: Locale('de', 'CH')),
          ),
          ('fr', 'fr'),
        );
      });

      testWidgets('selectionLanguageCode still applies to details', (
        tester,
      ) async {
        expect(
          await _languagesSent(
            tester,
            mode,
            _ptPT,
            selectionLanguageCode: 'es',
          ),
          ('pt-PT', 'es'),
        );
      });
    });
  }

  testWidgets('the form field sends the app Locale', (tester) async {
    final recorder = _Recorder();
    await tester.pumpWidget(
      _app(
        _ptPT,
        Form(
          child: PlacesAutocompleteFormField(
            client: PlacesClient.custom(transport: recorder),
          ),
        ),
      ),
    );
    await _searchAndPick(tester, PlacesAutocompleteFieldMode.inline);

    expect(recorder.searched, <String?>['pt-PT']);
    expect(recorder.detailed, <String?>['pt-PT']);
  });

  testWidgets('show() sends the app Locale', (tester) async {
    final recorder = _Recorder();
    await tester.pumpWidget(
      _app(
        _ptPT,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => PlacesAutocompleteOverlay.show(
              context,
              client: PlacesClient.custom(transport: recorder),
            ),
            child: const Text('Pick'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pick'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(PlacesAutocompleteOverlay),
        matching: find.byType(TextField),
      ),
      'cof',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coffee Lab'));
    await tester.pumpAndSettle();

    expect(recorder.searched, <String?>['pt-PT']);
    expect(recorder.detailed, <String?>['pt-PT']);
  });

  testWidgets('a changed app Locale applies to the next search', (
    tester,
  ) async {
    final recorder = _Recorder();
    final client = PlacesClient.custom(transport: recorder);
    Future<void> search(Locale locale) async {
      await tester.pumpWidget(
        _app(locale, PlacesAutocompleteField(client: client)),
      );
      await tester.enterText(find.byType(TextField), 'cof${locale.hashCode}');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
    }

    await search(_ptPT);
    await search(const Locale('en', 'GB'));

    expect(recorder.searched, <String?>['pt-PT', 'en-GB']);
  });

  testWidgets('the headless controller sends only its options', (tester) async {
    final recorder = _Recorder();
    await tester.pumpWidget(_app(_ptPT, const SizedBox()));
    final controller = PlacesAutocompleteController(
      client: PlacesClient.custom(transport: recorder),
    );
    addTearDown(controller.dispose);

    controller.textController.text = 'cof';
    controller.search();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    controller.options = const PlacesAutocompleteOptions(languageCode: 'it');
    controller.search();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(recorder.searched, <String?>[null, 'it']);
  });

  testWidgets('PlacesClient requests are unchanged', (tester) async {
    final recorder = _Recorder();
    await tester.pumpWidget(_app(_ptPT, const SizedBox()));
    final client = PlacesClient.custom(transport: recorder);

    await client.autocompleteSuggestions(
      AutocompleteRequest(
        input: 'cof',
        sessionToken: AutocompleteSessionToken.generate(),
      ),
    );
    await client.fetchPlace(const PlaceDetailsRequest(placeId: 'place-1'));

    expect(recorder.searched, <String?>[null]);
    expect(recorder.detailed, <String?>[null]);
  });
}
