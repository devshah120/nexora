/// The phone's copy of the server's entry / exit rules
/// (ERP `src/lib/geofence/detector.ts`), used only to show the status live
/// and to send readings at once when a change looks likely. The server runs
/// the same rules over the same readings and its answer is the record.
enum Presence { unknown, inside, outside }

Presence presenceFrom(String s) => switch (s) {
      'INSIDE' => Presence.inside,
      'OUTSIDE' => Presence.outside,
      _ => Presence.unknown,
    };

class DetectorRules {
  const DetectorRules({this.maxAccuracy = 100, this.exitBuffer = 25, this.confirmReadings = 2});
  final double maxAccuracy;
  final double exitBuffer;
  final int confirmReadings;
}

class LocalPresence {
  const LocalPresence({this.state = Presence.unknown, this.pending, this.pendingCount = 0, this.distance});
  final Presence state;
  final Presence? pending;
  final int pendingCount;

  /// Metres to the boundary at the last reading (negative inside).
  final double? distance;

  /// A change is half-way confirmed: worth sending readings now.
  bool get changing => pending != null;
}

/// One reading against the current state. Returns the new state.
LocalPresence stepPresence(LocalPresence mem, {required double distance, required double? accuracy, required DetectorRules rules}) {
  final acc = accuracy ?? rules.maxAccuracy;
  Presence? reading;
  var certain = false;
  if (acc <= rules.maxAccuracy) {
    if (distance <= 0) {
      reading = Presence.inside;
      certain = distance + acc <= 0;
    } else if (distance >= rules.exitBuffer) {
      reading = Presence.outside;
      certain = distance - acc >= rules.exitBuffer;
    }
  }
  if (reading == null) return LocalPresence(state: mem.state, pending: mem.pending, pendingCount: mem.pendingCount, distance: distance);
  if (reading == mem.state) return LocalPresence(state: mem.state, distance: distance);
  final count = mem.pending == reading ? mem.pendingCount + 1 : 1;
  if (count < rules.confirmReadings.clamp(1, 5) && !certain) return LocalPresence(state: mem.state, pending: reading, pendingCount: count, distance: distance);
  return LocalPresence(state: reading, distance: distance);
}
