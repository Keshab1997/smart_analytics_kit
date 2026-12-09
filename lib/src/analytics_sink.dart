import 'analytics_event.dart';

/// Transport hook — the **only** way data leaves this kit.
///
/// The kit never opens a socket, HTTP client or file handle beyond local
/// storage. When the host app wants events in its own backend (Firebase,
/// Supabase, its own API), it implements this interface and passes it to
/// [AnalyticsClient]; the kit then hands every logged event to [send].
///
/// Implementations own all I/O, retries and batching, and must not throw:
/// a sink failure must never break the calling app's flow.
abstract class AnalyticsSink {
  /// Called once per logged event, in log order.
  void send(AnalyticsEvent event);
}

/// A sink that discards everything — the default when no transport is wired.
class NoopAnalyticsSink implements AnalyticsSink {
  /// Creates a no-op sink.
  const NoopAnalyticsSink();

  @override
  void send(AnalyticsEvent event) {}
}

/// A sink that keeps events in memory — handy for tests and debug screens.
class MemoryAnalyticsSink implements AnalyticsSink {
  /// Creates an in-memory sink.
  MemoryAnalyticsSink();

  final List<AnalyticsEvent> _events = <AnalyticsEvent>[];

  /// Everything sent so far, oldest first.
  List<AnalyticsEvent> get events => List<AnalyticsEvent>.unmodifiable(_events);

  @override
  void send(AnalyticsEvent event) => _events.add(event);
}
