import '../models/place_models.dart';

/// Fields the REST `Place` resource has but the Maps JavaScript `Place` class
/// lacks (diffed against the JavaScript reference); requests that include one
/// are served over HTTP on web, never tried on Maps JavaScript first.
const Set<PlaceField> webRestOnlyPlaceFields = {
  PlaceField.name,
  PlaceField.googleMapsTypeLabel,
  PlaceField.movedPlace,
  PlaceField.movedPlaceId,
  PlaceField.entrances,
  PlaceField.navigationPoints,
  PlaceField.darkIconBackgroundColor,
};

/// Maps REST Place field names to their Maps JavaScript Place counterparts.
String webPlaceFieldName(PlaceField field) {
  return switch (field) {
    PlaceField.googleMapsUri => 'googleMapsURI',
    PlaceField.websiteUri => 'websiteURI',
    PlaceField.iconMaskBaseUri => 'svgIconMaskURI',
    PlaceField.delivery => 'hasDelivery',
    PlaceField.dineIn => 'hasDineIn',
    PlaceField.takeout => 'hasTakeout',
    PlaceField.curbsidePickup => 'hasCurbsidePickup',
    PlaceField.reservable => 'isReservable',
    PlaceField.outdoorSeating => 'hasOutdoorSeating',
    PlaceField.liveMusic => 'hasLiveMusic',
    PlaceField.menuForChildren => 'hasMenuForChildren',
    PlaceField.restroom => 'hasRestroom',
    PlaceField.goodForChildren => 'isGoodForChildren',
    PlaceField.goodForGroups => 'isGoodForGroups',
    PlaceField.goodForWatchingSports => 'isGoodForWatchingSports',
    PlaceField.pureServiceAreaBusiness => 'isPureServiceAreaBusiness',
    PlaceField.openingDate => 'futureOpeningDate',
    _ => field.apiName,
  };
}
