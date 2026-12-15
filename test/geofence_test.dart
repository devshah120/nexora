import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/features/geofence/data/geofence_models.dart';
import 'package:nexora/features/geofence/domain/detector.dart';
import 'package:nexora/features/geofence/domain/geo.dart';

/// Same cases as the server's test/geofence.unit.test.ts: the phone and the
/// server must agree on inside / outside.
void main() {
  const office = GeoPoint(23.0225, 72.5714);
  GeoPoint north(double m) => GeoPoint(office.lat + m / 111195, office.lng);
  const d = 0.0009;
  final square = [
    GeoPoint(office.lat - d, office.lng - d),
    GeoPoint(office.lat - d, office.lng + d),
    GeoPoint(office.lat + d, office.lng + d),
    GeoPoint(office.lat + d, office.lng - d),
  ];

  group('geometry', () {
    test('haversine', () {
      expect(haversine(office, const GeoPoint(19.076, 72.8777)) / 1000, closeTo(441, 5));
      expect(haversine(office, north(100)), closeTo(100, 0.5));
    });

    test('circle and polygon signed distance', () {
      expect(signedDistance(circle: true, centre: office, radius: 100, polygon: const [], p: north(150)), closeTo(50, 0.5));
      expect(pointInPolygon(office, square), isTrue);
      expect(pointInPolygon(north(200), square), isFalse);
      // Nearest edges east / west: 0.0009° × cos(23°) ≈ 92 m.
      expect(signedDistance(circle: false, centre: office, radius: 0, polygon: square, p: office), closeTo(-92, 1));
    });
  });

  group('detector', () {
    const rules = DetectorRules();
    test('needs two readings unless certain, ignores the band and bad accuracy', () {
      var m = const LocalPresence(state: Presence.outside);
      m = stepPresence(m, distance: -10, accuracy: 20, rules: rules);
      expect(m.state, Presence.outside);
      expect(m.changing, isTrue);
      m = stepPresence(m, distance: -12, accuracy: 20, rules: rules);
      expect(m.state, Presence.inside);

      m = stepPresence(m, distance: 10, accuracy: 20, rules: rules); // band
      expect(m.state, Presence.inside);
      expect(m.changing, isFalse);
      m = stepPresence(m, distance: 500, accuracy: 400, rules: rules); // too inaccurate
      expect(m.state, Presence.inside);
      m = stepPresence(m, distance: 400, accuracy: 20, rules: rules); // certain
      expect(m.state, Presence.outside);
    });
  });

  test('reading JSON keeps the original time in UTC', () {
    final r = PendingReading(id: 'abc12345', lat: 1, lng: 2, accuracy: 5, speed: null, heading: null, recordedAt: DateTime.utc(2026, 12, 1, 9, 30), mocked: false);
    expect(r.toJson()['recordedAt'], '2026-12-01T09:30:00.000Z');
    expect(PendingReading.fromJson(r.toJson()).recordedAt.toUtc(), DateTime.utc(2026, 12, 1, 9, 30));
  });
}
