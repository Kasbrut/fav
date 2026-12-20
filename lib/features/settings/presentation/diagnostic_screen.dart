import 'package:fav/core/diagnostics/diagnostic_event.dart';
import 'package:fav/core/diagnostics/diagnostic_journal.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/responsive_app_bar.dart';
import 'package:fav/core/widgets/responsive_content.dart';
import 'package:fav/core/widgets/secondary_button.dart';
import 'package:fav/features/settings/application/diagnostic_export.dart';
import 'package:fav/features/settings/presentation/widgets/diagnostic_entry.dart';
import 'package:fav/features/settings/presentation/widgets/diagnostic_preview.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
        ).showSnackBar(SnackBar(content: Text(t.journalSaved)));
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(t.journalFailed)));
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
      body: ResponsiveContent(
        child: RefreshIndicator(
          onRefresh: () async {
            try {
              ref.invalidate(_snapshot);
              await ref.read(_snapshot.future);
            } on Object {
              // The provider exposes the error state below.
            }
          },
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            itemCount: visible.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.lock_outline,
                          size: AppSizes.statusIcon,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            t.journalHint,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        for (final (duration, label) in [
                          (const Duration(hours: 1), t.journalOneHour),
                          (const Duration(days: 1), t.journalDay),
                        ])
                          FilterChip(
                            label: Text(label),
                            selected: _period == duration,
                            onSelected: (value) => setState(
                              () => _period = value ? duration : null,
                            ),
                          ),
                        _JournalFilter(
                          label: t.journalProblems,
                          selected: _problems,
                          onSelected: (value) =>
                              setState(() => _problems = value),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        for (final operation in _Operation.values)
                          _JournalFilter(
                            label: operation.label(t),
                            selected: _operation == operation,
                            onSelected: (value) => setState(
                              () => _operation = value ? operation : null,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SecondaryButton(
                      label: t.journalPreview,
                      icon: Icons.archive_outlined,
                      onPressed: _busy || visible.isEmpty
                          ? null
                          : () => _export(visible),
                    ),
                    const SizedBox(height: AppSpacing.lg),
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
              }
              return DiagnosticEntry(record: visible[index - 1]);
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
