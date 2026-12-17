// The Google Maps logo under the suggestions, in every mode, both
// brightnesses, and a legacy host: the right file, Google's size and clear
// space, legible contrast on the surface it is actually drawn on, and its
// screen-reader label.
//
// Flutter 3.50 deprecates package:flutter/material.dart, imported here only
// to build a legacy host, as in legacy_host_test.dart.
// ignore_for_file: deprecated_member_use
import 'dart:math' as math;
import 'dart:typed_data' show ByteData;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' as legacy;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';
import 'package:material_ui/material_ui.dart';

final class _FakeBackend extends PlacesTransport {
  @override
  Future<List<PlaceSuggestion>> autocomplete(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => const <PlaceSuggestion>[
    PlaceSuggestion(
      placeId: 'place-1',
      placeResourceName: 'places/place-1',
      fullText: StructuredText(text: 'Coffee Lab, Main Street'),
      primaryText: StructuredText(text: 'Coffee Lab'),
      secondaryText: StructuredText(text: 'Main Street'),
    ),
  ];

  @override
  Future<void> endAutocompleteSession(AutocompleteSessionToken token) async {}

  @override
  Future<void> close() async {}

  // Nothing else is reached by these tests.
}

const _package = 'google_places_sdk_flutter';
const _boundary = ValueKey<String>('screen');

/// Google's logo colours: #1F1F1F on light surfaces, white on dark ones.
const _logoColours = <String, Color>{
  'assets/google_maps_light.png': Color(0xFF1F1F1F),
  'assets/google_maps_dark.png': Color(0xFFFFFFFF),
};

final _logo = find.byWidgetPredicate(
  (widget) =>
      widget is Image &&
      widget.image is AssetImage &&
      (widget.image as AssetImage).assetName.startsWith('assets/google_maps'),
);

/// Pumps a field in [mode] and searches, so the suggestions show the logo.
Future<void> _openAndSearch(
  WidgetTester tester,
  PlacesAutocompleteFieldMode mode, {
  Brightness brightness = Brightness.light,
  bool legacyHost = false,
  PlacesStrings strings = const PlacesStrings(),
}) async {
  final field = PlacesAutocompleteField(
    client: PlacesClient.custom(transport: _FakeBackend()),
    fieldMode: mode,
    strings: strings,
  );
  await tester.pumpWidget(
    RepaintBoundary(
      key: _boundary,
      child: legacyHost
          ? legacy.MaterialApp(
              theme: legacy.ThemeData(brightness: brightness),
              home: legacy.Scaffold(body: field),
            )
          : MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: Scaffold(body: field),
            ),
    ),
  );
  if (mode != PlacesAutocompleteFieldMode.inline) {
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
  }
  await tester.enterText(find.byType(TextField).last, 'cof');
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

String _assetName(WidgetTester tester) =>
    (tester.widget<Image>(_logo).image as AssetImage).assetName;

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// The screen as rendered, at one pixel per logical pixel, with the logo
/// files loaded — except on web, where the test runner never finishes
/// loading an image asset, so the logo itself is not drawn there.
Future<(ByteData, int)> _capture(WidgetTester tester) async {
  if (!kIsWeb) {
    await tester.runAsync(() async {
      for (final asset in _logoColours.keys) {
        await precacheImage(
          AssetImage(asset, package: _package),
          tester.element(_logo),
        );
      }
    });
    await tester.pump();
  }
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData();
    final width = image.width;
    image.dispose();
    return (bytes!, width);
  }))!;
}

Color _pixel((ByteData, int) capture, Offset at) {
  final (bytes, width) = capture;
  final i = (at.dy.floor() * width + at.dx.floor()) * 4;
  return Color.fromARGB(
    bytes.getUint8(i + 3),
    bytes.getUint8(i),
    bytes.getUint8(i + 1),
    bytes.getUint8(i + 2),
  );
}

void main() {
  for (final mode in PlacesAutocompleteFieldMode.values) {
    for (final brightness in Brightness.values) {
      testWidgets('${mode.name}, ${brightness.name}: the logo file, its size '
          'and its clear space', (tester) async {
        await _openAndSearch(tester, mode, brightness: brightness);

        expect(
          _assetName(tester),
          brightness == Brightness.dark
              ? 'assets/google_maps_dark.png'
              : 'assets/google_maps_light.png',
        );
        expect(
          (tester.widget<Image>(_logo).image as AssetImage).package,
          _package,
        );

        final logo = tester.getRect(_logo);
        expect(logo.size, const Size(98, 18));

        // Google: 10 dp clear left, right and top, 5 dp below — inside the
        // container the suggestions are in, and clear of the rows above.
        final container = tester.getRect(
          find.ancestor(of: _logo, matching: find.byType(Material)).first,
        );
        final rows = tester.getRect(find.byType(ListView));
        expect(logo.top - rows.bottom, 10);
        expect(logo.left - container.left, greaterThanOrEqualTo(10));
        expect(container.right - logo.right, greaterThanOrEqualTo(10));
        expect(container.bottom - logo.bottom, greaterThanOrEqualTo(5));
      });

      for (final legacyHost in <bool>[false, true]) {
        final host = legacyHost ? 'legacy host' : 'default theme';
        testWidgets('${mode.name}, ${brightness.name}, $host: the logo has '
            'accessible contrast on its surface', (tester) async {
          await _openAndSearch(
            tester,
            mode,
            brightness: brightness,
            legacyHost: legacyHost,
          );
          final logoColour = _logoColours[_assetName(tester)]!;
          final logo = tester.getRect(_logo);
          final capture = await _capture(tester);

          // Inside the clear space beside the logo: the surface it is on.
          final background = _pixel(
            capture,
            Offset(logo.left - 5, logo.center.dy),
          );
          expect(background.a, 1.0, reason: 'an opaque surface');
          expect(
            _contrast(logoColour, background),
            greaterThanOrEqualTo(4.5),
            reason: '$logoColour on $background',
          );

          // And the logo is drawn in that colour (not on web; see _capture).
          if (kIsWeb) return;
          var drawn = false;
          for (var x = logo.left; x < logo.right && !drawn; x++) {
            for (var y = logo.top; y < logo.bottom && !drawn; y++) {
              drawn = _pixel(capture, Offset(x, y)) == logoColour;
            }
          }
          expect(drawn, isTrue, reason: 'no $logoColour pixel in the logo');
        });
      }
    }

    testWidgets('${mode.name}: an app override of the label is read out', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _openAndSearch(
        tester,
        mode,
        strings: const PlacesStrings(poweredByGoogleLabel: 'Map data: Google'),
      );
      expect(find.bySemanticsLabel('Map data: Google'), findsOneWidget);
      expect(find.bySemanticsLabel('Google Maps'), findsNothing);
      semantics.dispose();
    });
  }

  // A light app that shows its suggestions on a panel of its own: a dark
  // one, and a mid-tone that brightness estimation would give the white logo
  // (3.5:1) though the dark one reads at 4.8:1.
  for (final (name, panel, asset) in <(String, Color, String)>[
    ('dark', const Color(0xFF202124), 'assets/google_maps_dark.png'),
    ('mid-tone', const Color(0xFF8A8A8A), 'assets/google_maps_light.png'),
  ]) {
    testWidgets('on a $name panel the logo follows the panel, not the theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: _boundary,
          child: MaterialApp(
            home: Scaffold(
              body: PlacesAutocompleteField(
                client: PlacesClient.custom(transport: _FakeBackend()),
                suggestionsViewBuilder: (context, view) => Material(
                  color: panel,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[...view.items, ?view.attribution],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(_assetName(tester), asset);
      final logo = tester.getRect(_logo);
      final capture = await _capture(tester);
      expect(
        _contrast(
          _logoColours[asset]!,
          _pixel(capture, Offset(logo.left - 5, logo.center.dy)),
        ),
        greaterThanOrEqualTo(4.5),
      );
    });
  }

  testWidgets('a see-through panel follows the theme, not black', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: PlacesClient.custom(transport: _FakeBackend()),
            suggestionsViewBuilder: (context, view) => Material(
              color: const Color(0x00000000),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[...view.items, ?view.attribution],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(_assetName(tester), 'assets/google_maps_light.png');
  });

  // Google: "Include an accessibility label with the text Google Maps."
  for (final language in <String>[
    'en',
    'he',
    'ar',
    'ru',
    'fr',
    'de',
    'es',
    'pt',
  ]) {
    testWidgets('$language: screen readers say "Google Maps"', (tester) async {
      final semantics = tester.ensureSemantics();
      await _openAndSearch(
        tester,
        PlacesAutocompleteFieldMode.inline,
        strings: PlacesStrings(locale: Locale(language)),
      );
      expect(find.bySemanticsLabel('Google Maps'), findsOneWidget);
      semantics.dispose();
    });
  }
}
