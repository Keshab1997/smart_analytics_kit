import 'package:flutter/foundation.dart';

/// A single recorded product-analytics event.
///
/// Immutable and JSON-round-trippable: the kit stores these as JSON strings in
/// `shared_preferences`, so [toJson]/[fromJson] are the persistence contract.
@immutable
class AnalyticsEvent {
  /// Creates an event. Prefer [AnalyticsClient.log] so the event is persisted.
  const AnalyticsEvent({
    required this.name,
    this.params = const <String, Object?>{},
    required this.timestamp,
  });

  /// Stable event name, conventionally `snake_case` (`checkout_started`).
  final String name;

  /// Arbitrary event payload. Values must be JSON-encodable (null, bool, num,
  /// String, List or Map) — anything else is dropped at persistence time.
  final Map<String, Object?> params;

  /// When the event was recorded (UTC, millisecond precision).
  final DateTime timestamp;

  /// The params as a read-only view.
  Map<String, Object?> get readOnlyParams => Map<String, Object?>.unmodifiable(params);

  /// JSON-safe map for persistence and custom sinks.
  Map<String, Object?> toJson() => <String, Object?>{
        'name': name,
        'params': params,
        'ts': timestamp.toUtc().millisecondsSinceEpoch,
      };

  /// Rebuilds an event from [toJson] output. Unknown shapes degrade to an empty
  /// param map rather than throwing — a corrupt stored row must never break the
  /// app's own startup.
  factory AnalyticsEvent.fromJson(Map<String, Object?> json) {
    final rawParams = json['params'];
    final rawTs = json['ts'];
    return AnalyticsEvent(
      name: json['name'] as String? ?? '',
      params: rawParams is Map
          ? <String, Object?>{
              for (final entry in rawParams.entries)
                entry.key.toString(): entry.value,
            }
          : const <String, Object?>{},
      timestamp: rawTs is int
          ? DateTime.fromMillisecondsSinceEpoch(rawTs, isUtc: true)
          : DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  @override
  String toString() => 'AnalyticsEvent($name, $params, $timestamp)';

  @override
  bool operator ==(Object other) =>
      other is AnalyticsEvent &&
      other.name == name &&
      other.timestamp == timestamp &&
      mapEquals(other.params, params);

  @override
  int get hashCode => Object.hash(name, timestamp, params.length);
}
