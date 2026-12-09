import 'package:flutter_test/flutter_test.dart';
import 'package:smart_analytics_kit/smart_analytics_kit.dart';

void main() {
  group('AnalyticsEvent', () {
    test('carries name, params and timestamp', () {
      final ts = DateTime.utc(2026, 12, 8, 10, 30);
      final event = AnalyticsEvent(
        name: 'checkout_started',
        params: <String, Object?>{'cart_items': 3, 'coupon': null},
        timestamp: ts,
      );

      expect(event.name, 'checkout_started');
      expect(event.params['cart_items'], 3);
      expect(event.params.containsKey('coupon'), isTrue);
      expect(event.timestamp, ts);
    });

    test('json round-trips name, params and timestamp', () {
      final event = AnalyticsEvent(
        name: 'payment_ok',
        params: <String, Object?>{'amount': 499.5, 'upi': true},
        timestamp: DateTime.utc(2026, 1, 2, 3, 4, 5),
      );

      final restored = AnalyticsEvent.fromJson(event.toJson());

      expect(restored.name, event.name);
      expect(restored.params, event.params);
      expect(restored.timestamp, event.timestamp);
      expect(restored, event);
    });

    test('fromJson survives corrupt rows instead of throwing', () {
      final restored = AnalyticsEvent.fromJson(<String, Object?>{
        'params': 'not-a-map',
        'ts': 'not-an-int',
      });

      expect(restored.name, '');
      expect(restored.params, isEmpty);
      expect(restored.timestamp.millisecondsSinceEpoch, 0);
    });

    test('params are exposed read-only', () {
      final event = AnalyticsEvent(
        name: 'x',
        params: <String, Object?>{'a': 1},
        timestamp: DateTime.utc(2026),
      );
      expect(
        () => event.readOnlyParams['b'] = 2,
        throwsUnsupportedError,
      );
    });
  });
}
