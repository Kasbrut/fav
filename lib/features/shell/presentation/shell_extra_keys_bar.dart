import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

/// Termux-style extra-keys bar shown between the terminal and the soft
/// keyboard, providing the keys phone keyboards lack (ESC, TAB, CTRL, ALT,
/// arrows, HOME/END/PGUP/PGDN and the common `/` and `-`).
///
/// Pure presentation: every tap is reported through a callback and the sticky
/// CTRL/ALT state is owned by the parent, so the widget stays testable in
/// isolation. [ExcludeFocus] keeps the buttons out of the focus tree — a tap
/// must never steal focus from the terminal, or the soft keyboard would close.
class ShellExtraKeysBar extends StatelessWidget {
  /// Creates a [ShellExtraKeysBar].
  const ShellExtraKeysBar({
    required this.ctrlActive,
    required this.altActive,
    required this.onKey,
    required this.onChar,
    required this.onToggleCtrl,
    required this.onToggleAlt,
    required this.onCopy,
    required this.onPaste,
    super.key,
  });

  /// Whether the sticky CTRL modifier is armed (rendered highlighted).
  final bool ctrlActive;

  /// Whether the sticky ALT modifier is armed (rendered highlighted).
  final bool altActive;

  /// Called with the [TerminalKey] of a tapped special key.
  final ValueChanged<TerminalKey> onKey;

  /// Called with the literal character of a tapped character key.
  final ValueChanged<String> onChar;

  /// Called when the sticky CTRL key is tapped.
  final VoidCallback onToggleCtrl;

  /// Called when the sticky ALT key is tapped.
  final VoidCallback onToggleAlt;

  /// Called when the copy key is tapped (copies the terminal selection).
  final VoidCallback onCopy;

  /// Called when the paste key is tapped (pastes the clipboard).
  final VoidCallback onPaste;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    Widget key(Widget child, VoidCallback action, {bool? selected}) {
      final active = selected ?? false;
      final fill = scheme.brightness == Brightness.light
          ? scheme.primary
          : scheme.onPrimary;
      return MergeSemantics(
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: active ? fill : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(AppRadii.badge),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: action,
              child: Center(child: child),
            ),
          ),
        ),
      );
    }

    Widget textKey(String label, VoidCallback action, {bool? selected}) => key(
      Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: selected ?? false ? Colors.white : scheme.onSurface,
        ),
      ),
      action,
      selected: selected,
    );
    Widget iconKey(IconData icon, String label, VoidCallback action) => key(
      Icon(icon, semanticLabel: label, size: AppSizes.statusIcon),
      action,
    );
    final keys = [
      textKey(t.shellKeyEsc, () => onKey(TerminalKey.escape)),
      textKey(t.shellKeyTab, () => onKey(TerminalKey.tab)),
      textKey(t.shellKeyCtrl, onToggleCtrl, selected: ctrlActive),
      textKey(t.shellKeyAlt, onToggleAlt, selected: altActive),
      textKey('/', () => onChar('/')),
      textKey('-', () => onChar('-')),
      textKey(t.shellKeyHome, () => onKey(TerminalKey.home)),
      textKey(t.shellKeyEnd, () => onKey(TerminalKey.end)),
      textKey(t.shellKeyPgUp, () => onKey(TerminalKey.pageUp)),
      textKey(t.shellKeyPgDn, () => onKey(TerminalKey.pageDown)),
      iconKey(
        Icons.keyboard_arrow_left,
        t.shellKeyLeft,
        () => onKey(TerminalKey.arrowLeft),
      ),
      iconKey(
        Icons.keyboard_arrow_right,
        t.shellKeyRight,
        () => onKey(TerminalKey.arrowRight),
      ),
      iconKey(
        Icons.keyboard_arrow_up,
        t.shellKeyUp,
        () => onKey(TerminalKey.arrowUp),
      ),
      iconKey(
        Icons.keyboard_arrow_down,
        t.shellKeyDown,
        () => onKey(TerminalKey.arrowDown),
      ),
      iconKey(Icons.copy, t.shellKeyCopy, onCopy),
      iconKey(Icons.content_paste, t.shellKeyPaste, onPaste),
    ];

    return ExcludeFocus(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Keep full-size keys and the terminal cursor visible even with an
          // open IME. In landscape the key strip can scroll horizontally.
          const gap = AppSpacing.xs;
          const height = AppSizes.minTouchTarget;
          final minimum = MediaQuery.textScalerOf(context).scale(13) * 4;
          final width = minimum.clamp(height, double.infinity);
          final columns = (constraints.maxWidth / (width + gap)).floor();
          final maxRows = constraints.maxHeight >= height * 3 + gap * 2
              ? 3
              : constraints.maxHeight >= height * 2 + gap
              ? 2
              : 1;
          final rows = columns >= keys.length
              ? 1
              : (columns >= 8 && maxRows >= 2)
              ? 2
              : maxRows;
          final perRow = (keys.length / rows).ceil();
          final cellWidth = ((constraints.maxWidth + gap) / perRow - gap).clamp(
            width,
            double.infinity,
          );
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var r = 0; r < rows; r++) ...[
                  if (r > 0) const SizedBox(height: gap),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: gap,
                    children: [
                      for (final k in keys.skip(r * perRow).take(perRow))
                        SizedBox(width: cellWidth, height: height, child: k),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
