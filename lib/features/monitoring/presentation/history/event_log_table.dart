import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/theme/app_semantic_colors.dart';
import 'package:fav/core/utils/relative_time.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/features/monitoring/application/peer_display_labels_provider.dart';
import 'package:fav/features/monitoring/domain/peer_event.dart';
import 'package:fav/features/monitoring/presentation/history/history_detail_sheet.dart';
import 'package:fav/features/monitoring/presentation/history/history_format.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// How many rows are built up front before the user expands. Bounds the
/// build cost on busy servers without hiding anything: the rest is one tap
/// away behind a "Show older events" button.
const int _initialLogLimit = 100;

/// Filterable list of [PeerEvent]s rendered as one row each, capped to the
/// most recent [_initialLogLimit] until the user asks for older ones.
class EventLogTable extends ConsumerStatefulWidget {
  /// Creates an [EventLogTable].
  const EventLogTable({
    required this.serverId,
    required this.events,
    super.key,
  });

  /// Server whose peer labels we resolve for display.
  final String serverId;

  /// Events to render, already filtered and ordered (newest first).
  final List<PeerEvent> events;

  @override
  ConsumerState<EventLogTable> createState() => _EventLogTableState();
}

class _EventLogTableState extends ConsumerState<EventLogTable> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final events = widget.events;
    if (events.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Text(
          l10n.historyLogEmpty,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    final labels = ref.watch(peerDisplayLabelsProvider(widget.serverId));
    final fmt = DateFormat.MMMd(l10n.localeName).add_Hms();
    final showAll = _showAll || events.length <= _initialLogLimit;
    final visible = showAll
        ? events
        : events.take(_initialLogLimit).toList(growable: false);
    return AppGroup(
      children: [
        for (final event in visible)
          _LogRow(
            event: event,
            displayLabel: peerDisplayLabel(event.peerPublicKey, labels),
            isFallbackLabel: isPubkeyFallback(event.peerPublicKey, labels),
            l10n: l10n,
            fmt: fmt,
          ),
        if (!showAll)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _showAll = true),
                child: Text(
                  l10n.historyLogShowOlder(events.length - _initialLogLimit),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({
    required this.event,
    required this.displayLabel,
    required this.isFallbackLabel,
    required this.l10n,
    required this.fmt,
  });

  final PeerEvent event;
  final String displayLabel;
  final bool isFallbackLabel;
  final AppLocalizations l10n;
  final DateFormat fmt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isConnect = event.type == PeerEventType.connect;
    final color = isConnect
        ? context.semantic.success
        : theme.colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: () => showEventDetails(context, event),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.sm,
          horizontal: AppSpacing.lg,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isConnect ? Icons.wifi : Icons.logout,
              size: AppSizes.statusIcon,
              color: color,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$displayLabel · '
                    '${relativeTime(l10n, event.serverTimestamp)}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontFamily: monoFamilyFor(isFallback: isFallbackLabel),
                      fontFamilyFallback: monoFallbackFor(
                        isFallback: isFallbackLabel,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: AppSpacing.sm,
                      children: [
                        Text(
                          isConnect
                              ? l10n.historyEventConnect
                              : l10n.historyEventDisconnect,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: color,
                          ),
                        ),
                        Text(
                          fmt.format(event.serverTimestamp.toLocal()),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (event.rx > 0 || event.tx > 0)
                    HistoryTraffic(rx: event.rx, tx: event.tx),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
