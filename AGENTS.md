# AGENTS.md — `smart_analytics_kit`

## Package Overview
`smart_analytics_kit` is an offline-first Flutter analytics package. It records
product events locally and derives sessions and funnel conversion from them:

- `AnalyticsEvent`: immutable event (`name`, `params`, `timestamp`) with a
  JSON contract used for persistence.
- `AnalyticsSink` (+ `NoopAnalyticsSink`, `MemoryAnalyticsSink`): the **only**
  transport hook. The kit never performs network I/O.
- `AnalyticsClient`: bounded local event store (last 200 events in
  `shared_preferences`), `log()`, `recent`, `byName()`, `clear()`, `exportJson()`.
- `SessionTracker`: timestamp-based session id persisted across restarts,
  `start()` / `heartbeat()` / `end()`, `elapsed`.
- `FunnelDefinition` / `FunnelTracker` / `FunnelProgress`: `funnel_enter` /
  `funnel_step` / `funnel_complete` events in, `entered`, `stepCounts` and
  `conversion` out.
- `EventLogList`: the single widget — a themed view of `client.recent`.

## Guardrails
- **Zero network.** No HTTP client, socket, platform channel or `dart:io`
  network call may ever be added to `lib/` or `test/`. If an app needs to ship
  events, it implements `AnalyticsSink` itself; that is the contract.
- **No hardcoded colours.** Every colour in a widget must come from
  `Theme.of(context)` (`colorScheme` / `textTheme`). A `Color(0x…)` literal is
  only allowed inside `lib/src/*tokens*.dart`, and only for genuine data (e.g.
  a brand swatch) that has no theme role — never in widget code.
- **Dependency floor.** Runtime deps stay `flutter` + `shared_preferences`
  only. No new third-party packages without the Captain's approval.
- **Bounded storage.** The event ring must stay capped (default 200) so the
  kit can never grow a user's preferences file without limit.
- **Tests are the gate.** Use `SharedPreferences.setMockInitialValues({})` for
  storage and inject clocks for anything time-based — tests must be
  deterministic and offline.
- Run `python3 tool/preflight.py`, `flutter analyze --fatal-infos` and
  `flutter test` before pushing shared-surface changes.
