# Changelog

## 0.1.0 - 2026-12-08

Initial release of `smart_analytics_kit` — offline local event + funnel
analytics for Flutter. No network I/O anywhere: transport is the host app's
business through `AnalyticsSink`.

- **`AnalyticsEvent`**: immutable event with `name`, `params` and `timestamp`,
  plus a tolerant `toJson`/`fromJson` persistence contract (a corrupt stored row
  degrades to an empty event instead of throwing).
- **`AnalyticsSink`**: the transport seam. Ships with `NoopAnalyticsSink`
  (default) and `MemoryAnalyticsSink` (tests / debug screens).
- **`AnalyticsClient`**: bounded local event store in `shared_preferences` —
  keeps the last 200 events, synchronous `recent` snapshots, `log()`,
  `byName()`, `clear()`, `reload()`, `exportJson()`, and per-event forwarding to
  the sink. Custom `storageKey` supported.
- **`SessionTracker`**: timestamp-based `sess_…` ids persisted across restarts
  (cold start resumes, `end()` rotates), `start()` / `heartbeat()` / `end()`,
  `elapsed`, `startedAt`, `lastSeenAt`; works in-memory when no prefs.
- **Funnels**: `FunnelDefinition`, `FunnelTracker` (`enter` / `step` /
  `complete` / `walk`) and `FunnelProgress` (`entered`, `completed`,
  `stepCounts`, `conversion`) derived from `funnel_enter` / `funnel_step` /
  `funnel_complete` events — surviving restarts for as long as the events stay
  in the ring. `biggestDropOff()` names the leakiest step.
- **`EventLogList`**: the single widget — a themed, newest-first view of
  `client.recent` built only from `Theme.of(context)` colours.
- **Tests**: 22 tests covering events, persistence, the ring bound, sinks,
  corrupt-storage recovery, sessions across restarts, funnel maths and the
  widget.
