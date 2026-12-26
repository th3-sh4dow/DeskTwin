/// Hybrid Logical Clock (HLC) for deterministic conflict resolution
/// immune to device wall-clock skew.
class Hlc implements Comparable<Hlc> {
  const Hlc({
    required this.wallMs,
    required this.counter,
    required this.deviceId,
  });

  final int wallMs;
  final int counter;
  final String deviceId;

  static Hlc zero(String deviceId) =>
      Hlc(wallMs: 0, counter: 0, deviceId: deviceId);

  /// Generates the next local HLC event.
  static Hlc tick(Hlc last, String localDeviceId, {int? nowMs}) {
    final physical = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    if (physical > last.wallMs) {
      return Hlc(wallMs: physical, counter: 0, deviceId: localDeviceId);
    }
    return Hlc(
      wallMs: last.wallMs,
      counter: last.counter + 1,
      deviceId: localDeviceId,
    );
  }

  /// Advances local HLC after observing a remote timestamp.
  static Hlc merge(Hlc local, Hlc remote, String localDeviceId, {int? nowMs}) {
    final physical = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final maxWall = [physical, local.wallMs, remote.wallMs].reduce(
      (a, b) => a > b ? a : b,
    );

    int nextCounter;
    if (maxWall == local.wallMs && maxWall == remote.wallMs) {
      nextCounter = (local.counter > remote.counter
              ? local.counter
              : remote.counter) +
          1;
    } else if (maxWall == local.wallMs) {
      nextCounter = local.counter + 1;
    } else if (maxWall == remote.wallMs) {
      nextCounter = remote.counter + 1;
    } else {
      nextCounter = 0;
    }
    return Hlc(wallMs: maxWall, counter: nextCounter, deviceId: localDeviceId);
  }

  /// Total deterministic order: wallMs -> counter -> deviceId.
  @override
  int compareTo(Hlc other) {
    final wallCmp = wallMs.compareTo(other.wallMs);
    if (wallCmp != 0) return wallCmp;
    final cntCmp = counter.compareTo(other.counter);
    if (cntCmp != 0) return cntCmp;
    return deviceId.compareTo(other.deviceId);
  }

  bool isAfter(Hlc other) => compareTo(other) > 0;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'w': wallMs,
        'c': counter,
        'd': deviceId,
      };

  factory Hlc.fromJson(Map<String, dynamic> json) => Hlc(
        wallMs: (json['w'] as num).toInt(),
        counter: (json['c'] as num).toInt(),
        deviceId: json['d'] as String,
      );

  @override
  String toString() => '$wallMs:$counter:$deviceId';

  factory Hlc.parse(String raw) {
    final first = raw.indexOf(':');
    final second = raw.indexOf(':', first + 1);
    if (first <= 0 || second <= first) {
      return Hlc(wallMs: 0, counter: 0, deviceId: raw);
    }
    return Hlc(
      wallMs: int.tryParse(raw.substring(0, first)) ?? 0,
      counter: int.tryParse(raw.substring(first + 1, second)) ?? 0,
      deviceId: raw.substring(second + 1),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Hlc &&
      wallMs == other.wallMs &&
      counter == other.counter &&
      deviceId == other.deviceId;

  @override
  int get hashCode => Object.hash(wallMs, counter, deviceId);
}
