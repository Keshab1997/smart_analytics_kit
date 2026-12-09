# smart_analytics_kit

**Offline local event + funnel analytics for Flutter.** Records what happened in
the app, keeps the last 200 events on device, tracks sessions across restarts
and derives funnel conversion — with **zero network I/O**. Shipping data
anywhere is your app's decision, via a sink.

[![Flutter](https://img.shields.io/badge/Flutter-%3E%3D3.22-blue)](https://flutter.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

## Why

Most analytics SDKs phone home by default. `smart_analytics_kit` gives you the
useful 90% — event capture, session continuity, funnel maths and a debug screen
— as a purely local store with a one-method seam for transport. It is safe on
first launch, safe offline, safe in tests, and safe for privacy-reviewed apps.

```dart
import 'package:smart_analytics_kit/smart_analytics_kit.dart';
```

## Quick start

```dart
// 1. Store events locally (default: no transport).
final client = AnalyticsClient();

client.log('app_open');
client.log('checkout_started', <String, Object?>{'cart_items': 3});

print(client.recent.last.name); // checkout_started

// 2. Optionally ship them yourself — the kit never does.
class MyBackendSink implements AnalyticsSink {
  @override
  void send(AnalyticsEvent event) {
    // your HTTP/Supabase/Firebase call, your retries, your consent gate
  }
}

final shipped = AnalyticsClient(sink: MyBackendSink());

// 3. Sessions survive restarts.
final session = SessionTracker();
session.start();               // resumes the persisted id, or mints sess_…
print(session.elapsed);        // Duration since the session began
await session.end();           // next start() rotates the id

// 4. Funnels are derived from the events themselves.
final funnels = FunnelTracker(client)..enter('checkout');
funnels.step('checkout', 'address');
funnels.step('checkout', 'payment');
funnels.complete('checkout');

final p = funnels.progress('checkout');
print('${p.entered} entered, ${p.completed} done, ${p.conversion * 100}%');
```

Drop the log into any screen — it follows your `Theme` (including `SmartTheme`):

```dart
Scaffold(body: EventLogList(client: client));
```

## API

| Type | Surface |
|---|---|
| `AnalyticsEvent` | `name`, `params` (`Map<String, Object?>`), `timestamp`, `toJson()` / `fromJson()` |
| `AnalyticsSink` | `void send(AnalyticsEvent event)` — implement for your transport. `NoopAnalyticsSink`, `MemoryAnalyticsSink` included |
| `AnalyticsClient` | `AnalyticsClient({String storageKey = 'sa_events', AnalyticsSink? sink})`, `log(name, [params])`, `recent`, `byName(name)`, `clear()`, `reload()`, `exportJson()` — bounded ring, keeps the last **200** events |
| `SessionTracker` | `start()`, `heartbeat()`, `end()`, `sessionId`, `elapsed`, `startedAt`, `lastSeenAt` — timestamp-based id persisted across restarts |
| `FunnelDefinition` | `id`, `steps` (`List<String>`) |
| `FunnelTracker` | `FunnelTracker(client)`, `enter(funnelId, [params])`, `step(funnelId, step)`, `complete(funnelId, [params])`, `walk(definition)`, `progress(funnelId)`, `biggestDropOff(definition)` |
| `FunnelProgress` | `entered`, `completed`, `stepCounts`, `conversion` (`completed / entered`, clamped 0–1) |
| `EventLogList` | Themed `StatelessWidget` rendering `client.recent`, newest first (`maxRows`, `emptyLabel`) |

### Event names the funnel tracker writes

`funnel_enter` · `funnel_step` · `funnel_complete` — each carries a `funnel`
param (and `step` for steps), so the stored stream stays self-describing and
`progress()` can rebuild a funnel from a cold buffer.

## Offline by design

- **No network calls, ever** — no HTTP client, socket or platform channel in
  `lib/`. The kit only touches `shared_preferences`.
- **Bounded storage** — the ring keeps the last 200 events, so preferences can
  never grow without limit.
- **Corruption-tolerant** — an unreadable stored buffer degrades to "no events"
  and the app keeps working.
- **Transport is yours** — implement `AnalyticsSink` when (and only when) you
  want events to leave the device; consent, batching and retries are your call.
- **Theme-native UI** — `EventLogList` uses `Theme.of(context)` only, so it
  matches whatever Material 3 / `SmartTheme` preset the app is using.

## Install

```yaml
dependencies:
  smart_analytics_kit:
    git:
      url: https://github.com/Keshab1997/smart_analytics_kit.git
```

Requires Dart `>=3.4.0 <4.0.0` and Flutter `>=3.22.0`.

## Development

```bash
flutter pub get
python3 tool/preflight.py          # ~1s hygiene check
flutter analyze --fatal-infos
flutter test                       # 22 tests, no network
flutter test --coverage            # CI enforces >= 50% line coverage
```

## License

MIT — see [LICENSE](LICENSE). Copyright (c) 2026 Keshab Sarkar.
