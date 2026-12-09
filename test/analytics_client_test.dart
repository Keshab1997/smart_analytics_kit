import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_analytics_kit/smart_analytics_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('AnalyticsClient', () {
    test('log records events in order with params', () async {
      final client = AnalyticsClient();
      client.log('app_open');
      client.log('screen_view', <String, Object?>{'screen': 'home'});
      client.log('tap', <String, Object?>{'target': 'cta'});

      expect(client.recent.map((e) => e.name).toList(),
          <String>['app_open', 'screen_view', 'tap']);
      expect(client.recent[1].params['screen'], 'home');
      expect(client.byName('tap').single.params['target'], 'cta');
    });

    test('events persist across client instances', () async {
      final prefs = await SharedPreferences.getInstance();
      final first = AnalyticsClient(prefs: prefs);
      first.log('saved_event', <String, Object?>{'n': 1});
      await Future<void>.delayed(Duration.zero);

      final second = AnalyticsClient(prefs: prefs);
      await second.reload();

      expect(second.recent, hasLength(1));
      expect(second.recent.single.name, 'saved_event');
      expect(second.recent.single.params['n'], 1);
    });

    test('ring buffer keeps only the last maxEvents', () async {
      final client = AnalyticsClient(maxEvents: 3);
      for (var i = 0; i < 6; i++) {
        client.log('e$i');
      }

      expect(client.recent.map((e) => e.name).toList(), <String>['e3', 'e4', 'e5']);
    });

    test('default ring bound is 200', () async {
      final client = AnalyticsClient();
      for (var i = 0; i < 205; i++) {
        client.log('e$i');
      }
      expect(client.recent, hasLength(200));
      expect(client.recent.first.name, 'e5');
      expect(client.recent.last.name, 'e204');
    });

    test('forwards every event to the sink in log order', () async {
      final sink = MemoryAnalyticsSink();
      final client = AnalyticsClient(sink: sink);

      client.log('first');
      client.log('second', <String, Object?>{'k': 'v'});

      expect(sink.events.map((e) => e.name).toList(), <String>['first', 'second']);
      expect(sink.events.last.params['k'], 'v');
    });

    test('clear empties the buffer and storage', () async {
      final prefs = await SharedPreferences.getInstance();
      final client = AnalyticsClient(prefs: prefs);
      client.log('doomed');
      await Future<void>.delayed(Duration.zero);

      await client.clear();

      expect(client.recent, isEmpty);
      expect(prefs.getString(AnalyticsClient.defaultStorageKey), isNull);
    });

    test('a corrupt stored buffer degrades to empty, never throws', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        AnalyticsClient.defaultStorageKey: '{{{not json',
      });
      final prefs = await SharedPreferences.getInstance();
      final client = AnalyticsClient(prefs: prefs);

      expect(client.recent, isEmpty);
      client.log('fresh');
      expect(client.recent.single.name, 'fresh');
    });

    test('exportJson serialises the whole buffer', () async {
      final client = AnalyticsClient();
      client.log('a');
      client.log('b');

      final json = client.exportJson();
      expect(json, contains('"name":"a"'));
      expect(json, contains('"name":"b"'));
    });

    test('custom storageKey is honoured', () async {
      final prefs = await SharedPreferences.getInstance();
      final client = AnalyticsClient(prefs: prefs, storageKey: 'other_key');
      client.log('custom');
      await Future<void>.delayed(Duration.zero);

      expect(prefs.getString('other_key'), isNotNull);
      expect(prefs.getString(AnalyticsClient.defaultStorageKey), isNull);
    });
  });
}
