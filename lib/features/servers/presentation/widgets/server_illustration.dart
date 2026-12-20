import 'package:material_ui/material_ui.dart';

/// Vector illustration shared by the empty list and server identities.
class ServerIllustration extends CustomPainter {
  /// No server data is rendered into this decorative layer.
  const ServerIllustration();

  static const _lid = LinearGradient(
    colors: [Color(0xFFF3EBFF), Color(0xFFBBA3FA), Color(0xFF8060CF)],
  );
  static const _shelf = LinearGradient(
    colors: [Color(0xFFA888F1), Color(0xFF7351B7)],
  );
  static const _edge = LinearGradient(
    colors: [Color(0xFF9771EB), Color(0xFF6142AC), Color(0xFF342165)],
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 180, size.height / 180)
      ..translate(92, 64);
    final wire = Paint()
      ..color = const Color(0x42DBCAFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9;
    for (final n in [-1, 1]) {
      for (final y in [13, 44, 55, 66, 77]) {
        canvas.drawLine(
          Offset(0, y.toDouble()),
          Offset(n * 90.0, y + 45.0),
          wire,
        );
      }
      canvas
        ..drawLine(const Offset(0, 22), Offset(n * 77.0, -16), wire)
        ..drawCircle(
          Offset(n * 77.0, -16),
          2,
          Paint()..color = const Color(0xFFCAB6FF),
        )
        ..drawCircle(
          Offset(n * 63.0, 75),
          2.5,
          Paint()..color = const Color(0xFFCAB6FF),
        );
    }
    final top = Path()
      ..moveTo(-45, -4)
      ..lineTo(-6, -23)
      ..quadraticBezierTo(0, -26, 6, -23)
      ..lineTo(45, -4)
      ..quadraticBezierTo(53, 0, 45, 4)
      ..lineTo(6, 23)
      ..quadraticBezierTo(0, 26, -6, 23)
      ..lineTo(-45, 4)
      ..quadraticBezierTo(-53, 0, -45, -4)
      ..close();
    final side = Path()
      ..moveTo(-49, 0)
      ..lineTo(-49, 13)
      ..quadraticBezierTo(-49, 16, -44, 18)
      ..lineTo(-6, 37)
      ..quadraticBezierTo(0, 40, 6, 37)
      ..lineTo(44, 18)
      ..quadraticBezierTo(49, 16, 49, 13)
      ..lineTo(49, 0)
      ..close();
    final led = Paint()..strokeCap = StrokeCap.round;
    for (var j = 2; j >= 0; j--) {
      canvas
        ..save()
        ..translate(0, j * 24.0)
        ..drawPath(side, Paint()..shader = _edge.createShader(side.getBounds()))
        ..drawPath(side, wire)
        ..drawPath(
          top,
          Paint()
            ..shader = (j == 0 ? _lid : _shelf).createShader(top.getBounds()),
        )
        ..drawPath(top, wire..color = const Color(0x91EADFFF));
      for (final n in [-1, 1]) {
        final x = 40.0 * n;
        canvas
          ..drawLine(
            Offset(x, 12),
            Offset(17.0 * n, 23.5),
            led
              ..strokeWidth = 4
              ..color = const Color(0xFF35205F),
          )
          ..drawLine(
            Offset(x, 12),
            Offset(30.0 * n, 17),
            led
              ..strokeWidth = 2
              ..color = const Color(0xFFE2D7FF),
          );
      }
      canvas
        ..drawCircle(const Offset(-10, 27), 1.6, Paint()..color = Colors.white)
        ..restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ServerIllustration oldDelegate) => false;
}
