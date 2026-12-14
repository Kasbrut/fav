import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/detail_row.dart';
import 'package:fav/features/monitoring/application/peer_display_labels_provider.dart';
import 'package:fav/features/monitoring/domain/connection_session.dart';
import 'package:fav/features/monitoring/domain/peer_event.dart';
import 'package:fav/features/monitoring/presentation/history/history_format.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Shows one event, omitting traffic when neither counter has a value.
void showEventDetails(BuildContext context, PeerEvent event) {
  _showHistoryDetails(
    context,
    serverId: event.serverId,
    peerKey: event.peerPublicKey,
    rows: (l10n, fmt) => [
      DetailRow(
        label: l10n.historyFilterEventTypeLabel,
        value: event.type == PeerEventType.connect
            ? l10n.historyEventConnect
            : l10n.historyEventDisconnect,
      ),
      DetailRow(
        label: l10n.historyEventTimeLabel,
        value: fmt.format(event.serverTimestamp.toLocal()),
      ),
    ],
    traffic: event.rx > 0 || event.tx > 0 ? (rx: event.rx, tx: event.tx) : null,
  );
}

/// Shows the session interval and totals, including zero-byte sessions.
void showSessionDetails(
  BuildContext context,
  ConnectionSession session,
  String serverId,
) {
  _showHistoryDetails(
    context,
    serverId: serverId,
    peerKey: session.peerPublicKey,
    rows: (l10n, fmt) => [
      DetailRow(
        label: l10n.historySessionStartLabel,
        value: fmt.format(session.start.toLocal()),
      ),
      DetailRow(
        label: l10n.historySessionEndLabel,
        value: session.end == null
            ? l10n.historySessionInProgress
            : fmt.format(session.end!.toLocal()),
      ),
      DetailRow(
        label: l10n.historySessionDurationLabel,
        value: formatDuration(
          l10n,
          session.durationUntil(DateTime.now().toUtc()),
        ),
      ),
    ],
    traffic: (rx: session.rxBytes, tx: session.txBytes),
  );
}

void _showHistoryDetails(
  BuildContext context, {
  required String serverId,
  required String peerKey,
  required List<DetailRow> Function(AppLocalizations, DateFormat) rows,
  required ({int rx, int tx})? traffic,
}) {
  // The modal route may be above the history screen's provider scope.
  final container = ProviderScope.containerOf(context, listen: false);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => UncontrolledProviderScope(
      container: container,
      child: Consumer(
        builder: (context, ref, _) {
          final labels = ref.watch(peerDisplayLabelsProvider(serverId));
          final fallback = isPubkeyFallback(peerKey, labels);
          final theme = Theme.of(context);
          final l10n = AppLocalizations.of(context)!;
          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    peerDisplayLabel(peerKey, labels),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontFamily: monoFamilyFor(isFallback: fallback),
                      fontFamilyFallback: monoFallbackFor(isFallback: fallback),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ...rows(l10n, DateFormat.yMMMd().add_Hms()),
                  if (traffic != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    HistoryTraffic(rx: traffic.rx, tx: traffic.tx),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// Localized transfer counters shared by log rows and history details.
class HistoryTraffic extends StatelessWidget {
  /// Displays received and transmitted byte counts.
  const HistoryTraffic({required this.rx, required this.tx, super.key});

  /// Received bytes.
  final int rx;

  /// Transmitted bytes.
  final int tx;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      AppLocalizations.of(
        context,
      )!.historyBytesPair(formatBytes(rx), formatBytes(tx)),
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
