import 'package:flutter/material.dart';
import '../core/branding.dart';
import '../core/theme.dart';

/// Default Glimpse mark: a purple-to-magenta rounded square with an open lens
/// ring and a soft pink "glimpse" dot. Replaceable through [Branding.logoAsset].
class GlimpseLogo extends StatelessWidget {
  const GlimpseLogo({super.key, this.size = 56, this.showWordmark = false, this.onDark = false});
  final double size;
  final bool showWordmark;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final mark = Branding.logoAsset != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(size * 0.26),
            child: Image.asset(Branding.logoAsset!, width: size, height: size, fit: BoxFit.cover),
          )
        : CustomPaint(size: Size.square(size), painter: _MarkPainter());
    final label = Semantics(label: '${Branding.appName} logo', child: mark);
    if (!showWordmark) return label;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      label,
      SizedBox(width: size * 0.28),
      Text(
        Branding.appName,
        style: TextStyle(
          fontSize: size * 0.52,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          color: onDark ? Colors.white : AppColors.offWhite,
        ),
      ),
    ]);
  }
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final rect = Offset.zero & s;
    final c = s.center(Offset.zero);

    // Soft magenta glow behind the mark, matching the Upload action.
    canvas.drawCircle(
      c,
      s.width * 0.46,
      Paint()
        ..color = AppColors.vibrantMagenta.withValues(alpha: 0.30)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.width * 0.10),
    );

    final r = RRect.fromRectAndRadius(rect, Radius.circular(s.width * 0.26));
    canvas.drawRRect(
      r,
      Paint()..shader = AppColors.brandGradient.createShader(rect),
    );

    final ring = Paint()
      ..color = AppColors.offWhite
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s.width * 0.09;
    final ringRect = Rect.fromCircle(center: c, radius: s.width * 0.26);
    // open ring (gap at the top right) reads as a lens / "g"
    canvas.drawArc(ringRect, -0.35, 5.6, false, ring);
    canvas.drawCircle(c, s.width * 0.085, Paint()..color = AppColors.softPink);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
