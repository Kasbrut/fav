import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/theme/app_semantic_colors.dart';
import 'package:fav/features/monitoring/application/peer_display_labels_provider.dart';
import 'package:fav/features/monitoring/domain/connection_session.dart';
import 'package:fav/features/monitoring/presentation/history/history_detail_sheet.dart';
import 'package:fav/features/monitoring/presentation/history/history_format.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

const double _trackHeight = AppSizes.minTouchTarget;
const double _barRadius = AppRadii.badge;

/// A horizontal Gantt-style timeline of connection sessions, one block per
/// peer. Narrow layouts move the name above a full-width track. The
/// name shows the display label, or a short pubkey when the peer is not in
/// the local peers store; a trailing summary shows total connected time.
class ConnectionTimelineChart extends ConsumerWidget {
  /// Creates a [ConnectionTimelineChart].
  const ConnectionTimelineChart({
    required this.serverId,
    required this.sessions,
    required this.windowStart,
    required this.windowEnd,
    super.key,
  });

  /// Server whose peer labels we resolve for display.
  final String serverId;

  /// Sessions clipped to the window — see `serverHistoryProvider`.
  final List<ConnectionSession> sessions;

  /// Inclusive start of the visible window.
  final DateTime windowStart;

  /// Exclusive end of the visible window.
  final DateTime windowEnd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final labels = ref.watch(peerDisplayLabelsProvider(serverId));
    final peers = sortPeersByDisplay(<String>{
      for (final s in sessions) s.peerPublicKey,
    }, labels);
    final byPeer = <String, List<ConnectionSession>>{
      for (final peer in peers) peer: [],
    };
    for (final session in sessions) {
      byPeer[session.peerPublicKey]!.add(session);
    }

    if (peers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Text(
          l10n.historyChartEmpty,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final totalSpanMs = windowEnd.difference(windowStart).inMilliseconds;
    if (totalSpanMs <= 0) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final textSize = MediaQuery.textScalerOf(context).scale(14);
        final labelWidth = constraints.maxWidth >= textSize * 21
            ? textSize * 6.5
            : 0.0;
        final chartWidth = constraints.maxWidth - labelWidth;
        if (chartWidth < 2) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.only(left: labelWidth),
              child: _AxisLabels(
                windowStart: windowStart,
                windowEnd: windowEnd,
                chartWidth: chartWidth,
              ),
            ),
            for (var i = 0; i < peers.length; i++) ...[
              _PeerRow(
                labelWidth: labelWidth,
                displayLabel: peerDisplayLabel(peers[i], labels),
                isFallbackLabel: isPubkeyFallback(peers[i], labels),
                summary: formatDuration(
                  l10n,
                  byPeer[peers[i]]!.fold<Duration>(
                    Duration.zero,
                    (total, s) => total + s.durationUntil(windowEnd),
                  ),
                ),
                serverId: serverId,
                sessions: byPeer[peers[i]]!,
                chartWidth: chartWidth,
                windowStart: windowStart,
                totalSpanMs: totalSpanMs,
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            const _ChartLegend(),
          ],
        );
      },
    );
  }
}

/// A compact legend explaining the bar colours and the RX/TX shorthand, so a
/// first-time viewer knows what the timeline is showing.
class _ChartLegend extends StatelessWidget {
  const _ChartLegend();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final success = context.semantic.success;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xs,
          children: [
            _LegendItem(
              color: theme.colorScheme.primary,
              label: l10n.historyEventDisconnect,
              style: muted,
            ),
            _LegendItem(
              color: success,
              bordered: true,
              label: l10n.historySessionInProgress,
              style: muted,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(l10n.historyLegendBytes, style: muted),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    this.bordered = false,
    this.style,
  });

  final Color color;
  final String label;
  final bool bordered;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
            border: bordered
                ? Border.all(color: Theme.of(context).colorScheme.onSurface)
                : null,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Flexible(child: Text(label, style: style)),
      ],
    );
  }
}

class _PeerRow extends StatelessWidget {
  const _PeerRow({
    required this.labelWidth,
    required this.displayLabel,
    required this.isFallbackLabel,
    required this.summary,
    required this.serverId,
    required this.sessions,
    required this.chartWidth,
    required this.windowStart,
    required this.totalSpanMs,
  });

  final double labelWidth;
  final String displayLabel;
  final bool isFallbackLabel;
  final String summary;
  final String serverId;
  final List<ConnectionSession> sessions;
  final double chartWidth;
  final DateTime windowStart;
  final int totalSpanMs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          displayLabel,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontFamily: monoFamilyFor(isFallback: isFallbackLabel),
            fontFamilyFallback: monoFallbackFor(isFallback: isFallbackLabel),
          ),
        ),
        Text(
          summary,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    final track = SizedBox(
      height: _trackHeight,
      width: chartWidth,
      child: Stack(
        children: [
          for (final x in [-1.0, -.5, 0.0, .5, 1.0])
            Align(
              alignment: Alignment(x, 0),
              child: VerticalDivider(
                width: 1,
                thickness: 1,
                color: theme.colorScheme.outlineVariant,
              ),
            ),
          Center(
            child: Container(
              height: AppSpacing.sm,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(_barRadius),
              ),
            ),
          ),
          for (final session in sessions)
            _SessionBar(
              session: session,
              expandTarget: sessions.length == 1,
              displayLabel: displayLabel,
              serverId: serverId,
              chartWidth: chartWidth,
              windowStart: windowStart,
              totalSpanMs: totalSpanMs,
            ),
        ],
      ),
    );
    if (labelWidth == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [label, track],
      );
    }
    return Row(
      children: [
        SizedBox(
          width: labelWidth,
          child: Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: label,
          ),
        ),
        track,
      ],
    );
  }
}

class _SessionBar extends StatelessWidget {
  const _SessionBar({
    required this.session,
    required this.expandTarget,
    required this.displayLabel,
    required this.serverId,
    required this.chartWidth,
    required this.windowStart,
    required this.totalSpanMs,
  });

  final ConnectionSession session;
  final bool expandTarget;
  final String displayLabel;
  final String serverId;
  final double chartWidth;
  final DateTime windowStart;
  final int totalSpanMs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final windowEnd = windowStart.add(Duration(milliseconds: totalSpanMs));
    final fmt = DateFormat.MMMd(l10n.localeName).add_Hm();
    final endText = session.end == null
        ? l10n.historySessionInProgress
        : fmt.format(session.end!.toLocal());
    final semanticLabel = l10n.historySessionSemantic(
      displayLabel,
      fmt.format(session.start.toLocal()),
      endText,
      formatDuration(l10n, session.durationUntil(windowEnd)),
    );
    final startMs = session.start
        .difference(windowStart)
        .inMilliseconds
        .clamp(0, totalSpanMs);
    final effectiveEnd =
        session.end ?? windowStart.add(Duration(milliseconds: totalSpanMs));
    final endMs = effectiveEnd
        .difference(windowStart)
        .inMilliseconds
        .clamp(startMs, totalSpanMs);

    final width = (chartWidth * ((endMs - startMs) / totalSpanMs)).clamp(
      2.0,
      chartWidth,
    );
    final left = (chartWidth * (startMs / totalSpanMs)).clamp(
      0.0,
      chartWidth - width,
    );
    // Inflating two neighbours can make taps on the first bar open the
    // second. Keep exact intervals in dense rows. The session list offers
    // full-size targets even for intervals shorter than a pixel.
    final target = expandTarget
        ? width
              .clamp(AppSizes.minTouchTarget, double.infinity)
              .clamp(0.0, chartWidth)
        : width;
    final targetLeft = (left - (target - width) / 2).clamp(
      0.0,
      chartWidth - target,
    );
    final color = session.isOpen
        ? context.semantic.success
        : theme.colorScheme.primary;
    return Positioned(
      left: targetLeft,
      width: target,
      top: 0,
      bottom: 0,
      child: Semantics(
        button: true,
        label: semanticLabel,
        child: InkWell(
          onTap: () => showSessionDetails(context, session, serverId),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Positioned(
                left: left - targetLeft,
                width: width,
                child: Container(
                  height: AppSpacing.md,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(_barRadius),
                    border: session.isOpen
                        ? Border.all(color: theme.colorScheme.onSurface)
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AxisLabels extends StatelessWidget {
  const _AxisLabels({
    required this.windowStart,
    required this.windowEnd,
    required this.chartWidth,
  });

  final DateTime windowStart;
  final DateTime windowEnd;
  final double chartWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final span = windowEnd.difference(windowStart);
    final locale = AppLocalizations.of(context)!.localeName;
    final fmt = span > const Duration(days: 1)
        ? DateFormat.Md(locale)
        : DateFormat.Hm(locale);
    final style = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final size = MediaQuery.textScalerOf(context).scale(12);
    final intervals = chartWidth >= size * 20
        ? 4
        : chartWidth >= size * 12
        ? 2
        : 1;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i <= intervals; i++)
          Flexible(
            child: Text(
              fmt.format(windowStart.add(span * i ~/ intervals).toLocal()),
              style: style,
            ),
          ),
      ],
    );
  }
}
