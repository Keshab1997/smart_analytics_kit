import 'package:flutter/material.dart';

import '../analytics_client.dart';
import '../analytics_event.dart';

/// Themed, read-only view of [AnalyticsClient.recent] — newest first.
///
/// Colours come exclusively from `Theme.of(context).colorScheme`/`textTheme`,
/// so the list follows whatever `SmartTheme`/Material theme the host app is
/// using. No hardcoded colour literals live in this widget.
class EventLogList extends StatelessWidget {
  /// Creates the list.
  const EventLogList({
    super.key,
    required this.client,
    this.emptyLabel = 'No events recorded yet',
    this.maxRows = 50,
  });

  /// The store to render.
  final AnalyticsClient client;

  /// Shown when the buffer is empty.
  final String emptyLabel;

  /// Caps rendered rows (the buffer itself keeps up to 200).
  final int maxRows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final events = client.recent.reversed.take(maxRows).toList(growable: false);

    if (events.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            emptyLabel,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: events.length,
      separatorBuilder: (BuildContext context, int index) => Divider(
        height: 1,
        color: colors.outlineVariant,
      ),
      itemBuilder: (BuildContext context, int index) {
        final event = events[index];
        final subset = event.params.entries
            .map((MapEntry<String, Object?> e) => '${e.key}: ${e.value}')
            .join(' · ');
        return ListTile(
          dense: true,
          leading: Icon(Icons.bolt_rounded, size: 20, color: colors.primary),
          title: Text(
            event.name,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: subset.isEmpty
              ? Text(
                  _clockLabel(event),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                )
              : Text(
                  '$subset\n${_clockLabel(event)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
        );
      },
    );
  }

  static String _clockLabel(AnalyticsEvent event) {
    final t = event.timestamp.toLocal();
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    final ss = t.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }
}
