import 'dart:math';

import '../content/exercises.dart';
import '../logic/figure.dart';
import 'kit.dart';

/// The animated athlete. Right form lights the muscle; wrong form rings the joint that goes astray.
class FigureView extends StatefulWidget {
  final Exercise exercise;
  final bool wrong, play;
  final double height;
  final double? at; // fixes the pose, for stills
  const FigureView(this.exercise, {super.key, this.wrong = false, this.play = true, this.height = 240, this.at});
  @override
  State<FigureView> createState() => _FigureViewState();
}

class _FigureViewState extends State<FigureView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: moves[widget.exercise.move]!.gait ? 1000 : 2600));
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(FigureView old) {
    super.didUpdateWidget(old);
    _run();
  }

  void _run() {
    if (widget.play && !_still && widget.at == null && !calm(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Down slowly, a short hold, up a little faster, a short hold.
  double _t(double v) {
    if (moves[widget.exercise.move]!.gait) return (1 - cos(v * 2 * pi)) / 2;
    double s(double x) => Curves.easeInOut.transform(x.clamp(0, 1));
    if (v < .45) return s(v / .45);
    if (v < .55) return 1;
    if (v < .9) return 1 - s((v - .55) / .35);
    return 0;
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${widget.wrong ? 'Wrong way' : 'Right way'} to do ${widget.exercise.name}. ${_still ? 'Paused' : 'Playing'}. Tap to ${_still ? 'play' : 'pause'}.',
        button: true,
        child: GestureDetector(
          onTap: widget.play ? () => setState(() {
                _still = !_still;
                _run();
              }) : null,
          child: SizedBox(
              height: widget.height,
              width: double.infinity,
              child: AnimatedBuilder(animation: _c, builder: (_, _) => CustomPaint(painter: FigurePaint(moves[widget.exercise.move]!, widget.at ?? (calm(context) ? .8 : _t(_c.value)), widget.exercise, widget.wrong)))),
        ),
      );
}

/// The space one movement needs, both ways of doing it, so a person lying down fills the panel as well as one standing.
/// Small figures side by side share one scale instead.
const _standing = Rect.fromLTRB(2, -7, 118, 113);
final _boxes = <Move, Rect>{};
Rect _box(Move m) => _boxes[m] ??= () {
      var r = Rect.fromLTRB(60, 100, 60, 113);
      void add(Offset? p, [double pad = 6]) {
        if (p != null) r = r.expandToInclude(Rect.fromCircle(center: p, radius: pad));
      }

      for (final wrong in [false, true]) {
        for (final t in [0.0, .25, .5, .75, 1.0]) {
          final j = solve(m.pose(t, wrong: wrong), front: m.front);
          for (final p in [j.neck, j.shoulder, j.elbow, j.hip, j.knee, j.foot, j.toe, j.spine, j.elbow2, j.shoulder2, j.knee2, j.foot2, j.toe2, j.hip2]) {
            add(p);
          }
          add(j.head, 8);
          for (final p in [j.hand, j.hand2, j.palm]) {
            add(p, m.load == 'none' ? 5 : 12);
          }
        }
      }
      for (final (p, q) in m.scene) {
        add(p, 3);
        add(q, 3);
      }
      add(m.pulley, 4);
      if (m.front && m.load != 'none') r = r.expandToInclude(Rect.fromLTRB(8, r.top, 112, r.bottom));
      // Never larger than about one and a half times the standing size.
      if (r.width < 74) r = Rect.fromCenter(center: r.center, width: 74, height: r.height);
      if (r.height < 74) r = Rect.fromLTRB(r.left, r.bottom - 74, r.right, r.bottom);
      return Rect.fromLTRB(r.left, r.top, r.right, 113);
    }();

class FigurePaint extends CustomPainter {
  final Move m;
  final double t;
  final Exercise e;
  final bool wrong;
  FigurePaint(this.m, this.t, this.e, this.wrong);

  @override
  void paint(Canvas canvas, Size size) {
    final j = solve(m.pose(t, wrong: wrong), front: m.front), hips = m.front ? (j.hip + j.hip2!) / 2 : j.hip;
    final box = size.height < 120 ? _standing : _box(m), k = min(size.width / (box.width + 16), size.height / (box.height + 12));
    canvas.translate(size.width / 2 - box.center.dx * k, size.height - (box.bottom + 6) * k);
    canvas.scale(k);

    Paint w(double s, [Color? c]) => Paint()..color = c ?? C.wine..strokeWidth = s..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..style = PaintingStyle.stroke;
    final far = Color.alphaBlend(C.ink(.42), C.white);

    canvas.drawLine(Offset(box.left - 4, 112.5), Offset(box.right + 4, 112.5), w(1, C.ink(.18)));
    for (final (p, q) in m.scene) {
      canvas.drawLine(p, q, w(4.4, C.sky));
    }

    final parts = {for (final h in e.main) partFor(h)}, helps = {for (final h in e.also) partFor(h)};
    Color tint(String part, Color base) => wrong ? base : parts.contains(part) ? C.coral : helps.contains(part) && !parts.contains(part) ? C.sky : base;

    void limb(List<Offset> p, List<String> names, double s, Color base) {
      for (var i = 0; i < p.length - 1; i++) {
        canvas.drawLine(p[i], p[i + 1], w(s - i * .8, base));
      }
      for (var i = 0; i < p.length - 1; i++) {
        final c = tint(names[i], base);
        if (c != base) canvas.drawLine(Offset.lerp(p[i], p[i + 1], .16)!, Offset.lerp(p[i], p[i + 1], .84)!, w(s - 2.4 - i * .5, c));
      }
    }

    final other = m.front ? C.wine : far;
    if (j.foot2 != null) {
      limb([j.hip2!, j.knee2!, j.foot2!], ['thigh', 'shin'], 8.2, other);
      canvas.drawLine(j.foot2!, j.toe2!, w(5, other));
    }
    if (j.hand2 != null && !m.front) limb([j.shoulder2!, j.elbow2!, j.hand2!], ['upper', 'fore'], 6.2, other);

    // Trunk: a tapered shape, so it reads as a person and not a stick.
    final d = j.neck - j.hip, n = Offset(-d.dy, d.dx) / max(d.distance, .01);
    final Path trunk;
    if (m.front) {
      trunk = Path()..moveTo(j.shoulder2!.dx, j.shoulder2!.dy)..lineTo(j.shoulder.dx, j.shoulder.dy)..quadraticBezierTo(hips.dx + 7, (hips.dy + j.neck.dy) / 2 + 4, hips.dx + 6.4, hips.dy)..lineTo(hips.dx - 6.4, hips.dy)..quadraticBezierTo(hips.dx - 7, (hips.dy + j.neck.dy) / 2 + 4, j.shoulder2!.dx, j.shoulder2!.dy)..close();
    } else {
      final up = j.neck, mid = j.spine;
      trunk = Path()..moveTo((up + n * 4.6).dx, (up + n * 4.6).dy)..quadraticBezierTo((mid + n * 5.4).dx, (mid + n * 5.4).dy, (j.hip + n * 3.8).dx, (j.hip + n * 3.8).dy)..lineTo((j.hip - n * 3.8).dx, (j.hip - n * 3.8).dy)..quadraticBezierTo((mid - n * 4.6).dx, (mid - n * 4.6).dy, (up - n * 4.6).dx, (up - n * 4.6).dy)..close();
    }
    canvas.drawPath(trunk, Paint()..color = C.wine);
    canvas.drawPath(trunk, w(4));
    final torso = tint('torso', C.wine);
    if (torso != C.wine) canvas.drawPath(trunk, Paint()..color = torso);

    final hip = tint('hip', C.wine);
    limb([j.hip, j.knee, j.foot], ['thigh', 'shin'], 8.8, C.wine);
    canvas.drawLine(j.foot, j.toe, w(5.4));
    if (hip != C.wine) {
      for (final p in [j.hip, if (m.front) j.hip2!]) {
        canvas.drawCircle(p, 4.2, Paint()..color = hip);
      }
    }

    canvas.drawLine(j.neck, Offset.lerp(j.neck, j.head, .6)!, w(5.2, tint('neck', C.wine)));
    canvas.drawCircle(j.head, 6.6, Paint()..color = C.wine);
    if (tint('neck', C.wine) != C.wine) canvas.drawLine(j.neck, Offset.lerp(j.neck, j.head, .42)!, w(4.4, tint('neck', C.wine)));

    _cable(canvas, j, w);
    if (j.hand2 != null && m.front) {
      limb([j.shoulder2!, j.elbow2!, j.hand2!], ['upper', 'fore'], 6.6, C.wine);
      if (tint('shoulder', C.wine) != C.wine) canvas.drawCircle(j.shoulder2!, 3.4, Paint()..color = tint('shoulder', C.wine));
    }
    if (!m.front) {
      canvas.drawLine(j.shoulder, j.elbow, w(8.6, C.white));
      canvas.drawLine(j.elbow, j.hand, w(7.8, C.white));
    }
    limb([j.shoulder, j.elbow, j.hand], ['upper', 'fore'], 6.8, C.wine);
    if (tint('shoulder', C.wine) != C.wine) canvas.drawCircle(j.shoulder, 3.6, Paint()..color = tint('shoulder', C.wine));
    if (j.palm != null) canvas.drawLine(j.hand, j.palm!, w(5));
    _weight(canvas, j, w);

    if (e.move == 'leg_press') {
      final v = j.foot - j.hip, u = Offset(-v.dy, v.dx) / v.distance;
      canvas.drawLine(j.foot + v / v.distance * 4 - u * 13, j.foot + v / v.distance * 4 + u * 13, w(4.4, C.sky));
    }
    if (wrong) {
      final p = switch (m.fault) { 'spine' => j.spine, 'knee' => j.knee, 'elbow' => j.elbow, 'shoulder' => j.shoulder, 'foot' => j.foot, 'head' => j.head, _ => j.hip };
      canvas.drawCircle(p, 11 + 1.6 * t, w(2.6, C.coral));
    }
  }

  void _cable(Canvas c, Joints j, Paint Function(double, [Color?]) w) {
    if (m.pulley == null || e.gear != 'Cable' && e.gear != 'Machine') return;
    c.drawLine(m.pulley!, j.hand, w(1.1, C.ink(.45)));
    c.drawCircle(m.pulley!, 2.6, Paint()..color = C.ink(.5));
    if (m.front && j.hand2 != null && m.pulley!.dx > 100 && e.move != 'chop') {
      final p = Offset(120 - m.pulley!.dx, m.pulley!.dy);
      c.drawLine(p, j.hand2!, w(1.1, C.ink(.45)));
      c.drawCircle(p, 2.6, Paint()..color = C.ink(.5));
    }
  }

  void _weight(Canvas c, Joints j, Paint Function(double, [Color?]) w) {
    if (m.load == 'none' || e.bodyweight) return;
    final at = switch (m.load) { 'shoulder' => j.shoulder + const Offset(-1, -2), 'hip' => j.hip + const Offset(0, -7), 'foot' => j.foot, _ => j.palm ?? j.hand };
    void plate(Offset p, double r) {
      c.drawCircle(p, r, Paint()..color = C.white);
      c.drawCircle(p, r, w(2.4, C.wine));
      c.drawCircle(p, 1.8, Paint()..color = C.wine);
    }

    void bell(Offset p) {
      c.drawLine(p - const Offset(5, 0), p + const Offset(5, 0), w(2.2));
      for (final x in [-5.5, 5.5]) {
        c.drawLine(p + Offset(x, -3.4), p + Offset(x, 3.4), w(3.6));
      }
    }

    switch (e.gear) {
      case 'Barbell' || 'Bar':
        if (m.front) {
          c.drawLine(Offset(8, at.dy), Offset(112, at.dy), w(2));
          c.drawLine(Offset(12, at.dy - 9), Offset(12, at.dy + 9), w(4));
          c.drawLine(Offset(108, at.dy - 9), Offset(108, at.dy + 9), w(4));
        } else {
          plate(at, 9.5);
        }
      case 'Dumbbells' || 'Dumbbell' || 'Plate':
        bell(at);
        if (m.front && j.hand2 != null) bell(j.hand2!);
      case 'Kettlebell':
        c.drawCircle(at + const Offset(0, 6), 5, Paint()..color = C.wine);
      default:
        c.drawCircle(at, 3.2, Paint()..color = C.wine);
    }
  }

  @override
  bool shouldRepaint(FigurePaint o) => o.t != t || o.wrong != wrong || o.e != e;
}
