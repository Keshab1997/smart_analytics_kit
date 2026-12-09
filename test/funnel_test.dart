import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_analytics_kit/smart_analytics_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  const checkout = FunnelDefinition(
    id: 'checkout',
    steps: <String>['address', 'payment', 'confirm'],
  );

  group('FunnelTracker', () {
    test('enter → step → complete yields correct counts and conversion', () {
      final client = AnalyticsClient();
      final funnels = FunnelTracker(client);

      funnels.enter('checkout');
      funnels.step('checkout', 'address');
      funnels.step('checkout', 'payment');
      funnels.step('checkout', 'confirm');
      funnels.complete('checkout');

      final progress = funnels.progress('checkout');
      expect(progress.funnelId, 'checkout');
      expect(progress.entered, 1);
      expect(progress.completed, 1);
      expect(progress.conversion, 1.0);
      expect(progress.hasConversions, isTrue);
      expect(progress.stepCounts, <String, int>{
        'address': 1,
        'payment': 1,
        'confirm': 1,
      });
    });

    test('conversion is completed / entered across multiple entries', () {
      final client = AnalyticsClient();
      final funnels = FunnelTracker(client);

      for (var i = 0; i < 4; i++) {
        funnels.enter('checkout');
      }
      funnels.step('checkout', 'address');
      funnels.complete('checkout');

      final progress = funnels.progress('checkout');
      expect(progress.entered, 4);
      expect(progress.completed, 1);
      expect(progress.conversion, 0.25);
      expect(progress.stepCounts['address'], 1);
    });

    test('conversion is 0 with no entries and never exceeds 1.0', () {
      final client = AnalyticsClient();
      final funnels = FunnelTracker(client);

      expect(funnels.progress('never_seen').conversion, 0.0);
      expect(funnels.progress('never_seen').entered, 0);
      expect(funnels.progress('never_seen').hasConversions, isFalse);

      // Completion without any entry has no denominator to divide by, so the
      // rate stays 0.0 (never NaN, never > 1.0) while the count is recorded.
      funnels.complete('orphan');
      funnels.complete('orphan');
      final orphan = funnels.progress('orphan');
      expect(orphan.entered, 0);
      expect(orphan.completed, 2);
      expect(orphan.conversion, 0.0);
      expect(orphan.conversion, lessThanOrEqualTo(1.0));
    });

    test('funnels are isolated by id and ignore unrelated events', () {
      final client = AnalyticsClient();
      final funnels = FunnelTracker(client);

      funnels.enter('checkout');
      funnels.enter('onboarding');
      funnels.step('onboarding', 'welcome');
      client.log('funnel_enter'); // no funnel param → ignored
      client.log('funnel_enter', <String, Object?>{'funnel': 'other'});

      expect(funnels.progress('checkout').entered, 1);
      expect(funnels.progress('onboarding').entered, 1);
      expect(funnels.progress('onboarding').stepCounts, <String, int>{'welcome': 1});
      expect(FunnelEvents.enter, 'funnel_enter');
      expect(FunnelEvents.step, 'funnel_step');
      expect(FunnelEvents.complete, 'funnel_complete');
    });

    test('walk enters and records the requested prefix of steps', () {
      final client = AnalyticsClient();
      final funnels = FunnelTracker(client);

      funnels.walk(checkout, upToStep: 2);
      expect(funnels.progress('checkout').stepCounts.keys.toList(),
          <String>['address', 'payment']);

      funnels.walk(checkout);
      final full = funnels.progress('checkout');
      expect(full.entered, 2);
      expect(full.stepCounts['confirm'], 1);
    });

    test('biggestDropOff identifies the worst step', () {
      final client = AnalyticsClient();
      final funnels = FunnelTracker(client);

      funnels.enter('checkout');
      funnels.step('checkout', 'address');
      funnels.step('checkout', 'payment');
      funnels.enter('checkout');
      funnels.step('checkout', 'address');

      // entered=2 → address reached 2, payment reached 1 → drop at payment.
      expect(funnels.biggestDropOff(checkout), 'payment');
      expect(
        funnels.biggestDropOff(const FunnelDefinition(id: 'x', steps: <String>['only'])),
        isNull,
      );
    });

    test('progress survives a restart because it is derived from the buffer',
        () async {
      final prefs = await SharedPreferences.getInstance();
      final client = AnalyticsClient(prefs: prefs);
      FunnelTracker(client)
        ..enter('checkout')
        ..complete('checkout');
      await Future<void>.delayed(Duration.zero);

      final reloaded = AnalyticsClient(prefs: prefs);
      await reloaded.reload();

      final progress = FunnelTracker(reloaded).progress('checkout');
      expect(progress.entered, 1);
      expect(progress.completed, 1);
      expect(progress.conversion, 1.0);
    });
  });
}
