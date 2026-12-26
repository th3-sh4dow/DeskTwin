import 'dart:collection';

/// Rolling percentile latency tracker (p50 / p95 / p99 / max).
/// Reports percentiles instead of misleading averages per report §10.
class LatencySnapshot {
  const LatencySnapshot({
    required this.count,
    required this.lastMs,
    required this.p50Ms,
    required this.p95Ms,
    required this.p99Ms,
    required this.maxMs,
  });

  static const LatencySnapshot empty = LatencySnapshot(
    count: 0,
    lastMs: null,
    p50Ms: null,
    p95Ms: null,
    p99Ms: null,
    maxMs: null,
  );

  final int count;
  final double? lastMs;
  final double? p50Ms;
  final double? p95Ms;
  final double? p99Ms;
  final double? maxMs;
}

class LatencyStats {
  LatencyStats({this.capacity = 200});

  final int capacity;
  final Queue<double> _samples = Queue<double>();
  double? _last;

  void addSampleMs(double ms) {
    if (ms.isNaN || ms.isInfinite || ms < 0) return;
    _last = ms;
    if (_samples.length >= capacity) {
      _samples.removeFirst();
    }
    _samples.addLast(ms);
  }

  void addDuration(Duration duration) {
    addSampleMs(duration.inMicroseconds / 1000.0);
  }

  void clear() {
    _samples.clear();
    _last = null;
  }

  LatencySnapshot snapshot() {
    if (_samples.isEmpty) return LatencySnapshot.empty;
    final sorted = _samples.toList()..sort();
    return LatencySnapshot(
      count: sorted.length,
      lastMs: _last,
      p50Ms: _percentile(sorted, 0.50),
      p95Ms: _percentile(sorted, 0.95),
      p99Ms: _percentile(sorted, 0.99),
      maxMs: sorted.last,
    );
  }

  static double _percentile(List<double> sorted, double p) {
    if (sorted.length == 1) return sorted.first;
    final idx = (p * (sorted.length - 1)).round().clamp(0, sorted.length - 1);
    return sorted[idx];
  }
}
