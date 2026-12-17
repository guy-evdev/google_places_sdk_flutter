import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_places_sdk_flutter/google_places_sdk_flutter.dart';
import 'package:google_places_sdk_flutter/src/internal/error_handling.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

typedef _Json = Map<String, Object?>;

PlaceCoordinates _c(double lat, double lng) =>
    PlaceCoordinates(latitude: lat, longitude: lng);

/// Parses [a] twice (distinct instances) and [b] once.
void _valueSemantics(Object? Function(Object?) parse, _Json a, _Json b) {
  expect(parse(a), parse(a));
  expect(parse(a).hashCode, parse(a).hashCode);
  expect(parse(a), isNot(parse(b)));
}

void main() {
  group('coordinates and areas', () {
    test('validate rejects a bad longitude; web and JSON forms', () {
      expect(
        () => _c(0, 181).validate(),
        throwsA(
          isA<PlacesException>().having(
            (e) => e.code,
            'code',
            'invalid_longitude',
          ),
        ),
      );
      expect(_c(1, 2).toWebJson(), <String, Object?>{'lat': 1.0, 'lng': 2.0});
      expect(_c(1, 2).toString(), 'PlaceCoordinates(${1.0}, ${2.0})');
    });

    test('fromJson accepts both key styles, strings and gaps', () {
      expect(
        PlaceCoordinates.fromJson(<String, Object?>{'lat': 1, 'lng': 2}),
        _c(1, 2),
      );
      expect(
        PlaceCoordinates.fromJson(<String, Object?>{
          'latitude': '3.5',
          'longitude': 'x',
        }),
        _c(3.5, 0),
      );
    });

    test('areas serialize for REST and web; viewport compares by value', () {
      final circle = CircleArea(center: _c(1, 2), radiusMeters: 5);
      expect(circle.toWebJson(), <String, Object?>{
        'center': <String, Object?>{'lat': 1.0, 'lng': 2.0},
        'radius': 5.0,
      });
      final rect = RectangleArea(low: _c(1, 2), high: _c(3, 4));
      expect(rect.toRestJson(), <String, Object?>{
        'rectangle': <String, Object?>{
          'low': <String, Object?>{'latitude': 1.0, 'longitude': 2.0},
          'high': <String, Object?>{'latitude': 3.0, 'longitude': 4.0},
        },
      });
      expect(rect.toWebJson(), <String, Object?>{
        'south': 1.0,
        'west': 2.0,
        'north': 3.0,
        'east': 4.0,
      });
      final bias = LocationBias.rectangle(low: _c(1, 2), high: _c(3, 4));
      expect(bias, LocationBias.rectangle(low: _c(1, 2), high: _c(3, 4)));
      expect(bias.area, rect);

      PlaceViewport viewport(double n) =>
          PlaceViewport(northeast: _c(n, 2), southwest: _c(0, 1));
      expect(viewport(1), viewport(1));
      expect(viewport(1), isNot(viewport(2)));
      expect(viewport(1).toJson()['northeast'], <String, Object?>{
        'latitude': 1.0,
        'longitude': 2.0,
      });
    });

    test('PlaceData reads a viewport in either corner naming', () {
      final place = PlaceData.fromJson(<String, Object?>{
        'id': 'p',
        'viewport': <String, Object?>{
          'low': <String, Object?>{'latitude': 1, 'longitude': 2},
          'high': <String, Object?>{'latitude': 3, 'longitude': 4},
        },
      });
      expect(place.viewport!.northeast, _c(3, 4));
      expect(place.viewport!.southwest, _c(1, 2));
      expect(
        PlaceData.fromJson(<String, Object?>{
          'id': 'p',
          'viewport': <String, Object?>{
            'low': <String, Object?>{'latitude': 1, 'longitude': 2},
          },
        }).viewport,
        isNull,
      );
    });
  });

  group('text and suggestions', () {
    test('LocalizedText and StructuredText', () {
      expect(const LocalizedText(text: 'a').toString(), 'LocalizedText(a)');
      expect(
        const LocalizedText(text: 'a', languageCode: 'en').toString(),
        'LocalizedText(a, en)',
      );
      expect(LocalizedText.fromJson('plain').text, 'plain');
      expect(StructuredText.fromJson('plain').text, 'plain');
      expect(
        StructuredText.fromJson('plain').toString(),
        'StructuredText(plain)',
      );
      expect(
        const TextMatch(startOffset: 1, endOffset: 3).toString(),
        'TextMatch(1, 3)',
      );
      final text = StructuredText.fromJson(<String, Object?>{
        'text': 'abc',
        'matches': <Object?>[
          <String, Object?>{'startOffset': 2},
          <String, Object?>{},
        ],
      });
      expect(text.matches, const <TextMatch>[
        TextMatch(startOffset: 2, endOffset: 3),
        TextMatch(startOffset: 0, endOffset: 1),
      ]);
    });

    test('structured format and query suggestions', () {
      final suggestion = PlaceSuggestion.fromRestJson(<String, Object?>{
        'placePrediction': <String, Object?>{
          'placeId': 'p',
          'place': 'places/p',
          'text': <String, Object?>{'text': 'Cafe, Main St'},
          'structuredFormat': <String, Object?>{
            'mainText': <String, Object?>{'text': 'Cafe'},
            'secondaryText': <String, Object?>{'text': 'Main St'},
          },
        },
      });
      expect(suggestion.primaryText.text, 'Cafe');
      expect(suggestion.secondaryText!.text, 'Main St');

      _Json query(String t) => <String, Object?>{
        'queryPrediction': <String, Object?>{
          'text': <String, Object?>{'text': t},
        },
      };
      final a = AutocompleteSuggestion.fromRestJson(query('a'));
      expect(a, AutocompleteSuggestion.fromRestJson(query('a')));
      expect(
        a.hashCode,
        AutocompleteSuggestion.fromRestJson(query('a')).hashCode,
      );
      expect(a, isNot(AutocompleteSuggestion.fromRestJson(query('b'))));
      expect(a.toString(), 'QuerySuggestion(a)');
    });

    test('time zone data and selection', () {
      PlaceTimeZoneData zone(String id) =>
          PlaceTimeZoneData.fromJson(<String, Object?>{
            'timeZoneId': id,
            'dstOffset': 3600,
            'rawOffset': 7200,
          }, timestamp: DateTime.utc(2026));
      expect(zone('a'), zone('a'));
      expect(zone('a').hashCode, zone('a').hashCode);
      expect(zone('a'), isNot(zone('b')));
      expect(zone('a').dstOffset, const Duration(hours: 1));
      final selection = PlaceSelection.fromPlace(PlaceData(id: 'p'));
      expect(selection.hasTimeZone, isFalse);
      expect(selection.copyWith(timeZone: zone('a')).hasTimeZone, isTrue);
    });

    test('address toString', () {
      expect(
        const PlaceAddressComponent(
          longText: 'Main',
          types: <String>['route'],
        ).toString(),
        'PlaceAddressComponent(Main, types: [route])',
      );
      expect(
        const PlacePostalAddress(
          regionCode: 'US',
          locality: 'LA',
          postalCode: '9',
        ).toString(),
        'PlacePostalAddress(US, LA, 9)',
      );
    });
  });

  group('photos, reviews, dates, hours', () {
    test('photo types compare by value', () {
      _valueSemantics(
        PlacePhotoAuthorAttribution.fromJson,
        <String, Object?>{'displayName': 'Ann', 'photoURI': 'u'},
        <String, Object?>{'displayName': 'Bob'},
      );
      expect(
        PlacePhotoAuthorAttribution.fromJson(<String, Object?>{
          'photoURI': 'u',
        }).photoUri,
        'u',
      );
      PlacePhoto photo(String n) => PlacePhoto.fromJson(<String, Object?>{
        'name': n,
        'googleMapsURI': 'g',
        'authorAttributions': <Object?>[
          <String, Object?>{'displayName': 'Ann'},
        ],
      });
      expect(photo('a'), photo('a'));
      expect(photo('a').hashCode, photo('a').hashCode);
      expect(photo('a'), isNot(photo('b')));
      expect(photo('a').googleMapsUri, 'g');
      PlacePhotoMedia media(String n) => PlacePhotoMedia.fromJson(
        <String, Object?>{'name': n, 'photoUri': 'u'},
      );
      expect(media('a'), media('a'));
      expect(media('a'), isNot(media('b')));
    });

    test('PlaceReview parses and compares', () {
      _Json review(String author) => <String, Object?>{
        'authorAttribution': <String, Object?>{'displayName': author},
        'text': <String, Object?>{'text': 'Great', 'languageCode': 'en'},
        'originalText': 'Super',
        'rating': 4,
        'relativePublishTimeDescription': 'a week ago',
        'googleMapsURI': 'g',
      };
      final parsed = PlaceReview.fromJson(review('Ann'));
      expect(parsed.authorName, 'Ann');
      expect(parsed.text.text, 'Great');
      expect(parsed.originalText!.text, 'Super');
      expect(parsed.rating, 4.0);
      expect(parsed.relativePublishTimeDescription, 'a week ago');
      expect(parsed.googleMapsUri, 'g');
      expect(parsed, PlaceReview.fromJson(review('Ann')));
      expect(parsed.hashCode, PlaceReview.fromJson(review('Ann')).hashCode);
      expect(parsed, isNot(PlaceReview.fromJson(review('Bob'))));
      expect(PlaceReview.fromJson(<String, Object?>{}).authorName, '');

      final place = PlaceData.fromJson(<String, Object?>{
        'id': 'p',
        'reviews': <Object?>[review('Ann'), 'junk'],
      });
      expect(place.reviews.single, parsed);
    });

    test('PlaceDate string form and hours toString', () {
      expect(
        PlaceDate.fromJson('2026-12-25'),
        const PlaceDate(year: 2026, month: 12, day: 25),
      );
      expect(
        PlaceDate.fromJson('nope'),
        const PlaceDate(year: 0, month: 0, day: 0),
      );
      expect(
        const PlaceOpeningHoursPoint(day: 1, hour: 9, minute: 5).toString(),
        'PlaceOpeningHoursPoint(1 9:5)',
      );
      expect(
        PlaceOpeningHours(openNow: true).toString(),
        'PlaceOpeningHours(openNow: true, 0 periods)',
      );
    });
  });

  group('place detail value types', () {
    test('simple types compare by value', () {
      _valueSemantics(
        PlacePlusCode.fromJson,
        {'globalCode': 'a'},
        {'globalCode': 'b'},
      );
      _valueSemantics(PlaceTimeZone.fromJson, {'id': 'a'}, {'id': 'b'});
      _valueSemantics(
        PlaceAttribution.fromJson,
        {'provider': 'a'},
        {'provider': 'b'},
      );
      _valueSemantics(
        PlaceResourceReference.fromJson,
        {'id': 'a'},
        {'id': 'b'},
      );
      _valueSemantics(
        PlaceMoney.fromJson,
        {'currencyCode': 'USD', 'units': 5},
        {'currencyCode': 'EUR'},
      );
      _valueSemantics(
        PlacePriceRange.fromJson,
        {
          'startPrice': {'currencyCode': 'USD'},
        },
        {
          'endPrice': {'currencyCode': 'USD'},
        },
      );
      _valueSemantics(
        PlaceTransitIcon.fromJson,
        {'url': 'a'},
        {'nameIncluded': true},
      );
      expect(
        PlaceResourceReference.fromJson({'name': 'places/x'}).resourceName,
        'places/x',
      );
      expect(PlaceAttribution.fromJson({'providerURI': 'u'}).providerUri, 'u');
      final money = PlaceMoney.fromJson({'units': 5, 'nanos': 7.0});
      expect((money.units, money.nanos, money.currencyCode), ('5', 7, ''));
      final icon = PlaceTransitIcon.fromJson({
        'url': 'u',
        'nameIncluded': true,
      });
      expect((icon.url, icon.nameIncluded), ('u', true));
    });

    test('option sets parse both key styles and compare by value', () {
      _valueSemantics(
        PlacePaymentOptions.fromJson,
        {'acceptsNFC': true},
        {'acceptsCashOnly': true},
      );
      expect(
        PlacePaymentOptions.fromJson({'acceptsNFC': true}).acceptsNfc,
        isTrue,
      );
      _valueSemantics(
        PlaceParkingOptions.fromJson,
        {'hasFreeParkingLot': true, 'hasValetParking': true},
        {'paidGarageParking': true},
      );
      final parking = PlaceParkingOptions.fromJson({
        'hasFreeParkingLot': true,
        'hasPaidParkingLot': false,
        'hasFreeStreetParking': true,
        'hasPaidStreetParking': false,
        'hasValetParking': true,
        'hasFreeGarageParking': true,
        'hasPaidGarageParking': false,
      });
      expect(
        <bool?>[
          parking.freeParkingLot,
          parking.paidParkingLot,
          parking.freeStreetParking,
          parking.paidStreetParking,
          parking.valetParking,
          parking.freeGarageParking,
          parking.paidGarageParking,
        ],
        <bool>[true, false, true, false, true, true, false],
      );
      _valueSemantics(
        PlaceAccessibilityOptions.fromJson,
        {'hasWheelchairAccessibleSeating': true},
        {'wheelchairAccessibleEntrance': true},
      );
      expect(
        PlaceAccessibilityOptions.fromJson({
          'hasWheelchairAccessibleSeating': true,
        }).wheelchairAccessibleSeating,
        isTrue,
      );
      _valueSemantics(
        PlaceGoogleMapsLinks.fromJson,
        {'directionsURI': 'a', 'photosUri': 'p'},
        {'reviewsUri': 'r'},
      );
      final links = PlaceGoogleMapsLinks.fromJson({
        'directionsURI': 'd',
        'placeURI': 'p',
        'writeAReviewURI': 'w',
        'reviewsURI': 'r',
        'photosURI': 'ph',
      });
      expect(
        <String?>[
          links.directionsUri,
          links.placeUri,
          links.writeAReviewUri,
          links.reviewsUri,
          links.photosUri,
        ],
        <String>['d', 'p', 'w', 'r', 'ph'],
      );
    });

    test('transit types parse and compare by value', () {
      _Json line(String id) => {
        'id': id,
        'vehicleType': 'BUS',
        'displayName': {'text': 'Line'},
        'shortDisplayName': {'text': 'L'},
        'textColor': '#fff',
        'backgroundColor': '#000',
        'url': 'u',
        'icon': {'url': 'i'},
        'vehicleIcon': {'url': 'v'},
      };
      final parsedLine = PlaceTransitLine.fromJson(line('a'));
      expect(parsedLine.shortDisplayName!.text, 'L');
      expect(parsedLine.vehicleIcon!.url, 'v');
      _valueSemantics(PlaceTransitLine.fromJson, line('a'), line('b'));

      _Json agency(String name) => {
        'displayName': {'text': name},
        'fareURL': 'f',
        'icon': {'url': 'i'},
        'lines': [line('a')],
      };
      expect(PlaceTransitAgency.fromJson(agency('x')).fareUrl, 'f');
      _valueSemantics(PlaceTransitAgency.fromJson, agency('x'), agency('y'));

      _Json stop(String id) => {
        'id': id,
        'location': {'latitude': 1, 'longitude': 2},
        'hasWheelchairAccessibleEntrance': true,
        'displayName': {'text': 's'},
        'platformCode': {'text': '1'},
        'signageText': {'text': 'sig'},
        'stopCode': {'text': 'c'},
      };
      expect(
        PlaceTransitStop.fromJson(stop('a')).wheelchairAccessibleEntrance,
        isTrue,
      );
      expect(PlaceTransitStop.fromJson(stop('a')).location, _c(1, 2));
      _valueSemantics(PlaceTransitStop.fromJson, stop('a'), stop('b'));

      _Json station(String id) => {
        'displayName': {'text': 'St'},
        'agencies': [agency('x')],
        'stops': [stop(id)],
      };
      _valueSemantics(PlaceTransitStation.fromJson, station('a'), station('b'));
      expect(
        PlaceData.fromJson({
          'id': 'p',
          'transitStation': station('a'),
        }).transitStation!.stops.single.id,
        'a',
      );
    });

    test('PlaceData administrativeArea falls back to the postal address', () {
      final place = PlaceData.fromJson({
        'id': 'p',
        'postalAddress': {'regionCode': 'US', 'administrativeArea': 'CA'},
      });
      expect(place.administrativeArea, 'CA');
    });

    test('TextSearchPage compares by value', () {
      TextSearchPage page(String token) => TextSearchPage.fromJson({
        'places': [
          {'id': 'p'},
        ],
        'nextPageToken': token,
        'searchUri': 's',
      });
      expect(page('a'), page('a'));
      expect(page('a').hashCode, page('a').hashCode);
      expect(page('a'), isNot(page('b')));
    });
  });

  group('request validation and serialization', () {
    final bigCircle = LocationRestriction.circle(
      center: _c(1, 2),
      radiusMeters: 10,
    );
    LocationRestriction rect(
      double lowLat,
      double lowLng,
      double highLat,
      double highLng,
    ) => LocationRestriction.rectangle(
      low: _c(lowLat, lowLng),
      high: _c(highLat, highLng),
    );

    void invalid(void Function() fn, String code) => expect(
      fn,
      throwsA(isA<PlacesException>().having((e) => e.code, 'code', code)),
    );

    test('autocomplete and text search serialize a restriction', () {
      final restriction = rect(1, 2, 3, 4);
      final auto = AutocompleteRequest(
        input: 'a',
        locationRestriction: restriction,
      );
      expect(
        auto.toRestJson()['locationRestriction'],
        restriction.area.toRestJson(),
      );
      final search = TextSearchRequest(
        textQuery: 'a',
        locationRestriction: restriction,
      );
      expect(
        search.toRestJson()['locationRestriction'],
        restriction.area.toRestJson(),
      );
    });

    test('text search rejects a circle restriction', () {
      invalid(
        () => TextSearchRequest(
          textQuery: 'a',
          locationRestriction: bigCircle,
        ).validate(),
        'invalid_location_restriction_shape',
      );
    });

    test('rectangles must be non-empty and at most 180 degrees wide', () {
      for (final bad in <LocationRestriction>[
        rect(3, 2, 1, 4), // low latitude above high
        rect(1, 2, 3, 2), // zero width
        rect(1, 180, 3, -180),
        rect(1, -100, 3, 100), // 200 degrees wide
      ]) {
        invalid(
          () => TextSearchRequest(
            textQuery: 'a',
            locationRestriction: bad,
          ).validate(),
          'invalid_rectangle',
        );
      }
      // Full width and antimeridian-crossing rectangles are fine.
      TextSearchRequest(
        textQuery: 'a',
        locationRestriction: rect(1, -180, 3, 180),
      ).validate();
      TextSearchRequest(
        textQuery: 'a',
        locationRestriction: rect(1, 170, 3, -170),
      ).validate();
    });

    test('nearby search validates type lists and result count', () {
      NearbySearchRequest nearby({
        List<String> included = const <String>[],
        List<String> primary = const <String>[],
        List<String> excludedPrimary = const <String>[],
        int? max,
      }) => NearbySearchRequest(
        locationRestriction: bigCircle,
        includedTypes: included,
        includedPrimaryTypes: primary,
        excludedPrimaryTypes: excludedPrimary,
        maxResultCount: max,
      );
      invalid(
        () => nearby(
          included: List<String>.generate(51, (i) => 't$i'),
        ).validate(),
        'too_many_types',
      );
      invalid(
        () => nearby(included: <String>[' ']).validate(),
        'empty_filter_value',
      );
      invalid(() => nearby(max: 21).validate(), 'invalid_max_result_count');
      invalid(() => nearby(max: 0).validate(), 'invalid_max_result_count');
      final json = nearby(
        primary: <String>['cafe'],
        excludedPrimary: <String>['bar'],
      ).toRestJson();
      expect(json['includedPrimaryTypes'], <String>['cafe']);
      expect(json['excludedPrimaryTypes'], <String>['bar']);
    });

    test('fields must not be empty', () {
      invalid(
        () => TextSearchRequest(
          textQuery: 'a',
          fields: <PlaceField>{},
        ).validate(),
        'empty_field_mask',
      );
    });
  });

  group('error handling', () {
    const op = PlacesOperation.autocomplete;
    const timeout = Duration(seconds: 5);

    Future<Object> failure(Future<Object?> Function() run) async {
      try {
        await run();
      } on PlacesException catch (e) {
        return e;
      }
      fail('expected a PlacesException');
    }

    test(
      'an uncancelled token passes the result through and detaches',
      () async {
        final token = PlacesCancellationToken();
        final value = await runPlacesOperation<int>(
          operation: op,
          timeout: timeout,
          action: () async => 7,
          cancellationToken: token,
        );
        expect(value, 7);
        expect(token.debugListenerCount, 0);
      },
    );

    test(
      'cancelling mid-flight and pre-cancelled tokens map to cancellation',
      () async {
        final token = PlacesCancellationToken();
        final pending = Completer<int>();
        final result = failure(
          () => runPlacesOperation<int>(
            operation: op,
            timeout: timeout,
            action: () => pending.future,
            cancellationToken: token,
          ),
        );
        token.cancel();
        expect(
          (await result as PlacesException).kind,
          PlacesErrorKind.cancellation,
        );
        expect(token.debugListenerCount, 0);

        final again = await failure(
          () => runPlacesOperation<int>(
            operation: op,
            timeout: timeout,
            action: () async => 1,
            cancellationToken: token,
          ),
        );
        expect((again as PlacesException).code, 'request_cancelled');
      },
    );

    test(
      'unexpected errors map to the fallback kind with a fitting message',
      () async {
        final expected = <PlacesErrorKind, String>{
          PlacesErrorKind.javascript: 'The Maps JavaScript operation failed.',
          PlacesErrorKind.proxy:
              'The configured Places proxy operation failed.',
          PlacesErrorKind.network: 'The Places network request failed.',
          PlacesErrorKind.unknown: 'The Places operation failed.',
        };
        for (final entry in expected.entries) {
          final e =
              await failure(
                    () => runPlacesOperation<int>(
                      operation: op,
                      timeout: timeout,
                      action: () async => throw StateError('boom'),
                      fallbackKind: entry.key,
                    ),
                  )
                  as PlacesException;
          expect(e.kind, entry.key);
          expect(e.message, entry.value);
          expect(e.metadata['errorType'], 'StateError');
        }
      },
    );

    test(
      'a client failure while sending maps to a retryable network error',
      () async {
        final e =
            await failure(
                  () => sendPlacesHttpRequest(
                    client: MockClient(
                      (_) async => throw http.ClientException('down'),
                    ),
                    method: 'GET',
                    uri: Uri.parse('https://example.test/'),
                    headers: const <String, String>{},
                    operation: op,
                    timeout: timeout,
                  ),
                )
                as PlacesException;
        expect(e.kind, PlacesErrorKind.network);
        expect(e.retryable, isTrue);
      },
    );
  });
}
