import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_card.dart';
import 'package:fav/core/widgets/detail_row.dart';
import 'package:fav/core/widgets/expandable_details.dart';
import 'package:fav/features/servers/application/package_check.dart';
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
        DateTime.now().toUtc().difference(refreshed) > const Duration(days: 1);
    final partial =
        data != null &&
        (data.candidates.isEmpty ||
            data.installed.versions.entries.any(
              (e) => e.value != null && !data.candidates.containsKey(e.key),
            ));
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
              if (partial) Text(t.aptPartial),
              if (refreshed == null)
                Text(t.aptUnknown)
              else ...[
                Text('${t.aptRefreshed} · ${date(refreshed)}'),
                if (stale)
                  Text(t.aptOld)
                else if (!partial && data.newer.isEmpty)
                  Text(t.aptNone),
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
