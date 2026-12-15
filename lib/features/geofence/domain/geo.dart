import 'dart:math' as math;

/// Geofence geometry, the same formulas as the server
/// (ERP `src/lib/geofence/geo.ts`). The phone uses them only to show its own
/// status and to decide when to send readings early; entries and exits are
/// worked out on the server.
class GeoPoint {
  const GeoPoint(this.lat, this.lng);
  final double lat;
  final double lng;
}

const earthRadiusM = 6371008.8;

double _rad(double d) => d * math.pi / 180;

/// Great-circle distance in metres (haversine).
double haversine(GeoPoint a, GeoPoint b) {
  final dLat = _rad(b.lat - a.lat);
  final dLng = _rad(b.lng - a.lng);
  final h = math.pow(math.sin(dLat / 2), 2) + math.cos(_rad(a.lat)) * math.cos(_rad(b.lat)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * earthRadiusM * math.asin(math.min(1, math.sqrt(h)));
}

({double x, double y}) _project(GeoPoint origin, GeoPoint p) {
  var dLng = p.lng - origin.lng;
  if (dLng > 180) dLng -= 360;
  if (dLng < -180) dLng += 360;
  return (x: _rad(dLng) * math.cos(_rad(origin.lat)) * earthRadiusM, y: _rad(p.lat - origin.lat) * earthRadiusM);
}

double _segment(double ax, double ay, double bx, double by) {
  final dx = bx - ax;
  final dy = by - ay;
  final len2 = dx * dx + dy * dy;
  final t = len2 == 0 ? 0.0 : (((-ax) * dx + (-ay) * dy) / len2).clamp(0.0, 1.0);
  final px = ax + t * dx;
  final py = ay + t * dy;
  return math.sqrt(px * px + py * py);
}

/// Ray casting; a point on an edge counts as inside.
bool pointInPolygon(GeoPoint p, List<GeoPoint> polygon) {
  if (polygon.length < 3) return false;
  final pts = [for (final q in polygon) _project(p, q)];
  var inside = false;
  for (var i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    final a = pts[i];
    final b = pts[j];
    if (_segment(a.x, a.y, b.x, b.y) < 1e-6) return true;
    if ((a.y > 0) != (b.y > 0) && 0 < (b.x - a.x) * (0 - a.y) / (b.y - a.y) + a.x) inside = !inside;
  }
  return inside;
}

double distanceToPolygonEdge(GeoPoint p, List<GeoPoint> polygon) {
  final pts = [for (final q in polygon) _project(p, q)];
  var best = double.infinity;
  for (var i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    best = math.min(best, _segment(pts[j].x, pts[j].y, pts[i].x, pts[i].y));
  }
  return best;
}

/// Metres to the boundary: negative inside, positive outside.
double signedDistance({required bool circle, required GeoPoint centre, required double radius, required List<GeoPoint> polygon, required GeoPoint p}) {
  if (circle) return haversine(centre, p) - radius;
  final d = distanceToPolygonEdge(p, polygon);
  return pointInPolygon(p, polygon) ? -d : d;
}
