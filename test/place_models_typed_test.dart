import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';

Map<String, Object?> _hoursJson() => <String, Object?>{
  'openNow': true,
  'periods': <Object?>[
    <String, Object?>{
      'open': <String, Object?>{
        'day': 1,
        'hour': 9,
        'minute': 30,
        'date': <String, Object?>{'year': 2026, 'month': 12, 'day': 14},
      },
      'close': <String, Object?>{'day': 1, 'hour': 17, 'minute': 0},
    },
    // No closing time: always open.
    <String, Object?>{
      'open': <String, Object?>{'day': 0, 'hour': 0, 'minute': 0},
    },
    // No open: skipped.
    <String, Object?>{
      'close': <String, Object?>{'day': 2, 'hour': 1, 'minute': 1},
    },
  ],
  'weekdayDescriptions': <Object?>['Monday: 9:30 AM - 5:00 PM', 42],
  'secondaryHoursType': 'DRIVE_THROUGH',
  'specialDays': <Object?>[
    <String, Object?>{
      'date': <String, Object?>{'year': 2026, 'month': 12, 'day': 25},
    },
    <String, Object?>{},
  ],
  'nextOpenTime': '2026-12-18T07:30:00Z',
  'nextCloseTime': '2026-12-17T15:00:00Z',
};

PlaceSuggestion _suggestion({String id = 'p1'}) =>
    PlaceSuggestion.fromRestJson(<String, Object?>{
      'placePrediction': <String, Object?>{
        'placeId': id,
        'place': 'places/$id',
        'text': <String, Object?>{
          'text': 'Main St',
          'matches': <Object?>[
            <String, Object?>{'startOffset': 0, 'endOffset': 2},
          ],
        },
        'types': <Object?>['route'],
      },
    });

PlaceData _place({String name = 'Cafe'}) =>
    PlaceData.fromJson(<String, Object?>{
      'id': 'p1',
      'displayName': <String, Object?>{'text': name, 'languageCode': 'en'},
      'types': <Object?>['cafe'],
      'addressComponents': <Object?>[
        <String, Object?>{
          'longText': 'Main St',
          'types': <Object?>['route'],
        },
      ],
      'regularOpeningHours': _hoursJson(),
    });

void main() {
  group('businessStatusValue', () {
    PlaceData withStatus(String? status) =>
        PlaceData(id: 'p', businessStatus: status);

    test('maps Google values and keeps the raw string', () {
      expect(
        withStatus('OPERATIONAL').businessStatusValue,
        PlaceBusinessStatus.operational,
      );
      expect(
        withStatus('CLOSED_TEMPORARILY').businessStatusValue,
        PlaceBusinessStatus.closedTemporarily,
      );
      expect(
        withStatus('CLOSED_PERMANENTLY').businessStatusValue,
        PlaceBusinessStatus.closedPermanently,
      );
      expect(
        withStatus('FUTURE_OPENING').businessStatusValue,
        PlaceBusinessStatus.futureOpening,
      );
      expect(
        withStatus('BUSINESS_STATUS_UNSPECIFIED').businessStatusValue,
        PlaceBusinessStatus.unspecified,
      );
      expect(
        withStatus('operational').businessStatusValue,
        PlaceBusinessStatus.operational,
      );
      expect(withStatus('OPERATIONAL').businessStatus, 'OPERATIONAL');
    });

    test('absent and unknown values are null', () {
      expect(withStatus(null).businessStatusValue, isNull);
      expect(withStatus('SOMETHING_NEW').businessStatusValue, isNull);
    });
  });

  group('PlaceOpeningHours', () {
    test('parses every field', () {
      final hours = PlaceOpeningHours.fromJson(_hoursJson());
      expect(hours.openNow, isTrue);
      expect(hours.periods, hasLength(2));
      final first = hours.periods.first;
      expect(first.open.day, 1);
      expect(first.open.hour, 9);
      expect(first.open.minute, 30);
      expect(first.open.date, const PlaceDate(year: 2026, month: 12, day: 14));
      expect(first.close!.hour, 17);
      expect(first.close!.date, isNull);
      expect(hours.periods.last.close, isNull);
      expect(hours.weekdayDescriptions, <String>['Monday: 9:30 AM - 5:00 PM']);
      expect(hours.secondaryHoursType, 'DRIVE_THROUGH');
      expect(hours.specialDays, <PlaceDate>[
        const PlaceDate(year: 2026, month: 12, day: 25),
      ]);
      expect(hours.nextOpenTime, DateTime.utc(2026, 12, 18, 7, 30));
      expect(hours.nextOpenTime!.isUtc, isTrue);
      expect(hours.nextCloseTime, DateTime.utc(2026, 12, 17, 15));
    });

    test('absent data gives empty values, not errors', () {
      for (final source in <Object?>[null, <String, Object?>{}, 'junk']) {
        final hours = PlaceOpeningHours.fromJson(source);
        expect(hours.openNow, isNull);
        expect(hours.periods, isEmpty);
        expect(hours.weekdayDescriptions, isEmpty);
        expect(hours.specialDays, isEmpty);
        expect(hours.nextOpenTime, isNull);
        expect(hours.toJson(), isEmpty);
      }
      expect(
        PlaceOpeningHours.fromJson(<String, Object?>{
          'nextOpenTime': 'not a time',
        }).nextOpenTime,
        isNull,
      );
    });

    test('toJson round trips, including partial data', () {
      final hours = PlaceOpeningHours.fromJson(_hoursJson());
      expect(PlaceOpeningHours.fromJson(hours.toJson()), hours);
      final partial = PlaceOpeningHours(openNow: false);
      expect(partial.toJson(), <String, Object?>{'openNow': false});
      expect(PlaceOpeningHours.fromJson(partial.toJson()), partial);
      const point = PlaceOpeningHoursPoint(
        day: 6,
        hour: 23,
        minute: 59,
        truncated: true,
      );
      expect(PlaceOpeningHoursPoint.fromJson(point.toJson()), point);
    });

    test('PlaceData exposes typed accessors beside the raw maps', () {
      final place = _place();
      expect(place.regularOpeningHours, isNotNull);
      expect(place.regularHours!.openNow, isTrue);
      expect(place.currentHours, isNull);
      expect(place.regularSecondaryHours, isEmpty);

      final secondary = PlaceData.fromJson(<String, Object?>{
        'id': 'p',
        'currentSecondaryOpeningHours': <Object?>[_hoursJson()],
        'regularSecondaryOpeningHours': <Object?>[_hoursJson(), _hoursJson()],
        'currentOpeningHours': _hoursJson(),
      });
      expect(
        secondary.currentSecondaryHours.single.secondaryHoursType,
        'DRIVE_THROUGH',
      );
      expect(secondary.regularSecondaryHours, hasLength(2));
      expect(secondary.currentHours!.periods, hasLength(2));
      expect(
        () => secondary.regularSecondaryHours.add(PlaceOpeningHours()),
        throwsUnsupportedError,
      );
    });

    test('collections are copied and unmodifiable', () {
      final periods = <PlaceOpeningHoursPeriod>[
        const PlaceOpeningHoursPeriod(
          open: PlaceOpeningHoursPoint(day: 1, hour: 9, minute: 0),
        ),
      ];
      final days = <String>['Monday'];
      final hours = PlaceOpeningHours(
        periods: periods,
        weekdayDescriptions: days,
      );
      periods.clear();
      days.clear();
      expect(hours.periods, hasLength(1));
      expect(hours.weekdayDescriptions, <String>['Monday']);
      expect(() => hours.periods.clear(), throwsUnsupportedError);
      expect(() => hours.weekdayDescriptions.add('x'), throwsUnsupportedError);
      expect(
        () => hours.specialDays.add(const PlaceDate(year: 1, month: 1, day: 1)),
        throwsUnsupportedError,
      );
    });
  });

  group('darkIconBackgroundColor', () {
    test('parses, and joins all but not recommended', () {
      final place = PlaceData.fromJson(<String, Object?>{
        'id': 'p',
        'iconBackgroundColor': '#4B2E83',
        'darkIconBackgroundColor': '#B39DDB',
      });
      expect(place.darkIconBackgroundColor, '#B39DDB');
      expect(place.iconBackgroundColor, '#4B2E83');
      expect(
        PlaceData.fromJson(<String, Object?>{
          'id': 'p',
        }).darkIconBackgroundColor,
        isNull,
      );
      expect(
        PlaceField.darkIconBackgroundColor.apiName,
        'darkIconBackgroundColor',
      );
      expect(
        PlaceFieldPresets.all,
        contains(PlaceField.darkIconBackgroundColor),
      );
      for (final preset in <Set<PlaceField>>[
        PlaceFieldPresets.address,
        PlaceFieldPresets.minimal,
        PlaceFieldPresets.recommended,
        PlaceFieldPresets.rich,
      ]) {
        expect(preset, isNot(contains(PlaceField.darkIconBackgroundColor)));
      }
    });
  });

  group('value equality', () {
    test('equal selections, suggestions and places dedupe in a Set', () {
      final token = AutocompleteSessionToken.fromValue('tok');
      PlaceSelection selection() => PlaceSelection(
        suggestion: _suggestion(),
        sessionToken: AutocompleteSessionToken.fromValue('tok'),
        place: _place(),
      );
      expect(selection(), selection());
      expect(selection().hashCode, selection().hashCode);
      expect(<PlaceSelection>{selection(), selection()}, hasLength(1));
      expect(<PlaceSuggestion>{_suggestion(), _suggestion()}, hasLength(1));
      expect(<PlaceData>{_place(), _place()}, hasLength(1));
      expect(<PlaceData, int>{_place(): 1}[_place()], 1);
      expect(token, AutocompleteSessionToken.fromValue('tok'));
      expect(<PlaceSuggestion, String>{_suggestion(): 'a'}[_suggestion()], 'a');
    });

    test('a difference anywhere makes values unequal', () {
      expect(_place(), isNot(_place(name: 'Bar')));
      expect(_suggestion(), isNot(_suggestion(id: 'p2')));
      final a = PlaceSelection(suggestion: _suggestion());
      expect(a, isNot(a.copyWith(place: _place())));
      expect(
        a,
        isNot(
          a.copyWith(sessionToken: AutocompleteSessionToken.fromValue('x')),
        ),
      );
      expect(
        PlaceData(id: 'p', types: const <String>['a']),
        isNot(PlaceData(id: 'p', types: const <String>['b'])),
      );
      // Same fields, different type.
      expect(
        const QuerySuggestion(fullText: StructuredText(text: 'a')),
        isNot(
          const PlaceSuggestion(
            placeId: '',
            placeResourceName: '',
            fullText: StructuredText(text: 'a'),
            primaryText: StructuredText(text: 'a'),
          ),
        ),
      );
    });

    test('collections and nested raw data compare by content', () {
      PlaceData withRaw(int n) => PlaceData(
        id: 'p',
        types: <String>['a', 'b'],
        rawData: <String, Object?>{
          'x': <Object?>[
            1,
            <String, Object?>{'n': n},
          ],
        },
      );
      expect(withRaw(1), withRaw(1));
      expect(withRaw(1).hashCode, withRaw(1).hashCode);
      expect(withRaw(1), isNot(withRaw(2)));
    });

    test('address types and their parts', () {
      PlaceAddressComponent component() => const PlaceAddressComponent(
        longText: 'California',
        shortText: 'CA',
        types: <String>['administrative_area_level_1'],
      );
      expect(component(), component());
      expect(<PlaceAddressComponent>{component(), component()}, hasLength(1));
      expect(component(), isNot(const PlaceAddressComponent(longText: 'x')));
      PlacePostalAddress address(String city) => PlacePostalAddress(
        regionCode: 'US',
        locality: city,
        addressLines: <String>['1 Main St'],
      );
      expect(address('A'), address('A'));
      expect(address('A').hashCode, address('A').hashCode);
      expect(address('A'), isNot(address('B')));
      expect(
        const PlaceViewport(
          northeast: PlaceCoordinates(latitude: 1, longitude: 2),
          southwest: PlaceCoordinates(latitude: 0, longitude: 1),
        ),
        const PlaceViewport(
          northeast: PlaceCoordinates(latitude: 1, longitude: 2),
          southwest: PlaceCoordinates(latitude: 0, longitude: 1),
        ),
      );
    });

    test('toString is short and keeps the session token redacted', () {
      final selection = PlaceSelection(
        suggestion: _suggestion(),
        sessionToken: AutocompleteSessionToken.fromValue('secret-token'),
        place: _place(),
      );
      expect(selection.toString(), 'PlaceSelection(p1, Main St)');
      expect(selection.toString(), isNot(contains('secret-token')));
      expect(
        AutocompleteSessionToken.fromValue('secret-token').toString(),
        isNot(contains('secret-token')),
      );
      expect(_place().toString(), startsWith('PlaceData(id: p1'));
      expect(_place().toString().length, lessThan(120));
      expect(_suggestion().toString(), 'PlaceSuggestion(p1, Main St)');
    });
  });

  group('copyWith on requests', () {
    final location = LocationRestriction.circle(
      center: const PlaceCoordinates(latitude: 1, longitude: 2),
      radiusMeters: 100,
    );

    test('AutocompleteRequest replaces, keeps and clears', () {
      final base = AutocompleteRequest(
        input: 'cof',
        sessionToken: AutocompleteSessionToken.fromValue('s'),
        languageCode: 'en',
        regionCode: 'us',
        inputOffset: 2,
        origin: const PlaceCoordinates(latitude: 1, longitude: 2),
        locationBias: LocationBias.circle(
          center: const PlaceCoordinates(latitude: 1, longitude: 2),
          radiusMeters: 10,
        ),
        includedPrimaryTypes: const <String>['cafe'],
        includeQueryPredictions: true,
      );
      final same = base.copyWith();
      expect(same.input, 'cof');
      expect(same.languageCode, 'en');
      expect(same.locationBias, base.locationBias);
      expect(same.includedPrimaryTypes, <String>['cafe']);
      expect(same.includeQueryPredictions, isTrue);

      final changed = base.copyWith(input: 'coffee', regionCode: 'il');
      expect(changed.input, 'coffee');
      expect(changed.regionCode, 'il');
      expect(changed.languageCode, 'en');

      final cleared = base.copyWith(
        sessionToken: null,
        languageCode: null,
        regionCode: null,
        inputOffset: null,
        origin: null,
        locationBias: null,
        locationRestriction: location,
      );
      expect(cleared.sessionToken, isNull);
      expect(cleared.languageCode, isNull);
      expect(cleared.regionCode, isNull);
      expect(cleared.inputOffset, isNull);
      expect(cleared.origin, isNull);
      expect(cleared.locationBias, isNull);
      expect(cleared.locationRestriction, location);
      cleared.validate();
      expect(() => base.copyWith(languageCode: 5), throwsA(isA<TypeError>()));
    });

    test('PlaceDetailsRequest and TimeZoneRequest and PhotoMediaRequest', () {
      final details =
          PlaceDetailsRequest(
            placeId: 'p',
            languageCode: 'en',
            sessionToken: AutocompleteSessionToken.fromValue('s'),
          ).copyWith(
            placeId: 'q',
            fields: PlaceFieldPresets.minimal,
            languageCode: null,
          );
      expect(details.placeId, 'q');
      expect(details.fields, PlaceFieldPresets.minimal);
      expect(details.languageCode, isNull);
      expect(details.sessionToken, AutocompleteSessionToken.fromValue('s'));
      expect(details.copyWith(sessionToken: null).sessionToken, isNull);

      final zone = TimeZoneRequest(
        location: const PlaceCoordinates(latitude: 1, longitude: 2),
        timestamp: DateTime.utc(2026),
        languageCode: 'en',
      );
      expect(zone.copyWith(timestamp: null).timestamp, isNull);
      expect(zone.copyWith(languageCode: null).languageCode, isNull);
      expect(zone.copyWith().timestamp, DateTime.utc(2026));

      const photo = PhotoMediaRequest(
        name: 'places/a/photos/b',
        maxWidthPx: 100,
        maxHeightPx: 50,
      );
      final photoCopy = photo.copyWith(maxWidthPx: null);
      expect(photoCopy.maxWidthPx, isNull);
      expect(photoCopy.maxHeightPx, 50);
      expect(photo.copyWith(name: 'places/c/photos/d').maxWidthPx, 100);
    });

    test('TextSearchRequest and NearbySearchRequest', () {
      const search = TextSearchRequest(
        textQuery: 'pizza',
        languageCode: 'en',
        includedType: 'restaurant',
        pageSize: 5,
        pageToken: 'next',
        minRating: 4,
        openNow: true,
        strictTypeFiltering: true,
        priceLevels: <PlacePriceLevel>[PlacePriceLevel.moderate],
      );
      final cleared = search.copyWith(
        languageCode: null,
        includedType: null,
        pageToken: null,
        minRating: null,
        openNow: null,
        textQuery: 'sushi',
        priceLevels: const <PlacePriceLevel>[],
      );
      expect(cleared.textQuery, 'sushi');
      expect(cleared.languageCode, isNull);
      expect(cleared.includedType, isNull);
      expect(cleared.pageToken, isNull);
      expect(cleared.minRating, isNull);
      expect(cleared.openNow, isNull);
      expect(cleared.priceLevels, isEmpty);
      expect(cleared.pageSize, 5);
      expect(cleared.strictTypeFiltering, isTrue);
      expect(search.copyWith().minRating, 4);

      final nearby = NearbySearchRequest(
        locationRestriction: location,
        languageCode: 'en',
        maxResultCount: 5,
        includedTypes: const <String>['cafe'],
      );
      final nearbyCopy = nearby.copyWith(
        languageCode: null,
        maxResultCount: null,
        includedTypes: const <String>[],
        excludedTypes: const <String>['bar'],
      );
      expect(nearbyCopy.languageCode, isNull);
      expect(nearbyCopy.maxResultCount, isNull);
      expect(nearbyCopy.includedTypes, isEmpty);
      expect(nearbyCopy.excludedTypes, <String>['bar']);
      expect(nearbyCopy.locationRestriction, location);
      expect(nearby.copyWith().maxResultCount, 5);
    });
  });

  group('immutability of parsed models', () {
    test('mutating the source JSON afterwards changes nothing', () {
      final prediction = <String, Object?>{
        'placeId': 'p1',
        'place': 'places/p1',
        'text': <String, Object?>{
          'text': 'Main',
          'matches': <Object?>[
            <String, Object?>{'startOffset': 0, 'endOffset': 1},
          ],
        },
        'types': <Object?>['route'],
      };
      final suggestion = PlaceSuggestion.fromRestJson(<String, Object?>{
        'placePrediction': prediction,
      });
      (prediction['types']! as List<Object?>).add('x');
      (prediction['text']! as Map<String, Object?>)['text'] = 'changed';
      expect(suggestion.types, <String>['route']);
      expect(suggestion.rawData['types'], <Object?>['route']);
      expect(suggestion.fullText.text, 'Main');
    });

    test('exposed collections throw on mutation', () {
      final suggestion = _suggestion();
      expect(() => suggestion.types.add('x'), throwsUnsupportedError);
      expect(() => suggestion.types[0] = 'x', throwsUnsupportedError);
      expect(() => suggestion.fullText.matches.clear(), throwsUnsupportedError);
      expect(() => suggestion.rawData['k'] = 1, throwsUnsupportedError);
      expect(
        () => (suggestion.rawData['types']! as List<Object?>).add('x'),
        throwsUnsupportedError,
      );

      final query = QuerySuggestion.fromRestJson(<String, Object?>{
        'queryPrediction': <String, Object?>{
          'text': <String, Object?>{'text': 'q'},
        },
      });
      expect(
        () => query.matches.add(const TextMatch(startOffset: 0, endOffset: 1)),
        throwsUnsupportedError,
      );

      final place = _place();
      expect(() => place.types.add('x'), throwsUnsupportedError);
      expect(() => place.types[0] = 'x', throwsUnsupportedError);
      expect(
        () => place.addressComponents.add(place.addressComponents.first),
        throwsUnsupportedError,
      );
      expect(
        () => place.addressComponents.first.types.add('x'),
        throwsUnsupportedError,
      );
      expect(() => place.rawData['k'] = 1, throwsUnsupportedError);
      expect(
        () => place.regularOpeningHours!['openNow'] = false,
        throwsUnsupportedError,
      );

      final address = PlacePostalAddress.fromJson(<String, Object?>{
        'regionCode': 'US',
        'addressLines': <Object?>['a'],
        'recipients': <Object?>['b'],
      });
      expect(() => address.addressLines[0] = 'x', throwsUnsupportedError);
      expect(() => address.recipients.add('x'), throwsUnsupportedError);

      final photo = PlacePhoto.fromJson(<String, Object?>{
        'name': 'places/a/photos/b',
        'authorAttributions': <Object?>[
          <String, Object?>{'displayName': 'Ann'},
        ],
      });
      expect(
        () => photo.authorAttributions.first['displayName'] = 'x',
        throwsUnsupportedError,
      );
      expect(
        () => photo.authors.add(photo.authors.first),
        throwsUnsupportedError,
      );
      expect(
        () => PlacePhotoMedia.fromJson(<String, Object?>{
          'photoUri': 'u',
          'nested': <String, Object?>{},
        }).rawData['k'] = 1,
        throwsUnsupportedError,
      );
      expect(
        () => PlaceTimeZoneData.fromJson(<String, Object?>{
          'timeZoneId': 'x',
        }, timestamp: DateTime.utc(2026)).rawData['k'] = 1,
        throwsUnsupportedError,
      );
    });

    test('collections handed to non-const constructors are copied', () {
      final lines = <PlaceTransitLine>[const PlaceTransitLine(id: 'l')];
      final agency = PlaceTransitAgency(lines: lines);
      lines.clear();
      expect(agency.lines, hasLength(1));
      expect(() => agency.lines.clear(), throwsUnsupportedError);

      final results = <PlaceData>[PlaceData(id: 'p')];
      final page = TextSearchPage(results: results);
      results.clear();
      expect(page.results, hasLength(1));
      expect(() => page.results.clear(), throwsUnsupportedError);
    });
  });
}
