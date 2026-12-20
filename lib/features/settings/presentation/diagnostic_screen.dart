import 'package:fav/core/diagnostics/diagnostic_event.dart';
import 'package:fav/core/diagnostics/diagnostic_journal.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_page_body.dart';
import 'package:fav/core/widgets/responsive_app_bar.dart';
import 'package:fav/core/widgets/responsive_content.dart';

import 'package:fav/features/settings/application/diagnostic_export.dart';
import 'package:fav/features/settings/presentation/widgets/diagnostic_entry.dart';
import 'package:fav/features/settings/presentation/widgets/diagnostic_preview.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:logger/logger.dart';
import 'package:material_ui/material_ui.dart';

final FutureProvider<List<DiagnosticRecord>> _snapshot =
    FutureProvider.autoDispose(
      (ref) => ref.watch(diagnosticJournalProvider).read(),
    );

enum _Operation {
  app,
  installation,
  check,
  maintenance;

  static _Operation of(DiagnosticEvent event) => switch (event.phase) {
    AptPhase.check || AptPhase.systemPreview => check,
    AptPhase.prepare || AptPhase.apply || AptPhase.status => maintenance,
    null => event.kind == DiagnosticKind.errorReported ? app : installation,
  };

  String label(AppLocalizations t) => switch (this) {
    app => t.journalAppErrors,
    installation => t.helpInstallTitle,
    check => t.journalAptCheck,
    maintenance => t.journalAptMaintenance,
  };
}

/// A local snapshot of allowlisted events. Event names match the support file.
class DiagnosticScreen extends ConsumerStatefulWidget {
  /// Creates the log screen.
  const DiagnosticScreen({super.key});

  @override
  ConsumerState<DiagnosticScreen> createState() => _DiagnosticScreenState();
}

class _DiagnosticScreenState extends ConsumerState<DiagnosticScreen> {
  bool _problems = false;
  bool _filtersOpen = false;
  Duration? _period;
  _Operation? _operation;
  bool _busy = false;

  Future<void> _export(List<DiagnosticRecord> rows) async {
    final t = AppLocalizations.of(context)!;
    final snapshot = DiagnosticExport(rows);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => DiagnosticPreview(snapshot: snapshot),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _busy = true);
    try {
      final saved = await ref.read(diagnosticSaveProvider)(snapshot);
      if (mounted && saved) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(AppPageBody.feedback(context, t.journalSaved));
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(AppPageBody.feedback(context, t.journalFailed));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clear() async {
    final t = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(t.journalClear),
        content: Text(t.journalConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(t.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(t.actionConfirm),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(diagnosticJournalProvider).clear();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(t.journalUnavailable)));
      }
    } finally {
      if (mounted) {
        ref.invalidate(_snapshot);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final snapshot = ref.watch(_snapshot);
    final rows = snapshot.asData?.value ?? const <DiagnosticRecord>[];
    final cutoff = DateTime.now().toUtc().subtract(
      _period ?? DiagnosticJournal.retention,
    );
    final visible = rows
        .where(
          (row) =>
              row.time.isAfter(cutoff) &&
              (_operation == null || _Operation.of(row.event) == _operation) &&
              (!_problems || row.event.kind.level != Level.info),
        )
        .toList();
    final unavailable = !ref.watch(diagnosticJournalProvider).healthy;
    final theme = Theme.of(context);
    final dates = DateFormat.yMMMd(t.localeName);
    final filterCount = (_operation == null ? 0 : 1) + (_problems ? 1 : 0);
    final export = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: FilledButton.icon(
        onPressed: _busy || visible.isEmpty ? null : () => _export(visible),
        icon: const Icon(Icons.archive_outlined),
        label: Wrap(
          alignment: WrapAlignment.center,
          children: [
            Text(t.journalPreview),
            if (visible.isNotEmpty) Text(' · ${visible.length}'),
          ],
        ),
      ),
    );
    final filters = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => setState(() => _filtersOpen = !_filtersOpen),
              icon: const Icon(Icons.tune),
              label: Text(
                filterCount == 0
                    ? t.journalFilters
                    : '${t.journalFilters} ($filterCount)',
              ),
            ),
            for (final (duration, label) in [
              (const Duration(hours: 1), t.journalOneHour),
              (const Duration(days: 1), t.journalDay),
            ])
              _JournalFilter(
                label: label,
                selected: _period == duration,
                onSelected: (value) =>
                    setState(() => _period = value ? duration : null),
              ),
          ],
        ),
        if (_filtersOpen)
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              _JournalFilter(
                label: t.journalProblems,
                selected: _problems,
                onSelected: (value) => setState(() => _problems = value),
              ),
              for (final operation in _Operation.values)
                _JournalFilter(
                  label: operation.label(t),
                  selected: _operation == operation,
                  onSelected: (value) =>
                      setState(() => _operation = value ? operation : null),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.md),
        DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: AppSizes.statusIcon,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    t.journalHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (snapshot.isLoading || _busy)
          const LinearProgressIndicator()
        else if (snapshot.hasError || unavailable) ...[
          Text(t.journalUnavailable),
          TextButton(
            onPressed: () => ref.invalidate(_snapshot),
            child: Text(t.actionRetry),
          ),
        ] else if (visible.isEmpty)
          Text(t.journalEmpty),
      ],
    );
    return Scaffold(
      appBar: ResponsiveAppBar(
        title: t.journalTitle,
        maxContentWidth: AppSizes.contentMaxWidth,
        actions: [
          IconButton(
            tooltip: t.journalClear,
            icon: const Icon(Icons.delete_outline),
            onPressed: _busy || rows.isEmpty ? null : _clear,
          ),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContent(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final inline =
                  constraints.maxHeight <
                  MediaQuery.textScalerOf(context).scale(16) * 7;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () async {
                        try {
                          ref.invalidate(_snapshot);
                          await ref.read(_snapshot.future);
                        } on Object {
                          // The provider exposes the error state above.
                        }
                      },
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        itemCount: visible.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            if (inline) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [filters, export],
                              );
                            }
                            return filters;
                          }
                          final row = visible[index - 1];
                          final date = row.time.toLocal();
                          final startsDay =
                              index == 1 ||
                              !DateUtils.isSameDay(
                                date,
                                visible[index - 2].time.toLocal(),
                              );
                          final endsDay =
                              index == visible.length ||
                              !DateUtils.isSameDay(
                                date,
                                visible[index].time.toLocal(),
                              );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (startsDay)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.md,
                                  ),
                                  child: Semantics(
                                    header: true,
                                    child: Text(
                                      dates.format(date),
                                      style: theme.textTheme.labelLarge,
                                    ),
                                  ),
                                ),
                              DiagnosticEntry(record: row, endOfDay: endsDay),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  if (!inline) export,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// Material chips force their labels onto one line. Keep long translations
// readable on narrow displays with enlarged text.
class _JournalFilter extends StatelessWidget {
  const _JournalFilter({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final text = Text(label);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    if (MediaQuery.sizeOf(context).width < 300 * scale) {
      return CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: text,
        value: selected,
        onChanged: (value) => onSelected(value ?? false),
      );
    }
    return FilterChip(label: text, selected: selected, onSelected: onSelected);
  }
}
