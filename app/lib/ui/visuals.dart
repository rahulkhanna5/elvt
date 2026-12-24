import 'dart:math';

import '../content/muscles.dart';
import 'kit.dart';

/// A line over time. One line, one colour, first and last values written out.
class Trend extends StatelessWidget {
  final List<(DateTime, double)> points;
  final String Function(double) label;
  final bool lowIsGood;
  final double height;
  final Color color;
  const Trend(this.points, {super.key, required this.label, this.lowIsGood = false, this.height = 130, this.color = C.coral});

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) return Text(points.isEmpty ? 'Nothing logged yet.' : '${label(points.first.$2)}. One more entry draws the line.', style: T.small);
    return Semantics(
      label: 'From ${label(points.first.$2)} on ${dateText(points.first.$1)} to ${label(points.last.$2)} on ${dateText(points.last.$1)}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(height: height, width: double.infinity, child: CustomPaint(painter: _TrendPaint(points, color, lowIsGood, label(points.last.$2)))),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(dateText(points.first.$1), style: T.small), Text(dateText(points.last.$1), style: T.small)]),
      ]),
    );
  }
}

class _TrendPaint extends CustomPainter {
  final List<(DateTime, double)> p;
  final Color color;
  final bool flip;
  final String last;
  _TrendPaint(this.p, this.color, this.flip, this.last);
  @override
  void paint(Canvas canvas, Size s) {
    var lo = p.map((e) => e.$2).reduce(min), hi = p.map((e) => e.$2).reduce(max);
    if (hi - lo < hi.abs() * .02) {
      lo -= hi.abs() * .02 + .5;
      hi += hi.abs() * .02 + .5;
    }
    final t0 = p.first.$1.millisecondsSinceEpoch, t1 = max(t0 + 1, p.last.$1.millisecondsSinceEpoch);
    Offset at((DateTime, double) e) {
      final y = (e.$2 - lo) / (hi - lo);
      return Offset(6 + (s.width - 16) * (e.$1.millisecondsSinceEpoch - t0) / (t1 - t0), 28 + (s.height - 38) * (flip ? y : 1 - y));
    }

    final o = p.map(at).toList(), line = Path()..moveTo(o.first.dx, o.first.dy);
    for (final q in o.skip(1)) {
      line.lineTo(q.dx, q.dy);
    }
    canvas.drawPath(Path.from(line)..lineTo(o.last.dx, s.height)..lineTo(o.first.dx, s.height)..close(), Paint()..color = C.blush);
    canvas.drawPath(line, Paint()..color = color..strokeWidth = 3.5..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
    canvas.drawCircle(o.last, 7, Paint()..color = C.wine);
    canvas.drawCircle(o.last, 3, Paint()..color = C.white);
    write(canvas, last, Offset(o.last.dx, max(0, o.last.dy - 28)), T.bold, right: true);
  }

  @override
  bool shouldRepaint(_TrendPaint old) => old.p != p;
}

void write(Canvas c, String text, Offset at, TextStyle style, {bool right = false, bool center = false, double width = 400}) {
  final t = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout(maxWidth: width);
  t.paint(c, at - Offset(right ? t.width : center ? t.width / 2 : 0, 0));
}

/// Columns with the number on top. For weeks, days and counts.
class Columns extends StatelessWidget {
  final List<(String, double)> data;
  final int mark; // highlighted column, -1 for none
  final String Function(double) label;
  final double height;
  const Columns(this.data, {super.key, this.mark = -1, required this.label, this.height = 130});
  @override
  Widget build(BuildContext context) {
    final top = max(1e-9, data.map((d) => d.$2).fold(0.0, max));
    return SizedBox(
      height: height,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, d) in data.indexed)
          Expanded(
            child: MergeSemantics(
              child: Padding(
                padding: EdgeInsets.only(right: i == data.length - 1 ? 0 : 6),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(d.$2 == 0 ? '' : label(d.$2), style: type(12.5, weight: i == mark ? 760 : 520, line: 1.2))),
                  const SizedBox(height: 4),
                  Container(height: max(3, (height - 46) * d.$2 / top), decoration: BoxDecoration(color: i == mark ? C.coral : d.$2 == 0 ? C.ink(.08) : C.sky, borderRadius: const BorderRadius.vertical(top: Radius.circular(3)).copyWith(topRight: const Radius.circular(16)))),
                  const SizedBox(height: 6),
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(d.$1, style: type(12.5, color: C.ink(.72), line: 1.2))),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Two-part bar, used for muscle fibres and the 80/20 rule.
class FibreBar extends StatelessWidget {
  final int left;
  final String a, b;
  const FibreBar(this.left, this.a, this.b, {super.key});
  @override
  Widget build(BuildContext context) => Semantics(
        label: '$a $left percent, $b ${100 - left} percent',
        child: ExcludeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(borderRadius: dee(22, 3), child: SizedBox(height: 40, child: Row(children: [
              Expanded(flex: left, child: Container(color: C.sky, alignment: Alignment.centerLeft, padding: const EdgeInsets.only(left: 12), child: Text('$left%', style: T.num(17)))),
              const SizedBox(width: 3),
              Expanded(flex: 100 - left, child: Container(color: C.coral, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: Text('${100 - left}%', style: T.num(17)))),
            ]))),
            const SizedBox(height: 7),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Flexible(child: Text(a, style: T.small)), const SizedBox(width: 12), Flexible(child: Text(b, style: T.small, textAlign: TextAlign.right))]),
          ]),
        ),
      );
}

/// The four-step growth timeline, shared by every muscle.
class Timeline extends StatelessWidget {
  const Timeline({super.key});
  @override
  Widget build(BuildContext context) => Column(children: [
        for (final (i, (time, what)) in growthTimeline.indexed)
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(width: 30, child: Column(children: [Container(width: 10.0 + i * 5, height: 10.0 + i * 5, decoration: BoxDecoration(color: C.coral, borderRadius: dee(20, 2))), if (i < 3) Expanded(child: Container(width: 3, color: C.blush))])),
              const SizedBox(width: 10),
              Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(time, style: T.h3), Text(what, style: T.body.copyWith(color: C.ink(.8)))]))),
            ]),
          ),
      ]);
}

/// The drawing at the top of a guide.
class GuideArt extends StatelessWidget {
  final String id;
  const GuideArt(this.id, {super.key});
  @override
  Widget build(BuildContext context) => switch (id) {
        'timeline' => const Timeline(),
        'fibres' => const _FibreList(),
        'overload' => _Paint('Weight and reps climbing like stairs: 40 kg for 8 to 12 reps, then 42.5 kg from 8 again', 190, _overload),
        'sexes' => const _Sexes(),
        'pace' => const _Pace(),
        'zones' => const _Zones(),
        'taper' => _Paint('Training load falls over the last two weeks while freshness rises', 180, _taper),
        'energy' => _Paint('Sprint energy lasts about 10 seconds, sugar burning up to 2 minutes, oxygen for the rest', 190, _energy),
        'recovery' => _Paint('After training you dip, recover in two to three days, then rise a little above where you began', 180, _recovery),
        _ => const SizedBox.shrink(),
      };
}

class _Paint extends StatelessWidget {
  final String label;
  final double height;
  final void Function(Canvas, Size) draw;
  const _Paint(this.label, this.height, this.draw);
  @override
  Widget build(BuildContext context) => Semantics(label: label, image: true, child: SizedBox(height: height, width: double.infinity, child: CustomPaint(painter: _Fn(draw))));
}

class _Fn extends CustomPainter {
  final void Function(Canvas, Size) draw;
  const _Fn(this.draw);
  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);
  @override
  bool shouldRepaint(_Fn o) => false;
}

Paint _stroke(Color c, [double w = 4]) => Paint()..color = c..style = PaintingStyle.stroke..strokeWidth = w..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;

void _overload(Canvas c, Size s) {
  const reps = [8, 9, 10, 12, 8, 9, 11, 12, 8];
  final w = s.width / reps.length;
  for (final (i, r) in reps.indexed) {
    final step = i < 4 ? 0 : i < 8 ? 1 : 2, h = 22.0 + r * 5 + step * 34;
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(i * w, s.height - 26 - h, w - 5, h), topLeft: const Radius.circular(3), topRight: const Radius.circular(14)), Paint()..color = r == 12 ? C.coral : [C.blush, C.sky, C.blush][step]);
    write(c, '$r', Offset(i * w + (w - 5) / 2, s.height - 26 - h + 8), type(14, weight: 700, line: 1), center: true);
  }
  for (final (i, t) in ['40 kg', '42.5 kg', '45'].indexed) {
    write(c, t, Offset(i * 4 * w, s.height - 20), T.small);
  }
}

void _taper(Canvas c, Size s) {
  const load = [.55, .7, .82, .95, .6, .38], fresh = [.42, .36, .3, .22, .5, .86];
  final w = s.width / 6, h = s.height - 30;
  for (final (i, v) in load.indexed) {
    c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(i * w, h - h * v, w - 6, h * v), topLeft: const Radius.circular(3), topRight: const Radius.circular(16)), Paint()..color = i > 3 ? C.sky : C.blush);
  }
  final p = Path()..moveTo(w / 2, h - h * fresh[0]);
  for (var i = 1; i < 6; i++) {
    p.lineTo(i * w + w / 2 - 3, h - h * fresh[i]);
  }
  c.drawPath(p, _stroke(C.coral, 4.5));
  c.drawCircle(Offset(5 * w + w / 2 - 3, h - h * fresh[5]), 7, Paint()..color = C.wine);
  write(c, 'Bars: training load. Line: how fresh you feel.', Offset(0, s.height - 20), T.small);
}

void _energy(Canvas c, Size s) {
  final h = s.height - 46;
  Path hill(double peak, double wide, double tall, {bool stay = false}) {
    final p = Path()..moveTo(0, h);
    for (var x = 0.0; x <= s.width; x += 3) {
      final u = x / s.width, y = stay ? tall / (1 + exp(-(u - peak) / wide)) : tall * exp(-pow((u - peak) / wide, 2));
      p.lineTo(x, h - h * y);
    }
    return p..lineTo(s.width, h)..close();
  }

  c.drawPath(hill(.62, .09, .72, stay: true), Paint()..color = C.sky);
  c.drawPath(hill(.4, .19, .82), Paint()..color = Color.alphaBlend(C.ink(.12), C.blush));
  c.drawPath(hill(.08, .13, .98), Paint()..color = C.coral);
  write(c, 'Power', Offset(4, h - 24), type(13.5, weight: 700));
  write(c, 'Sugar', Offset(s.width * .4, h * .42), type(13.5, weight: 700), center: true);
  write(c, 'Oxygen', Offset(s.width * .86, h * .55), type(13.5, weight: 700), center: true);
  for (final (x, t) in [(0.0, '0'), (.2, '10 sec'), (.62, '2 min'), (1.0, 'Hours')]) {
    write(c, t, Offset(s.width * x, h + 8), T.small, center: x > 0 && x < 1, right: x == 1);
  }
}

void _recovery(Canvas c, Size s) {
  final base = s.height * .42, w = s.width;
  c.drawLine(Offset(0, base), Offset(w, base), _stroke(C.ink(.18), 1.5));
  final p = Path()..moveTo(0, base)..lineTo(w * .14, base)..cubicTo(w * .22, s.height * .95, w * .3, s.height * .85, w * .45, base)..cubicTo(w * .55, s.height * .06, w * .68, s.height * .08, w * .78, s.height * .16)..quadraticBezierTo(w * .92, s.height * .28, w, base);
  c.drawPath(p, _stroke(C.coral, 5));
  c.drawCircle(Offset(w * .7, s.height * .115), 7, Paint()..color = C.wine);
  write(c, 'Train', Offset(w * .02, base - 26), T.small);
  write(c, 'Tired', Offset(w * .27, s.height * .84), T.small, center: true);
  write(c, 'Best time to train again', Offset(w * .7, base + 12), T.bold, center: true, width: 200);
}

class _FibreList extends StatelessWidget {
  const _FibreList();
  @override
  Widget build(BuildContext context) {
    final m = ['calves', 'shins', 'glutes', 'quads', 'hamstrings', 'chest', 'triceps'].map((i) => muscleById[i]).nonNulls.toList()..sort((a, b) => b.slowTwitch - a.slowTwitch);
    return Column(children: [for (final x in m) Padding(padding: const EdgeInsets.only(bottom: 12), child: Row(children: [SizedBox(width: 96, child: Text(x.name, style: T.bold)), Expanded(child: Bar(x.slowTwitch / 100, height: 22, color: C.sky, track: C.coral)), SizedBox(width: 50, child: Text('${x.slowTwitch}%', style: T.num(15), textAlign: TextAlign.right))])),
      Text('Blue is the slow-fibre share, on average. People vary a lot.', style: T.small)]);
  }
}

class _Sexes extends StatelessWidget {
  const _Sexes();
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(bottom: 16), child: Row(children: [
          for (final (name, color) in const [('Women', C.coral), ('Men', C.sky)]) ...[Container(width: 18, height: 14, decoration: BoxDecoration(color: color, borderRadius: dee(7, 2))), const SizedBox(width: 7), Text(name, style: T.bold), const SizedBox(width: 18)],
        ])),
        for (final (what, w, m, note) in const [('Upper body strength', .55, 1.0, 'Women about 50 to 60 percent of men'), ('Lower body strength', .7, 1.0, 'Women about 60 to 75 percent of men'), ('Growth rate from training', .97, 1.0, 'About the same')])
          Padding(padding: const EdgeInsets.only(bottom: 16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(what, style: T.bold), const SizedBox(height: 6), Bar(w, height: 14), const SizedBox(height: 3), Bar(m, height: 14, color: C.sky), const SizedBox(height: 5), Text('$note, on average', style: T.small)])),
      ]);
}

class _Zones extends StatelessWidget {
  const _Zones();
  @override
  Widget build(BuildContext context) => Column(children: [
        for (final (i, (n, feel, pct)) in const [('1  Warm-up', 'Barely working', '50 to 60%'), ('2  Easy', 'Full sentences', '60 to 70%'), ('3  Steady', 'Short sentences', '70 to 80%'), ('4  Threshold', 'A few words', '80 to 90%'), ('5  Maximum', 'No talking', '90 to 100%')].indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Align(alignment: Alignment.centerLeft, child: FractionallySizedBox(widthFactor: .6 + i * .1, child: Container(padding: const EdgeInsets.fromLTRB(14, 10, 20, 10), decoration: BoxDecoration(color: [C.blush, C.sky, C.sky, C.coral, C.coral][i], borderRadius: dee(24, 4)),
                child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(n, style: T.bold), Text(feel, style: type(13.5, line: 1.3))])), Text(pct, style: type(14, weight: 700))])))),
          ),
      ]);
}

class _Pace extends StatefulWidget {
  const _Pace();
  @override
  State<_Pace> createState() => _PaceState();
}

class _PaceState extends State<_Pace> {
  double sec = 360;
  String _c(num s) => '${s ~/ 60}:${(s.round() % 60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 28, runSpacing: 12, children: [Stat(_c(sec), 'minutes per km'), Stat((3600 / sec).toStringAsFixed(1), 'km per hour'), Stat(_c(sec * 5), '5K time')]),
          Slider(value: sec, min: 210, max: 540, divisions: 66, label: '${_c(sec)} per km', onChanged: (v) => setState(() => sec = v)),
          Text('Slide to feel the link between pace and speed.', style: T.small),
        ]),
      );
}
