import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'analytics_event.dart';
import 'analytics_sink.dart';

/// Local event store: logs events into a bounded ring buffer in
/// `shared_preferences` and (optionally) forwards them to an [AnalyticsSink].
///
/// - **Bounded**: the last [maxEvents] (200) events are kept; older ones fall
///   off the front, so storage can never grow without limit.
/// - **Offline**: the kit performs no network I/O. Forwarding is the sink's job.
/// - **Cheap**: [log] updates the in-memory list synchronously and persists in
///   the background; [recent] is always immediately readable.
class AnalyticsClient extends ChangeNotifier {
  /// Creates a client.
  ///
  /// [storageKey] is the `shared_preferences` key holding the JSON ring buffer.
  /// [sink] receives every event after it is recorded; omit it for store-only.
  AnalyticsClient({
    this.storageKey = defaultStorageKey,
    AnalyticsSink? sink,
    this.maxEvents = 200,
    SharedPreferences? prefs,
  })  : _sink = sink ?? const NoopAnalyticsSink(),
        _prefs = prefs {
    _events.addAll(_readStored());
  }

  /// Default `shared_preferences` key for the event ring.
  static const String defaultStorageKey = 'sa_events';

  /// The `shared_preferences` key this client reads and writes.
  final String storageKey;

  /// Maximum number of retained events (the ring is trimmed to this length).
  final int maxEvents;

  final AnalyticsSink _sink;
  final List<AnalyticsEvent> _events = <AnalyticsEvent>[];
  SharedPreferences? _prefs;
  DateTime Function() _clock = DateTime.now;

  /// Overrides the clock — tests use it for deterministic timestamps.
  @visibleForTesting
  void debugSetClock(DateTime Function() clock) => _clock = clock;

  /// Stored events, oldest first. Returns an unmodifiable snapshot.
  List<AnalyticsEvent> get recent => List<AnalyticsEvent>.unmodifiable(_events);

  /// Records [name] with optional [params] and forwards it to the sink.
  ///
  /// Persistence happens asynchronously and is safe to leave unawaited.
  void log(String name, [Map<String, Object?> params = const <String, Object?>{}]) {
    final event = AnalyticsEvent(
      name: name,
      params: Map<String, Object?>.unmodifiable(params),
      timestamp: _clock().toUtc(),
    );
    _events.add(event);
    if (_events.length > maxEvents) {
      _events.removeRange(0, _events.length - maxEvents);
    }
    notifyListeners();
    _sink.send(event);
    unawaited(_persist());
  }

  /// Events whose [AnalyticsEvent.name] equals [name], oldest first.
  List<AnalyticsEvent> byName(String name) =>
      _events.where((AnalyticsEvent e) => e.name == name).toList(growable: false);

  /// Drops every stored event (keeps the key, empties the list).
  Future<void> clear() async {
    _events.clear();
    notifyListeners();
    final prefs = await _resolvedPrefs();
    await prefs.remove(storageKey);
  }

  /// Reloads events from storage — use after another isolate/instance wrote.
  Future<void> reload() async {
    _events
      ..clear()
      ..addAll(_readStored());
    notifyListeners();
  }

  // ------------------------------------------------------------------ storage
  Future<SharedPreferences> _resolvedPrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  List<AnalyticsEvent> _readStored() {
    final raw = _prefs?.getString(storageKey);
    return _decode(raw);
  }

  static List<AnalyticsEvent> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return <AnalyticsEvent>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <AnalyticsEvent>[];
      final out = <AnalyticsEvent>[];
      for (final row in decoded) {
        if (row is Map) {
          out.add(AnalyticsEvent.fromJson(<String, Object?>{
            for (final entry in row.entries) entry.key.toString(): entry.value,
          }));
        }
      }
      return out;
    } catch (_) {
      // A corrupt buffer must never break app startup — start clean instead.
      return <AnalyticsEvent>[];
    }
  }

  static String encodeEvents(List<AnalyticsEvent> events) => jsonEncode(
        events.map((AnalyticsEvent e) => e.toJson()).toList(growable: false),
      );

  Future<void> _persist() async {
    final prefs = await _resolvedPrefs();
    await prefs.setString(storageKey, encodeEvents(_events));
  }

  /// The persisted JSON payload for the current buffer (exposed for sinks that
  /// want a single batched blob instead of per-event delivery).
  String exportJson() => encodeEvents(_events);
}
