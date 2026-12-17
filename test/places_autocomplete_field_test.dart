import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';
import 'package:google_places_sdk_flutter/src/internal/backend.dart';
import 'package:material_ui/material_ui.dart';

base class _FakeBackend extends PlacesBackend {
  final List<AutocompleteSessionToken> endedSessions =
      <AutocompleteSessionToken>[];
  AutocompleteRequest? lastAutocompleteRequest;

  @override
  Future<List<PlaceSuggestion>> autocomplete(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async {
    lastAutocompleteRequest = request;
    return <PlaceSuggestion>[
      PlaceSuggestion(
        placeId: 'place-1',
        placeResourceName: 'places/place-1',
        fullText: const StructuredText(text: 'Coffee Lab, Main Street'),
        primaryText: const StructuredText(text: 'Coffee Lab'),
        secondaryText: const StructuredText(text: 'Main Street'),
      ),
      for (var index = 2; index <= 10; index++)
        PlaceSuggestion(
          placeId: 'place-$index',
          placeResourceName: 'places/place-$index',
          fullText: StructuredText(text: 'Coffee Lab $index, Main Street'),
          primaryText: StructuredText(text: 'Coffee Lab $index'),
          secondaryText: const StructuredText(text: 'Main Street'),
        ),
    ];
  }

  @override
  Future<List<AutocompleteSuggestion>> autocompleteSuggestions(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async {
    final places = await autocomplete(request);
    return <AutocompleteSuggestion>[
      places.first,
      const QuerySuggestion(
        fullText: StructuredText(
          text: 'coffee near me',
          matches: <TextMatch>[TextMatch(startOffset: 0, endOffset: 6)],
        ),
      ),
      ...places.skip(1),
    ];
  }

  @override
  Future<void> close() async {}

  @override
  Future<void> endAutocompleteSession(AutocompleteSessionToken token) async {
    endedSessions.add(token);
  }

  @override
  Future<PlaceData> fetchPlace(
    PlaceDetailsRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async {
    return const PlaceData(
      id: 'place-1',
      displayName: LocalizedText(text: 'Coffee Lab'),
      formattedAddress: 'Main Street',
      location: PlaceCoordinates(latitude: 40.7128, longitude: -74.0060),
    );
  }

  @override
  Future<PlacePhotoMedia> fetchPhotoMedia(
    PhotoMediaRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => const PlacePhotoMedia(
    name: 'places/place-1/photos/photo-1/media',
    photoUri: 'https://example.com/photo.jpg',
  );

  @override
  Future<PlaceTimeZoneData> fetchTimeZone(
    TimeZoneRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async {
    return PlaceTimeZoneData(
      dstOffset: const Duration(hours: 1),
      rawOffset: const Duration(hours: -5),
      timeZoneId: 'America/New_York',
      timeZoneName: 'Eastern Daylight Time',
      timestamp: request.timestamp ?? DateTime.utc(2026, 4, 15),
      rawData: const <String, Object?>{
        'dstOffset': 3600,
        'rawOffset': -18000,
        'timeZoneId': 'America/New_York',
        'timeZoneName': 'Eastern Daylight Time',
        'status': 'OK',
      },
    );
  }

  @override
  Future<List<PlaceData>> searchNearby(
    NearbySearchRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => const <PlaceData>[];

  @override
  Future<List<PlaceData>> searchText(
    TextSearchRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => const <PlaceData>[];

  @override
  Future<TextSearchPage> searchTextPage(
    TextSearchRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => TextSearchPage(results: const <PlaceData>[]);
}

class _RecordingNavigatorObserver extends NavigatorObserver {
  int pushCount = 0;
  int popCount = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushCount++;
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    popCount++;
    super.didPop(route, previousRoute);
  }
}

final class _SlowDetailsBackend extends _FakeBackend {
  final Completer<PlaceData> completer = Completer<PlaceData>();
  int fetchPlaceCount = 0;

  @override
  Future<PlaceData> fetchPlace(
    PlaceDetailsRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) {
    fetchPlaceCount++;
    return completer.future;
  }
}

final class _SlowTimeZoneBackend extends _FakeBackend {
  final Completer<PlaceTimeZoneData> completer = Completer<PlaceTimeZoneData>();
  int fetchTimeZoneCount = 0;

  @override
  Future<PlaceTimeZoneData> fetchTimeZone(
    TimeZoneRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) {
    fetchTimeZoneCount++;
    return completer.future;
  }
}

final class _SlowAutocompleteBackend extends _FakeBackend {
  final Completer<List<PlaceSuggestion>> completer =
      Completer<List<PlaceSuggestion>>();
  int autocompleteCount = 0;

  @override
  Future<List<PlaceSuggestion>> autocomplete(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) {
    autocompleteCount++;
    return completer.future;
  }
}

final class _DistanceBackend extends _FakeBackend {
  _DistanceBackend([this.meters = 1234]);

  final int meters;

  @override
  Future<List<PlaceSuggestion>> autocomplete(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async {
    lastAutocompleteRequest = request;
    return <PlaceSuggestion>[
      PlaceSuggestion(
        placeId: 'place-1',
        placeResourceName: 'places/place-1',
        fullText: const StructuredText(text: 'Coffee Lab, Main Street'),
        primaryText: const StructuredText(text: 'Coffee Lab'),
        secondaryText: const StructuredText(text: 'Main Street'),
        // Google only populates this when the request carries an origin.
        distanceMeters: request.origin == null ? null : meters,
      ),
    ];
  }
}

final class _RetryBackend extends _FakeBackend {
  int attempts = 0;
  final Completer<List<PlaceSuggestion>> firstAttempt =
      Completer<List<PlaceSuggestion>>();

  void failFirstAttempt() {
    firstAttempt.completeError(
      const PlacesException(
        'Temporary failure.',
        kind: PlacesErrorKind.network,
        retryable: true,
      ),
    );
  }

  @override
  Future<List<PlaceSuggestion>> autocomplete(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) {
    attempts++;
    if (attempts == 1) {
      return firstAttempt.future;
    }
    return super.autocomplete(request, cancellationToken: cancellationToken);
  }
}

/// Answers the first autocomplete request at once and holds every later one.
final class _HoldsLaterSearchesBackend extends _FakeBackend {
  int autocompleteCount = 0;

  @override
  Future<List<PlaceSuggestion>> autocomplete(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) {
    autocompleteCount++;
    return autocompleteCount == 1
        ? super.autocomplete(request)
        : Completer<List<PlaceSuggestion>>().future;
  }
}

/// Returns a place with a parsed address, as the default `address` fields do.
final class _AddressBackend extends _FakeBackend {
  @override
  Future<PlaceData> fetchPlace(
    PlaceDetailsRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => const PlaceData(
    id: 'place-1',
    formattedAddress: '1 Main Street, Springfield',
    addressComponents: <PlaceAddressComponent>[
      PlaceAddressComponent(
        longText: 'Springfield',
        types: <String>['locality'],
      ),
    ],
  );
}

final class _EmptyBackend extends _FakeBackend {
  @override
  Future<List<PlaceSuggestion>> autocomplete(
    AutocompleteRequest request, {
    PlacesCancellationToken? cancellationToken,
  }) async => const <PlaceSuggestion>[];
}

/// Where an option has to arrive: the three field modes, and the form field,
/// which forwards every option to the field it builds.
enum _Surface {
  inline,
  dialog,
  fullscreen,
  form;

  PlacesAutocompleteFieldMode get fieldMode => switch (this) {
    dialog => PlacesAutocompleteFieldMode.dialog,
    fullscreen => PlacesAutocompleteFieldMode.fullscreen,
    inline || form => PlacesAutocompleteFieldMode.inline,
  };

  bool get launches => this == dialog || this == fullscreen;
}

/// One `TextField` option: the value passed to a Places widget, and how to read
/// it back from the built `TextField`.
class _TextFieldOption {
  _TextFieldOption(this.name, this.value, this.read, [Matcher? matcher])
    : matcher =
          matcher ??
          (value is num || value is bool || value is Enum
              ? equals(value)
              : same(value));

  final Symbol name;
  final Object? value;
  final Object? Function(TextField field) read;
  final Matcher matcher;
}

void _onEditingComplete() {}
void _onSubmitted(String _) {}
void _onAppPrivateCommand(String _, Map<String, dynamic> _) {}
Widget? _buildCounter(
  BuildContext _, {
  required int currentLength,
  required bool isFocused,
  required int? maxLength,
}) => null;

/// Every `TextField` option forwarded unchanged, each with a value other than
/// its default. The composed ones and the search-field-only controllers have
/// their own tests.
List<_TextFieldOption> _textFieldOptions() => <_TextFieldOption>[
  _TextFieldOption(
    #keyboardType,
    TextInputType.url,
    (f) => f.keyboardType,
    equals(TextInputType.url),
  ),
  _TextFieldOption(
    #textInputAction,
    TextInputAction.search,
    (f) => f.textInputAction,
  ),
  _TextFieldOption(
    #textCapitalization,
    TextCapitalization.words,
    (f) => f.textCapitalization,
  ),
  _TextFieldOption(#style, const TextStyle(fontSize: 21), (f) => f.style),
  _TextFieldOption(
    #strutStyle,
    const StrutStyle(height: 2),
    (f) => f.strutStyle,
  ),
  _TextFieldOption(#textAlign, TextAlign.end, (f) => f.textAlign),
  _TextFieldOption(
    #textAlignVertical,
    TextAlignVertical.center,
    (f) => f.textAlignVertical,
  ),
  _TextFieldOption(#textDirection, TextDirection.rtl, (f) => f.textDirection),
  _TextFieldOption(#showCursor, false, (f) => f.showCursor),
  _TextFieldOption(#autocorrect, false, (f) => f.autocorrect),
  _TextFieldOption(
    #smartDashesType,
    SmartDashesType.disabled,
    (f) => f.smartDashesType,
  ),
  _TextFieldOption(
    #smartQuotesType,
    SmartQuotesType.disabled,
    (f) => f.smartQuotesType,
  ),
  _TextFieldOption(#enableSuggestions, false, (f) => f.enableSuggestions),
  _TextFieldOption(#maxLength, 40, (f) => f.maxLength),
  _TextFieldOption(
    #maxLengthEnforcement,
    MaxLengthEnforcement.none,
    (f) => f.maxLengthEnforcement,
  ),
  _TextFieldOption(
    #onEditingComplete,
    _onEditingComplete,
    (f) => f.onEditingComplete,
  ),
  _TextFieldOption(#onSubmitted, _onSubmitted, (f) => f.onSubmitted),
  _TextFieldOption(
    #onAppPrivateCommand,
    _onAppPrivateCommand,
    (f) => f.onAppPrivateCommand,
  ),
  _TextFieldOption(#inputFormatters, <TextInputFormatter>[
    FilteringTextInputFormatter.deny('#'),
  ], (f) => f.inputFormatters),
  // true would stop the launcher tap that opens the search.
  _TextFieldOption(#ignorePointers, false, (f) => f.ignorePointers),
  _TextFieldOption(#cursorWidth, 3.0, (f) => f.cursorWidth),
  _TextFieldOption(#cursorHeight, 17.0, (f) => f.cursorHeight),
  _TextFieldOption(
    #cursorRadius,
    const Radius.circular(2),
    (f) => f.cursorRadius,
    equals(const Radius.circular(2)),
  ),
  _TextFieldOption(
    #cursorOpacityAnimates,
    false,
    (f) => f.cursorOpacityAnimates,
  ),
  _TextFieldOption(
    #cursorColor,
    const Color(0xFF123456),
    (f) => f.cursorColor,
    equals(const Color(0xFF123456)),
  ),
  _TextFieldOption(
    #cursorErrorColor,
    const Color(0xFF654321),
    (f) => f.cursorErrorColor,
    equals(const Color(0xFF654321)),
  ),
  _TextFieldOption(
    #selectionHeightStyle,
    ui.BoxHeightStyle.max,
    (f) => f.selectionHeightStyle,
  ),
  _TextFieldOption(
    #selectionWidthStyle,
    ui.BoxWidthStyle.max,
    (f) => f.selectionWidthStyle,
  ),
  _TextFieldOption(
    #keyboardAppearance,
    Brightness.dark,
    (f) => f.keyboardAppearance,
  ),
  _TextFieldOption(
    #scrollPadding,
    const EdgeInsets.all(7),
    (f) => f.scrollPadding,
    equals(const EdgeInsets.all(7)),
  ),
  _TextFieldOption(
    #dragStartBehavior,
    DragStartBehavior.down,
    (f) => f.dragStartBehavior,
  ),
  _TextFieldOption(
    #enableInteractiveSelection,
    false,
    (f) => f.enableInteractiveSelection,
  ),
  _TextFieldOption(#selectAllOnFocus, true, (f) => f.selectAllOnFocus),
  _TextFieldOption(
    #selectionControls,
    emptyTextSelectionControls,
    (f) => f.selectionControls,
  ),
  _TextFieldOption(#onTapAlwaysCalled, true, (f) => f.onTapAlwaysCalled),
  _TextFieldOption(
    #mouseCursor,
    SystemMouseCursors.help,
    (f) => f.mouseCursor,
    equals(SystemMouseCursors.help),
  ),
  _TextFieldOption(#buildCounter, _buildCounter, (f) => f.buildCounter),
  _TextFieldOption(
    #scrollPhysics,
    const BouncingScrollPhysics(),
    (f) => f.scrollPhysics,
  ),
  _TextFieldOption(#autofillHints, const <String>[
    AutofillHints.fullStreetAddress,
  ], (f) => f.autofillHints),
  _TextFieldOption(
    #contentInsertionConfiguration,
    ContentInsertionConfiguration(onContentInserted: (_) {}),
    (f) => f.contentInsertionConfiguration,
  ),
  _TextFieldOption(#clipBehavior, Clip.none, (f) => f.clipBehavior),
  _TextFieldOption(
    #stylusHandwritingEnabled,
    false,
    (f) => f.stylusHandwritingEnabled,
  ),
  _TextFieldOption(
    #enableIMEPersonalizedLearning,
    false,
    (f) => f.enableIMEPersonalizedLearning,
  ),
  _TextFieldOption(
    #enableInlinePrediction,
    true,
    (f) => f.enableInlinePrediction,
  ),
  _TextFieldOption(
    #spellCheckConfiguration,
    const SpellCheckConfiguration.disabled(),
    (f) => f.spellCheckConfiguration,
  ),
  _TextFieldOption(
    #magnifierConfiguration,
    TextMagnifierConfiguration.disabled,
    (f) => f.magnifierConfiguration,
  ),
  _TextFieldOption(#hintLocales, const <Locale>[
    Locale('fr'),
  ], (f) => f.hintLocales),
];

/// The widget for [surface], built with [options] and [extra] as named
/// arguments, so one list of options drives every surface.
Widget _build(
  _Surface surface,
  PlacesClient client,
  List<_TextFieldOption> options, [
  Map<Symbol, Object?> extra = const <Symbol, Object?>{},
]) {
  final arguments = <Symbol, Object?>{
    #client: client,
    if (surface != _Surface.form) #fieldMode: surface.fieldMode,
    for (final option in options) option.name: option.value,
    ...extra,
  };
  return Function.apply(
        surface == _Surface.form
            ? PlacesAutocompleteFormField.new
            : PlacesAutocompleteField.new,
        const <Object?>[],
        arguments,
      )
      as Widget;
}

/// A text field built from the widgets layer only, wired the way
/// [PlacesFieldData] asks.
Widget _plainField(PlacesFieldData field) => EditableText(
  key: const ValueKey<String>('plain-field'),
  controller: field.controller,
  focusNode: field.focusNode,
  onChanged: field.onChanged,
  readOnly: field.readOnly,
  autofocus: field.autofocus,
  style: const TextStyle(fontSize: 16),
  cursorColor: const Color(0xFF000000),
  backgroundCursorColor: const Color(0xFF808080),
);

/// Overrides one getter, as an app could in 0.7.x.
class _ExtendedStrings extends PlacesStrings {
  const _ExtendedStrings();

  @override
  String get searchHint => 'EXT';
}

/// Implements the interface: every string is 'IMPL'.
class _ImplementedStrings implements PlacesStrings {
  const _ImplementedStrings();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      invocation.memberName == #locale ||
          invocation.memberName == #distanceUnits
      ? null
      : 'IMPL';
}

void main() {
  testWidgets('renders custom strings and suggestion results', (tester) async {
    final client = PlacesClient.testing(
      apiKey: 'test',
      backend: _FakeBackend(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: client,
            strings: const PlacesStrings(searchHint: 'Search demo'),
          ),
        ),
      ),
    );

    expect(find.text('Search demo'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.text('Coffee Lab'), findsOneWidget);
    expect(find.text('Main Street'), findsWidgets);
  });

  testWidgets('sends the current Unicode cursor offset', (tester) async {
    final backend = _FakeBackend();
    final client = PlacesClient.testing(apiKey: 'test', backend: backend);
    final controller = PlacesAutocompleteController();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(client: client, controller: controller),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '😀 cafe');
    controller.textController.selection = const TextSelection.collapsed(
      offset: 2,
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(backend.lastAutocompleteRequest, isNotNull);
    expect(backend.lastAutocompleteRequest!.inputOffset, 1);
  });

  testWidgets('emits a unified selection with resolved place data', (
    tester,
  ) async {
    final backend = _FakeBackend();
    final client = PlacesClient.testing(apiKey: 'test', backend: backend);
    final controller = PlacesAutocompleteController();
    final sessionToken = controller.sessionToken;
    PlaceSelection? selection;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: client,
            controller: controller,
            fetchPlaceDetailsOnSelection: true,
            selectionFields: PlaceFieldPresets.rich,
            onSelection: (value) {
              selection = value;
            },
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Coffee Lab'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(selection, isNotNull);
    expect(selection!.suggestion.placeId, 'place-1');
    expect(selection!.sessionToken, sessionToken);
    expect(selection!.place, isNotNull);
    expect(selection!.place!.formattedAddress, 'Main Street');
    expect(find.byType(ListTile), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(const PlacesStrings().noResultsText), findsNothing);
    expect(find.text('Main Street'), findsNothing);
    expect(
      backend.endedSessions.map((token) => token.value),
      contains(sessionToken.value),
    );
    expect(controller.sessionToken.value, isNot(sessionToken.value));
  });

  testWidgets('can enrich the selection with time-zone data', (tester) async {
    final client = PlacesClient.testing(
      apiKey: 'test',
      backend: _FakeBackend(),
    );
    PlaceSelection? selection;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: client,
            fetchTimeZoneOnSelection: true,
            selectionFields: PlaceFieldPresets.minimal,
            onSelection: (value) {
              selection = value;
            },
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Coffee Lab'));
    await tester.pumpAndSettle();

    expect(selection, isNotNull);
    expect(selection!.place, isNotNull);
    expect(selection!.timeZone, isNotNull);
    expect(selection!.timeZone!.timeZoneId, 'America/New_York');
    expect(find.byType(ListTile), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('clear button clears the field and calls onClearField', (
    tester,
  ) async {
    final client = PlacesClient.testing(
      apiKey: 'test',
      backend: _FakeBackend(),
    );
    final controller = PlacesAutocompleteController(initialText: 'Coffee Lab');
    var didClear = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: client,
            controller: controller,
            onClearField: () {
              didClear = true;
            },
          ),
        ),
      ),
    );

    expect(controller.textController.text, 'Coffee Lab');

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();

    expect(controller.textController.text, isEmpty);
    expect(didClear, isTrue);
  });

  testWidgets('clear button is only visible while the field has text', (
    tester,
  ) async {
    final client = PlacesClient.testing(
      apiKey: 'test',
      backend: _FakeBackend(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlacesAutocompleteField(client: client)),
      ),
    );

    expect(find.byIcon(Icons.clear), findsNothing);

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump();

    expect(find.byIcon(Icons.clear), findsOneWidget);
  });

  testWidgets(
    'merges user decoration styling with package hint and clear button',
    (tester) async {
      final client = PlacesClient.testing(
        apiKey: 'test',
        backend: _FakeBackend(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlacesAutocompleteField(
              client: client,
              strings: const PlacesStrings(searchHint: 'Search demo'),
              decoration: const InputDecoration(
                labelText: 'Place',
                border: OutlineInputBorder(),
                floatingLabelBehavior: FloatingLabelBehavior.always,
                suffixIcon: Icon(Icons.favorite),
              ),
            ),
          ),
        ),
      );

      final textField = tester.widget<TextField>(find.byType(TextField));
      final decoration = textField.decoration!;

      expect(decoration.labelText, 'Place');
      expect(decoration.border, isA<OutlineInputBorder>());
      expect(decoration.floatingLabelBehavior, FloatingLabelBehavior.always);
      expect(decoration.hintText, 'Search demo');
      expect(decoration.suffixIcon, isNotNull);

      expect(find.byIcon(Icons.favorite), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'cof');
      await tester.pump();

      final updatedTextField = tester.widget<TextField>(find.byType(TextField));
      expect(updatedTextField.decoration!.suffix, isNotNull);
      expect(find.byIcon(Icons.clear), findsOneWidget);
      expect(find.byIcon(Icons.favorite), findsOneWidget);
    },
  );

  testWidgets(
    'switching from launcher mode back to inline works after opening overlay',
    (tester) async {
      final client = PlacesClient.testing(
        apiKey: 'test',
        backend: _FakeBackend(),
      );
      final controller = PlacesAutocompleteController();
      final navigatorKey = GlobalKey<NavigatorState>();
      var mode = PlacesAutocompleteFieldMode.fullscreen;

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: Column(
                  children: <Widget>[
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          mode = PlacesAutocompleteFieldMode.inline;
                        });
                      },
                      child: const Text('Switch'),
                    ),
                    PlacesAutocompleteField(
                      client: client,
                      controller: controller,
                      fieldMode: mode,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(find.byType(Scaffold), findsWidgets);

      navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Switch'));
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('Coffee Lab'), findsOneWidget);
    },
  );

  testWidgets('shows query suggestions when explicitly enabled', (
    tester,
  ) async {
    final client = PlacesClient.testing(
      apiKey: 'test',
      backend: _FakeBackend(),
    );
    QuerySuggestion? querySelection;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: client,
            includeQueryPredictions: true,
            onQuerySelection: (selection) {
              querySelection = selection;
            },
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.text('coffee near me'), findsOneWidget);

    await tester.tap(find.text('coffee near me'));
    await tester.pumpAndSettle();

    expect(querySelection, isNotNull);
    expect(querySelection!.displayText, 'coffee near me');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'coffee near me',
    );
  });

  testWidgets('Enter selects the highlighted suggestion', (tester) async {
    final backend = _FakeBackend();
    final client = PlacesClient.testing(apiKey: 'test', backend: backend);
    final controller = PlacesAutocompleteController();
    final sessionToken = controller.sessionToken;
    PlaceSelection? selection;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: client,
            controller: controller,
            onSelection: (value) {
              selection = value;
            },
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(selection, isNotNull);
    expect(selection!.placeId, 'place-1');
    expect(selection!.sessionToken, sessionToken);
    expect(
      backend.endedSessions.map((token) => token.value),
      contains(sessionToken.value),
    );
  });

  testWidgets('external session reset ends the prior backend session', (
    tester,
  ) async {
    final backend = _FakeBackend();
    final client = PlacesClient.testing(apiKey: 'test', backend: backend);
    final controller = PlacesAutocompleteController();
    final initialToken = controller.sessionToken;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(client: client, controller: controller),
        ),
      ),
    );

    controller.resetSession();
    await tester.pump();

    expect(
      backend.endedSessions.map((token) => token.value),
      contains(initialToken.value),
    );
  });

  testWidgets('disposal invalidates an in-flight details selection', (
    tester,
  ) async {
    final backend = _SlowDetailsBackend();
    final client = PlacesClient.testing(apiKey: 'test', backend: backend);
    final controller = PlacesAutocompleteController();
    final sessionToken = controller.sessionToken;
    var selectionCount = 0;
    var errorCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: client,
            controller: controller,
            fetchPlaceDetailsOnSelection: true,
            onSelection: (_) => selectionCount++,
            onError: (_) => errorCount++,
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coffee Lab'));
    await tester.pump();
    expect(backend.fetchPlaceCount, 1);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    backend.completer.complete(const PlaceData(id: 'place-1'));
    await tester.pump();

    expect(selectionCount, 0);
    expect(errorCount, 0);
    expect(
      backend.endedSessions.map((token) => token.value),
      contains(sessionToken.value),
    );
  });

  testWidgets('disposal invalidates an in-flight time-zone selection', (
    tester,
  ) async {
    final backend = _SlowTimeZoneBackend();
    final client = PlacesClient.testing(apiKey: 'test', backend: backend);
    var selectionCount = 0;
    var errorCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: client,
            fetchTimeZoneOnSelection: true,
            onSelection: (_) => selectionCount++,
            onError: (_) => errorCount++,
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coffee Lab'));
    await tester.pump();
    expect(backend.fetchTimeZoneCount, 1);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    backend.completer.complete(
      PlaceTimeZoneData(
        dstOffset: Duration.zero,
        rawOffset: Duration.zero,
        timeZoneId: 'UTC',
        timeZoneName: 'Coordinated Universal Time',
        timestamp: DateTime.utc(2026, 7, 19),
      ),
    );
    await tester.pump();

    expect(selectionCount, 0);
    expect(errorCount, 0);
  });

  testWidgets('replacing the client invalidates an in-flight selection', (
    tester,
  ) async {
    final firstBackend = _SlowDetailsBackend();
    final firstClient = PlacesClient.testing(
      apiKey: 'first',
      backend: firstBackend,
    );
    final secondClient = PlacesClient.testing(
      apiKey: 'second',
      backend: _FakeBackend(),
    );
    var selectionCount = 0;

    Widget buildField(PlacesClient client) {
      return MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            key: const ValueKey<String>('field'),
            client: client,
            fetchPlaceDetailsOnSelection: true,
            onSelection: (_) => selectionCount++,
          ),
        ),
      );
    }

    await tester.pumpWidget(buildField(firstClient));
    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coffee Lab'));
    await tester.pump();
    expect(firstBackend.fetchPlaceCount, 1);

    await tester.pumpWidget(buildField(secondClient));
    firstBackend.completer.complete(const PlaceData(id: 'place-1'));
    await tester.pump();

    expect(selectionCount, 0);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('replacing the client rejects stale autocomplete results', (
    tester,
  ) async {
    final firstBackend = _SlowAutocompleteBackend();
    final firstClient = PlacesClient.testing(
      apiKey: 'first',
      backend: firstBackend,
    );
    final secondClient = PlacesClient.testing(
      apiKey: 'second',
      backend: _FakeBackend(),
    );

    Widget buildField(PlacesClient client) {
      return MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            key: const ValueKey<String>('field'),
            client: client,
          ),
        ),
      );
    }

    await tester.pumpWidget(buildField(firstClient));
    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    expect(firstBackend.autocompleteCount, 1);

    await tester.pumpWidget(buildField(secondClient));
    firstBackend.completer.complete(<PlaceSuggestion>[
      const PlaceSuggestion(
        placeId: 'stale-place',
        placeResourceName: 'places/stale-place',
        fullText: StructuredText(text: 'Stale result'),
        primaryText: StructuredText(text: 'Stale result'),
        secondaryText: StructuredText(text: 'Old client'),
      ),
    ]);
    await tester.pump();

    expect(find.text('Stale result'), findsNothing);
  });

  testWidgets(
    'shows selection loading and prevents duplicate details requests',
    (tester) async {
      final backend = _SlowDetailsBackend();
      final client = PlacesClient.testing(apiKey: 'test', backend: backend);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlacesAutocompleteField(
              client: client,
              fetchPlaceDetailsOnSelection: true,
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Coffee Lab'));
      await tester.pump();
      await tester.tap(find.byType(TextField));
      await tester.pump();

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(backend.fetchPlaceCount, 1);

      backend.completer.complete(
        const PlaceData(
          id: 'place-1',
          displayName: LocalizedText(text: 'Coffee Lab'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LinearProgressIndicator), findsNothing);
    },
  );

  testWidgets('fullscreen overlay uses the root navigator by default', (
    tester,
  ) async {
    final client = PlacesClient.testing(
      apiKey: 'test',
      backend: _FakeBackend(),
    );
    final rootObserver = _RecordingNavigatorObserver();
    final nestedObserver = _RecordingNavigatorObserver();
    late BuildContext nestedContext;

    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: <NavigatorObserver>[rootObserver],
        home: Navigator(
          observers: <NavigatorObserver>[nestedObserver],
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (context) {
              nestedContext = context;
              return Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () {
                      unawaited(
                        PlacesAutocompleteOverlay.show(
                          nestedContext,
                          client: client,
                          mode: PlacesAutocompleteOverlayMode.fullscreen,
                        ),
                      );
                    },
                    child: const Text('Open overlay'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    final initialRootPushes = rootObserver.pushCount;
    final initialNestedPushes = nestedObserver.pushCount;

    await tester.tap(find.text('Open overlay'));
    await tester.pumpAndSettle();

    expect(rootObserver.pushCount, initialRootPushes + 1);
    expect(nestedObserver.pushCount, initialNestedPushes);
  });

  testWidgets(
    'dialog selection dismisses the dialog instead of popping the nested navigator',
    (tester) async {
      final client = PlacesClient.testing(
        apiKey: 'test',
        backend: _FakeBackend(),
      );
      final rootObserver = _RecordingNavigatorObserver();
      final nestedObserver = _RecordingNavigatorObserver();
      PlaceSelection? result;
      late BuildContext nestedContext;

      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: <NavigatorObserver>[rootObserver],
          home: Navigator(
            observers: <NavigatorObserver>[nestedObserver],
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (context) {
                nestedContext = context;
                return Scaffold(
                  body: Center(
                    child: FilledButton(
                      onPressed: () async {
                        result = await PlacesAutocompleteOverlay.show(
                          nestedContext,
                          client: client,
                          mode: PlacesAutocompleteOverlayMode.dialog,
                        );
                      },
                      child: const Text('Open dialog'),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

      final initialNestedPops = nestedObserver.popCount;

      await tester.tap(find.text('Open dialog'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Coffee Lab'));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.suggestion.placeId, 'place-1');
      expect(nestedObserver.popCount, initialNestedPops);
      expect(find.byType(Dialog), findsNothing);
    },
  );

  testWidgets('overlay show clamps maxSuggestions to the Google limit', (
    tester,
  ) async {
    final client = PlacesClient.testing(
      apiKey: 'test',
      backend: _FakeBackend(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () {
                unawaited(
                  PlacesAutocompleteOverlay.show(
                    context,
                    client: client,
                    mode: PlacesAutocompleteOverlayMode.dialog,
                    maxSuggestions: 7,
                  ),
                );
              },
              child: const Text('Open dialog'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.byType(ListTile), findsNWidgets(5));
    expect(find.text('Coffee Lab 6'), findsNothing);
  });

  testWidgets('form reset restores initial selection and calls onReset', (
    tester,
  ) async {
    final formKey = GlobalKey<FormState>();
    final controller = PlacesAutocompleteController();
    var resetCount = 0;
    final selection = PlaceSelection(
      suggestion: const PlaceSuggestion(
        placeId: 'initial-place',
        placeResourceName: 'places/initial-place',
        fullText: StructuredText(text: 'Initial Place'),
        primaryText: StructuredText(text: 'Initial Place'),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: formKey,
            child: PlacesAutocompleteFormField(
              client: PlacesClient.testing(
                apiKey: 'test',
                backend: _FakeBackend(),
              ),
              controller: controller,
              initialValue: selection,
              onReset: () => resetCount++,
            ),
          ),
        ),
      ),
    );
    // External controllers are synchronized after the current build so a
    // shared controller cannot notify another field while widgets mount.
    await tester.pump();

    expect(controller.textController.text, 'Initial Place');
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(controller.textController.text, isEmpty);

    formKey.currentState!.reset();
    await tester.pump();

    expect(controller.textController.text, 'Initial Place');
    expect(controller.selectedSelection, same(selection));
    expect(resetCount, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  group('FormState.reset()', () {
    final initial = PlaceSelection(
      suggestion: const PlaceSuggestion(
        placeId: 'initial-place',
        placeResourceName: 'places/initial-place',
        fullText: StructuredText(text: 'Initial Place'),
        primaryText: StructuredText(text: 'Initial Place'),
      ),
    );

    Future<GlobalKey<FormState>> pumpForm(
      WidgetTester tester,
      _FakeBackend backend, {
      PlacesAutocompleteFieldMode fieldMode =
          PlacesAutocompleteFieldMode.inline,
      PlaceSelection? initialValue,
      VoidCallback? onClearField,
    }) async {
      final formKey = GlobalKey<FormState>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              key: formKey,
              child: PlacesAutocompleteFormField(
                client: PlacesClient.testing(apiKey: 'test', backend: backend),
                fieldMode: fieldMode,
                initialValue: initialValue,
                onClearField: onClearField,
              ),
            ),
          ),
        ),
      );
      return formKey;
    }

    String text(WidgetTester tester) =>
        tester.widget<TextField>(find.byType(TextField)).controller!.text;

    PlaceSelection? value(WidgetTester tester) => tester
        .state<FormFieldState<PlaceSelection?>>(
          find.byType(PlacesAutocompleteFormField),
        )
        .value;

    for (final initialValue in <PlaceSelection?>[null, initial]) {
      final restored = initialValue?.displayText ?? '';

      // The reported case: typed, never picked, so the form value was null
      // before and after and nothing used to be restored.
      testWidgets('inline: typing without a pick, then reset, gives '
          '"$restored"', (tester) async {
        final backend = _SlowDetailsBackend();
        var cleared = 0;
        final formKey = await pumpForm(
          tester,
          backend,
          initialValue: initialValue,
          onClearField: () => cleared++,
        );
        await tester.enterText(find.byType(TextField), 'cof');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        expect(find.text('Coffee Lab'), findsOneWidget);
        final session = backend.lastAutocompleteRequest!.sessionToken;

        formKey.currentState!.reset();
        await tester.pumpAndSettle();

        expect(text(tester), restored);
        expect(value(tester), same(initialValue));
        expect(find.text('Coffee Lab'), findsNothing);
        expect(backend.endedSessions, contains(session));
        expect(backend.fetchPlaceCount, 0);
        // Typing over the initial value clears it once; the reset does not.
        expect(cleared, initialValue == null ? 0 : 1);
      });

      for (final mode in <PlacesAutocompleteFieldMode>[
        PlacesAutocompleteFieldMode.dialog,
        PlacesAutocompleteFieldMode.fullscreen,
      ]) {
        testWidgets('${mode.name}: a pick, then reset, gives "$restored"', (
          tester,
        ) async {
          var cleared = 0;
          final formKey = await pumpForm(
            tester,
            _FakeBackend(),
            fieldMode: mode,
            initialValue: initialValue,
            onClearField: () => cleared++,
          );
          await tester.tap(find.byType(TextField));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField).last, 'cof');
          await tester.pump(const Duration(milliseconds: 350));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Coffee Lab'));
          await tester.pumpAndSettle();
          expect(text(tester), 'Coffee Lab, Main Street');

          formKey.currentState!.reset();
          await tester.pumpAndSettle();

          expect(text(tester), restored);
          expect(value(tester), same(initialValue));
          expect(cleared, 0);
        });
      }
    }

    testWidgets('a reset cancels the pending search', (tester) async {
      final backend = _FakeBackend();
      final formKey = await pumpForm(tester, backend);
      await tester.enterText(find.byType(TextField), 'cof');
      await tester.pump(const Duration(milliseconds: 100));

      formKey.currentState!.reset();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(backend.lastAutocompleteRequest, isNull);
      expect(text(tester), isEmpty);
    });

    testWidgets('a reset abandons a loading pick', (tester) async {
      final backend = _SlowDetailsBackend();
      final formKey = await pumpForm(tester, backend);
      await tester.enterText(find.byType(TextField), 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Coffee Lab'));
      await tester.pump();
      expect(backend.fetchPlaceCount, 1);

      formKey.currentState!.reset();
      await tester.pump();
      backend.completer.complete(
        const PlaceData(id: 'place-1', formattedAddress: 'Main Street'),
      );
      await tester.pumpAndSettle();

      expect(text(tester), isEmpty);
      expect(value(tester), isNull);
    });
  });

  testWidgets(
    'switching a shared controller from field to form is build-safe',
    (tester) async {
      final controller = PlacesAutocompleteController(initialText: 'draft');
      final client = PlacesClient.testing(
        apiKey: 'test',
        backend: _FakeBackend(),
      );
      var showForm = false;

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: ListView(
                children: <Widget>[
                  TextButton(
                    onPressed: () => setState(() => showForm = true),
                    child: const Text('Show form'),
                  ),
                  if (!showForm) ...<Widget>[
                    const Text('Regular field'),
                    const SizedBox(height: 8),
                    PlacesAutocompleteField(
                      client: client,
                      controller: controller,
                    ),
                  ],
                  if (showForm) ...<Widget>[
                    const Text('Form field'),
                    PlacesAutocompleteFormField(
                      client: client,
                      controller: controller,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show form'));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byType(PlacesAutocompleteFormField), findsOneWidget);
      expect(controller.textController.text, isEmpty);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await client.close();
    },
  );

  testWidgets('form: typing after a pick keeps the text and clears the value', (
    tester,
  ) async {
    final client = PlacesClient.testing(
      apiKey: 'test',
      backend: _FakeBackend(),
    );
    final formKey = GlobalKey<FormState>();
    PlaceSelection? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: formKey,
            child: PlacesAutocompleteFormField(
              client: client,
              onSaved: (value) => saved = value,
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coffee Lab'));
    await tester.pumpAndSettle();
    final picked = tester
        .widget<TextField>(find.byType(TextField))
        .controller!
        .text;

    await tester.enterText(find.byType(TextField), '${picked}x');
    await tester.pump();
    await tester.pump();

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '${picked}x',
    );
    formKey.currentState!.save();
    expect(saved, isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('form exposes forceErrorText, errorBuilder, and enabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteFormField(
            client: PlacesClient.testing(
              apiKey: 'test',
              backend: _FakeBackend(),
            ),
            enabled: false,
            forceErrorText: 'required place',
            errorBuilder: (context, errorText) => Text('custom: $errorText'),
            restorationId: 'place-field',
          ),
        ),
      ),
    );

    expect(find.text('custom: required place'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
  });

  testWidgets('error state exposes a localized retry action', (tester) async {
    final backend = _RetryBackend();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: PlacesClient.testing(apiKey: 'test', backend: backend),
            strings: const PlacesStrings(retryText: 'Try again'),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'coffee');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(backend.attempts, 1);
    backend.failFirstAttempt();
    await tester.pump();
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(backend.attempts, 2);
    expect(find.text('Coffee Lab'), findsOneWidget);
  });

  testWidgets('dialog and Google attribution use localized semantics', (
    tester,
  ) async {
    final client = PlacesClient.testing(
      apiKey: 'test',
      backend: _FakeBackend(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => FilledButton(
            onPressed: () => PlacesAutocompleteOverlay.show(
              context,
              client: client,
              strings: const PlacesStrings(
                closeLabel: 'Dismiss places',
                poweredByGoogleLabel: 'Google attribution localized',
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Dismiss places'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'coffee');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('Google attribution localized'),
      findsOneWidget,
    );
  });

  group('field options reach every field mode', () {
    // Standing rule from the 0.6.1 audit: dialog and fullscreen used to
    // silently drop decoration, suggestionBuilder, showPoweredByGoogle,
    // onClearField, and enabled, because _openOverlay never forwarded them and
    // PlacesAutocompleteOverlay never declared them. Every option added to
    // PlacesAutocompleteField must be proven to reach all three modes.
    // In launcher modes the read-only launcher field stays mounted behind the
    // overlay, so assertions must be scoped to the overlay itself. Otherwise a
    // test would pass on the launcher's copy of the option and prove nothing.
    Finder scopeFor(PlacesAutocompleteFieldMode fieldMode) =>
        fieldMode == PlacesAutocompleteFieldMode.inline
        ? find.byType(PlacesAutocompleteField)
        : find.byType(PlacesAutocompleteOverlay);

    Finder within(PlacesAutocompleteFieldMode fieldMode, Finder matching) =>
        find.descendant(of: scopeFor(fieldMode), matching: matching);

    Future<void> openMode(
      WidgetTester tester,
      PlacesAutocompleteFieldMode fieldMode,
      Widget field,
    ) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: field)));
      if (fieldMode != PlacesAutocompleteFieldMode.inline) {
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
      }
    }

    Future<void> search(
      WidgetTester tester,
      PlacesAutocompleteFieldMode fieldMode,
    ) async {
      await tester.enterText(within(fieldMode, find.byType(TextField)), 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
    }

    for (final fieldMode in PlacesAutocompleteFieldMode.values) {
      testWidgets('${fieldMode.name} honours decoration', (tester) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );

        await openMode(
          tester,
          fieldMode,
          PlacesAutocompleteField(
            client: client,
            fieldMode: fieldMode,
            decoration: const InputDecoration(labelText: 'Delivery address'),
          ),
        );

        expect(
          within(fieldMode, find.text('Delivery address')),
          findsOneWidget,
        );
      });

      testWidgets('${fieldMode.name} honours showPoweredByGoogle: false', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );

        await openMode(
          tester,
          fieldMode,
          PlacesAutocompleteField(
            client: client,
            fieldMode: fieldMode,
            showPoweredByGoogle: false,
          ),
        );
        await search(tester, fieldMode);

        expect(within(fieldMode, find.text('Coffee Lab')), findsWidgets);
        expect(find.bySemanticsLabel('Google Maps'), findsNothing);
      });

      testWidgets('${fieldMode.name} honours suggestionBuilder', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );

        await openMode(
          tester,
          fieldMode,
          PlacesAutocompleteField(
            client: client,
            fieldMode: fieldMode,
            suggestionBuilder: (context, suggestion) =>
                Text('custom ${suggestion.placeId}'),
          ),
        );
        await search(tester, fieldMode);

        expect(within(fieldMode, find.text('custom place-1')), findsOneWidget);
      });

      testWidgets('${fieldMode.name} honours origin', (tester) async {
        // A metric region, so the default units are kilometres.
        tester.platformDispatcher.localeTestValue = const Locale('en', 'IL');
        addTearDown(tester.platformDispatcher.clearLocaleTestValue);
        final backend = _DistanceBackend();
        final client = PlacesClient.testing(apiKey: 'test', backend: backend);

        await openMode(
          tester,
          fieldMode,
          PlacesAutocompleteField(
            client: client,
            fieldMode: fieldMode,
            origin: const PlaceCoordinates(latitude: 40.7, longitude: -74.0),
            strings: const PlacesStrings(distanceUnitKilometers: 'kilometers'),
          ),
        );
        await search(tester, fieldMode);

        expect(backend.lastAutocompleteRequest?.origin?.latitude, 40.7);
        expect(
          within(fieldMode, find.text('1.2\u00a0kilometers')),
          findsOneWidget,
        );
      });

      testWidgets('${fieldMode.name} honours fieldBuilder', (tester) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        PlaceSelection? selection;

        await openMode(
          tester,
          fieldMode,
          PlacesAutocompleteField(
            client: client,
            fieldMode: fieldMode,
            onSelection: (value) => selection = value,
            fieldBuilder: (context, field) => TextField(
              key: const ValueKey<String>('custom-field'),
              controller: field.controller,
              focusNode: field.focusNode,
              onChanged: field.onChanged,
              onTap: field.onTap,
              readOnly: field.readOnly,
              decoration: InputDecoration(hintText: 'custom hint'),
            ),
          ),
        );
        await search(tester, fieldMode);

        expect(
          within(fieldMode, find.byKey(const ValueKey<String>('custom-field'))),
          findsOneWidget,
        );
        expect(within(fieldMode, find.text('custom hint')), findsOneWidget);
        await tester.tap(within(fieldMode, find.text('Coffee Lab')));
        await tester.pumpAndSettle();
        expect(selection?.placeId, 'place-1');
      });

      testWidgets('${fieldMode.name} honours suggestionItemBuilder', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        PlaceSelection? selection;

        await openMode(
          tester,
          fieldMode,
          PlacesAutocompleteField(
            client: client,
            fieldMode: fieldMode,
            onSelection: (value) => selection = value,
            suggestionItemBuilder: (context, item) => GestureDetector(
              onTap: item.onSelected,
              child: Text(
                'row ${(item.suggestion as PlaceSuggestion).placeId} '
                '${item.highlighted}',
              ),
            ),
          ),
        );
        await search(tester, fieldMode);

        expect(
          within(fieldMode, find.text('row place-1 true')),
          findsOneWidget,
        );
        expect(
          within(fieldMode, find.text('row place-2 false')),
          findsOneWidget,
        );
        await tester.tap(within(fieldMode, find.text('row place-2 false')));
        await tester.pumpAndSettle();
        expect(selection?.placeId, 'place-2');
      });

      testWidgets("${fieldMode.name} honours a Theme's listTileTheme", (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );

        await openMode(
          tester,
          fieldMode,
          Builder(
            builder: (context) => Theme(
              data: Theme.of(context).copyWith(
                listTileTheme: const ListTileThemeData(
                  titleTextStyle: TextStyle(fontSize: 31),
                ),
              ),
              child: PlacesAutocompleteField(
                client: client,
                fieldMode: fieldMode,
              ),
            ),
          ),
        );
        await search(tester, fieldMode);

        final title = tester.widget<RichText>(
          within(fieldMode, find.text('Coffee Lab', findRichText: true)),
        );
        expect(title.text.style?.fontSize, 31);
      });

      testWidgets('${fieldMode.name} honours suggestionsViewBuilder', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );

        await openMode(
          tester,
          fieldMode,
          PlacesAutocompleteField(
            client: client,
            fieldMode: fieldMode,
            suggestionsViewBuilder: (context, view) => ListView(
              shrinkWrap: true,
              children: <Widget>[
                Text('view ${view.status.name} ${view.suggestions.length}'),
                ...view.items,
              ],
            ),
          ),
        );
        await search(tester, fieldMode);

        expect(within(fieldMode, find.text('view results 5')), findsOneWidget);
        expect(within(fieldMode, find.text('Coffee Lab')), findsOneWidget);
      });
    }
  });

  group('localization reaches every field mode', () {
    Finder scopeFor(PlacesAutocompleteFieldMode fieldMode) =>
        fieldMode == PlacesAutocompleteFieldMode.inline
        ? find.byType(PlacesAutocompleteField)
        : find.byType(PlacesAutocompleteOverlay);

    Finder within(PlacesAutocompleteFieldMode fieldMode, Finder matching) =>
        find.descendant(of: scopeFor(fieldMode), matching: matching);

    // An app localized as flutter_localizations does it, on [locale].
    Future<void> openMode(
      WidgetTester tester,
      PlacesAutocompleteFieldMode fieldMode,
      Widget field, {
      Locale locale = const Locale('he'),
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: const <Locale>[
            Locale('en'),
            Locale('he'),
            Locale('ar'),
            Locale('de'),
          ],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(body: field),
        ),
      );
      if (fieldMode != PlacesAutocompleteFieldMode.inline) {
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
      }
    }

    Future<void> search(
      WidgetTester tester,
      PlacesAutocompleteFieldMode fieldMode,
    ) async {
      await tester.enterText(within(fieldMode, find.byType(TextField)), 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
    }

    PlacesClient client([PlacesBackend? backend]) => PlacesClient.testing(
      apiKey: 'test',
      backend: backend ?? _FakeBackend(),
    );

    for (final fieldMode in PlacesAutocompleteFieldMode.values) {
      final mode = fieldMode.name;

      // flutter_test's device is en_US, a miles region; IL is metric.
      for (final (country, meters, strings, text)
          in <(String, int, PlacesStrings, String)>[
            ('US', 1234, const PlacesStrings(), '0.8\u00a0mi'),
            ('IL', 1234, const PlacesStrings(), '1.2\u00a0km'),
            (
              'US',
              1234,
              const PlacesStrings(distanceUnits: PlacesDistanceUnits.metric),
              '1.2\u00a0km',
            ),
            (
              'IL',
              1234,
              const PlacesStrings(distanceUnits: PlacesDistanceUnits.imperial),
              '0.8\u00a0mi',
            ),
            (
              'US',
              1234,
              const PlacesStrings(distanceUnitMiles: 'miles'),
              '0.8\u00a0miles',
            ),
            // 100 m is 328 ft, shown to the nearest 10.
            (
              'US',
              100,
              const PlacesStrings(distanceUnitFeet: 'feet'),
              '330\u00a0feet',
            ),
          ]) {
        testWidgets('$mode: $text in $country', (tester) async {
          tester.platformDispatcher.localeTestValue = Locale('en', country);
          addTearDown(tester.platformDispatcher.clearLocaleTestValue);
          await openMode(
            tester,
            fieldMode,
            PlacesAutocompleteField(
              client: client(_DistanceBackend(meters)),
              fieldMode: fieldMode,
              origin: const PlaceCoordinates(latitude: 40.7, longitude: -74.0),
              strings: strings,
            ),
            locale: const Locale('en'),
          );
          await search(tester, fieldMode);
          expect(within(fieldMode, find.text(text)), findsOne);
        });
      }

      for (final (country, origin, placeText) in <(String, bool, String?)>[
        ('IL', true, '1.2 km'),
        ('US', true, '0.8 mi'),
        ('US', false, null),
      ]) {
        testWidgets(
          '$mode: suggestionItemBuilder gets distanceText $placeText in $country',
          (tester) async {
            tester.platformDispatcher.localeTestValue = Locale('en', country);
            addTearDown(tester.platformDispatcher.clearLocaleTestValue);
            final place = <String?>[];
            final query = <String?>[];
            await openMode(
              tester,
              fieldMode,
              PlacesAutocompleteField(
                client: client(_DistanceBackend()),
                fieldMode: fieldMode,
                includeQueryPredictions: true,
                origin: origin
                    ? const PlaceCoordinates(latitude: 40.7, longitude: -74.0)
                    : null,
                suggestionItemBuilder: (context, item) {
                  (item.suggestion is PlaceSuggestion ? place : query).add(
                    item.distanceText,
                  );
                  return const SizedBox(height: 10);
                },
              ),
              locale: const Locale('en'),
            );
            await search(tester, fieldMode);

            expect(place, isNotEmpty);
            expect(place.toSet(), <String?>{placeText});
            expect(query, isNotEmpty);
            expect(query.toSet(), <String?>{null});
          },
        );
      }

      testWidgets('$mode: distance in the app language', (tester) async {
        tester.platformDispatcher.localeTestValue = const Locale('de', 'DE');
        addTearDown(tester.platformDispatcher.clearLocaleTestValue);
        await openMode(
          tester,
          fieldMode,
          PlacesAutocompleteField(
            client: client(_DistanceBackend()),
            fieldMode: fieldMode,
            origin: const PlaceCoordinates(latitude: 40.7, longitude: -74.0),
          ),
          locale: const Locale('de'),
        );
        await search(tester, fieldMode);
        expect(within(fieldMode, find.text('1,2 km')), findsOne);
      });

      testWidgets('$mode: builders get the resolved strings', (tester) async {
        final received = <String, PlacesStrings>{};
        await openMode(
          tester,
          fieldMode,
          PlacesAutocompleteField(
            client: client(),
            fieldMode: fieldMode,
            strings: const PlacesStrings(retryText: 'custom retry'),
            fieldBuilder: (context, field) {
              received['field'] = field.strings;
              return TextField(
                controller: field.controller,
                focusNode: field.focusNode,
                onChanged: field.onChanged,
                onTap: field.onTap,
                readOnly: field.readOnly,
              );
            },
            suggestionItemBuilder: (context, item) {
              received['item'] = item.strings;
              return const SizedBox(height: 10);
            },
            suggestionsViewBuilder: (context, view) {
              received['view'] = view.strings;
              return view.defaultView;
            },
          ),
        );
        await search(tester, fieldMode);

        expect(
          received.keys,
          unorderedEquals(<String>['field', 'item', 'view']),
        );
        for (final MapEntry(key: builder, value: strings) in received.entries) {
          expect(
            strings.noResultsText,
            'לא נמצאו מקומות תואמים.',
            reason: builder,
          );
          expect(strings.retryText, 'custom retry', reason: builder);
          expect(strings.locale, const Locale('he'), reason: builder);
          expect(strings.distanceUnits, isNotNull, reason: builder);
        }
      });
    }

    for (final (kind, strings, text) in <(String, PlacesStrings, String)>[
      ('a subclass', const _ExtendedStrings(), 'EXT'),
      ('an implementation', const _ImplementedStrings(), 'IMPL'),
    ]) {
      testWidgets('$kind of PlacesStrings is shown as-is', (tester) async {
        await openMode(
          tester,
          PlacesAutocompleteFieldMode.inline,
          PlacesAutocompleteField(client: client(), strings: strings),
        );
        expect(tester.takeException(), isNull);
        expect(
          tester.widget<TextField>(find.byType(TextField)).decoration?.hintText,
          text,
        );
      });
    }
  });

  testWidgets('no origin means no distance is requested or rendered', (
    tester,
  ) async {
    final backend = _DistanceBackend();
    final client = PlacesClient.testing(apiKey: 'test', backend: backend);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlacesAutocompleteField(client: client)),
      ),
    );

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(backend.lastAutocompleteRequest?.origin, isNull);
    expect(find.textContaining('1234'), findsNothing);
    // A distance is always a number joined to its unit by a no-break space.
    expect(find.textContaining(RegExp('\\d[\u00a0\u202f]')), findsNothing);
  });

  group('dialog and fullscreen layouts', () {
    // A short phone screen with the keyboard up: the old fullscreen layout
    // overflowed here, and both modes scrolled the field away with the list.
    const screen = Size(400, 640);
    const keyboard = 300.0;

    Future<Finder> openAndSearch(
      WidgetTester tester,
      PlacesAutocompleteOverlayMode mode, {
      String? title,
      InputDecoration? decoration,
      ThemeData? theme,
      Size size = screen,
      double keyboardHeight = keyboard,
      ValueChanged<PlaceSelection?>? onResult,
      TextDirection? direction,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboardHeight);
      addTearDown(tester.view.reset);
      final client = PlacesClient.testing(
        apiKey: 'test',
        backend: _FakeBackend(),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          builder: direction == null
              ? null
              : (context, child) =>
                    Directionality(textDirection: direction, child: child!),
          home: Builder(
            builder: (context) => FilledButton(
              onPressed: () async {
                final result = await PlacesAutocompleteOverlay.show(
                  context,
                  client: client,
                  mode: mode,
                  title: title,
                  decoration: decoration,
                );
                onResult?.call(result);
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final field = find.descendant(
        of: find.byType(PlacesAutocompleteOverlay),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      return field;
    }

    for (final mode in PlacesAutocompleteOverlayMode.values) {
      testWidgets('${mode.name}: the field stays put while results scroll', (
        tester,
      ) async {
        final field = await openAndSearch(tester, mode);
        final fieldRect = tester.getRect(field);
        final results = tester.state<ScrollableState>(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        );

        // Google's attribution is visible beside the results, above the
        // keyboard, before and after scrolling — never scrolled away.
        void expectAttributionVisible() => expect(
          tester.getRect(find.bySemanticsLabel('Google Maps')).bottom,
          lessThanOrEqualTo(screen.height - keyboard),
        );
        expectAttributionVisible();

        await tester.drag(find.byType(ListView), const Offset(0, -200));
        await tester.pumpAndSettle();

        expect(results.position.pixels, greaterThan(0));
        expect(tester.getRect(field), fieldRect);
        expectAttributionVisible();
      });

      testWidgets('${mode.name}: result rows run edge to edge', (tester) async {
        await openAndSearch(tester, mode);
        final row = find.ancestor(
          of: find.text('Coffee Lab'),
          matching: find.byType(ListTile),
        );
        final overlay = tester.getRect(find.byType(PlacesAutocompleteOverlay));

        expect(tester.getRect(row).left, overlay.left);
        expect(tester.getRect(row).right, overlay.right);
      });
    }

    testWidgets('fullscreen puts the field in the top bar, with one dismiss '
        'control', (tester) async {
      final field = await openAndSearch(
        tester,
        PlacesAutocompleteOverlayMode.fullscreen,
      );

      final back = tester.getRect(find.byTooltip('Close'));
      final fieldRect = tester.getRect(field);
      expect(fieldRect.top, lessThan(kToolbarHeight));
      expect(back.center.dy, moreOrLessEquals(fieldRect.center.dy, epsilon: 1));
      expect(back.right, lessThanOrEqualTo(fieldRect.left));
      expect(
        tester.getRect(find.text('Coffee Lab')).top,
        greaterThan(fieldRect.bottom),
      );
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(find.byType(BackButtonIcon), findsOneWidget);
      // Borderless in the bar unless the decoration sets a border.
      expect(
        tester.widget<TextField>(field).decoration!.border,
        InputBorder.none,
      );

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(PlacesAutocompleteOverlay), findsNothing);
    });

    for (final direction in TextDirection.values) {
      testWidgets('fullscreen field ends 16 from the screen edge, $direction', (
        tester,
      ) async {
        final field = await openAndSearch(
          tester,
          PlacesAutocompleteOverlayMode.fullscreen,
          direction: direction,
        );

        final rect = tester.getRect(field);
        expect(
          direction == TextDirection.ltr
              ? screen.width - rect.right
              : rect.left,
          16,
        );
      });
    }

    testWidgets('fullscreen bar ignores a coloured appBarTheme', (
      tester,
    ) async {
      // The field's text is onSurface; on an app's brand-coloured bar it
      // would be unreadable.
      final theme = ThemeData(
        appBarTheme: const AppBarThemeData(
          backgroundColor: Color(0xFF3F51B5),
          foregroundColor: Color(0xFFFFFFFF),
        ),
      );
      final field = await openAndSearch(
        tester,
        PlacesAutocompleteOverlayMode.fullscreen,
        theme: theme,
      );

      final bar = tester.widget<Material>(
        find.ancestor(of: field, matching: find.byType(Material)).first,
      );
      expect(bar.color, theme.colorScheme.surface);
    });

    testWidgets('fullscreen bar fits a labelled field and its error line', (
      tester,
    ) async {
      final field = await openAndSearch(
        tester,
        PlacesAutocompleteOverlayMode.fullscreen,
        decoration: const InputDecoration(
          labelText: 'Address',
          errorText: 'Pick a place',
          border: OutlineInputBorder(),
        ),
      );

      final bar = tester.getRect(
        find.ancestor(of: field, matching: find.byType(Material)).first,
      );
      for (final text in <String>['Address', 'Pick a place']) {
        final rect = tester.getRect(find.text(text));
        expect(rect.top, greaterThanOrEqualTo(bar.top), reason: text);
        expect(rect.bottom, lessThanOrEqualTo(bar.bottom), reason: text);
      }
      expect(
        tester.getRect(find.text('Coffee Lab')).top,
        greaterThan(bar.bottom),
      );
      // A decoration that sets a border keeps it.
      expect(
        tester.widget<TextField>(field).decoration!.border,
        isA<OutlineInputBorder>(),
      );
    });

    testWidgets('Enter on the back button goes back; it does not select', (
      tester,
    ) async {
      PlaceSelection? result;
      var returned = false;
      await openAndSearch(
        tester,
        PlacesAutocompleteOverlayMode.fullscreen,
        onResult: (value) {
          result = value;
          returned = true;
        },
      );
      // Back from the field: the back button comes before it. Leaving the
      // field closes the results, so Enter reaches the button.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(returned, isTrue);
      expect(result, isNull);
    });

    testWidgets('a dialog too short to pin its field scrolls as a whole', (
      tester,
    ) async {
      // A phone in landscape with the keyboard up.
      final field = await openAndSearch(
        tester,
        PlacesAutocompleteOverlayMode.dialog,
        size: const Size(640, 360),
        keyboardHeight: 200,
      );

      expect(tester.takeException(), isNull);
      expect(tester.getRect(field).top, greaterThanOrEqualTo(0));
    });

    testWidgets('dialog draws the title', (tester) async {
      await openAndSearch(
        tester,
        PlacesAutocompleteOverlayMode.dialog,
        title: 'Find a place',
      );
      expect(find.text('Find a place'), findsOneWidget);
    });

    testWidgets('fullscreen names the screen with the title instead', (
      tester,
    ) async {
      await openAndSearch(
        tester,
        PlacesAutocompleteOverlayMode.fullscreen,
        title: 'Find a place',
      );
      expect(find.text('Find a place'), findsNothing);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Find a place')),
        isSemantics(label: 'Find a place', namesRoute: true),
      );
    });
  });

  group('inline suggestions float, anchored to the field', () {
    const screen = Size(400, 640);
    const keyboard = 300.0;

    PlacesClient fakeClient() =>
        PlacesClient.testing(apiKey: 'test', backend: _FakeBackend());

    Future<void> search(WidgetTester tester) async {
      await tester.enterText(find.byType(TextField), 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    void useKeyboard(WidgetTester tester) {
      tester.view.physicalSize = screen;
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
      addTearDown(tester.view.reset);
    }

    Rect attributionRect(WidgetTester tester) =>
        tester.getRect(find.bySemanticsLabel('Google Maps'));

    testWidgets('they cover the content below instead of pushing it down', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                PlacesAutocompleteField(client: fakeClient()),
                const Text('Below the field'),
              ],
            ),
          ),
        ),
      );
      final below = tester.getTopLeft(find.text('Below the field'));
      await search(tester);

      expect(tester.getTopLeft(find.text('Below the field')), below);
      final results = tester.getRect(find.byType(ListView));
      expect(
        results.top,
        greaterThan(tester.getRect(find.byType(TextField)).bottom),
      );
      expect(
        results.overlaps(tester.getRect(find.text('Below the field'))),
        isTrue,
        reason: 'drawn over the content below',
      );
    });

    testWidgets('they stay above the keyboard, and only they scroll', (
      tester,
    ) async {
      useKeyboard(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlacesAutocompleteField(client: fakeClient())),
        ),
      );
      await search(tester);
      expect(attributionRect(tester).bottom, lessThanOrEqualTo(340));
      final results = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );

      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();

      expect(results.position.pixels, greaterThan(0));
      expect(attributionRect(tester).bottom, lessThanOrEqualTo(340));
    });

    testWidgets('they still show after the field visits a launcher mode', (
      tester,
    ) async {
      // A portal that unmounts loses its shown state for good, so the field
      // keeps one mounted in every mode.
      var mode = PlacesAutocompleteFieldMode.inline;
      late StateSetter setMode;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                setMode = setState;
                return PlacesAutocompleteField(
                  client: fakeClient(),
                  fieldMode: mode,
                );
              },
            ),
          ),
        ),
      );
      setMode(() => mode = PlacesAutocompleteFieldMode.dialog);
      await tester.pump();
      setMode(() => mode = PlacesAutocompleteFieldMode.inline);
      await tester.pump();

      await search(tester);
      expect(find.text('Coffee Lab'), findsOneWidget);
    });

    testWidgets("scrolling them is not scrolling the page", (tester) async {
      useKeyboard(tester);
      var pageNotifications = 0;
      late BuildContext pageContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(title: const Text('Page')),
            body: NotificationListener<ScrollNotification>(
              onNotification: (_) {
                pageNotifications++;
                return false;
              },
              child: Builder(
                builder: (context) {
                  pageContext = context;
                  return Column(
                    children: <Widget>[
                      PlacesAutocompleteField(client: fakeClient()),
                      Expanded(
                        child: ListView(
                          children: const <Widget>[Text('Page content')],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
      await search(tester);
      pageNotifications = 0;

      await tester.drag(
        find.descendant(
          of: find.byType(PlacesAutocompleteField),
          matching: find.byType(ListView),
        ),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();

      expect(pageNotifications, 0);
      // The page's own list is the only one on its PrimaryScrollController.
      expect(PrimaryScrollController.of(pageContext).positions, hasLength(1));
    });

    testWidgets('they open above a field the keyboard leaves no room under', (
      tester,
    ) async {
      useKeyboard(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: PlacesAutocompleteField(client: fakeClient()),
            ),
          ),
        ),
      );
      await search(tester);

      final fieldRect = tester.getRect(find.byType(TextField));
      expect(fieldRect.bottom, lessThanOrEqualTo(screen.height - keyboard));
      expect(attributionRect(tester).bottom, lessThanOrEqualTo(fieldRect.top));
      expect(
        tester.getRect(find.byType(ListView)).top,
        greaterThanOrEqualTo(0),
      );
    });
  });

  testWidgets('Escape closes the suggestion list', (tester) async {
    final client = PlacesClient.testing(
      apiKey: 'test',
      backend: _FakeBackend(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlacesAutocompleteField(client: client)),
      ),
    );

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Coffee Lab'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text('Coffee Lab'), findsNothing);
  });

  testWidgets('retry actually retries, including when it takes focus', (
    tester,
  ) async {
    // On web the retry TextButton takes focus from the field. That used to
    // trip the focus listener into treating the tap as session abandonment:
    // the search UI closed and no second request was ever issued, so Retry
    // silently did nothing in a browser. This test fails on the Chrome lane
    // without the pointer guard around the whole search surface.
    final backend = _RetryBackend();
    final client = PlacesClient.testing(apiKey: 'test', backend: backend);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlacesAutocompleteField(client: client)),
      ),
    );

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    backend.failFirstAttempt();
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(backend.attempts, 1);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(backend.attempts, 2);
    expect(find.text('Coffee Lab'), findsOneWidget);
  });

  testWidgets('retry issues exactly one more request', (tester) async {
    // _retrySearch now cancels any pending debounce before searching. Typing
    // clears the error and hides the Retry button, so that guard is defensive
    // rather than a user-reachable double-billing path; what is reachable, and
    // what this pins, is that a retry never bills more than one extra call.
    final backend = _RetryBackend();
    final client = PlacesClient.testing(apiKey: 'test', backend: backend);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlacesAutocompleteField(client: client)),
      ),
    );

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    backend.failFirstAttempt();
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(backend.attempts, 1);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(backend.attempts, 2);

    // Nothing left pending may fire a third, billed request.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(backend.attempts, 2);
    expect(find.text('Coffee Lab'), findsOneWidget);
  });

  testWidgets('the field keeps focus and decoration while a selection loads', (
    tester,
  ) async {
    final backend = _SlowDetailsBackend();
    final client = PlacesClient.testing(apiKey: 'test', backend: backend);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesAutocompleteField(
            client: client,
            fetchPlaceDetailsOnSelection: true,
            decoration: const InputDecoration(labelText: 'Pickup address'),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coffee Lab'));
    await tester.pump();

    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    // Previously enabled: false here, which dropped focus and flickered the
    // decoration into its disabled colours mid-selection.
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
    expect(find.text('Pickup address'), findsOneWidget);

    backend.completer.complete(const PlaceData(id: 'place-1'));
    await tester.pumpAndSettle();
  });

  group('builders', () {
    PlacesClient clientFor(PlacesBackend backend) =>
        PlacesClient.testing(apiKey: 'test', backend: backend);

    Widget app(Widget field) => MaterialApp(home: Scaffold(body: field));

    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
    }

    testWidgets('the view sees loading, then results — never an empty '
        'result before the first request', (tester) async {
      final statuses = <PlacesSuggestionsStatus>[];
      await tester.pumpWidget(
        app(
          PlacesAutocompleteField(
            client: clientFor(_FakeBackend()),
            suggestionsViewBuilder: (context, view) {
              statuses.add(view.status);
              return view.defaultView;
            },
          ),
        ),
      );

      await type(tester, 'cof');
      // Inside the debounce: no request has been sent yet.
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Loading places…'), findsOneWidget);
      expect(find.text('No matching places found.'), findsNothing);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(statuses.toSet(), <PlacesSuggestionsStatus>{
        PlacesSuggestionsStatus.loading,
        PlacesSuggestionsStatus.results,
      });
      expect(statuses.last, PlacesSuggestionsStatus.results);
    });

    testWidgets('the view sees empty once a search finds nothing', (
      tester,
    ) async {
      PlacesSuggestionsViewData? last;
      await tester.pumpWidget(
        app(
          PlacesAutocompleteField(
            client: clientFor(_EmptyBackend()),
            suggestionsViewBuilder: (context, view) {
              last = view;
              return view.defaultView;
            },
          ),
        ),
      );

      await type(tester, 'zzz');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(last?.status, PlacesSuggestionsStatus.empty);
      expect(last?.items, isEmpty);
      expect(find.text('No matching places found.'), findsOneWidget);
    });

    testWidgets('the view gets the typed error and a working retry', (
      tester,
    ) async {
      final backend = _RetryBackend();
      PlacesSuggestionsViewData? last;
      await tester.pumpWidget(
        app(
          PlacesAutocompleteField(
            client: clientFor(backend),
            suggestionsViewBuilder: (context, view) {
              last = view;
              if (view.status != PlacesSuggestionsStatus.error) {
                return view.defaultView;
              }
              return GestureDetector(
                onTap: view.onRetry,
                child: Text('failed: ${view.error?.kind.name}'),
              );
            },
          ),
        ),
      );

      await type(tester, 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      backend.failFirstAttempt();
      await tester.pumpAndSettle();

      expect(last?.error?.kind, PlacesErrorKind.network);
      expect(last?.error?.retryable, isTrue);
      expect(find.text('failed: network'), findsOneWidget);

      await tester.tap(find.text('failed: network'));
      await tester.pumpAndSettle();

      expect(backend.attempts, 2);
      expect(last?.status, PlacesSuggestionsStatus.results);
      expect(find.text('Coffee Lab'), findsOneWidget);
    });

    testWidgets('the attribution is handed to the view, or null when off', (
      tester,
    ) async {
      final attributions = <bool, Widget?>{};
      for (final show in <bool>[true, false]) {
        await tester.pumpWidget(
          app(
            PlacesAutocompleteField(
              key: ValueKey<bool>(show),
              client: clientFor(_FakeBackend()),
              showPoweredByGoogle: show,
              suggestionsViewBuilder: (context, view) {
                attributions[show] = view.attribution;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[?view.attribution],
                );
              },
            ),
          ),
        );
        await type(tester, 'cof');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
      }

      expect(attributions[true], isNotNull);
      expect(attributions[false], isNull);
    });

    testWidgets('the keyboard highlight paints the focus colour and leaves '
        'the text alone', (tester) async {
      await tester.pumpWidget(
        app(PlacesAutocompleteField(client: clientFor(_FakeBackend()))),
      );
      await type(tester, 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
      final focusColor = Theme.of(
        tester.element(find.byType(ListTile).first),
      ).focusColor;
      expect(tiles.first.tileColor, focusColor);
      expect(tiles.first.selected, isFalse);
      expect(tiles[1].tileColor, isNull);
      // Previously `selected: true`, which tinted the highlighted subtitle
      // with the primary colour.
      final subtitle = tester.widget<RichText>(
        find
            .descendant(
              of: find.byType(ListTile).first,
              matching: find.byType(RichText),
            )
            .at(1),
      );
      final primary = Theme.of(
        tester.element(find.byType(ListTile).first),
      ).colorScheme.primary;
      expect(subtitle.text.style?.color, isNot(primary));
    });

    testWidgets('arrow keys keep the highlighted row in view', (tester) async {
      tester.view.physicalSize = const Size(400, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: 420);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app(PlacesAutocompleteField(client: clientFor(_FakeBackend()))),
      );
      await type(tester, 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      final list = tester.getRect(find.byType(ListView));
      expect(
        tester.getRect(find.text('Coffee Lab 5', skipOffstage: false)).top,
        greaterThan(list.bottom),
        reason: 'the last row starts out of view',
      );

      for (var i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
      }

      final last = tester.getRect(find.text('Coffee Lab 5'));
      expect(last.top, greaterThanOrEqualTo(list.top));
      expect(last.bottom, lessThanOrEqualTo(list.bottom));
    });

    testWidgets('a ListTileTheme styles matched text too', (tester) async {
      await tester.pumpWidget(
        app(
          ListTileTheme(
            data: const ListTileThemeData(
              titleTextStyle: TextStyle(fontSize: 31),
            ),
            child: PlacesAutocompleteField(
              client: clientFor(_FakeBackend()),
              includeQueryPredictions: true,
            ),
          ),
        ),
      );
      await type(tester, 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      // The query suggestion has a match, so it renders as rich text.
      final query = tester.widget<RichText>(
        find.text('coffee near me', findRichText: true),
      );
      // Each run of text, matched or not, ends up at the theme's size.
      final sizes = <double?>[];
      void visit(InlineSpan span, TextStyle? inherited) {
        final style = inherited?.merge(span.style) ?? span.style;
        if (span is TextSpan && span.text != null) {
          sizes.add(style?.fontSize);
        }
        if (span is TextSpan) {
          for (final child in span.children ?? const <InlineSpan>[]) {
            visit(child, style);
          }
        }
      }

      visit(query.text, null);
      expect(sizes, hasLength(2));
      expect(sizes, everyElement(31));
    });

    testWidgets('a custom field shows selection loading; the package draws '
        'no progress bar', (tester) async {
      final backend = _SlowDetailsBackend();
      final loading = <bool>[];
      await tester.pumpWidget(
        app(
          PlacesAutocompleteField(
            client: clientFor(backend),
            fieldBuilder: (context, field) {
              loading.add(field.selectionLoading);
              return TextField(
                controller: field.controller,
                focusNode: field.focusNode,
                onChanged: field.onChanged,
                readOnly: field.readOnly,
              );
            },
          ),
        ),
      );
      await type(tester, 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Coffee Lab'));
      await tester.pump();

      expect(loading.last, isTrue);
      expect(find.byType(LinearProgressIndicator), findsNothing);

      backend.completer.complete(const PlaceData(id: 'place-1'));
      await tester.pumpAndSettle();
      expect(loading.last, isFalse);
    });

    testWidgets('a custom field gets onClear only while there is text', (
      tester,
    ) async {
      PlacesFieldData? last;
      var cleared = 0;
      await tester.pumpWidget(
        app(
          PlacesAutocompleteField(
            client: clientFor(_FakeBackend()),
            onClearField: () => cleared++,
            fieldBuilder: (context, field) {
              last = field;
              return TextField(
                controller: field.controller,
                focusNode: field.focusNode,
                onChanged: field.onChanged,
              );
            },
          ),
        ),
      );
      expect(last?.onClear, isNull);
      expect(last?.onTap, isNull);

      await type(tester, 'cof');
      expect(last?.onClear, isNotNull);
      last!.onClear!();
      await tester.pumpAndSettle();

      expect(cleared, 1);
      expect(last?.controller.text, isEmpty);
      expect(last?.onClear, isNull);
    });

    testWidgets('the form field hands its validation error to a custom field', (
      tester,
    ) async {
      final formKey = GlobalKey<FormState>();
      PlacesFieldData? last;
      await tester.pumpWidget(
        app(
          Form(
            key: formKey,
            child: PlacesAutocompleteFormField(
              client: clientFor(_FakeBackend()),
              validator: (value) => value == null ? 'Pick a place' : null,
              // Styles the default field's error; a custom field renders the
              // text itself.
              errorBuilder: (context, error) => Text('styled $error'),
              fieldBuilder: (context, field) {
                last = field;
                return TextField(
                  controller: field.controller,
                  focusNode: field.focusNode,
                  onChanged: field.onChanged,
                );
              },
            ),
          ),
        ),
      );

      formKey.currentState!.validate();
      await tester.pump();

      expect(last?.errorText, 'Pick a place');
    });

    testWidgets('builders made of widgets-layer types alone run the whole '
        'search', (tester) async {
      PlaceSelection? selection;
      await tester.pumpWidget(
        app(
          PlacesAutocompleteField(
            client: clientFor(_FakeBackend()),
            onSelection: (value) => selection = value,
            fieldBuilder: (context, field) => _plainField(field),
            suggestionItemBuilder: (context, item) => GestureDetector(
              onTap: item.onSelected,
              child: Text(switch (item.suggestion) {
                PlaceSuggestion(:final primaryText) => primaryText.text,
                QuerySuggestion(:final displayText) => displayText,
              }),
            ),
            suggestionsViewBuilder: (context, view) => switch (view.status) {
              PlacesSuggestionsStatus.results => Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[...view.items, ?view.attribution],
              ),
              _ => Text(view.status.name),
            },
          ),
        ),
      );

      await tester.enterText(
        find.byKey(const ValueKey<String>('plain-field')),
        'cof',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(ListTile), findsNothing);

      await tester.tap(find.text('Coffee Lab 2'));
      await tester.pumpAndSettle();

      expect(selection?.placeId, 'place-2');
      expect(tester.takeException(), isNull);
    });

    testWidgets('Enter cannot pick a row hidden behind the loading state', (
      tester,
    ) async {
      final backend = _HoldsLaterSearchesBackend();
      PlaceSelection? selection;
      PlacesSuggestionsViewData? last;
      await tester.pumpWidget(
        app(
          PlacesAutocompleteField(
            client: clientFor(backend),
            onSelection: (value) => selection = value,
            suggestionsViewBuilder: (context, view) {
              last = view;
              return view.defaultView;
            },
          ),
        ),
      );
      await type(tester, 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Coffee Lab'), findsOneWidget);

      await type(tester, 'coff');
      await tester.pump(const Duration(milliseconds: 350));
      expect(backend.autocompleteCount, 2);
      expect(last?.status, PlacesSuggestionsStatus.loading);
      expect(last?.suggestions, isEmpty);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(selection, isNull);
    });

    testWidgets('typing over a loading pick in a custom field abandons it', (
      tester,
    ) async {
      final backend = _SlowDetailsBackend();
      PlaceSelection? selection;
      var cleared = 0;
      final controller = PlacesAutocompleteController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        app(
          PlacesAutocompleteField(
            client: clientFor(backend),
            controller: controller,
            onSelection: (value) => selection = value,
            onClearField: () => cleared++,
            // Ignores readOnly, as CupertinoSearchTextField has no such option.
            fieldBuilder: (context, field) => TextField(
              controller: field.controller,
              focusNode: field.focusNode,
              onChanged: field.onChanged,
            ),
          ),
        ),
      );
      await type(tester, 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Coffee Lab'));
      await tester.pump();
      expect(backend.fetchPlaceCount, 1);

      await type(tester, 'tea');
      expect(cleared, 1);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      backend.completer.complete(const PlaceData(id: 'place-1'));
      await tester.pumpAndSettle();

      expect(selection, isNull, reason: 'the abandoned pick never completes');
      expect(controller.selectedSelection, isNull);
      expect(find.text('Coffee Lab'), findsOneWidget, reason: 'the new search');
    });

    testWidgets('a disabled widget ignores typing in a custom field', (
      tester,
    ) async {
      final backend = _SlowAutocompleteBackend();
      final controller = PlacesAutocompleteController();
      addTearDown(controller.dispose);
      const picked = PlaceSelection(
        suggestion: PlaceSuggestion(
          placeId: 'place-1',
          placeResourceName: 'places/place-1',
          fullText: StructuredText(text: 'Coffee Lab'),
          primaryText: StructuredText(text: 'Coffee Lab'),
        ),
      );
      controller.restoreSelection(picked);
      var cleared = 0;
      await tester.pumpWidget(
        app(
          PlacesAutocompleteField(
            client: clientFor(backend),
            controller: controller,
            enabled: false,
            onClearField: () => cleared++,
            // Ignores enabled.
            fieldBuilder: (context, field) => TextField(
              controller: field.controller,
              focusNode: field.focusNode,
              onChanged: field.onChanged,
            ),
          ),
        ),
      );
      await type(tester, 'cof');
      expect(find.text('Loading places…'), findsNothing);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(backend.autocompleteCount, 0);
      expect(find.text('Loading places…'), findsNothing);
      expect(controller.selectedSelection, same(picked));
      expect(cleared, 0);
    });

    testWidgets('text set from code during the debounce does not leave the '
        'search spinning', (tester) async {
      final backend = _SlowAutocompleteBackend();
      final controller = PlacesAutocompleteController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        app(
          PlacesAutocompleteField(
            client: clientFor(backend),
            controller: controller,
          ),
        ),
      );
      await type(tester, 'cof');
      expect(find.text('Loading places…'), findsOneWidget);

      controller.textController.text = 'something else';
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(backend.autocompleteCount, 0);
      expect(find.text('Loading places…'), findsNothing);
    });

    testWidgets('a custom launcher field does not keep focus', (tester) async {
      final controller = PlacesAutocompleteController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        app(
          PlacesAutocompleteField(
            client: clientFor(_FakeBackend()),
            controller: controller,
            fieldMode: PlacesAutocompleteFieldMode.dialog,
            // Ignores readOnly and can take focus, unlike the default field.
            fieldBuilder: (context, field) => TextField(
              controller: field.controller,
              focusNode: field.focusNode,
              onChanged: field.onChanged,
              onTap: field.onTap,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(find.byType(PlacesAutocompleteOverlay), findsOneWidget);
      expect(controller.focusNode.hasFocus, isFalse);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(PlacesAutocompleteOverlay), findsNothing);
      expect(controller.focusNode.hasFocus, isFalse);
    });

    test('suggestionItemBuilder and the deprecated suggestionBuilder are '
        'exclusive', () {
      final client = clientFor(_FakeBackend());
      Widget row(BuildContext context, PlacesSuggestionItemData item) =>
          const SizedBox();
      Widget title(BuildContext context, PlaceSuggestion suggestion) =>
          const SizedBox();
      expect(
        () => PlacesAutocompleteField(
          client: client,
          suggestionItemBuilder: row,
          suggestionBuilder: title,
        ),
        throwsAssertionError,
      );
      expect(
        () => PlacesAutocompleteOverlay(
          client: client,
          controller: PlacesAutocompleteController(),
          mode: PlacesAutocompleteOverlayMode.dialog,
          suggestionItemBuilder: row,
          suggestionBuilder: title,
        ),
        throwsAssertionError,
      );
      expect(
        () => PlacesAutocompleteFormField(
          client: client,
          suggestionItemBuilder: row,
          suggestionBuilder: title,
        ),
        throwsAssertionError,
      );
    });
  });

  group('options batch', () {
    // In launcher modes the read-only launcher stays mounted behind the
    // overlay, so look inside the overlay — or a test could pass on the
    // launcher's copy of an option and prove nothing.
    Finder textField(_Surface surface) => find.descendant(
      of: surface.launches
          ? find.byType(PlacesAutocompleteOverlay)
          : find.byType(PlacesAutocompleteField),
      matching: find.byType(TextField),
    );

    Future<void> open(
      WidgetTester tester,
      _Surface surface,
      Widget widget,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: surface == _Surface.form ? Form(child: widget) : widget,
          ),
        ),
      );
      if (surface.launches) {
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
      }
    }

    Future<void> type(
      WidgetTester tester,
      _Surface surface,
      String text,
    ) async {
      await tester.enterText(textField(surface), text);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
    }

    for (final surface in _Surface.values) {
      testWidgets('${surface.name}: minInputLength holds the search back', (
        tester,
      ) async {
        final backend = _FakeBackend();
        final client = PlacesClient.testing(apiKey: 'test', backend: backend);
        await open(
          tester,
          surface,
          surface == _Surface.form
              ? PlacesAutocompleteFormField(client: client, minInputLength: 3)
              : PlacesAutocompleteField(
                  client: client,
                  fieldMode: surface.fieldMode,
                  minInputLength: 3,
                ),
        );

        await type(tester, surface, 'co');
        expect(backend.lastAutocompleteRequest, isNull);
        expect(find.text('Coffee Lab'), findsNothing);

        await type(tester, surface, 'cof');
        expect(backend.lastAutocompleteRequest?.input, 'cof');
        expect(find.text('Coffee Lab'), findsOneWidget);
      });

      testWidgets('${surface.name}: debounceDuration sets the wait', (
        tester,
      ) async {
        final backend = _FakeBackend();
        final client = PlacesClient.testing(apiKey: 'test', backend: backend);
        const wait = Duration(seconds: 1);
        await open(
          tester,
          surface,
          surface == _Surface.form
              ? PlacesAutocompleteFormField(
                  client: client,
                  debounceDuration: wait,
                )
              : PlacesAutocompleteField(
                  client: client,
                  fieldMode: surface.fieldMode,
                  debounceDuration: wait,
                ),
        );

        await tester.enterText(textField(surface), 'cof');
        await tester.pump(const Duration(milliseconds: 900));
        expect(backend.lastAutocompleteRequest, isNull);
        await tester.pump(const Duration(milliseconds: 200));
        expect(backend.lastAutocompleteRequest?.input, 'cof');
        await tester.pumpAndSettle();
      });

      testWidgets('${surface.name}: includeFutureOpeningBusinesses is sent', (
        tester,
      ) async {
        final backend = _FakeBackend();
        final client = PlacesClient.testing(apiKey: 'test', backend: backend);
        await open(
          tester,
          surface,
          surface == _Surface.form
              ? PlacesAutocompleteFormField(
                  client: client,
                  includeFutureOpeningBusinesses: true,
                )
              : PlacesAutocompleteField(
                  client: client,
                  fieldMode: surface.fieldMode,
                  includeFutureOpeningBusinesses: true,
                ),
        );

        await type(tester, surface, 'cof');
        expect(
          backend.lastAutocompleteRequest?.includeFutureOpeningBusinesses,
          isTrue,
        );
      });

      testWidgets('${surface.name}: the keyboard is for street addresses', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        await open(
          tester,
          surface,
          surface == _Surface.form
              ? PlacesAutocompleteFormField(client: client)
              : PlacesAutocompleteField(
                  client: client,
                  fieldMode: surface.fieldMode,
                ),
        );

        expect(
          tester.widget<TextField>(textField(surface)).keyboardType,
          TextInputType.streetAddress,
        );
      });

      testWidgets('${surface.name}: TextField options reach the field', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        final options = _textFieldOptions();
        await open(tester, surface, _build(surface, client, options));

        final field = tester.widget<TextField>(textField(surface));
        for (final option in options) {
          expect(
            option.read(field),
            option.matcher,
            reason: '${surface.name}: ${option.name}',
          );
        }
      });

      testWidgets('${surface.name}: onChanged is called and still searches', (
        tester,
      ) async {
        final backend = _FakeBackend();
        final client = PlacesClient.testing(apiKey: 'test', backend: backend);
        final changes = <String>[];
        await open(
          tester,
          surface,
          _build(surface, client, const <_TextFieldOption>[], <Symbol, Object?>{
            #onChanged: changes.add,
          }),
        );

        await type(tester, surface, 'cof');
        expect(changes, <String>['cof']);
        expect(backend.lastAutocompleteRequest?.input, 'cof');
      });

      testWidgets('${surface.name}: onTap is called and still opens search', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        var taps = 0;
        await open(
          tester,
          surface,
          _build(surface, client, const <_TextFieldOption>[], <Symbol, Object?>{
            #onTap: () => taps++,
          }),
        );

        if (surface.launches) {
          // open() tapped the launcher.
          expect(taps, 1);
          expect(find.byType(PlacesAutocompleteOverlay), findsOneWidget);
        }
        await tester.tap(textField(surface));
        await tester.pump();
        expect(taps, surface.launches ? 2 : 1);
      });

      testWidgets('${surface.name}: the tap-outside callbacks are called', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        final downs = <PointerDownEvent>[];
        final ups = <PointerUpEvent>[];
        await open(
          tester,
          surface,
          _build(surface, client, const <_TextFieldOption>[], <Symbol, Object?>{
            #onTapOutside: downs.add,
            #onTapUpOutside: ups.add,
          }),
        );

        final field = tester.widget<TextField>(textField(surface));
        const down = PointerDownEvent();
        const up = PointerUpEvent();
        field.onTapOutside!(down);
        field.onTapUpOutside!(up);
        expect(downs.single, same(down));
        expect(ups.single, same(up));
      });

      testWidgets('${surface.name}: contextMenuBuilder builds the menu', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        EditableTextState? builtFor;
        Widget menu(BuildContext context, EditableTextState state) {
          builtFor = state;
          return const SizedBox(key: ValueKey<String>('menu'));
        }

        await open(
          tester,
          surface,
          _build(surface, client, const <_TextFieldOption>[], <Symbol, Object?>{
            #contextMenuBuilder: menu,
          }),
        );

        final field = tester.widget<TextField>(textField(surface));
        final state = tester.state<EditableTextState>(
          find.descendant(
            of: textField(surface),
            matching: find.byType(EditableText),
          ),
        );
        // A new app, not the old one: its navigator still holds the search.
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: Builder(
              builder: (context) => field.contextMenuBuilder!(context, state),
            ),
          ),
        );
        expect(builtFor, same(state));
        expect(find.byKey(const ValueKey<String>('menu')), findsOneWidget);
      });

      testWidgets('${surface.name}: a null contextMenuBuilder turns it off', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        await open(
          tester,
          surface,
          _build(surface, client, const <_TextFieldOption>[], <Symbol, Object?>{
            #contextMenuBuilder: null,
          }),
        );

        expect(
          tester.widget<TextField>(textField(surface)).contextMenuBuilder,
          isNull,
        );
      });

      testWidgets('${surface.name}: controllers attach to the search field', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        final scroll = ScrollController();
        final undo = UndoHistoryController();
        final states = WidgetStatesController();
        addTearDown(scroll.dispose);
        addTearDown(undo.dispose);
        addTearDown(states.dispose);
        await open(
          tester,
          surface,
          _build(surface, client, const <_TextFieldOption>[], <Symbol, Object?>{
            #scrollController: scroll,
            #undoController: undo,
            #statesController: states,
          }),
        );

        final search = tester.widget<TextField>(textField(surface));
        expect(search.scrollController, same(scroll));
        expect(search.undoController, same(undo));
        expect(search.statesController, same(states));
        if (surface.launches) {
          // The first field in the tree is the launcher, under the route.
          final launcher = tester.widget<TextField>(
            find
                .descendant(
                  of: find
                      .byType(PlacesAutocompleteField, skipOffstage: false)
                      .first,
                  matching: find.byType(TextField, skipOffstage: false),
                )
                .first,
          );
          expect(launcher, isNot(same(search)));
          expect(launcher.scrollController, isNull);
          expect(launcher.undoController, isNull);
          expect(launcher.statesController, isNull);
        }
      });

      testWidgets('${surface.name}: groupId covers the suggestions', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        final group = Object();
        await open(
          tester,
          surface,
          _build(surface, client, const <_TextFieldOption>[], <Symbol, Object?>{
            #groupId: group,
          }),
        );

        await type(tester, surface, 'cof');
        final region = tester.widget<TextFieldTapRegion>(
          find
              .ancestor(
                of: find.text('Coffee Lab'),
                matching: find.byType(TextFieldTapRegion),
              )
              .first,
        );
        expect(region.groupId, same(group));
        expect(tester.widget<TextField>(textField(surface)).groupId, group);
      });

      testWidgets('${surface.name}: a view builder can cap the height', (
        tester,
      ) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        Widget capped(BuildContext context, PlacesSuggestionsViewData view) =>
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 120),
              child: view.defaultView,
            );
        await open(
          tester,
          surface,
          surface == _Surface.form
              ? PlacesAutocompleteFormField(
                  client: client,
                  suggestionsViewBuilder: capped,
                )
              : PlacesAutocompleteField(
                  client: client,
                  fieldMode: surface.fieldMode,
                  suggestionsViewBuilder: capped,
                ),
        );

        await type(tester, surface, 'cof');
        expect(tester.takeException(), isNull);
        final results = find.descendant(
          of: find.byType(ConstrainedBox),
          matching: find.byType(ListView),
        );
        expect(tester.getSize(results.first).height, lessThanOrEqualTo(120));
        expect(find.text('Coffee Lab'), findsOneWidget);
      });
    }

    testWidgets('a launcher passes its controller\'s wait to the search', (
      tester,
    ) async {
      final backend = _FakeBackend();
      final controller = PlacesAutocompleteController(
        debounceDuration: const Duration(seconds: 1),
      );
      addTearDown(controller.dispose);
      await open(
        tester,
        _Surface.dialog,
        PlacesAutocompleteField(
          client: PlacesClient.testing(apiKey: 'test', backend: backend),
          controller: controller,
          fieldMode: PlacesAutocompleteFieldMode.dialog,
        ),
      );

      await tester.enterText(textField(_Surface.dialog), 'cof');
      await tester.pump(const Duration(milliseconds: 900));
      expect(backend.lastAutocompleteRequest, isNull);
      await tester.pump(const Duration(milliseconds: 200));
      expect(backend.lastAutocompleteRequest?.input, 'cof');
      await tester.pumpAndSettle();
    });

    for (final mode in PlacesAutocompleteOverlayMode.values) {
      testWidgets('show() defaults to the street-address keyboard: '
          '${mode.name}', (tester) async {
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => PlacesAutocompleteOverlay.show(
                  context,
                  client: client,
                  mode: mode,
                ),
                child: const Text('Search'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Search'));
        await tester.pumpAndSettle();

        expect(
          tester.widget<TextField>(find.byType(TextField)).keyboardType,
          TextInputType.streetAddress,
        );
      });
    }

    testWidgets('onTapOutside keeps the default: a click outside unfocuses', (
      tester,
    ) async {
      final client = PlacesClient.testing(
        apiKey: 'test',
        backend: _FakeBackend(),
      );
      final downs = <PointerDownEvent>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                PlacesAutocompleteField(
                  client: client,
                  onTapOutside: downs.add,
                ),
                const SizedBox(height: 400),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pump();
      final focusNode = tester
          .widget<TextField>(find.byType(TextField))
          .focusNode!;
      expect(focusNode.hasFocus, isTrue);

      await tester.tapAt(const Offset(400, 500), kind: PointerDeviceKind.mouse);
      await tester.pump();

      expect(downs, hasLength(1));
      expect(focusNode.hasFocus, isFalse);
    });

    testWidgets('below minInputLength the results close; the session '
        'carries on', (tester) async {
      final backend = _FakeBackend();
      final controller = PlacesAutocompleteController();
      addTearDown(controller.dispose);
      await open(
        tester,
        _Surface.inline,
        PlacesAutocompleteField(
          client: PlacesClient.testing(apiKey: 'test', backend: backend),
          controller: controller,
          minInputLength: 3,
        ),
      );
      await type(tester, _Surface.inline, 'cof');
      expect(find.text('Coffee Lab'), findsOneWidget);
      final session = controller.sessionToken;

      await type(tester, _Surface.inline, 'co');

      expect(find.text('Coffee Lab'), findsNothing);
      expect(backend.lastAutocompleteRequest?.input, 'cof');
      expect(controller.sessionToken, same(session));
      expect(backend.endedSessions, isEmpty);

      // Leaving the field ends that session, though nothing is on screen.
      controller.focusNode.unfocus();
      await tester.pump();
      expect(controller.sessionToken.value, isNot(session.value));
      expect(
        backend.endedSessions.map((token) => token.value),
        contains(session.value),
      );
    });

    testWidgets('keeping focus keeps the keyboard open while a pick loads', (
      tester,
    ) async {
      final backend = _SlowDetailsBackend();
      await open(
        tester,
        _Surface.inline,
        PlacesAutocompleteField(
          client: PlacesClient.testing(apiKey: 'test', backend: backend),
          unfocusOnSelection: false,
        ),
      );
      await type(tester, _Surface.inline, 'cof');

      await tester.tap(find.text('Coffee Lab'));
      await tester.pump();
      expect(backend.fetchPlaceCount, 1);
      expect(tester.testTextInput.hasAnyClients, isTrue);

      backend.completer.complete(
        const PlaceData(id: 'place-1', formattedAddress: 'Main Street'),
      );
      await tester.pumpAndSettle();
      expect(tester.testTextInput.hasAnyClients, isTrue);
    });

    testWidgets('minInputLength below 1 fails clearly on every surface', (
      tester,
    ) async {
      final client = PlacesClient.testing(
        apiKey: 'test',
        backend: _FakeBackend(),
      );
      expect(
        () => PlacesAutocompleteField(client: client, minInputLength: 0),
        throwsAssertionError,
      );
      expect(
        () => PlacesAutocompleteFormField(client: client, minInputLength: 0),
        throwsAssertionError,
      );
      expect(
        () => PlacesAutocompleteOverlay(
          client: client,
          controller: PlacesAutocompleteController(),
          mode: PlacesAutocompleteOverlayMode.dialog,
          minInputLength: 0,
        ),
        throwsAssertionError,
      );
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (value) {
              context = value;
              return const SizedBox();
            },
          ),
        ),
      );
      await expectLater(
        PlacesAutocompleteOverlay.show(
          context,
          client: client,
          minInputLength: 0,
        ),
        throwsAssertionError,
      );
    });

    testWidgets('minInputLength counts characters as the user sees them', (
      tester,
    ) async {
      final backend = _FakeBackend();
      await open(
        tester,
        _Surface.inline,
        PlacesAutocompleteField(
          client: PlacesClient.testing(apiKey: 'test', backend: backend),
          minInputLength: 2,
        ),
      );

      // One character, two UTF-16 code units: e and a combining acute.
      await type(tester, _Surface.inline, 'é');
      expect(backend.lastAutocompleteRequest, isNull);

      await type(tester, _Surface.inline, 'ét');
      expect(backend.lastAutocompleteRequest?.input, 'ét');
    });

    testWidgets('a form field starts from a saved place', (tester) async {
      final backend = _FakeBackend();
      final formKey = GlobalKey<FormState>();
      PlaceSelection? saved;
      const place = PlaceData(
        id: 'ChIJ-saved',
        formattedAddress: '1 Main Street, Springfield',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              key: formKey,
              child: PlacesAutocompleteFormField(
                client: PlacesClient.testing(apiKey: 'test', backend: backend),
                initialValue: PlaceSelection.fromPlace(place),
                onSaved: (value) => saved = value,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 Main Street, Springfield'), findsOneWidget);
      formKey.currentState!.save();
      expect(saved?.place, same(place));
      expect(backend.lastAutocompleteRequest, isNull);
    });

    group('suggestionsViewOpenDirection', () {
      // Tall enough that the field below the middle has more room above it,
      // and the one above the middle more room below — yet a row of room on
      // its other side.
      Future<Rect> resultsAround(
        WidgetTester tester, {
        required double fieldTop,
        required OptionsViewOpenDirection direction,
        bool form = false,
      }) async {
        tester.view.physicalSize = const Size(400, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _FakeBackend(),
        );
        final surface = form ? _Surface.form : _Surface.inline;
        await open(
          tester,
          surface,
          Padding(
            // A fresh field per call, so the search runs again.
            key: ValueKey<OptionsViewOpenDirection>(direction),
            padding: EdgeInsets.only(top: fieldTop),
            child: form
                ? PlacesAutocompleteFormField(
                    client: client,
                    suggestionsViewOpenDirection: direction,
                  )
                : PlacesAutocompleteField(
                    client: client,
                    suggestionsViewOpenDirection: direction,
                  ),
          ),
        );
        await type(tester, surface, 'cof');
        expect(tester.takeException(), isNull);
        return tester.getRect(find.byType(ListView));
      }

      testWidgets('down opens below a field with more room above', (
        tester,
      ) async {
        final mostSpace = await resultsAround(
          tester,
          fieldTop: 380,
          direction: OptionsViewOpenDirection.mostSpace,
        );
        final field = tester.getRect(find.byType(TextField));
        expect(mostSpace.bottom, lessThanOrEqualTo(field.top));

        final down = await resultsAround(
          tester,
          fieldTop: 380,
          direction: OptionsViewOpenDirection.down,
        );
        expect(down.top, greaterThanOrEqualTo(field.bottom));
      });

      testWidgets('up opens above a field with more room below', (
        tester,
      ) async {
        final mostSpace = await resultsAround(
          tester,
          fieldTop: 200,
          direction: OptionsViewOpenDirection.mostSpace,
        );
        final field = tester.getRect(find.byType(TextField));
        expect(mostSpace.top, greaterThanOrEqualTo(field.bottom));

        final up = await resultsAround(
          tester,
          fieldTop: 200,
          direction: OptionsViewOpenDirection.up,
        );
        expect(up.bottom, lessThanOrEqualTo(field.top));
      });

      testWidgets('the form field passes it on', (tester) async {
        final up = await resultsAround(
          tester,
          fieldTop: 200,
          direction: OptionsViewOpenDirection.up,
          form: true,
        );
        expect(
          up.bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(TextField)).top),
        );
      });
    });

    for (final surface in <_Surface>[_Surface.inline, _Surface.form]) {
      for (final unfocus in <bool>[true, false]) {
        testWidgets('${surface.name}: unfocusOnSelection: $unfocus', (
          tester,
        ) async {
          final client = PlacesClient.testing(
            apiKey: 'test',
            backend: _FakeBackend(),
          );
          await open(
            tester,
            surface,
            surface == _Surface.form
                ? PlacesAutocompleteFormField(
                    client: client,
                    unfocusOnSelection: unfocus,
                  )
                : PlacesAutocompleteField(
                    client: client,
                    unfocusOnSelection: unfocus,
                  ),
          );
          await type(tester, surface, 'cof');

          await tester.tap(find.text('Coffee Lab'));
          await tester.pumpAndSettle();

          final field = tester.widget<TextField>(textField(surface));
          expect(field.controller!.text, 'Coffee Lab, Main Street');
          expect(field.focusNode!.hasFocus, !unfocus);
        });
      }
    }

    // A query pick searches again for its text only when asked to — in a
    // launcher field too, whose search runs on a controller of its own.
    for (final surface in _Surface.values) {
      for (final again in <bool>[true, false]) {
        testWidgets('${surface.name}: searchOnQuerySelection: $again', (
          tester,
        ) async {
          final backend = _FakeBackend();
          final client = PlacesClient.testing(apiKey: 'test', backend: backend);
          await open(
            tester,
            surface,
            surface == _Surface.form
                ? PlacesAutocompleteFormField(
                    client: client,
                    includeQueryPredictions: true,
                    searchOnQuerySelection: again,
                  )
                : PlacesAutocompleteField(
                    client: client,
                    fieldMode: surface.fieldMode,
                    includeQueryPredictions: true,
                    searchOnQuerySelection: again,
                  ),
          );
          await type(tester, surface, 'cof');
          final firstSession = backend.lastAutocompleteRequest!.sessionToken;

          await tester.tap(find.text('coffee near me'));
          await tester.pumpAndSettle();

          expect(
            tester.widget<TextField>(textField(surface)).controller!.text,
            'coffee near me',
          );
          if (again) {
            expect(backend.lastAutocompleteRequest!.input, 'coffee near me');
            expect(
              backend.lastAutocompleteRequest!.sessionToken,
              isNot(firstSession),
            );
            expect(find.text('Coffee Lab'), findsOneWidget);
          } else {
            expect(backend.lastAutocompleteRequest!.input, 'cof');
            expect(find.text('Coffee Lab'), findsNothing);
          }
        });
      }
    }

    // The address-form recipe: onSelection fills another field and
    // onClearField empties it, in every mode. In dialog and fullscreen modes
    // the clear is pressed inside the search, and the field clears too.
    for (final surface in _Surface.values) {
      testWidgets('${surface.name}: an address form fills and clears', (
        tester,
      ) async {
        final city = TextEditingController();
        addTearDown(city.dispose);
        void fill(PlaceData? place) => city.text = place?.city ?? '';
        final client = PlacesClient.testing(
          apiKey: 'test',
          backend: _AddressBackend(),
        );
        await open(
          tester,
          surface,
          surface == _Surface.form
              ? PlacesAutocompleteFormField(
                  client: client,
                  onSelection: (selection) => fill(selection.place),
                  onClearField: () => fill(null),
                )
              : PlacesAutocompleteField(
                  client: client,
                  fieldMode: surface.fieldMode,
                  onSelection: (selection) => fill(selection.place),
                  onClearField: () => fill(null),
                ),
        );
        await type(tester, surface, 'cof');
        await tester.tap(find.text('Coffee Lab'));
        await tester.pumpAndSettle();
        expect(city.text, 'Springfield');

        if (surface.launches) {
          await tester.tap(find.byType(TextField));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.byTooltip('Clear search').last);
        await tester.pumpAndSettle();
        if (surface.launches) {
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();
          await tester.pumpAndSettle();
        }

        expect(city.text, isEmpty);
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty,
        );
      });
    }

    testWidgets('form in dialog mode: an address form fills and clears', (
      tester,
    ) async {
      final city = TextEditingController();
      addTearDown(city.dispose);
      await open(
        tester,
        _Surface.dialog,
        PlacesAutocompleteFormField(
          client: PlacesClient.testing(
            apiKey: 'test',
            backend: _AddressBackend(),
          ),
          fieldMode: PlacesAutocompleteFieldMode.dialog,
          onSelection: (selection) => city.text = selection.place?.city ?? '',
          onClearField: city.clear,
        ),
      );
      await type(tester, _Surface.dialog, 'cof');
      await tester.tap(find.text('Coffee Lab'));
      await tester.pumpAndSettle();
      expect(city.text, 'Springfield');

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear search').last);
      await tester.pumpAndSettle();
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      expect(city.text, isEmpty);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });

    // The search is a route, so it can outlive the launcher that opened it.
    testWidgets('clearing a search whose launcher is gone still reports it', (
      tester,
    ) async {
      final show = ValueNotifier<bool>(true);
      addTearDown(show.dispose);
      var cleared = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: show,
              builder: (context, visible, _) => visible
                  ? PlacesAutocompleteField(
                      client: PlacesClient.testing(
                        apiKey: 'test',
                        backend: _FakeBackend(),
                      ),
                      fieldMode: PlacesAutocompleteFieldMode.dialog,
                      onClearField: () => cleared++,
                    )
                  : const SizedBox(),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      await type(tester, _Surface.dialog, 'cof');

      show.value = false;
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear search').last);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(cleared, 1);
    });

    testWidgets('inline: typing over the pick empties the address form', (
      tester,
    ) async {
      final city = TextEditingController();
      addTearDown(city.dispose);
      await open(
        tester,
        _Surface.inline,
        PlacesAutocompleteField(
          client: PlacesClient.testing(
            apiKey: 'test',
            backend: _AddressBackend(),
          ),
          onSelection: (selection) => city.text = selection.place?.city ?? '',
          onClearField: city.clear,
        ),
      );
      await type(tester, _Surface.inline, 'cof');
      await tester.tap(find.text('Coffee Lab'));
      await tester.pumpAndSettle();
      expect(city.text, 'Springfield');

      await type(tester, _Surface.inline, 'tea');

      expect(city.text, isEmpty);
    });

    for (final mode in PlacesAutocompleteOverlayMode.values) {
      testWidgets('show() in ${mode.name} mode: searchOnQuerySelection', (
        tester,
      ) async {
        final backend = _FakeBackend();
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => PlacesAutocompleteOverlay.show(
                  context,
                  client: PlacesClient.testing(
                    apiKey: 'test',
                    backend: backend,
                  ),
                  mode: mode,
                  includeQueryPredictions: true,
                  searchOnQuerySelection: true,
                ),
                child: const Text('Search'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Search'));
        await tester.pumpAndSettle();
        await type(tester, _Surface.dialog, 'cof');

        await tester.tap(find.text('coffee near me'));
        await tester.pumpAndSettle();

        expect(backend.lastAutocompleteRequest!.input, 'coffee near me');
        expect(find.text('Coffee Lab'), findsOneWidget);
      });
    }
  });

  group('interactions and viewport changes', () {
    // The 0.7.0 gate's list: mouse, touch, keyboard traversal, focus,
    // escape/close, and a viewport change while results are open. Touch,
    // focus and the rest are covered above; these close the remaining gaps.
    Finder searchField(PlacesAutocompleteFieldMode mode) =>
        mode == PlacesAutocompleteFieldMode.inline
        ? find.byType(TextField)
        : find.descendant(
            of: find.byType(PlacesAutocompleteOverlay),
            matching: find.byType(TextField),
          );

    Future<void> search(WidgetTester tester, Finder field) async {
      await tester.enterText(field, 'cof');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Coffee Lab'), findsOneWidget);
    }

    for (final mode in PlacesAutocompleteFieldMode.values) {
      testWidgets('${mode.name}: a mouse click picks a suggestion', (
        tester,
      ) async {
        PlaceSelection? picked;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PlacesAutocompleteField(
                client: PlacesClient.testing(
                  apiKey: 'test',
                  backend: _FakeBackend(),
                ),
                fieldMode: mode,
                onSelection: (selection) => picked = selection,
              ),
            ),
          ),
        );
        if (mode != PlacesAutocompleteFieldMode.inline) {
          await tester.tap(find.byType(TextField));
          await tester.pumpAndSettle();
        }
        await search(tester, searchField(mode));

        await tester.tap(
          find.text('Coffee Lab'),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();

        expect(picked?.suggestion.placeId, 'place-1');
        expect(picked?.place?.id, 'place-1');
        expect(find.byType(PlacesAutocompleteOverlay), findsNothing);
      });
    }

    testWidgets('Tab leaves the input for the clear button, then moves on', (
      tester,
    ) async {
      final backend = _FakeBackend();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: <Widget>[
                PlacesAutocompleteField(
                  client: PlacesClient.testing(
                    apiKey: 'test',
                    backend: backend,
                  ),
                ),
                TextButton(onPressed: () {}, child: const Text('Next')),
              ],
            ),
          ),
        ),
      );
      await search(tester, find.byType(TextField));

      Widget? focusedAncestor<T extends Widget>() => FocusManager
          .instance
          .primaryFocus
          ?.context
          ?.findAncestorWidgetOfExactType<T>();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      // Leaving the input closes the results and ends the session, once.
      expect(find.text('Coffee Lab'), findsNothing);
      expect(backend.endedSessions, <AutocompleteSessionToken>[
        backend.lastAutocompleteRequest!.sessionToken!,
      ]);
      expect(
        (focusedAncestor<IconButton>() as IconButton?)?.tooltip,
        'Clear search',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(focusedAncestor<TextButton>(), isNotNull);
      expect(backend.endedSessions, hasLength(1));
    });

    for (final mode in PlacesAutocompleteOverlayMode.values) {
      testWidgets('show() in ${mode.name} mode: Escape closes the search', (
        tester,
      ) async {
        final backend = _FakeBackend();
        var closed = false;
        PlaceSelection? result;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await PlacesAutocompleteOverlay.show(
                    context,
                    client: PlacesClient.testing(
                      apiKey: 'test',
                      backend: backend,
                    ),
                    mode: mode,
                  );
                  closed = true;
                },
                child: const Text('Search'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Search'));
        await tester.pumpAndSettle();
        await search(tester, searchField(PlacesAutocompleteFieldMode.dialog));

        // The first Escape closes the results, as inline; the next one
        // closes the search.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Coffee Lab'), findsNothing);
        expect(find.byType(PlacesAutocompleteOverlay), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(PlacesAutocompleteOverlay), findsNothing);
        expect(closed, isTrue);
        expect(result, isNull);
        expect(
          backend.endedSessions,
          contains(backend.lastAutocompleteRequest!.sessionToken),
          reason: 'the session the search went out in is ended',
        );
      });
    }

    for (final mode in PlacesAutocompleteOverlayMode.values) {
      testWidgets('show() in ${mode.name} mode: arrow keys and Enter pick', (
        tester,
      ) async {
        PlaceSelection? result;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await PlacesAutocompleteOverlay.show(
                    context,
                    client: PlacesClient.testing(
                      apiKey: 'test',
                      backend: _FakeBackend(),
                    ),
                    mode: mode,
                  );
                },
                child: const Text('Search'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Search'));
        await tester.pumpAndSettle();
        await search(tester, searchField(PlacesAutocompleteFieldMode.dialog));

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(find.byType(PlacesAutocompleteOverlay), findsNothing);
        expect(result?.suggestion.placeId, 'place-2');
      });
    }

    group('a viewport change while results are open', () {
      const portrait = Size(400, 640);
      const landscape = Size(640, 400);

      void setView(WidgetTester tester, Size size, double keyboard) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      }

      Rect attribution(WidgetTester tester) =>
          tester.getRect(find.bySemanticsLabel('Google Maps'));

      testWidgets('inline: the keyboard going away gives the results room', (
        tester,
      ) async {
        // A keyboard tall enough that the five rows do not fit above it.
        setView(tester, portrait, 420);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PlacesAutocompleteField(
                client: PlacesClient.testing(
                  apiKey: 'test',
                  backend: _FakeBackend(),
                ),
              ),
            ),
          ),
        );
        await search(tester, find.byType(TextField));
        final withKeyboard = tester.getRect(find.byType(ListView));
        expect(attribution(tester).bottom, lessThanOrEqualTo(220));

        setView(tester, portrait, 0);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Coffee Lab'), findsOneWidget);
        final without = tester.getRect(find.byType(ListView));
        expect(without.top, withKeyboard.top, reason: 'still under the field');
        expect(without.height, greaterThan(withKeyboard.height));
        expect(attribution(tester).bottom, lessThanOrEqualTo(640));
      });

      testWidgets('inline: a keyboard coming up moves the results above it', (
        tester,
      ) async {
        setView(tester, portrait, 0);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PlacesAutocompleteField(
                client: PlacesClient.testing(
                  apiKey: 'test',
                  backend: _FakeBackend(),
                ),
              ),
            ),
          ),
        );
        await search(tester, find.byType(TextField));
        expect(attribution(tester).bottom, greaterThan(220));

        setView(tester, portrait, 420);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Coffee Lab'), findsOneWidget);
        expect(attribution(tester).bottom, lessThanOrEqualTo(220));
      });

      testWidgets('inline: rotating keeps the results on the field', (
        tester,
      ) async {
        setView(tester, portrait, 0);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PlacesAutocompleteField(
                client: PlacesClient.testing(
                  apiKey: 'test',
                  backend: _FakeBackend(),
                ),
              ),
            ),
          ),
        );
        await search(tester, find.byType(TextField));

        setView(tester, landscape, 0);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Coffee Lab'), findsOneWidget);
        final field = tester.getRect(find.byType(TextField));
        final results = tester.getRect(find.byType(ListView));
        expect(results.top, greaterThanOrEqualTo(field.bottom));
        expect(results.width, field.width, reason: 'as wide as the field');
        expect(attribution(tester).bottom, lessThanOrEqualTo(400));
      });

      for (final mode in PlacesAutocompleteOverlayMode.values) {
        testWidgets('show() in ${mode.name} mode: rotating with the keyboard '
            'up keeps the field and the results', (tester) async {
          setView(tester, portrait, 300);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              home: Builder(
                builder: (context) => TextButton(
                  onPressed: () => PlacesAutocompleteOverlay.show(
                    context,
                    client: PlacesClient.testing(
                      apiKey: 'test',
                      backend: _FakeBackend(),
                    ),
                    mode: mode,
                  ),
                  child: const Text('Search'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Search'));
          await tester.pumpAndSettle();
          final field = searchField(PlacesAutocompleteFieldMode.dialog);
          await search(tester, field);

          setView(tester, landscape, 200);
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Coffee Lab'), findsOneWidget);
          expect(tester.getRect(field).top, greaterThanOrEqualTo(0));
          expect(
            tester.getRect(field).bottom,
            lessThanOrEqualTo(200),
            reason: 'the field stays above the keyboard',
          );
          expect(
            tester.getRect(find.text('Coffee Lab')).bottom,
            lessThanOrEqualTo(200),
            reason: 'the first result stays above the keyboard',
          );
        });

        testWidgets('show() in ${mode.name} mode: the keyboard going away '
            'keeps the results and gives them room', (tester) async {
          setView(tester, portrait, 300);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              home: Builder(
                builder: (context) => TextButton(
                  onPressed: () => PlacesAutocompleteOverlay.show(
                    context,
                    client: PlacesClient.testing(
                      apiKey: 'test',
                      backend: _FakeBackend(),
                    ),
                    mode: mode,
                  ),
                  child: const Text('Search'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Search'));
          await tester.pumpAndSettle();
          await search(tester, searchField(PlacesAutocompleteFieldMode.dialog));
          final withKeyboard = tester.getRect(find.byType(ListView));

          setView(tester, portrait, 0);
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Coffee Lab'), findsOneWidget);
          expect(
            tester.getRect(find.byType(ListView)).height,
            greaterThanOrEqualTo(withKeyboard.height),
          );
          expect(attribution(tester).bottom, lessThanOrEqualTo(640));
        });
      }
    });
  });
}
