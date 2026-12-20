import 'package:fav/core/widgets/app_card.dart';
import 'package:material_ui/material_ui.dart';

/// Groups related full-width rows on one surface, separating adjacent rows.
class AppGroup extends StatelessWidget {
  /// Children provide their own tap targets and padding.
  const AppGroup({required this.children, super.key});

  /// Rows in reading order.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index != 0) const Divider(height: 1, indent: 16, endIndent: 16),
          child,
        ],
      ],
    ),
  );
}
