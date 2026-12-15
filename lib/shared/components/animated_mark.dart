import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The NEXORA mark drawn as vectors (same geometry and colours as the
/// launcher icon, see tool/make_icon.py), assembling stroke by stroke:
/// left pillar rises, the ribbon sweeps in, the right pillar drops, then a
/// soft light passes across the finished mark.
///
/// [progress] runs 0 → 1. Values outside the animation simply show the
/// finished mark, so `progress: 1` is a static logo.
class NexoraMarkPainter extends CustomPainter {
  NexoraMarkPainter(this.progress);
  final double progress;

  static const _navy = Color(0xFF0B2563);
  static const _blue = Color(0xFF1558E6);
  static const _skyTop = Color(0xFF00B0FF);
  static const _skyBottom = Color(0xFF1E50EB);

  // Shapes in the icon's 108-unit space (scaled 0.9 about the centre, as in
  // the launcher icon), then cropped to the mark's own box.
  static const _k = 0.9;
  static double _t(double v) => 54 + (v - 54) * _k;
  static const _left = [Offset(28, 74), Offset(37.5, 74), Offset(45.5, 34), Offset(36, 34)];
  static const _ribbon = [Offset(36, 34), Offset(46.5, 34), Offset(72, 74), Offset(61.5, 74)];
  static const _right = [Offset(62.5, 74), Offset(72, 74), Offset(80, 34), Offset(70.5, 34)];

  static double _phase(double p, double start, double end) => ((p - start) / (end - start)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    // Fit the mark's bounding box (x 28..80, y 34..74 before scaling) into the canvas.
    final minX = _t(28), maxX = _t(80), minY = _t(34), maxY = _t(74);
    final scale = math.min(size.width / (maxX - minX), size.height / (maxY - minY));
    final dx = (size.width - (maxX - minX) * scale) / 2 - minX * scale;
    final dy = (size.height - (maxY - minY) * scale) / 2 - minY * scale;
    Path shape(List<Offset> pts, Offset shift) {
      final p = Path();
      for (var i = 0; i < pts.length; i++) {
        final o = Offset(_t(pts[i].dx) * scale + dx + shift.dx * scale, _t(pts[i].dy) * scale + dy + shift.dy * scale);
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      return p..close();
    }

    final ease = Curves.easeOutCubic;
    final pl = ease.transform(_phase(progress, 0.00, 0.40));
    final pr = ease.transform(_phase(progress, 0.20, 0.62));
    final pp = ease.transform(_phase(progress, 0.40, 0.82));
    final shine = _phase(progress, 0.78, 1.0);

    final bounds = Offset.zero & size;
    canvas.saveLayer(bounds, Paint());

    void piece(List<Offset> pts, Offset from, double t, Paint paint) {
      if (t <= 0) return;
      final shift = Offset.lerp(from, Offset.zero, t)!;
      canvas.saveLayer(bounds, Paint()..color = Color.fromRGBO(0, 0, 0, t));
      canvas.drawPath(shape(pts, shift), paint);
      canvas.restore();
    }

    piece(_left, const Offset(0, 14), pl, Paint()..color = _navy);
    piece(
      _ribbon,
      const Offset(-10, -10),
      pr,
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, _t(34) * scale + dy), Offset(0, _t(74) * scale + dy), const [_skyTop, _skyBottom]),
    );
    piece(_right, const Offset(0, -14), pp, Paint()..color = _blue);

    // A diagonal band of light across the finished mark (only over the mark).
    if (shine > 0 && shine < 1) {
      final w = size.width;
      final x = -w * 0.6 + shine * w * 2.2;
      canvas.drawRect(
        bounds,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = ui.Gradient.linear(
            Offset(x - w * 0.25, 0),
            Offset(x + w * 0.25, size.height),
            [const Color(0x00FFFFFF), const Color(0x8CFFFFFF), const Color(0x00FFFFFF)],
            [0.0, 0.5, 1.0],
          ),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant NexoraMarkPainter old) => old.progress != progress;
}

/// Static vector mark (the finished state of the animation).
class NexoraVectorMark extends StatelessWidget {
  const NexoraVectorMark({super.key, this.size = 40, this.progress = 1});
  final double size;
  final double progress;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'NEXORA',
        image: true,
        child: CustomPaint(size: Size(size, size * 0.62), painter: NexoraMarkPainter(progress)),
      );
}
