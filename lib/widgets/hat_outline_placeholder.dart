import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Quiet line drawing of a hat, used when a shape has no photo yet.
class HatOutlinePlaceholder extends StatelessWidget {
  const HatOutlinePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface,
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.62,
          child: AspectRatio(
            aspectRatio: 1.9,
            child: CustomPaint(painter: _HatOutlinePainter()),
          ),
        ),
      ),
    );
  }
}

class _HatOutlinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.022).clamp(1.5, 3.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AppColors.espresso.withValues(alpha: 0.32);

    // Crown: straight sides with a soft dip on top.
    final crown = Path()
      ..moveTo(w * 0.30, h * 0.72)
      ..cubicTo(w * 0.29, h * 0.40, w * 0.31, h * 0.16, w * 0.38, h * 0.10)
      ..cubicTo(w * 0.45, h * 0.04, w * 0.47, h * 0.16, w * 0.50, h * 0.16)
      ..cubicTo(w * 0.53, h * 0.16, w * 0.55, h * 0.04, w * 0.62, h * 0.10)
      ..cubicTo(w * 0.69, h * 0.16, w * 0.71, h * 0.40, w * 0.70, h * 0.72);
    canvas.drawPath(crown, stroke);

    // Hat band.
    final band = Path()
      ..moveTo(w * 0.30, h * 0.62)
      ..quadraticBezierTo(w * 0.50, h * 0.72, w * 0.70, h * 0.62);
    canvas.drawPath(band, stroke);

    // Brim: a shallow curve that lifts at both ends.
    final brim = Path()
      ..moveTo(w * 0.03, h * 0.62)
      ..cubicTo(w * 0.10, h * 0.86, w * 0.30, h * 0.96, w * 0.50, h * 0.96)
      ..cubicTo(w * 0.70, h * 0.96, w * 0.90, h * 0.86, w * 0.97, h * 0.62)
      ..cubicTo(w * 0.88, h * 0.72, w * 0.78, h * 0.76, w * 0.70, h * 0.72);
    canvas.drawPath(brim, stroke);
    final brimLeft = Path()
      ..moveTo(w * 0.03, h * 0.62)
      ..cubicTo(w * 0.12, h * 0.72, w * 0.22, h * 0.76, w * 0.30, h * 0.72);
    canvas.drawPath(brimLeft, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
