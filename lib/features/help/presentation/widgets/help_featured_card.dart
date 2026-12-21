import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_feature_header.dart';
import 'package:fav/core/widgets/app_illustrated_content.dart';
import 'package:material_ui/material_ui.dart';

/// The quick-start entry, with a single semantic action.
class HelpFeaturedCard extends StatelessWidget {
  /// Creates the illustrated card.
  const HelpFeaturedCard({
    required this.title,
    required this.body,
    required this.ctaLabel,
    required this.onTap,
    super.key,
  });

  /// Guide title.
  final String title;

  /// Short description of the guide.
  final String body;

  /// Localized invitation to open the guide.
  final String ctaLabel;

  /// Opens the first step.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      button: true,
      child: AppHeroSurface(
        onTap: onTap,
        child: AppIllustratedContent(
          illustration: const _Book(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.schedule_outlined,
                    size: 17,
                    color: AppHeroSurface.muted,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      body,
                      style: text.bodySmall?.copyWith(
                        color: AppHeroSurface.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                title,
                style: text.titleLarge?.copyWith(
                  color: AppHeroSurface.foreground,
                  fontSize: 22,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AppHeroSurface.muted,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          ctaLabel,
                          style: text.labelLarge?.copyWith(
                            color: const Color(0xFF2D1F58),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      const Icon(
                        Icons.arrow_forward,
                        size: 18,
                        color: Color(0xFF2D1F58),
                      ),
                    ],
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

class _Book extends CustomPainter {
  const _Book();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 174, size.height / 174)
      ..translate(87, 87)
      ..rotate(-.15);
    final ink = Paint()..color = const Color(0xFFDED2FF);
    final orbit = Paint()
      ..color = const Color(0x55CDB7FF)
      ..style = PaintingStyle.stroke;
    canvas
      ..save()
      ..rotate(-.46);
    for (final r in [74.0, 80.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 2 * r, height: r),
        orbit,
      );
    }
    canvas
      ..drawCircle(const Offset(-74, 0), 2, ink)
      ..drawCircle(const Offset(56, 29), 2.5, ink)
      ..restore();
    for (final point in [const Offset(-38, -60), const Offset(57, -52)]) {
      canvas
        ..save()
        ..translate(point.dx, point.dy)
        ..drawPath(
          Path()
            ..moveTo(0, -10)
            ..quadraticBezierTo(0, 0, 9, 0)
            ..quadraticBezierTo(0, 0, 0, 10)
            ..quadraticBezierTo(0, 0, -9, 0)
            ..quadraticBezierTo(0, 0, 0, -10),
          ink,
        )
        ..restore();
    }
    for (final sign in [-1.0, 1.0]) {
      canvas
        ..save()
        ..scale(sign, 1);
      void page(double w, double y, Color a, Color b) {
        final path = Path()
          ..moveTo(0, y)
          ..quadraticBezierTo(w * .45, y - 20, w, y - 22)
          ..relativeLineTo(0, 62)
          ..quadraticBezierTo(w * .5, y + 41, 0, y + 62)
          ..close();
        canvas
          ..drawPath(
            path,
            Paint()
              ..shader = LinearGradient(
                colors: [a, b],
              ).createShader(path.getBounds()),
          )
          ..drawPath(path, orbit);
      }

      page(56, -15, const Color(0xFF7750C7), const Color(0xFFA68DF4));
      page(51, -21, const Color(0xFF967BDE), const Color(0xFFCAB8FF));
      page(46, -26, const Color(0xFFA992ED), const Color(0xFFF3EFFF));
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3
        ..color = const Color(0x997861B2);
      for (final y in [-16.0, -5.0, 6.0]) {
        canvas.drawPath(
          Path()
            ..moveTo(11, y)
            ..quadraticBezierTo(19, y - 6, y > 0 ? 26 : 35, y - 10),
          line,
        );
      }
      canvas.restore();
    }
    canvas
      ..drawPath(
        Path()
          ..moveTo(17, 24)
          ..lineTo(29, 18)
          ..lineTo(29, 45)
          ..lineTo(23, 41)
          ..lineTo(17, 50)
          ..close(),
        Paint()..color = const Color(0xFF80E4D0),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Book oldDelegate) => false;
}
