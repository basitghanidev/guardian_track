import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Displays the generated GuardianTrack app emblem with a crisp vector fallback.
class GuardianBrandMark extends StatelessWidget {
  const GuardianBrandMark({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.sm + (size > 40 ? 2 : 0)),
      child: SizedBox(
        width: size,
        height: size,
        child: Transform.scale(
          scale: 1.38,
          child: Image.asset(
            'assets/images/app_icon.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => CustomPaint(
              size: Size.square(size),
              painter: _GuardianBrandPainter(),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuardianBrandPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final bgRect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(s * 0.28),
    );
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppTheme.navy, AppTheme.navyLight],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(bgRect, bgPaint);

    // Subtle radar ring
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.032
      ..color = AppTheme.tealBright.withValues(alpha: 0.35);
    canvas.drawCircle(Offset(s * 0.5, s * 0.5), s * 0.35, ringPaint);

    // Shield path
    final shield = Path()
      ..moveTo(s * 0.5, s * 0.2)
      ..lineTo(s * 0.74, s * 0.29)
      ..lineTo(s * 0.74, s * 0.49)
      ..cubicTo(s * 0.74, s * 0.65, s * 0.63, s * 0.75, s * 0.5, s * 0.82)
      ..cubicTo(s * 0.37, s * 0.75, s * 0.26, s * 0.65, s * 0.26, s * 0.49)
      ..lineTo(s * 0.26, s * 0.29)
      ..close();

    final shieldPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AppTheme.tealBright, AppTheme.teal],
      ).createShader(Offset.zero & size);
    canvas.drawPath(shield, shieldPaint);

    // White location pin inside shield
    final pinCenter = Offset(s * 0.5, s * 0.48);
    final pinPath = Path()
      ..addOval(Rect.fromCircle(center: pinCenter, radius: s * 0.115))
      ..moveTo(s * 0.415, s * 0.53)
      ..lineTo(s * 0.5, s * 0.67)
      ..lineTo(s * 0.585, s * 0.53)
      ..close();
    canvas.drawPath(pinPath, Paint()..color = Colors.white);

    // Inner dot
    canvas.drawCircle(pinCenter, s * 0.048, Paint()..color = AppTheme.navy);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
