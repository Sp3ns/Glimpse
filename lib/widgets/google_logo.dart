import 'package:flutter/material.dart';

/// The official multicolored Google "G" mark, drawn from the published
/// 24x24 vector geometry so it stays crisp at any size without an asset
/// or an SVG dependency.
class GoogleLogo extends StatelessWidget {
  const GoogleLogo({super.key, this.size = 20});
  final double size;

  @override
  Widget build(BuildContext context) {
    // The button label already says "Continue with Google": the mark is decorative.
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _GoogleLogoPainter()),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  // Official Google "G" colours and paths (viewBox 0 0 24 24).
  static const _red = Color(0xFFEA4335);
  static const _blue = Color(0xFF4285F4);
  static const _green = Color(0xFF34A853);
  static const _yellow = Color(0xFFFBBC05);

  static const _shapes = <(String, Color)>[
    (
      'M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57'
          'c2.08-1.92 3.28-4.74 3.28-8.09z',
      _blue,
    ),
    (
      'M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84'
          'C3.99 20.53 7.7 23 12 23z',
      _green,
    ),
    (
      'M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.07H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.93'
          'l2.85-2.22.81-.62z',
      _yellow,
    ),
    (
      'M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.07l3.66 2.84'
          'c.87-2.6 3.3-4.53 6.16-4.53z',
      _red,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24.0;
    final paint = Paint()..isAntiAlias = true;
    canvas.save();
    canvas.scale(scale);
    for (final (data, color) in _shapes) {
      canvas.drawPath(_parseSvgPath(data), paint..color = color);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Minimal SVG path parser covering the commands used by the Google mark:
/// M/m, L/l, H/h, V/v, C/c, S/s and Z/z. Absolute coordinates only where the
/// source uses them; relative commands map to Flutter's relative API.
Path _parseSvgPath(String data) {
  final path = Path();
  final tokens = RegExp(r'[MmLlHhVvCcSsZz]|-?\d*\.?\d+(?:e-?\d+)?')
      .allMatches(data)
      .map((m) => m.group(0)!)
      .toList();
  var i = 0;
  String command = 'M';
  double num() => double.parse(tokens[i++]);
  double cx = 0, cy = 0; // current point
  double? lastCtrlX, lastCtrlY; // for S/s reflection
  bool rel = false;

  while (i < tokens.length) {
    if (RegExp(r'^[A-Za-z]$').hasMatch(tokens[i])) {
      command = tokens[i++];
    }
    rel = command == command.toLowerCase();
    switch (command.toUpperCase()) {
      case 'M':
        final x = num(), y = num();
        cx = rel ? cx + x : x;
        cy = rel ? cy + y : y;
        path.moveTo(cx, cy);
        lastCtrlX = lastCtrlY = null;
        // Following coordinate pairs are implicit lineto.
        command = rel ? 'l' : 'L';
      case 'L':
        final x = num(), y = num();
        cx = rel ? cx + x : x;
        cy = rel ? cy + y : y;
        path.lineTo(cx, cy);
        lastCtrlX = lastCtrlY = null;
      case 'H':
        final x = num();
        cx = rel ? cx + x : x;
        path.lineTo(cx, cy);
        lastCtrlX = lastCtrlY = null;
      case 'V':
        final y = num();
        cy = rel ? cy + y : y;
        path.lineTo(cx, cy);
        lastCtrlX = lastCtrlY = null;
      case 'C':
        final x1 = num(), y1 = num(), x2 = num(), y2 = num(), x = num(), y = num();
        final c1x = rel ? cx + x1 : x1, c1y = rel ? cy + y1 : y1;
        final c2x = rel ? cx + x2 : x2, c2y = rel ? cy + y2 : y2;
        final ex = rel ? cx + x : x, ey = rel ? cy + y : y;
        path.cubicTo(c1x, c1y, c2x, c2y, ex, ey);
        lastCtrlX = c2x;
        lastCtrlY = c2y;
        cx = ex;
        cy = ey;
      case 'S':
        final x2 = num(), y2 = num(), x = num(), y = num();
        final c1x = lastCtrlX == null ? cx : cx * 2 - lastCtrlX;
        final c1y = lastCtrlY == null ? cy : cy * 2 - lastCtrlY;
        final c2x = rel ? cx + x2 : x2, c2y = rel ? cy + y2 : y2;
        final ex = rel ? cx + x : x, ey = rel ? cy + y : y;
        path.cubicTo(c1x, c1y, c2x, c2y, ex, ey);
        lastCtrlX = c2x;
        lastCtrlY = c2y;
        cx = ex;
        cy = ey;
      case 'Z':
        path.close();
        lastCtrlX = lastCtrlY = null;
    }
  }
  return path;
}
