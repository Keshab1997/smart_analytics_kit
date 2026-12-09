import 'dart:async';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Tracks an app session across restarts: id, start time, last heartbeat.
///
/// The id and start time are persisted in `shared_preferences`, so a cold start
/// **resumes** the same session (the app was backgrounded/killed, not logged
/// out) until [end] is called. Ids are timestamp-based and collision-resistant
/// without depending on `uuid`.
class SessionTracker {
  /// Creates a tracker.
  ///
  /// Pass [prefs] in tests, or let it lazily resolve `SharedPreferences`.
  SessionTracker({
    this.storageKey = defaultStorageKey,
    SharedPreferences? prefs,
    DateTime Function()? clock,
  })  : _prefs = prefs,
        _clock = clock ?? DateTime.now;

  /// Default `shared_preferences` key prefix.
  static const String defaultStorageKey = 'sa_session';

  /// Key prefix; `_id`, `_start`, `_beat` suffixes hang off it.
  final String storageKey;

  SharedPreferences? _prefs;
  final DateTime Function() _clock;

  static final Random _rng = Random();
  String? _memoryId;
  DateTime? _memoryStart;
  DateTime? _memoryBeat;

  String get _idKey => '${storageKey}_id';
  String get _startKey => '${storageKey}_start';
  String get _beatKey => '${storageKey}_beat';

  /// The current session id, or `null` before the first [start].
  String? get sessionId {
    final prefs = _prefs;
    if (prefs == null) return _memoryId;
    return prefs.getString(_idKey) ?? _memoryId;
  }

  /// Time since the session started, or `null` when no session is active.
  Duration? get elapsed {
    final started = _startedAt;
    if (started == null) return null;
    final delta = _clock().difference(started);
    return delta.isNegative ? Duration.zero : delta;
  }

  /// When the current session started, or `null`.
  DateTime? get startedAt => _startedAt;

  /// Time of the last [heartbeat] (or [start]), or `null`.
  DateTime? get lastSeenAt => _beatAt;

  DateTime? get _startedAt {
    final prefs = _prefs;
    final ms = prefs?.getInt(_startKey) ?? _memoryStart?.millisecondsSinceEpoch;
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  DateTime? get _beatAt {
    final prefs = _prefs;
    final ms = prefs?.getInt(_beatKey) ?? _memoryBeat?.millisecondsSinceEpoch;
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  /// Starts a session, or resumes the persisted one.
  ///
  /// Returns the active session id. Safe to call on every launch.
  String start() {
    final existingId = sessionId;
    final existingStart = _startedAt;
    if (existingId != null && existingStart != null) {
      heartbeat();
      return existingId;
    }
    final now = _clock().toUtc();
    final id = _newId(now);
    _write(_idKey, id);
    _writeInt(_startKey, now.millisecondsSinceEpoch);
    _writeInt(_beatKey, now.millisecondsSinceEpoch);
    return id;
  }

  /// Marks activity; refreshes [lastSeenAt] and restarts the session if none.
  void heartbeat() {
    if (sessionId == null) {
      start();
      return;
    }
    _writeInt(_beatKey, _clock().toUtc().millisecondsSinceEpoch);
  }

  /// Ends the session: clears id, start and heartbeat.
  Future<void> end() async {
    _memoryId = null;
    _memoryStart = null;
    _memoryBeat = null;
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.remove(_idKey);
    await prefs.remove(_startKey);
    await prefs.remove(_beatKey);
  }

  /// Loads persisted state so [sessionId] is available before [start].
  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  // -------------------------------------------------------------------- guts
  static String _newId(DateTime now) {
    final stamp = now.millisecondsSinceEpoch.toRadixString(36);
    final salt = _rng.nextInt(1 << 20).toRadixString(36).padLeft(4, '0');
    return 'sess_${stamp}_$salt';
  }

  void _write(String key, String value) {
    if (_prefs == null) {
      if (key == _idKey) _memoryId = value;
      return;
    }
    unawaited(_prefs!.setString(key, value));
  }

  void _writeInt(String key, int value) {
    if (_prefs == null) {
      final dt = DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
      if (key == _startKey) _memoryStart = dt;
      if (key == _beatKey) _memoryBeat = dt;
      return;
    }
    unawaited(_prefs!.setInt(key, value));
  }
}
