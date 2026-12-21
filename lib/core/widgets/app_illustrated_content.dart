import 'package:material_ui/material_ui.dart';

/// Makes space for decorative artwork only when the text can remain readable.
class AppIllustratedContent extends StatelessWidget {
  /// [child] stays in the semantic tree even if [illustration] is omitted.
  const AppIllustratedContent({
    required this.child,
    required this.illustration,
    this.preferredTextWidth = 171,
    super.key,
  });

  /// Content describing the task or entity.
  final Widget child;

  /// A decorative illustration drawn in an approximately square box.
  final CustomPainter illustration;

  /// Reserve extra space for addresses before shrinking the artwork.
  final double preferredTextWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final available = width - 19 - preferredTextWidth * scale;
      final artWidth = available.clamp(0.0, (width * .42).clamp(0.0, 170.0));
      final show = artWidth >= 112;
      return Stack(
        alignment: AlignmentDirectional.centerEnd,
        children: [
          if (show)
            PositionedDirectional(
              end: 0,
              child: IgnorePointer(
                child: CustomPaint(
                  size: Size.square(artWidth),
                  painter: illustration,
                ),
              ),
            ),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              19,
              20,
              show ? artWidth : 19,
              20,
            ),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ],
      );
    },
  );
}
