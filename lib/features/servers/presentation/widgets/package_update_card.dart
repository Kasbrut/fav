import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_banner.dart';
import 'package:fav/core/widgets/app_card.dart';
import 'package:fav/core/widgets/detail_row.dart';
import 'package:fav/core/widgets/expandable_details.dart';
import 'package:fav/features/servers/application/package_check.dart';
import 'package:fav/features/servers/data/package_simulation.dart';
import 'package:fav/features/servers/data/package_updates.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Read-only snapshot from the same SSH session as system information.
class PackageUpdateCard extends ConsumerWidget {
  /// Creates the package section for one installation.
  const PackageUpdateCard({required this.scope, super.key});

  /// Identifies the host and installation whose snapshot can be shown.
  final PackageScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final check = ref.watch(packageCheckProvider(scope));
    final data = check?.data;
    final age = data?.indexAge;
    final local = MaterialLocalizations.of(context);
    String date(DateTime instant) {
      final time = instant.toLocal();
      final hour = local.formatTimeOfDay(
        TimeOfDay.fromDateTime(time),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );
      return '${local.formatShortDate(time)} · $hour';
    }

    String version(MapEntry<String, String?> entry) {
      final installed = entry.value;
      if (installed == null) return t.packageAbsent;
      final candidate = data?.candidates[entry.key] ?? t.packageUnknown;
      return '$installed → $candidate';
    }

    final refreshed = age == null ? null : check!.checkedAt.subtract(age);
    final stale =
        refreshed != null &&
        DateTime.now().toUtc().difference(refreshed) > PackagePolicy.maxAge;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t.packageVersions,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          if (check == null)
            Text('↓ ${t.actionReprobe}')
          else ...[
            Text('${t.aptChecked} · ${date(check.checkedAt)}'),
            if (data == null)
              Text(t.packageUnknown)
            else ...[
              if (data.newer.isNotEmpty)
                Text(
                  '${t.aptNewer} · ${data.newer.join(', ')}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              if (data.partial) Text(t.aptPartial),
              if (refreshed == null)
                Text(t.aptUnknown)
              else ...[
                Text('${t.aptRefreshed} · ${date(refreshed)}'),
                if (stale)
                  Text(t.aptOld)
                else if (!data.partial && data.newer.isEmpty)
                  Text(t.aptNone),
              ],
              if (data.newer.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                _SimulationSummary(
                  outcome: stale
                      ? PackageSimulation.incomplete
                      : check.simulation,
                  shared: data.newer.any(
                    (name) => name != 'wireguard' && name != 'wireguard-tools',
                  ),
                ),
              ],
              ExpandableDetails(
                title: t.aptLegend,
                children: [
                  for (final entry in data.installed.versions.entries)
                    DetailRow(label: entry.key, value: version(entry)),
                ],
              ),
            ],
          ],
          Text(t.aptHint, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _SimulationSummary extends StatelessWidget {
  const _SimulationSummary({required this.outcome, required this.shared});
  final PackageSimulation outcome;
  final bool shared;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final message = switch (outcome) {
      PackageSimulation.matched => t.aptPlanMatched,
      PackageSimulation.incomplete => t.aptPlanIncomplete,
      PackageSimulation.busy => t.aptPlanBusy,
      PackageSimulation.held => t.aptPlanHeld,
      PackageSimulation.changed => t.aptPlanChanged,
      PackageSimulation.unavailable ||
      PackageSimulation.none => t.aptPlanUnavailable,
    };
    final warning = shared || outcome != PackageSimulation.matched;
    return AppBanner(
      title: t.aptPlanTitle,
      icon: warning ? Icons.warning_amber : Icons.info_outline,
      variant: warning ? AppBannerVariant.warning : AppBannerVariant.info,
      message: [message, if (shared) t.aptPlanShared].join(' '),
    );
  }
}

/// A one-shot preview. Dismissing it restores the scoped FAV view.
Future<void> showSystemPreview(BuildContext context, SystemPreview? result) {
  final t = AppLocalizations.of(context)!;
  final entries = result?.changes.entries.toList() ?? [];
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        entries.isEmpty
            ? t.aptSystemPreview
            : '${t.aptSystemPreview} · ${entries.length}',
      ),
      content: PackagePlanList(
        changes: result?.changes ?? const {},
        hint: switch (result?.outcome) {
          PackageSimulation.busy => t.aptPlanBusy,
          PackageSimulation.none => t.aptSystemEmpty,
          PackageSimulation.matched => t.aptSystemHint,
          _ => t.aptPlanUnavailable,
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).closeButtonLabel),
        ),
      ],
    ),
  );
}

/// Lazy list shared by the read-only simulation and approval screen.
class PackagePlanList extends StatelessWidget {
  /// Includes the safety notice at the top of the scrollable area.
  const PackagePlanList({required this.changes, required this.hint, super.key});

  /// Each transition is from the installed to the candidate version.
  final Map<String, ({String current, String candidate})> changes;

  /// Scoped interpretation of this plan.
  final String hint;

  @override
  Widget build(BuildContext context) {
    final entries = changes.entries.toList();
    return SizedBox(
      width: double.maxFinite,
      child: ListView.builder(
        shrinkWrap: true,
        itemCount: entries.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) return Text(hint);
          final entry = entries[index - 1];
          return DetailRow(
            label: entry.key,
            value: '${entry.value.current} → ${entry.value.candidate}',
          );
        },
      ),
    );
  }
}
