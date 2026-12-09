import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_analytics_kit/smart_analytics_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('SessionTracker', () {
    test('start creates a timestamp-based id and zero elapsed', () async {
      final now = DateTime.utc(2026, 12, 8, 9);
      final tracker = await _tracker(now);
      await tracker.load();

      final id = tracker.start();

      expect(id, startsWith('sess_'));
      expect(tracker.sessionId, id);
      expect(tracker.startedAt, now);
      expect(tracker.elapsed, Duration.zero);
    });

    test('elapsed grows with the clock and heartbeat refreshes lastSeenAt',
        () async {
      var now = DateTime.utc(2026, 12, 8, 9);
      final prefs = await SharedPreferences.getInstance();
      final tracker = SessionTracker(prefs: prefs, clock: () => now);

      final id = tracker.start();
      now = now.add(const Duration(minutes: 5));
      expect(tracker.elapsed, const Duration(minutes: 5));

      tracker.heartbeat();
      expect(tracker.sessionId, id);
      expect(tracker.lastSeenAt, now);
    });

    test('a new tracker resumes the persisted session across restarts', () async {
      final prefs = await SharedPreferences.getInstance();
      final first = SessionTracker(prefs: prefs, clock: () => DateTime.utc(2026, 12, 8, 9));
      final id = first.start();

      final second = SessionTracker(prefs: prefs, clock: () => DateTime.utc(2026, 12, 8, 9, 30));
      await second.load();
      final resumed = second.start();

      expect(resumed, id, reason: 'cold start must resume, not rotate');
      expect(second.sessionId, id);
      expect(second.elapsed, const Duration(minutes: 30));
    });

    test('end clears the session so the next start rotates the id', () async {
      final prefs = await SharedPreferences.getInstance();
      var now = DateTime.utc(2026, 12, 8, 9);
      final tracker = SessionTracker(prefs: prefs, clock: () => now);
      final firstId = tracker.start();

      await tracker.end();
      expect(tracker.sessionId, isNull);
      expect(tracker.elapsed, isNull);

      now = now.add(const Duration(minutes: 1));
      final secondId = tracker.start();

      expect(secondId, isNot(firstId));
      expect(secondId, startsWith('sess_'));
    });

    test('heartbeat without a session starts one', () async {
      final tracker = await _tracker(DateTime.utc(2026, 12, 8, 9));
      await tracker.load();
      expect(tracker.sessionId, isNull);

      tracker.heartbeat();

      expect(tracker.sessionId, isNotNull);
      expect(tracker.elapsed, Duration.zero);
    });

    test('works without SharedPreferences too (in-memory fallback)', () {
      final tracker = SessionTracker(clock: () => DateTime.utc(2026, 12, 8, 9));
      final id = tracker.start();

      expect(tracker.sessionId, id);
      expect(tracker.elapsed, Duration.zero);
    });
  });
}

Future<SessionTracker> _tracker(DateTime now) async {
  final prefs = await SharedPreferences.getInstance();
  return SessionTracker(prefs: prefs, clock: () => now);
}
