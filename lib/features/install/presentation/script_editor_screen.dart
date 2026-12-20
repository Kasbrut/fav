import 'dart:async';
import 'dart:convert';
import 'dart:ui' show FlutterView;

import 'package:fav/core/crypto/sha256_hasher.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/theme/app_semantic_colors.dart';
import 'package:fav/core/theme/app_text_theme.dart';
import 'package:fav/core/theme/legacy_material_host.dart';
import 'package:fav/core/utils/line_diff.dart';
import 'package:fav/core/utils/suspicious_script_patterns.dart';
import 'package:fav/core/widgets/app_banner.dart';
import 'package:fav/core/widgets/app_feature_header.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/core/widgets/empty_state.dart';
import 'package:fav/core/widgets/expandable_details.dart';
import 'package:fav/core/widgets/monospace_text.dart';
import 'package:fav/core/widgets/primary_button.dart';
import 'package:fav/core/widgets/responsive_app_bar.dart';
import 'package:fav/core/widgets/responsive_content.dart';
import 'package:fav/core/widgets/secondary_button.dart';
import 'package:fav/core/widgets/status_badge.dart';
import 'package:fav/core/widgets/unsaved_changes_scope.dart';
import 'package:fav/features/install/data/scripts/asset_script_repository.dart';
import 'package:fav/features/install/data/scripts/editable_script_catalog.dart';
import 'package:fav/features/install/data/scripts/effective_script_resolver.dart';
import 'package:fav/features/install/data/scripts/hive_user_script_repository.dart';
import 'package:fav/features/install/data/scripts/script_integrity.dart';
import 'package:fav/features/install/domain/installer_release.dart';
import 'package:fav/features/install/domain/user_script.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:highlight/highlight.dart' show Mode;
import 'package:highlight/languages/bash.dart' show bash;
import 'package:highlight/languages/ini.dart' show ini;
import 'package:highlight/languages/plaintext.dart' show plaintext;
import 'package:highlight/languages/python.dart' show python;
import 'package:material_ui/material_ui.dart';

// Keep the visible language and syntax mode together on every file switch.
({String label, Mode mode}) _languageFor(String path) {
  return switch (path.split('.').last) {
    'sh' => (label: 'Bash', mode: bash),
    'py' => (label: 'Python', mode: python),
    'service' || 'timer' => (label: 'systemd', mode: ini),
    'logrotate' => (label: 'logrotate', mode: plaintext),
    _ => (label: 'TXT', mode: plaintext),
  };
}

String _scopeLabel(String folder) =>
    '${folder[0].toUpperCase()}${folder.substring(1).replaceFirst('/', ' ')}';

/// Viewer + editor for every bundled script (RF-09, RF-10, spec §6.3, §8).
///
/// Each file has two versions: the immutable bundled original and an editable
/// override stored in the encrypted `scripts` box keyed by stable ID. The
/// original is the backup the
/// "Restore" actions return to. Lives in Settings → Danger Zone (the scripts
/// run as root, so editing them is a destructive-class operation).
class ScriptEditorScreen extends ConsumerStatefulWidget {
  /// Creates the script editor screen.
  const ScriptEditorScreen({super.key});

  @override
  ConsumerState<ScriptEditorScreen> createState() => _ScriptEditorScreenState();
}

enum _LoadState { loading, failed, ready }

class _ScriptEditorScreenState extends ConsumerState<ScriptEditorScreen>
    with WidgetsBindingObserver {
  late FlutterView _view;
  bool _keyboardOpen = false;

  bool get _hasKeyboard => _view.viewInsets.bottom > _view.viewPadding.bottom;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _view = View.of(context);
    _keyboardOpen = _hasKeyboard;
  }

  @override
  void didChangeMetrics() {
    // The final keyboard frame may leave the shell size unchanged. Listen
    // to the view itself even when LayoutBuilder receives no new constraints.
    if (_keyboardOpen != _hasKeyboard) {
      setState(() => _keyboardOpen = _hasKeyboard);
    }
  }

  final CodeController _code = CodeController(
    language: bash,
    // Loading a script must not turn literal tabs into spaces.
    modifiers: CodeController.defaultCodeModifiers
        .where((modifier) => modifier is! TabModifier)
        .toList(),
  );

  _LoadState _loadState = _LoadState.loading;

  /// Paths shown in the picker, in catalog order (only those that loaded).
  List<String> _paths = const [];

  /// Immutable bundled original content, per path.
  final Map<String, String> _defaults = {};

  /// Active override content, per path (absent ⇒ no override / uses original).
  final Map<String, String> _overrides = {};

  final Map<String, String> _originalHashes = {};
  final Set<String> _pendingReview = {};

  String _selectedPath = kOrchestratorScript;

  String _sourceFor(String path) =>
      scriptSourceFor(path, _overrides.containsKey);

  String get _source => _sourceFor(_selectedPath);

  bool get _needsReview => _pendingReview.contains(_source);

  /// Baseline content of the selected file: what "unchanged" means right now.
  String _loadedContent = '';

  bool _saving = false;
  bool _editing = false;
  bool _showDiff = false;
  bool _showHash = false;

  bool get _isCustomized => _overrides.containsKey(_selectedPath);

  String get _selectedDefault => _defaults[_selectedPath] ?? '';

  /// The content to treat as the selected file's baseline.
  String _baselineFor(String path) =>
      _overrides[_sourceFor(path)] ?? _defaults[path] ?? '';

  String get _currentHash => sha256Hex(utf8.encode(_code.fullText));

  bool get _dirty => _editing && _code.fullText != _loadedContent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _code
      ..removeListener(_onCodeChanged)
      ..dispose();
    super.dispose();
  }

  void _retryLoad() {
    if (_loadState != _LoadState.failed) return;
    setState(() => _loadState = _LoadState.loading);
    // A cached failure must run through the same integrity checks again.
    if (ref.read(effectiveScriptResolverProvider).hasError) {
      ref
        ..invalidate(bootIntegrityProvider)
        ..invalidate(effectiveScriptResolverProvider);
    }
    unawaited(_load());
  }

  /// Loads every editable script's original + override.
  Future<void> _load() async {
    try {
      final resolver = await ref.read(effectiveScriptResolverProvider.future);
      if (!mounted) return;
      final repo = ref.read(userScriptRepositoryProvider);
      final defaults = <String, String>{};
      final overrides = <String, String>{};
      final hashes = <String, String>{};
      final pending = <String>{};
      final paths = <String>[];
      for (final entry in scriptIdsByPath.entries) {
        final path = entry.key;
        final original = await resolver.originalBytesFor(path);
        // Each release and distribution shares one verified module.
        final root = scriptCandidates(path).last;
        defaults[path] = defaults[root] ?? utf8.decode(original);
        hashes[path] = hashes[root] ?? sha256Hex(original);
        paths.add(path);
        final override = await repo.getById(entry.value);
        if (override != null) {
          overrides[path] = override.content;
          if (path != kReopenSshScript && override.needsReview(original)) {
            pending.add(path);
          }
        }
      }
      if (!mounted) {
        return;
      }
      _paths = paths;
      _originalHashes
        ..clear()
        ..addAll(hashes);
      _pendingReview
        ..clear()
        ..addAll(pending);
      _defaults
        ..clear()
        ..addAll(defaults);
      _overrides
        ..clear()
        ..addAll(overrides);
      _selectedPath = _pendingReview.firstOrNull ?? kOrchestratorScript;
      _loadedContent = _baselineFor(_selectedPath);
      // fullText, not .text — see _setCode.
      _code.language = _languageFor(_selectedPath).mode;
      _code.fullText = _loadedContent;
      _code.addListener(_onCodeChanged);
      setState(() => _loadState = _LoadState.ready);
    } on Object {
      if (mounted) setState(() => _loadState = _LoadState.failed);
    }
  }

  void _onCodeChanged() => setState(() {});

  /// Sets the editor text programmatically without firing [_onCodeChanged].
  ///
  /// Must go through [CodeController.fullText]: a plain `.text =` is treated
  /// by the controller as an *edit* of the current document and mangles a
  /// full-document swap (the newly selected file rendered as the tail of the
  /// previous one, cut mid-line — live editor corruption, 2026-08-19).
  void _setCode(String text, {String? path}) {
    _code
      ..removeListener(_onCodeChanged)
      ..language = _languageFor(path ?? _selectedPath).mode
      ..fullText = text
      ..addListener(_onCodeChanged);
  }

  void _selectFile(String path) {
    final baseline = _baselineFor(path);
    _setCode(baseline, path: path);
    setState(() {
      _selectedPath = path;
      _loadedContent = baseline;
      _editing = false;
      _showDiff = false;
      _showHash = false;
    });
  }

  void _customize() => setState(() => _editing = true);

  void _discardEditing() {
    _setCode(_loadedContent);
    setState(() => _editing = false);
  }

  Future<void> _restoreDefault() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _confirm(
      title: l10n.scriptEditorRestoreConfirmTitle,
      body: l10n.scriptEditorRestoreConfirmBody,
      action: l10n.scriptEditorRestore,
    );
    if (confirmed != true) {
      return;
    }
    await ref
        .read(userScriptRepositoryProvider)
        .delete(scriptIdsByPath[_selectedPath]!);
    _overrides.remove(_selectedPath);
    _pendingReview.remove(_selectedPath);
    final restored = _baselineFor(_selectedPath);
    _setCode(restored);
    setState(() {
      _loadedContent = restored;
      _editing = false;
      _showDiff = false;
    });
  }

  /// Deletes every override in one go, restoring all originals. Leaves the
  /// rest of the local data (servers, peers, preferences) untouched.
  Future<void> _restoreAll() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await _confirm(
      title: l10n.scriptEditorRestoreAllConfirmTitle,
      body: l10n.scriptEditorRestoreAllConfirmBody,
      action: l10n.scriptEditorRestoreAll,
    );
    if (confirmed != true) {
      return;
    }
    final repo = ref.read(userScriptRepositoryProvider);
    for (final path in _overrides.keys.toList()) {
      await repo.delete(scriptIdsByPath[path]!);
    }
    _overrides.clear();
    _pendingReview.clear();
    _setCode(_selectedDefault);
    setState(() {
      _loadedContent = _selectedDefault;
      _editing = false;
      _showDiff = false;
    });
    if (mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.scriptEditorRestoreAllDone)),
      );
    }
  }

  Future<bool?> _confirm({
    required String title,
    required String body,
    required String action,
  }) {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
  }

  Future<void> _copyHash() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: _currentHash));
    if (!mounted) {
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.scriptHashCopied)));
  }

  Future<void> _openPicker() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _ScriptPickerSheet(
        paths: _paths,
        overridden: _overrides.keys.toSet(),
        selected: _selectedPath,
      ),
    );
    if (selected != null && selected != _selectedPath) {
      _selectFile(selected);
    }
  }

  Future<void> _openScopes(String module) async {
    final l10n = AppLocalizations.of(context)!;
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        Widget scope(String path, String name) {
          final source = _sourceFor(path);
          final inherited = source != path;
          final pending = _pendingReview.contains(source);
          return ListTile(
            title: Text(name),
            subtitle: Text(
              [
                if (inherited)
                  l10n.scriptInherited(source)
                else if (_overrides.containsKey(path))
                  l10n.scriptEditorModifiedBadge
                else
                  l10n.scriptEditorDefault,
                if (pending) l10n.errScriptReview,
              ].join('\n'),
            ),
            leading: Icon(
              pending ? Icons.warning_amber : Icons.description_outlined,
            ),
            selected: _selectedPath == path,
            trailing: Icon(
              _selectedPath == path ? Icons.check : Icons.chevron_right,
            ),
            onTap: () => Navigator.of(context).pop(path),
          );
        }

        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              AppFeatureHeader(
                icon: Icons.device_hub,
                title: module,
                subtitle: l10n.detailSectionSystem,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppGroup(children: [scope(module, module)]),
              for (final entry in installerReleases.entries) ...[
                const SizedBox(height: AppSpacing.md),
                AppGroup(
                  children: [
                    scope('${entry.key}/$module', _scopeLabel(entry.key)),
                    for (final version in entry.value)
                      scope(
                        '${entry.key}/$version/$module',
                        _scopeLabel('${entry.key}/$version'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
    if (mounted && selected != null && selected != _selectedPath) {
      _selectFile(selected);
    }
  }

  Future<bool?> _confirmSuspicious(List<SuspiciousPattern> patterns) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    // Cap the listing so a pathological file does not blow up the dialog.
    final shown = patterns.take(8).toList();
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.scriptImportSuspiciousTitle),
        content: ConstrainedBox(
          // Cap the width on tablets but let it shrink on narrow phones.
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.scriptImportSuspiciousBody),
              const SizedBox(height: AppSpacing.md),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final p in shown) ...[
                        Text(
                          l10n.scriptImportLine(p.line),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        MonospaceText(p.text),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                      if (patterns.length > shown.length)
                        Text(
                          '+${patterns.length - shown.length}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.actionCancel),
          ),
          // Affirmative action follows the app convention (filled), but in the
          // error colour because importing unverified code is the risky path.
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.actionImportAnyway),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return UnsavedChangesScope(
      dirty: _dirty,
      saving: _saving,
      description: _selectedPath,
      child: Scaffold(
        appBar: ResponsiveAppBar(
          title: l10n.scriptEditorTitle,
          maxContentWidth: AppSizes.contentMaxWidth,
          actions: [
            if (_editing && _keyboardOpen)
              IconButton(
                icon: const Icon(Icons.keyboard_hide_outlined),
                tooltip: l10n.scriptHideKeyboard,
                onPressed: () => FocusScope.of(context).unfocus(),
              ),
            // Restore-all must not discard an active draft.
            if (!_saving &&
                !_dirty &&
                _loadState == _LoadState.ready &&
                _overrides.isNotEmpty)
              _buildOverflow(l10n),
          ],
        ),
        body: ResponsiveContent(
          child: switch (_loadState) {
            _LoadState.loading => const Center(
              child: CircularProgressIndicator(),
            ),
            _LoadState.failed => Center(
              child: SingleChildScrollView(
                child: EmptyState(
                  icon: Icons.error_outline,
                  title: l10n.scriptImportFailed,
                  action: PrimaryButton(
                    label: l10n.actionRetry,
                    icon: Icons.refresh,
                    onPressed: _retryLoad,
                  ),
                ),
              ),
            ),
            _LoadState.ready => AbsorbPointer(
              absorbing: _saving,
              child: _buildBody(context, l10n),
            ),
          },
        ),
      ),
    );
  }

  Widget _buildOverflow(AppLocalizations l10n) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert),
      onSelected: (value) {
        if (value == 'restore_all') {
          unawaited(_restoreAll());
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'restore_all',
          child: Text(l10n.scriptEditorRestoreAll),
        ),
      ],
    );
  }

  String? _scopeSummary(AppLocalizations l10n) {
    final impact = scriptEditImpact(_selectedPath, _overrides.containsKey);
    if (impact == null) return null;
    String systems(List<InstallerTarget> targets) => targets
        .map((target) => _scopeLabel('${target.id}/${target.version}'))
        .join(', ');
    return [
      if (impact.affected.isEmpty)
        l10n.scriptScopeUnused
      else
        l10n.scriptScopeApplies(systems(impact.affected)),
      if (impact.excluded.isNotEmpty)
        l10n.scriptScopeExcluded(systems(impact.excluded)),
    ].join(' ');
  }

  Widget _buildBody(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final module = scriptCandidates(_selectedPath).last;
    final lineCount = _code.fullText.split('\n').length;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_showDiff)
            AppFeatureHeader(
              icon: Icons.code,
              title: _selectedPath,
              subtitle: l10n.scriptEditorDiff,
            )
          else
            AppGroup(
              children: [
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(_selectedPath),
                  subtitle: Text(
                    l10n.scriptEditorMeta(
                      _languageFor(_selectedPath).label,
                      lineCount,
                    ),
                  ),
                  trailing: _editing ? null : const Icon(Icons.unfold_more),
                  onTap: _paths.length > 1 && !_editing ? _openPicker : null,
                ),
                if (scopedModules.contains(module) && !_editing)
                  ListTile(
                    leading: const Icon(Icons.device_hub),
                    title: Text(l10n.detailSectionSystem),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openScopes(module),
                  ),
              ],
            ),
          const SizedBox(height: AppSpacing.sm),
          if (_needsReview)
            AppBanner(
              variant: AppBannerVariant.warning,
              icon: Icons.warning_amber_outlined,
              message: l10n.errScriptReview,
            ),
          if (_scopeSummary(l10n) case final summary?)
            Text(summary, style: theme.textTheme.bodySmall),
          if (scopeParents.containsKey(_selectedPath) && !_isCustomized)
            Text(
              l10n.scriptInherited(_source),
              style: theme.textTheme.bodySmall,
            ),
          if (isPeerScriptPath(_selectedPath))
            Text(l10n.scriptPeerScope, style: theme.textTheme.bodySmall),
          if (kTeardownBundleAssets.contains(_selectedPath))
            Text(
              _selectedPath == kReopenSshScript
                  ? l10n.scriptReopenScope
                  : l10n.scriptRollbackScope,
              style: theme.textTheme.bodySmall,
            ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _statusBadge(l10n),
              if (_editing)
                StatusBadge(
                  label: l10n.scriptEditorEditingBadge,
                  variant: StatusBadgeVariant.info,
                  icon: Icons.edit_outlined,
                ),
            ],
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // The outer navigation shell may already have consumed the IME
        // insets. Keep the editor mounted while the keyboard opens.
        final typing = _editing && _keyboardOpen;
        final height = constraints.maxHeight;
        Widget panel(Widget child, double fraction) => ConstrainedBox(
          constraints: BoxConstraints(maxHeight: height * fraction),
          child: SingleChildScrollView(primary: false, child: child),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!typing) panel(header, .42),
            Expanded(
              key: const ValueKey('script-content'),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: typing ? 0 : AppSpacing.lg,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    typing ? 0 : AppRadii.control,
                  ),
                  child: _showDiff
                      ? _DiffView(
                          original: _selectedDefault,
                          modified: _code.fullText,
                        )
                      : _buildCodeField(theme),
                ),
              ),
            ),
            if (!typing) panel(_buildFooter(context, l10n), .42),
          ],
        );
      },
    );
  }

  Widget _statusBadge(AppLocalizations l10n) {
    return _overrides.containsKey(_source)
        ? StatusBadge(
            label: l10n.scriptEditorModifiedBadge,
            variant: StatusBadgeVariant.warning,
          )
        : StatusBadge(label: l10n.scriptEditorDefault);
  }

  // Shared monospace metrics so the gutter lines up with the code.
  static const double _codeFontSize = 13;
  static const double _codeLineHeight = 1.4;

  Widget _buildCodeField(ThemeData theme) {
    final scheme = theme.colorScheme;
    const codeStyle = TextStyle(
      fontFamily: kMonospacePrimaryFont,
      fontFamilyFallback: kMonospaceFontFallback,
      fontSize: _codeFontSize,
      height: _codeLineHeight,
    );
    // flutter_code_editor draws the line-number gutter itself, sharing the
    // code field's line metrics (the gutter font is taken from the widget
    // style), so the numbers always line up. We only theme it, and tighten
    // its width to the actual digit count (the 80px default wastes a lot of
    // space to the left of the numbers on a narrow phone).
    //
    // The visible number column = GutterStyle.width minus everything the
    // gutter reserves out of it: the hidden error + folding columns (16px
    // each, see gutter.dart) and its own right margin. So the width we pass
    // must be: measured number width + slack + 32 + margin.
    const hiddenColumnsOverhead = 32.0;
    const gutterMargin = AppSpacing.xs;
    // Measure the widest line number exactly (font-independent) instead of
    // estimating per-digit, so the numbers never wrap.
    final maxLabel = _code.fullText.split('\n').length.toString();
    final painter = TextPainter(
      text: TextSpan(text: maxLabel, style: codeStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final gutterWidth =
        hiddenColumnsOverhead + gutterMargin + painter.width + AppSpacing.md;
    painter.dispose();
    return LegacyMaterialHost(
      child: CodeTheme(
        data: CodeThemeData(styles: _highlightStyles(theme)),
        child: CodeField(
          controller: _code,
          readOnly: _saving || !_editing,
          expands: true,
          background: scheme.surfaceContainerHighest,
          textStyle: codeStyle,
          gutterStyle: GutterStyle(
            showErrors: false,
            showFoldingHandles: false,
            width: gutterWidth,
            margin: gutterMargin,
            background: scheme.surfaceContainerHigh,
            textStyle: codeStyle.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildVerify(theme, l10n),
              const SizedBox(height: AppSpacing.sm),
              ..._buildActions(l10n),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVerify(ThemeData theme, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _showHash = !_showHash),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppSizes.minTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                Icon(
                  _showHash ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    l10n.scriptEditorVerify,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_showHash) ...[
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: MonospaceText(_currentHash)),
              IconButton(
                tooltip: l10n.actionCopy,
                icon: const Icon(Icons.copy_outlined, size: 18),
                onPressed: _copyHash,
              ),
            ],
          ),
        ],
      ],
    );
  }

  List<Widget> _buildActions(AppLocalizations l10n) {
    if (_needsReview && !_isCustomized) {
      // Only the owning scope can approve an inherited customization.
      return [
        SecondaryButton(
          label: l10n.scriptEditorViewChanges,
          onPressed: () {
            _selectFile(_source);
            setState(() => _showDiff = true);
          },
        ),
      ];
    }
    if (_showDiff) {
      return [
        if (_needsReview) ...[
          PrimaryButton(
            label: l10n.scriptReviewAccept,
            onPressed: () => unawaited(_save()),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        SecondaryButton(
          label: l10n.scriptEditorHideChanges,
          icon: Icons.code,
          onPressed: () => setState(() => _showDiff = false),
        ),
      ];
    }
    if (_editing) {
      return [
        PrimaryButton(
          label: l10n.actionSave,
          onPressed: _dirty ? () => unawaited(_save()) : null,
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: l10n.scriptEditorDiscard,
                onPressed: _discardEditing,
              ),
            ),
            if (_isCustomized) ...[
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: SecondaryButton(
                  label: l10n.scriptEditorRestore,
                  onPressed: () => unawaited(_restoreDefault()),
                ),
              ),
            ],
          ],
        ),
      ];
    }
    return [
      PrimaryButton(
        label: l10n.actionCustomize,
        icon: Icons.edit_outlined,
        onPressed: _customize,
      ),
      if (_isCustomized) ...[
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: l10n.scriptEditorViewChanges,
                icon: Icons.difference_outlined,
                onPressed: () => setState(() => _showDiff = true),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: SecondaryButton(
                label: l10n.scriptEditorRestore,
                icon: Icons.restore,
                onPressed: () => unawaited(_restoreDefault()),
              ),
            ),
          ],
        ),
      ],
    ];
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _saveSelected();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveSelected() async {
    final content = _code.fullText;
    final repo = ref.read(userScriptRepositoryProvider);
    // An explicit choice of pristine bytes can mask an inherited override.
    final parent = scopeParents[_selectedPath];
    if (content == _selectedDefault &&
        (parent == null || _baselineFor(parent) == content)) {
      // Content identical to the original is not a customization.
      await repo.delete(scriptIdsByPath[_selectedPath]!);
      _overrides.remove(_selectedPath);
    } else {
      // The override will be uploaded and run as root: warn on common
      // remote-exec patterns before persisting it (spec §8.6), the same gate
      // applied to imports.
      final suspicious = detectSuspiciousScriptPatterns(content);
      if (suspicious.isNotEmpty) {
        final proceed = await _confirmSuspicious(suspicious);
        if (proceed != true || !mounted) {
          return;
        }
      }
      await repo.save(
        UserScript.fromContent(
          id: scriptIdsByPath[_selectedPath]!,
          originalHash: _originalHashes[_selectedPath],
          content: content,
          createdAt: DateTime.now(),
        ),
      );
      _overrides[_selectedPath] = content;
    }
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _pendingReview.remove(_selectedPath);
      _showDiff = false;
      _loadedContent = content;
      _editing = false;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.scriptEditorSaved)));
  }

  /// Syntax-highlight colours for scripts, derived from the app theme so the
  /// editor adapts to light and dark mode.
  Map<String, TextStyle> _highlightStyles(ThemeData theme) {
    final scheme = theme.colorScheme;
    final semantic = theme.extension<AppSemanticColors>();
    final muted = TextStyle(color: scheme.onSurfaceVariant);
    return {
      'root': TextStyle(color: scheme.onSurface),
      'comment': muted.copyWith(fontStyle: FontStyle.italic),
      'meta': muted,
      'keyword': TextStyle(color: scheme.primary),
      'built_in': TextStyle(color: scheme.primary),
      'literal': TextStyle(color: scheme.primary),
      'string': TextStyle(color: semantic?.success ?? scheme.tertiary),
      'variable': TextStyle(color: scheme.tertiary),
      'number': TextStyle(color: scheme.tertiary),
      'title': TextStyle(color: scheme.onSurface),
    };
  }
}

/// Bottom sheet listing every editable script, grouped, for selection.
class _ScriptPickerSheet extends StatefulWidget {
  const _ScriptPickerSheet({
    required this.paths,
    required this.overridden,
    required this.selected,
  });

  final List<String> paths;
  final Set<String> overridden;
  final String selected;

  @override
  State<_ScriptPickerSheet> createState() => _ScriptPickerSheetState();
}

class _ScriptPickerSheetState extends State<_ScriptPickerSheet> {
  bool _modifiedOnly = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    // Keep customized files directly accessible even inside a closed folder.
    final paths = widget.paths
        .where(
          (path) => _modifiedOnly
              ? widget.overridden.contains(path)
              : !scopeParents.containsKey(path),
        )
        .toList();
    const order = [
      ScriptGroup.installer,
      ScriptGroup.hardening,
      ScriptGroup.monitoring,
      ScriptGroup.peers,
      ScriptGroup.recovery,
    ];
    final labels = {
      ScriptGroup.installer: l10n.scriptGroupInstaller,
      ScriptGroup.hardening: l10n.scriptGroupHardening,
      ScriptGroup.monitoring: l10n.scriptGroupMonitoring,
      ScriptGroup.peers: l10n.scriptGroupPeers,
      ScriptGroup.recovery: l10n.scriptGroupRecovery,
    };
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        children: [
          Text(l10n.scriptEditorChooseFile, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (widget.overridden.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilterChip(
                label: Text(l10n.scriptModifiedOnly),
                selected: _modifiedOnly,
                onSelected: (value) => setState(() => _modifiedOnly = value),
              ),
            ),
          for (final group in order)
            if (paths.any((p) => scriptGroupFor(p) == group)) ...[
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.md,
                  bottom: AppSpacing.xs,
                ),
                child: Text(
                  labels[group]!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final path in paths.where((p) => scriptGroupFor(p) == group))
                _fileTile(context, path, l10n),
              if (group == ScriptGroup.installer && !_modifiedOnly)
                for (final folder in scriptScopeFolders.keys)
                  ExpandableDetails(
                    key: PageStorageKey(folder),
                    title: _scopeLabel(folder),
                    children: [
                      for (final module in scopedModules)
                        _fileTile(context, '$folder/$module', l10n),
                    ],
                  ),
            ],
        ],
      ),
    );
  }

  Widget _fileTile(BuildContext context, String path, AppLocalizations l10n) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      selected: path == widget.selected,
      title: Text(
        path,
        style: const TextStyle(
          fontFamily: kMonospacePrimaryFont,
          fontFamilyFallback: kMonospaceFontFallback,
          fontSize: 13,
        ),
      ),
      trailing: widget.overridden.contains(path)
          ? Icon(
              Icons.edit_outlined,
              semanticLabel: l10n.scriptEditorModifiedBadge,
              size: 16,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            )
          : null,
      onTap: () => Navigator.of(context).pop(path),
    );
  }
}

/// A line-by-line diff of the current script against the original (spec §8.5).
class _DiffView extends StatelessWidget {
  const _DiffView({required this.original, required this.modified});

  /// The bundled original script.
  final String original;

  /// The script content currently in the editor.
  final String modified;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = context.semantic;
    final diff = computeLineDiff(original, modified);
    final changed = diff.any((line) => line.type != DiffLineType.unchanged);
    if (!changed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(
            l10n.scriptEditorNoDiff,
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        itemCount: diff.length,
        itemBuilder: (context, index) {
          final line = diff[index];
          final (
            Color background,
            Color foreground,
            String prefix,
          ) = switch (line.type) {
            DiffLineType.added => (
              semantic.successSurface,
              semantic.success,
              '+',
            ),
            DiffLineType.removed => (scheme.errorContainer, scheme.error, '-'),
            DiffLineType.unchanged => (
              Colors.transparent,
              scheme.onSurfaceVariant,
              ' ',
            ),
          };
          return Container(
            width: double.infinity,
            color: background,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 1,
            ),
            child: Text(
              '$prefix ${line.text}',
              style: TextStyle(
                fontFamily: kMonospacePrimaryFont,
                fontFamilyFallback: kMonospaceFontFallback,
                fontSize: 13,
                height: 1.4,
                color: foreground,
              ),
            ),
          );
        },
      ),
    );
  }
}
