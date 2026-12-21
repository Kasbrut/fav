import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/theme/app_text_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Text rendered in the platform monospace font.
///
/// Used for code, configuration, SHA-256 hashes and host-key fingerprints —
/// the single place that applies the monospace font family.
class MonospaceText extends StatelessWidget {
  /// Creates a [MonospaceText] showing [data].
  const MonospaceText(
    this.data, {
    this.selectable = true,
    this.style,
    super.key,
  });

  /// The monospace text to display.
  final String data;

  /// Whether the text can be selected and copied.
  final bool selectable;

  /// Optional style merged on top of the monospace defaults.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = (Theme.of(context).textTheme.bodySmall ?? const TextStyle())
        .copyWith(
          fontFamily: kMonospacePrimaryFont,
          fontFamilyFallback: kMonospaceFontFallback,
        )
        .merge(style);
    if (!selectable) return Text(data, style: base);
    // Keep the entire long-press target inside the selectable region.
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppSizes.minTouchTarget,
        minWidth: AppSizes.minTouchTarget,
      ),
      child: SelectableText(data, style: base),
    );
  }
}
