// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart' as legacy;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';
import 'package:material_ui/material_ui.dart';

PlacesClient _client() => PlacesClient.fake();

/// The colour of the topmost barrier that has one.
Color? _barrier(WidgetTester tester) {
  final colored = tester
      .widgetList<ModalBarrier>(find.byType(ModalBarrier))
      .where((b) => b.color != null);
  return colored.isEmpty ? null : colored.last.color;
}

Future<void> _openFromField(
  WidgetTester tester,
  ThemeData theme, {
  PlacesAutocompleteFieldMode mode = PlacesAutocompleteFieldMode.dialog,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(
        body: PlacesAutocompleteField(client: _client(), fieldMode: mode),
      ),
    ),
  );
  await tester.tap(find.byType(TextField));
  await tester.pumpAndSettle();
}

Future<void> _openFromShow(WidgetTester tester, ThemeData theme) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              PlacesAutocompleteOverlay.show(context, client: _client()),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  final light = ThemeData(brightness: Brightness.light);
  final dark = ThemeData(brightness: Brightness.dark);
  Color scrim(ThemeData t) => t.colorScheme.scrim.withValues(alpha: 0.32);

  for (final entry in {'light': light, 'dark': dark}.entries) {
    final theme = entry.value;
    group('Material 3 ${entry.key}', () {
      testWidgets('field dialog barrier is the scheme scrim at 32 %', (
        tester,
      ) async {
        await _openFromField(tester, theme);
        expect(_barrier(tester), scrim(theme));
      });

      testWidgets('PlacesAutocompleteOverlay.show uses the same barrier', (
        tester,
      ) async {
        await _openFromShow(tester, theme);
        expect(_barrier(tester), scrim(theme));
      });
    });
  }

  testWidgets('Material 2 keeps black54', (tester) async {
    await _openFromField(tester, ThemeData(useMaterial3: false));
    expect(_barrier(tester), Colors.black54);
  });

  testWidgets("an app's DialogTheme.barrierColor wins", (tester) async {
    const mine = Color(0x66FF0000);
    final theme = ThemeData(
      dialogTheme: const DialogThemeData(barrierColor: mine),
    );
    await _openFromField(tester, theme);
    expect(_barrier(tester), mine);
  });

  testWidgets('fullscreen mode has no dialog barrier', (tester) async {
    await _openFromField(
      tester,
      light,
      mode: PlacesAutocompleteFieldMode.fullscreen,
    );
    expect(_barrier(tester), isNot(scrim(light)));
  });

  testWidgets('a legacy host gets the Material 3 default barrier', (
    tester,
  ) async {
    await tester.pumpWidget(
      legacy.MaterialApp(
        home: legacy.Scaffold(
          body: PlacesAutocompleteField(
            client: _client(),
            fieldMode: PlacesAutocompleteFieldMode.dialog,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(_barrier(tester), scrim(ThemeData()));
  });
}
