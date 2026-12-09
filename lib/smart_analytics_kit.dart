/// Offline local event + funnel analytics for Flutter.
///
/// `smart_analytics_kit` is a **local event store**: it records what happened
/// in the app, keeps the last 200 events in `shared_preferences`, tracks
/// sessions across restarts and derives funnel conversion from those events.
///
/// It performs **no network I/O, ever**. Shipping data anywhere is the host
/// app's decision — plug an [AnalyticsSink] in and forward events from there.
///
/// ```dart
/// final client = AnalyticsClient(sink: MyBackendSink());
/// client.log('checkout_started', <String, Object?>{'cart_items': 3});
///
/// final funnels = FunnelTracker(client);
/// funnels.enter('checkout');
/// funnels.step('checkout', 'address');
/// funnels.step('checkout', 'payment');
/// print(funnels.progress('checkout').conversion); // 0.0 — not completed yet
/// ```
library;

export 'src/analytics_client.dart';
export 'src/analytics_event.dart';
export 'src/analytics_sink.dart';
export 'src/funnel.dart';
export 'src/session_tracker.dart';
export 'src/widgets/event_log_list.dart';
