import 'package:flutter/material.dart';

/// Tres controles deslizantes de pie, con su perilla en forma de aro. Los de
/// Material son horizontales.
class IconoAjustes extends StatelessWidget {
  const IconoAjustes({super.key});

  @override
  Widget build(BuildContext context) {
    final IconThemeData tema = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(tema.size ?? 24),
      painter: _PintorAjustes(tema.color ?? Colors.black),
    );
  }
}

class _PintorAjustes extends CustomPainter {
  final Color color;

  const _PintorAjustes(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final Paint trazo = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final (double x, double y) in const [(6, 16), (12, 8), (18, 16)]) {
      // Un solo trazo por control: si el color es translúcido, no se encima.
      canvas.drawPath(
        Path()
          ..moveTo(x, 4)
          ..lineTo(x, y - 2)
          ..addOval(Rect.fromCircle(center: Offset(x, y), radius: 2))
          ..moveTo(x, y + 2)
          ..lineTo(x, 20),
        trazo,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorAjustes anterior) => anterior.color != color;
}
