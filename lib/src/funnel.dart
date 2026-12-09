import 'package:flutter/foundation.dart';

import 'analytics_client.dart';
import 'analytics_event.dart';

/// Event names the funnel tracker writes. Three names keep the stored stream
/// self-describing: `funnel_enter`, `funnel_step`, `funnel_complete`.
@immutable
class FunnelEvents {
  const FunnelEvents._();

  /// Fired by [FunnelTracker.enter].
  static const String enter = 'funnel_enter';

  /// Fired by [FunnelTracker.step].
  static const String step = 'funnel_step';

  /// Fired by [FunnelTracker.complete].
  static const String complete = 'funnel_complete';
}

/// Declares a funnel: an ordered list of step ids under one id.
@immutable
class FunnelDefinition {
  /// Creates a funnel definition.
  const FunnelDefinition({required this.id, required this.steps});

  /// Funnel identifier (`checkout`, `onboarding`).
  final String id;

  /// Ordered step ids. The last one is the success state.
  final List<String> steps;

  /// `true` when [steps] is non-empty.
  bool get isValid => steps.isNotEmpty;

  @override
  String toString() => 'FunnelDefinition($id, $steps)';
}

/// Conversion snapshot for one funnel, derived entirely from logged events.
@immutable
class FunnelProgress {
  /// Creates a progress snapshot.
  const FunnelProgress({
    required this.funnelId,
    required this.entered,
    required this.completed,
    required this.stepCounts,
  });

  /// The funnel this snapshot describes,
  final String funnelId;

  /// Number of `funnel_enter` events for this funnel.
  final int entered;

  /// Number of `funnel_complete` events for this funnel.
  final int completed;

  /// `funnel_step` counts keyed by step id, in first-seen order.
  final Map<String, int> stepCounts;

  /// Completion rate in `0.0–1.0`: `completed / entered`, or `0.0` with no
  /// entries. Never exceeds `1.0`.
  double get conversion {
    if (entered <= 0) return 0.0;
    final rate = completed / entered;
    return rate > 1.0 ? 1.0 : rate;
  }

  /// `true` when at least one entry completed the funnel.
  bool get hasConversions => completed > 0;

  @override
  String toString() =>
      'FunnelProgress($funnelId, entered: $entered, completed: $completed, '
      'conversion: ${conversion.toStringAsFixed(2)})';
}

/// Logs funnel lifecycle events to an [AnalyticsClient] and derives progress.
///
/// Nothing extra is stored: [progress] reads the client's event buffer, so a
/// funnel survives app restarts for as long as its events stay in the ring.
class FunnelTracker {
  /// Creates a tracker backed by [client].
  FunnelTracker(this.client);

  /// The store funnel events are written to.
  final AnalyticsClient client;

  /// Records an entry into [funnelId].
  void enter(String funnelId, [Map<String, Object?> params = const <String, Object?>{}]) {
    client.log(FunnelEvents.enter, <String, Object?>{'funnel': funnelId, ...params});
  }

  /// Records [step] of [funnelId]; completing the last declared step is done
  /// with [complete].
  void step(String funnelId, String step) {
    client.log(FunnelEvents.step, <String, Object?>{'funnel': funnelId, 'step': step});
  }

  /// Records successful completion of [funnelId].
  void complete(String funnelId, [Map<String, Object?> params = const <String, Object?>{}]) {
    client.log(FunnelEvents.complete, <String, Object?>{'funnel': funnelId, ...params});
  }

  /// Convenience: entering and walking every step of [definition] in order.
  void walk(FunnelDefinition definition, {int upToStep = -1}) {
    if (!definition.isValid) return;
    enter(definition.id);
    final limit = upToStep < 0
        ? definition.steps.length
        : (upToStep > definition.steps.length ? definition.steps.length : upToStep);
    for (var i = 0; i < limit; i++) {
      step(definition.id, definition.steps[i]);
    }
  }

  /// Derives [FunnelProgress] for [funnelId] from the client's stored events.
  FunnelProgress progress(String funnelId) {
    var entered = 0;
    var completed = 0;
    final stepCounts = <String, int>{};
    for (final AnalyticsEvent event in client.recent) {
      final params = event.params;
      if (params['funnel'] != funnelId) continue;
      switch (event.name) {
        case FunnelEvents.enter:
          entered++;
        case FunnelEvents.complete:
          completed++;
        case FunnelEvents.step:
          final stepId = params['step'];
          if (stepId is String && stepId.isNotEmpty) {
            stepCounts[stepId] = (stepCounts[stepId] ?? 0) + 1;
          }
      }
    }
    return FunnelProgress(
      funnelId: funnelId,
      entered: entered,
      completed: completed,
      stepCounts: Map<String, int>.unmodifiable(stepCounts),
    );
  }

  /// The step id with the biggest drop-off relative to the previous step, or
  /// `null` when the funnel has fewer than two steps with data.
  String? biggestDropOff(FunnelDefinition definition) {
    if (definition.steps.length < 2) return null;
    final counts = progress(definition.id).stepCounts;
    var worstStep = '';
    var worstDrop = 0;
    var previous = progress(definition.id).entered;
    for (final stepId in definition.steps) {
      final reached = counts[stepId] ?? 0;
      final drop = previous - reached;
      if (drop > worstDrop) {
        worstDrop = drop;
        worstStep = stepId;
      }
      previous = reached;
    }
    return worstStep.isEmpty ? null : worstStep;
  }
}
