import 'dart:math';
import 'dart:ui' show Offset;

/// A stick athlete on a 120 x 126 stage. Floor is y = 111. Side views face right.
/// Hands and feet are placed; elbows and knees are solved, so limbs never stretch.
class Fig {
  final Offset hip, foot;
  final Offset? hand, grip, el, hand2, foot2;
  final double torso, toe, bend, head, shrug, elbow, knee, palm;

  /// Where the far foot points, when it differs from the near one.
  final double? toe2;
  const Fig(this.hip, this.torso, this.foot,
      {this.hand, this.grip, this.el, this.hand2, this.foot2, this.toe = 90, this.bend = 0, this.head = 0, this.shrug = 0, this.elbow = 1, this.knee = -1, this.palm = -1, this.toe2});

  static Fig lerp(Fig a, Fig b, double t) {
    double d(double x, double y) => x + (y - x) * t;
    Offset? o(Offset? x, Offset? y) => x == null || y == null ? (x ?? y) : Offset.lerp(x, y, t);
    return Fig(Offset.lerp(a.hip, b.hip, t)!, d(a.torso, b.torso), Offset.lerp(a.foot, b.foot, t)!,
        hand: o(a.hand, b.hand), grip: o(a.grip, b.grip), el: o(a.el, b.el), hand2: o(a.hand2, b.hand2), foot2: o(a.foot2, b.foot2),
        toe: d(a.toe, b.toe), bend: d(a.bend, b.bend), head: d(a.head, b.head), shrug: d(a.shrug, b.shrug), elbow: a.elbow, knee: a.knee, palm: a.palm < 0 ? -1 : d(a.palm, b.palm), toe2: a.toe2);
  }
}

class Joints {
  final Offset head, neck, shoulder, elbow, hand, hip, knee, foot, toe, spine;
  final Offset? elbow2, hand2, shoulder2, knee2, foot2, toe2, hip2, palm;
  const Joints(this.head, this.neck, this.shoulder, this.elbow, this.hand, this.hip, this.knee, this.foot, this.toe, this.spine,
      {this.elbow2, this.hand2, this.shoulder2, this.knee2, this.foot2, this.toe2, this.hip2, this.palm});
}

Offset polar(double deg, double len) => Offset(sin(deg * pi / 180) * len, -cos(deg * pi / 180) * len);

(Offset, Offset) _reach(Offset a, Offset target, double l1, double l2, double sign) {
  final v = target - a;
  final d = v.distance.clamp((l1 - l2).abs() + .01, l1 + l2 - .01);
  final base = atan2(v.dy, v.dx);
  final k = acos(((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)).clamp(-1.0, 1.0));
  final j = a + Offset(cos(base + sign * k), sin(base + sign * k)) * l1;
  return (j, a + Offset(cos(base), sin(base)) * d);
}

const _upper = 17.0, _fore = 15.0, _leg = 24.2, _torso = 30.0;

Joints solve(Fig f, {bool front = false}) {
  final top = f.hip + polar(f.torso, _torso) - Offset(0, f.shrug);
  final head = top + Offset(0, f.shrug) + polar(f.torso + f.head, 10.5);
  final mid = (f.hip + top) / 2 + polar(f.torso - 90, f.bend * 1.6);
  if (front) {
    final sR = top + const Offset(9, 1.5), sL = top + const Offset(-9, 1.5), hR = f.hip + const Offset(5.5, 0), hL = f.hip + const Offset(-5.5, 0);
    Offset m(Offset o) => Offset(2 * f.hip.dx - o.dx, o.dy);
    final hand = f.hand ?? sR + f.grip!;
    final (eR, wR) = f.el != null ? (f.el!, hand) : _reach(sR, hand, _upper, _fore, f.elbow);
    final (kR, aR) = _reach(hR, f.foot, _leg, _leg, f.knee);
    final (eL, wL) = f.hand2 != null ? _reach(sL, f.hand2!, _upper, _fore, -f.elbow) : (m(eR), m(wR));
    return Joints(head, top, sR, eR, wR, hR, kR, aR, aR + const Offset(5, 3), mid, elbow2: eL, hand2: wL, shoulder2: sL, hip2: hL, knee2: m(kR), foot2: m(aR), toe2: m(aR + const Offset(5, 3)));
  }
  final hand = f.hand ?? top + (f.grip ?? const Offset(1, 32));
  final (e, w) = f.el != null ? (f.el!, hand) : _reach(top, hand, _upper, _fore, f.elbow);
  final (k, a) = _reach(f.hip, f.foot, _leg, _leg, f.knee);
  final two = f.foot2 != null ? _reach(f.hip, f.foot2!, _leg, _leg, f.knee) : null;
  final arm2 = f.hand2 != null ? _reach(top, f.hand2!, _upper, _fore, f.elbow) : null;
  return Joints(head, top, top, e, w, f.hip, k, a, a + polar(f.toe, 9), mid,
      elbow2: arm2?.$1, hand2: arm2?.$2, shoulder2: arm2 == null ? null : top, knee2: two?.$1, foot2: two?.$2, toe2: two == null ? null : two.$2 + polar(f.toe2 ?? f.toe + 15, 8), hip2: two == null ? null : f.hip,
      palm: f.palm < 0 ? null : w + polar(f.palm, 7));
}

class Move {
  final Fig a, b;
  final Fig? badA, badB;

  /// Which joint to ring on the wrong version.
  final String fault, load;
  final bool front, gait;
  final Offset? pulley;

  /// Benches, boxes and walls, as thick lines.
  final List<(Offset, Offset)> scene;

  /// 'arm' or 'leg' swings that limb by its angles instead of moving the hand or foot in a straight line.
  final String arc;
  const Move(this.a, this.b, {this.badA, this.badB, this.fault = 'hip', this.load = 'hand', this.front = false, this.gait = false, this.pulley, this.scene = const [], this.arc = ''});

  Fig pose(double t, {bool wrong = false}) {
    final p = wrong ? (badA ?? a) : a, q = wrong ? (badB ?? b) : b, f = Fig.lerp(p, q, t);
    Offset? hand, foot;
    if (arc.isEmpty && (front || f.el == null)) return f;
    final j = solve(p, front: front), k = solve(q, front: front), now = solve(f, front: front);
    Offset swing(Offset from1, Offset to1, Offset from2, Offset to2) {
      final u = to1 - from1, v = to2 - from2;
      var d = v.direction - u.direction;
      if (d > pi) d -= 2 * pi;
      if (d < -pi) d += 2 * pi;
      return Offset.fromDirection(u.direction + d * t, u.distance + (v.distance - u.distance) * t);
    }

    if (f.el != null && !front) hand = f.el! + swing(j.elbow, j.hand, k.elbow, k.hand);
    if (arc == 'arm') hand = now.shoulder + swing(j.shoulder, j.elbow, k.shoulder, k.elbow) + swing(j.elbow, j.hand, k.elbow, k.hand);
    if (arc == 'leg') foot = now.hip + swing(j.hip, j.knee, k.hip, k.knee) + swing(j.knee, j.foot, k.knee, k.foot);
    return Fig(f.hip, f.torso, foot ?? f.foot, hand: hand ?? f.hand, grip: hand == null ? f.grip : null, el: f.el, hand2: f.hand2, foot2: f.foot2, toe: f.toe, bend: f.bend, head: f.head, shrug: f.shrug, elbow: f.elbow, knee: f.knee, palm: f.palm, toe2: f.toe2);
  }
}

const _st = Offset(50, 60), _ft = Offset(50, 107);
const _bench = [(Offset(26, 84), Offset(78, 84)), (Offset(34, 84), Offset(34, 111)), (Offset(70, 84), Offset(70, 111))];
const _seat = [(Offset(32, 87), Offset(58, 87)), (Offset(45, 87), Offset(45, 111))];

const moves = <String, Move>{
  'squat': Move(Fig(_st, 4, _ft, grip: Offset(-1, 4)), Fig(Offset(35, 86), 38, _ft, grip: Offset(-1, 4)),
      badB: Fig(Offset(30, 82), 68, _ft, grip: Offset(-1, 4), bend: 4), fault: 'spine', load: 'shoulder'),
  'front_squat': Move(Fig(_st, 2, _ft, grip: Offset(6, 1)), Fig(Offset(39, 88), 20, _ft, grip: Offset(6, 1)),
      badB: Fig(Offset(33, 84), 52, _ft, grip: Offset(5, 9), bend: 4), fault: 'spine', load: 'shoulder'),
  'hinge': Move(Fig(Offset(33, 79), 62, _ft, hand: Offset(57, 97)), Fig(_st, 2, _ft, hand: Offset(53, 62)),
      badA: Fig(Offset(35, 72), 82, _ft, hand: Offset(57, 97), bend: 8), badB: Fig(Offset(52, 60), 350, _ft, hand: Offset(50, 62), bend: 3), fault: 'spine'),
  'rdl': Move(Fig(_st, 2, _ft, hand: Offset(53, 62)), Fig(Offset(35, 67), 82, _ft, hand: Offset(59, 94)),
      badB: Fig(Offset(38, 66), 92, _ft, hand: Offset(59, 100), bend: 9), fault: 'spine'),
  'bench': Move(Fig(Offset(72, 78), 272, Offset(92, 107), hand: Offset(44, 45)), Fig(Offset(72, 78), 272, Offset(92, 107), hand: Offset(50, 69)),
      badA: Fig(Offset(71, 68), 253, Offset(90, 107), hand: Offset(44, 45)), badB: Fig(Offset(71, 66), 251, Offset(90, 107), hand: Offset(50, 69)), fault: 'hip', scene: _bench),
  'incline': Move(Fig(Offset(66, 82), 298, Offset(88, 107), hand: Offset(42, 37)), Fig(Offset(66, 82), 298, Offset(88, 107), hand: Offset(50, 61)),
      badA: Fig(Offset(62, 82), 328, Offset(84, 107), hand: Offset(49, 25)), badB: Fig(Offset(62, 82), 328, Offset(84, 107), hand: Offset(58, 50)), fault: 'shoulder',
      scene: [(Offset(36, 75), Offset(64, 88)), (Offset(60, 88), Offset(80, 88)), (Offset(64, 88), Offset(64, 111))]),
  'pushup': Move(Fig(Offset(57.9, 85.5), 66, Offset(14, 105), hand: Offset(86, 105), toe: 130), Fig(Offset(61.4, 97.5), 80, Offset(14, 105), hand: Offset(86, 105), toe: 130),
      badA: Fig(Offset(58, 95), 48, Offset(14, 105), hand: Offset(84, 105), toe: 130, head: 40), badB: Fig(Offset(60, 104), 68, Offset(14, 105), hand: Offset(86, 105), toe: 130, head: 40), fault: 'hip'),
  'dip': Move(Fig(Offset(50, 46), 6, Offset(36, 86), hand: Offset(55, 47)), Fig(Offset(44, 66), 22, Offset(26, 98), hand: Offset(56, 47)),
      badB: Fig(Offset(42, 76), 30, Offset(25, 104), hand: Offset(56, 47), shrug: 4), fault: 'shoulder', scene: [(Offset(56, 51), Offset(56, 111))]),
  'fly': Move(Fig(Offset(60, 60), 0, Offset(68, 107), hand: Offset(98, 22), elbow: 1), Fig(Offset(60, 60), 0, Offset(68, 107), hand: Offset(62, 50), elbow: 1),
      badA: Fig(Offset(60, 60), 0, Offset(68, 107), hand: Offset(84, 28)), badB: Fig(Offset(60, 60), 0, Offset(68, 107), hand: Offset(66, 34)), fault: 'elbow', front: true, pulley: Offset(116, -6), arc: 'arm'),
  'fly_up': Move(Fig(Offset(60, 60), 0, Offset(68, 107), hand: Offset(92, 54)), Fig(Offset(60, 60), 0, Offset(68, 107), hand: Offset(62, 24)),
      badB: Fig(Offset(60, 60), 0, Offset(68, 107), hand: Offset(64, 14), shrug: 5), fault: 'shoulder', front: true, pulley: Offset(116, 106), arc: 'arm'),
  'chop': Move(Fig(Offset(60, 60), 0, Offset(70, 107), hand: Offset(94, 12), hand2: Offset(76, 14)), Fig(Offset(60, 60), 0, Offset(70, 107), hand: Offset(44, 54), hand2: Offset(38, 58)), front: true, pulley: Offset(116, -6)),
  'press': Move(Fig(_st, 2, _ft, hand: Offset(57, 27)), Fig(_st, 2, _ft, hand: Offset(51, -2)),
      badA: Fig(Offset(54, 60), 344, _ft, hand: Offset(53, 28), bend: -4), badB: Fig(Offset(55, 60), 336, _ft, hand: Offset(46, 2), bend: -6), fault: 'spine'),
  'seated_press': Move(Fig(Offset(46, 80), 354, Offset(70, 107), hand: Offset(49, 42)), Fig(Offset(46, 80), 354, Offset(70, 107), hand: Offset(43, 19)),
      badA: Fig(Offset(52, 80), 336, Offset(74, 107), hand: Offset(45, 44), bend: -5), badB: Fig(Offset(52, 80), 332, Offset(74, 107), hand: Offset(38, 22), bend: -6), fault: 'spine',
      scene: [(Offset(37, 48), Offset(37, 87)), (Offset(36, 87), Offset(60, 87)), (Offset(48, 87), Offset(48, 111))]),
  'raise': Move(Fig(Offset(60, 60), 0, Offset(67, 107), hand: Offset(74, 62), elbow: -1), Fig(Offset(60, 60), 0, Offset(67, 107), hand: Offset(100, 32), elbow: -1),
      badB: Fig(Offset(60, 60), 0, Offset(67, 107), hand: Offset(92, 8), shrug: 6, elbow: -1), fault: 'shoulder', front: true, arc: 'arm'),
  'upright': Move(Fig(Offset(60, 60), 0, Offset(67, 107), hand: Offset(76, 62), elbow: -1), Fig(Offset(60, 60), 0, Offset(67, 107), hand: Offset(78, 44), elbow: -1),
      badB: Fig(Offset(60, 60), 0, Offset(67, 107), hand: Offset(66, 24), shrug: 5, elbow: -1), fault: 'shoulder', front: true),
  'reverse_fly': Move(Fig(Offset(60, 62), 0, Offset(68, 107), hand: Offset(66, 62), elbow: -1), Fig(Offset(60, 62), 0, Offset(68, 107), hand: Offset(99, 38), elbow: -1),
      badB: Fig(Offset(60, 58), 6, Offset(68, 107), hand: Offset(92, 20), shrug: 5, elbow: -1), fault: 'shoulder', front: true, arc: 'arm'),
  'facepull': Move(Fig(_st, 2, _ft, hand: Offset(82, 26), elbow: -1), Fig(_st, 0, _ft, hand: Offset(60, 21), elbow: -1),
      badB: Fig(Offset(56, 60), 336, _ft, hand: Offset(58, 46)), fault: 'spine', pulley: Offset(118, 24)),
  'rotate': Move(Fig(Offset(60, 60), 0, Offset(67, 107), el: Offset(70, 48), hand: Offset(57, 49)), Fig(Offset(60, 60), 0, Offset(67, 107), el: Offset(70, 48), hand: Offset(85, 48)),
      badB: Fig(Offset(60, 60), 0, Offset(67, 107), el: Offset(82, 42), hand: Offset(96, 38)), fault: 'elbow', front: true),
  'rotate_in': Move(Fig(Offset(60, 60), 0, Offset(67, 107), el: Offset(70, 48), hand: Offset(85, 48)), Fig(Offset(60, 60), 0, Offset(67, 107), el: Offset(70, 48), hand: Offset(57, 49)),
      badA: Fig(Offset(60, 60), 0, Offset(67, 107), el: Offset(82, 42), hand: Offset(96, 38)), badB: Fig(Offset(60, 60), 0, Offset(67, 107), el: Offset(80, 44), hand: Offset(66, 50)), fault: 'elbow', front: true),
  'pullup': Move(Fig(Offset(56, 71), 4, Offset(36, 104), hand: Offset(60, 9)), Fig(Offset(50, 47), 8, Offset(36, 88), hand: Offset(60, 9)),
      badA: Fig(Offset(48, 70), 14, Offset(30, 108), hand: Offset(60, 9)), badB: Fig(Offset(54, 60), 4, Offset(90, 84), hand: Offset(60, 9)), fault: 'knee', scene: [(Offset(50, 6), Offset(70, 6))]),
  'pulldown': Move(Fig(Offset(46, 82), 356, Offset(70, 107), hand: Offset(54, 20)), Fig(Offset(46, 82), 352, Offset(70, 107), hand: Offset(55, 45)),
      badB: Fig(Offset(48, 82), 322, Offset(72, 107), hand: Offset(46, 56)), fault: 'spine', pulley: Offset(56, -10), scene: _seat),
  'pullover': Move(Fig(Offset(46, 61), 16, _ft, hand: Offset(82, 14)), Fig(Offset(46, 61), 12, _ft, hand: Offset(62, 62)),
      badB: Fig(Offset(46, 61), 20, _ft, hand: Offset(66, 48)), fault: 'elbow', pulley: Offset(100, -10), arc: 'arm'),
  'row': Move(Fig(Offset(36, 67), 70, _ft, hand: Offset(64, 89)), Fig(Offset(36, 67), 70, _ft, hand: Offset(55, 71)),
      badA: Fig(Offset(38, 66), 78, _ft, hand: Offset(66, 92), bend: 6), badB: Fig(Offset(46, 61), 32, _ft, hand: Offset(60, 58), bend: 3), fault: 'spine'),
  'seated_row': Move(Fig(Offset(40, 86), 6, Offset(82, 98), hand: Offset(74, 62)), Fig(Offset(40, 86), 0, Offset(82, 98), hand: Offset(50, 70)),
      badA: Fig(Offset(40, 86), 40, Offset(82, 98), hand: Offset(88, 72), bend: 6), badB: Fig(Offset(40, 86), 328, Offset(82, 98), hand: Offset(40, 74)), fault: 'spine', pulley: Offset(118, 70), scene: [(Offset(24, 92), Offset(62, 92)), (Offset(88, 84), Offset(88, 111))]),
  'shrug': Move(Fig(Offset(60, 60), 0, Offset(67, 107), hand: Offset(75, 62), elbow: -1), Fig(Offset(60, 60), 0, Offset(67, 107), hand: Offset(75, 55), shrug: 7, elbow: -1),
      badB: Fig(Offset(60, 60), 0, Offset(67, 107), hand: Offset(76, 48), shrug: 2, elbow: -1), fault: 'elbow', front: true),
  'curl': Move(Fig(_st, 2, _ft, el: Offset(50, 47), hand: Offset(54, 62)), Fig(_st, 2, _ft, el: Offset(50, 47), hand: Offset(60, 36)),
      badA: Fig(Offset(48, 60), 12, _ft, el: Offset(54, 47), hand: Offset(60, 61)), badB: Fig(Offset(55, 60), 340, _ft, el: Offset(56, 44), hand: Offset(66, 33), bend: -3), fault: 'elbow'),
  'incline_curl': Move(Fig(Offset(62, 82), 312, Offset(86, 107), el: Offset(37, 78), hand: Offset(36, 93)), Fig(Offset(62, 82), 312, Offset(86, 107), el: Offset(37, 78), hand: Offset(50, 71)),
      badB: Fig(Offset(62, 82), 312, Offset(86, 107), el: Offset(53, 71), hand: Offset(60, 58)), fault: 'elbow', scene: [(Offset(33, 68), Offset(60, 90)), (Offset(58, 90), Offset(78, 90)), (Offset(66, 90), Offset(66, 111))]),
  'preacher': Move(Fig(Offset(36, 80), 14, Offset(58, 107), el: Offset(56, 62), hand: Offset(68, 71)), Fig(Offset(36, 80), 14, Offset(58, 107), el: Offset(56, 62), hand: Offset(60, 48)),
      badA: Fig(Offset(36, 80), 20, Offset(58, 107), el: Offset(56, 62), hand: Offset(68, 71)), badB: Fig(Offset(38, 80), 345, Offset(58, 107), el: Offset(47, 58), hand: Offset(54, 44)), fault: 'spine',
      scene: [(Offset(52, 63), Offset(70, 78)), (Offset(66, 76), Offset(66, 111)), (Offset(26, 87), Offset(46, 87)), (Offset(36, 87), Offset(36, 111))]),
  'wrist': Move(Fig(Offset(38, 82), 26, Offset(60, 107), el: Offset(50, 71), hand: Offset(65, 76), palm: 150), Fig(Offset(38, 82), 26, Offset(60, 107), el: Offset(50, 71), hand: Offset(65, 76), palm: 40),
      badA: Fig(Offset(38, 82), 26, Offset(60, 107), el: Offset(50, 71), hand: Offset(65, 76), palm: 120), badB: Fig(Offset(38, 82), 22, Offset(60, 107), el: Offset(50, 69), hand: Offset(62, 60), palm: 60), fault: 'elbow', scene: _seat),
  'overhead_ext': Move(Fig(_st, 2, _ft, el: Offset(55, 13.5), hand: Offset(43, 22)), Fig(_st, 2, _ft, el: Offset(54, 13.5), hand: Offset(54, -1.5)),
      badA: Fig(Offset(56, 60), 340, _ft, el: Offset(54, 18), hand: Offset(40, 22), bend: -6), badB: Fig(Offset(56, 60), 338, _ft, el: Offset(56, 18), hand: Offset(62, 4), bend: -6), fault: 'spine', pulley: Offset(6, 106)),
  'skull': Move(Fig(Offset(72, 78), 272, Offset(92, 107), el: Offset(38, 60.5), hand: Offset(24, 64)), Fig(Offset(72, 78), 272, Offset(92, 107), el: Offset(38, 60.5), hand: Offset(36, 45.5)),
      badA: Fig(Offset(72, 78), 272, Offset(92, 107), el: Offset(27, 69), hand: Offset(13, 74)), badB: Fig(Offset(72, 78), 272, Offset(92, 107), el: Offset(46, 60.5), hand: Offset(50, 46)), fault: 'elbow', scene: _bench),
  'pushdown': Move(Fig(_st, 4, _ft, el: Offset(49, 47), hand: Offset(62, 40)), Fig(_st, 4, _ft, el: Offset(49, 47), hand: Offset(55, 61)),
      badA: Fig(Offset(46, 60), 22, _ft, el: Offset(66, 38), hand: Offset(74, 28)), badB: Fig(Offset(44, 61), 30, _ft, el: Offset(63, 51), hand: Offset(66, 65)), fault: 'elbow', pulley: Offset(68, -10)),
  'plank': Move(Fig(Offset(54.8, 93.5), 77, Offset(8, 104), el: Offset(84, 104), hand: Offset(98, 105), toe: 130), Fig(Offset(54.8, 92.5), 77, Offset(8, 104), el: Offset(84, 104), hand: Offset(98, 105), toe: 130),
      badA: Fig(Offset(55, 102), 62, Offset(8, 104), el: Offset(82, 104), hand: Offset(96, 105), toe: 130, head: 30), badB: Fig(Offset(55, 103), 61, Offset(8, 104), el: Offset(82, 104), hand: Offset(96, 105), toe: 130, head: 30), fault: 'hip'),
  'birddog': Move(Fig(Offset(40, 81), 88, Offset(17, 105), hand: Offset(70, 109), hand2: Offset(72, 109), foot2: Offset(17, 105), toe: 270), Fig(Offset(40, 81), 88, Offset(-6, 77), hand: Offset(102, 74), hand2: Offset(72, 109), foot2: Offset(17, 105), toe: 270),
      badB: Fig(Offset(42, 78), 80, Offset(0, 58), hand: Offset(98, 58), hand2: Offset(72, 109), foot2: Offset(17, 105), toe: 270, bend: -7), fault: 'spine'),
  'crunch': Move(Fig(Offset(58, 104), 272, Offset(88, 107), grip: Offset(-7, -5)), Fig(Offset(58, 104), 296, Offset(88, 107), grip: Offset(-3, -8), bend: 3, head: 12),
      badB: Fig(Offset(58, 104), 335, Offset(88, 107), grip: Offset(2, -9), head: 45), fault: 'head'),
  'deadbug': Move(Fig(Offset(60, 104), 271, Offset(84, 81), hand: Offset(31, 72), hand2: Offset(29, 72), foot2: Offset(84, 81), toe: 20), Fig(Offset(60, 104), 271, Offset(107, 98), hand: Offset(0, 95), hand2: Offset(29, 72), foot2: Offset(84, 81), toe: 20),
      badB: Fig(Offset(60, 104), 271, Offset(107, 104), hand: Offset(0, 102), hand2: Offset(29, 72), foot2: Offset(84, 81), toe: 20, bend: -6), fault: 'spine'),
  'cable_crunch': Move(Fig(Offset(47, 84), 8, Offset(26, 106), grip: Offset(7, -6), toe: 270), Fig(Offset(47, 84), 62, Offset(26, 106), grip: Offset(7, -3), bend: 8, toe: 270),
      badB: Fig(Offset(34, 92), 66, Offset(26, 106), grip: Offset(7, -6), toe: 270), fault: 'hip', pulley: Offset(84, -10)),
  'legraise': Move(Fig(Offset(60, 64), 0, Offset(60, 111), hand: Offset(60, 2)), Fig(Offset(63, 62), 354, Offset(106, 48), hand: Offset(60, 2)),
      badA: Fig(Offset(46, 62), 20, Offset(20, 100), hand: Offset(60, 2)), badB: Fig(Offset(76, 60), 335, Offset(112, 76), hand: Offset(60, 2)), fault: 'hip', scene: [(Offset(50, 0), Offset(70, 0))], arc: 'leg'),
  'walk': Move(Fig(Offset(56, 60), 2, Offset(68, 107), foot2: Offset(42, 104), grip: Offset(1, 32)), Fig(Offset(56, 60), 2, Offset(42, 104), foot2: Offset(68, 107), grip: Offset(1, 32)),
      badA: Fig(Offset(56, 61), 22, Offset(72, 107), foot2: Offset(38, 104), grip: Offset(1, 32), bend: 5), badB: Fig(Offset(56, 61), 22, Offset(38, 104), foot2: Offset(72, 107), grip: Offset(1, 32), bend: 5), fault: 'spine', gait: true),
  'lunge': Move(Fig(Offset(50, 64), 3, Offset(72, 107), foot2: Offset(26, 104)), Fig(Offset(49, 84), 8, Offset(72, 107), foot2: Offset(24, 104)),
      badB: Fig(Offset(62, 84), 42, Offset(72, 107), foot2: Offset(24, 104), bend: 4), fault: 'knee'),
  'split': Move(Fig(Offset(46, 63), 5, Offset(66, 107), foot2: Offset(18, 82)), Fig(Offset(46, 83), 14, Offset(66, 107), foot2: Offset(14, 85)),
      badB: Fig(Offset(60, 84), 46, Offset(66, 107), foot2: Offset(18, 84), bend: 4), fault: 'knee', scene: [(Offset(2, 91), Offset(24, 91)), (Offset(6, 91), Offset(6, 111)), (Offset(20, 91), Offset(20, 111))]),
  'stepup': Move(Fig(Offset(48, 63), 14, Offset(70, 84), foot2: Offset(42, 107)), Fig(Offset(69, 37), 4, Offset(70, 84), foot2: Offset(60, 84)),
      badA: Fig(Offset(46, 64), 46, Offset(70, 84), foot2: Offset(40, 107)), badB: Fig(Offset(62, 46), 44, Offset(70, 84), foot2: Offset(48, 92)), fault: 'spine', scene: [(Offset(60, 90), Offset(90, 90)), (Offset(60, 90), Offset(60, 111)), (Offset(90, 90), Offset(90, 111))]),
  'leg_press': Move(Fig(Offset(42, 92), 312, Offset(84, 69), hand: Offset(46, 95), toe: 30), Fig(Offset(42, 92), 312, Offset(66, 79), hand: Offset(46, 95), toe: 30),
      badB: Fig(Offset(47, 86), 300, Offset(60, 82), hand: Offset(46, 95), toe: 30), fault: 'hip', load: 'none', scene: [(Offset(16, 74), Offset(40, 100)), (Offset(40, 100), Offset(56, 102))]),
  'leg_ext': Move(Fig(Offset(40, 78), 346, Offset(60, 100), hand: Offset(42, 82)), Fig(Offset(40, 78), 346, Offset(88, 76), hand: Offset(42, 82), toe: 50),
      badB: Fig(Offset(42, 70), 328, Offset(88, 60), hand: Offset(42, 82), toe: 40), fault: 'hip', load: 'foot', scene: [(Offset(30, 50), Offset(34, 85)), (Offset(34, 85), Offset(60, 85)), (Offset(46, 85), Offset(46, 111))], arc: 'leg'),
  'leg_curl': Move(Fig(Offset(40, 78), 4, Offset(88, 78), hand: Offset(56, 74), toe: 20), Fig(Offset(40, 78), 8, Offset(54, 98), hand: Offset(56, 74), toe: 70),
      badB: Fig(Offset(42, 70), 16, Offset(60, 98), hand: Offset(56, 74), toe: 70), fault: 'hip', load: 'foot', scene: [(Offset(32, 50), Offset(32, 85)), (Offset(32, 85), Offset(60, 85)), (Offset(46, 85), Offset(46, 111))], arc: 'leg'),
  'nordic': Move(Fig(Offset(40, 82), 2, Offset(16, 105), grip: Offset(10, 14), toe: 270), Fig(Offset(60, 91), 56, Offset(16, 105), grip: Offset(12, 10), toe: 270),
      badB: Fig(Offset(42, 82), 84, Offset(16, 105), grip: Offset(10, 14), toe: 270), fault: 'hip', load: 'none'),
  'thrust': Move(Fig(Offset(48, 100), 323, Offset(78, 107), hand: Offset(54, 94)), Fig(Offset(60, 77), 272, Offset(78, 107), hand: Offset(58, 72)),
      badB: Fig(Offset(60, 68), 256, Offset(80, 107), hand: Offset(58, 64), bend: -5), fault: 'spine', load: 'hip', scene: [(Offset(12, 82), Offset(36, 82)), (Offset(16, 82), Offset(16, 111)), (Offset(32, 82), Offset(32, 111))]),
  'abduct': Move(Fig(Offset(60, 60), 0, Offset(66, 107), el: Offset(80, 44), hand: Offset(68, 57)), Fig(Offset(60, 60), 0, Offset(90, 101), el: Offset(80, 44), hand: Offset(68, 57)), front: true, load: 'none', arc: 'leg'),
  'adduct': Move(Fig(Offset(60, 60), 0, Offset(90, 101), el: Offset(80, 44), hand: Offset(68, 57)), Fig(Offset(60, 60), 0, Offset(64, 107), el: Offset(80, 44), hand: Offset(68, 57)), front: true, load: 'none', arc: 'leg'),
  'calf': Move(Fig(Offset(49, 61), 1, Offset(49.1, 107.6), toe: 80), Fig(Offset(51, 53), 1, Offset(51.1, 100.2), toe: 130),
      badA: Fig(Offset(46, 64), 6, Offset(49.6, 105), toe: 98), badB: Fig(Offset(47, 62), 6, Offset(50, 103), toe: 112), fault: 'knee', load: 'none', scene: [(Offset(54, 111), Offset(72, 111))]),
  'seated_calf': Move(Fig(Offset(40, 83), 356, Offset(61, 107.6), hand: Offset(60, 80), toe: 80), Fig(Offset(40, 83), 356, Offset(63, 100), hand: Offset(60, 74), toe: 130), load: 'none', scene: _seat),
  'tib': Move(Fig(Offset(46, 61), 352, Offset(56, 107), toe: 94), Fig(Offset(46, 61), 352, Offset(56, 107), toe: 45), load: 'none', scene: [(Offset(36, 14), Offset(36, 111))]),
  'balance': Move(Fig(Offset(50, 60), 2, _ft, foot2: Offset(34, 92), hand: Offset(76, 44), hand2: Offset(26, 46)), Fig(Offset(51, 60.5), 356, _ft, foot2: Offset(36, 90), hand: Offset(76, 40), hand2: Offset(26, 42)),
      badA: Fig(Offset(50, 60), 18, _ft, foot2: Offset(28, 96), hand: Offset(78, 52), hand2: Offset(34, 40)), badB: Fig(Offset(52, 60), 342, _ft, foot2: Offset(40, 98), hand: Offset(68, 34), hand2: Offset(16, 50)), fault: 'spine'),
  'neck': Move(Fig(Offset(70, 104), 270, Offset(100, 107), hand: Offset(71, 107)), Fig(Offset(70, 104), 270, Offset(100, 107), hand: Offset(71, 107), head: 38), load: 'none'),
  'run': Move(Fig(Offset(56, 60), 9, Offset(76, 98), foot2: Offset(26, 86), hand: Offset(42, 54), hand2: Offset(76, 40)), Fig(Offset(56, 60), 9, Offset(26, 86), foot2: Offset(76, 98), hand: Offset(76, 40), hand2: Offset(42, 54)),
      badA: Fig(Offset(52, 62), 354, Offset(92, 104), foot2: Offset(18, 88), hand: Offset(34, 50), hand2: Offset(72, 30)), badB: Fig(Offset(52, 62), 354, Offset(18, 88), foot2: Offset(92, 104), hand: Offset(72, 30), hand2: Offset(34, 50)), fault: 'foot', gait: true),
  'good_morning': Move(Fig(_st, 4, _ft, grip: Offset(-1, 4)), Fig(Offset(34, 67), 78, _ft, grip: Offset(-1, 4)),
      badB: Fig(Offset(34, 84), 44, _ft, grip: Offset(-1, 4)), fault: 'knee', load: 'shoulder'),
  'sumo': Move(Fig(Offset(36, 83), 42, _ft, hand: Offset(55, 95)), Fig(_st, 2, _ft, hand: Offset(53, 62)),
      badA: Fig(Offset(33, 68), 80, _ft, hand: Offset(58, 95), bend: 4), badB: Fig(Offset(38, 64), 50, _ft, hand: Offset(58, 76), bend: 5), fault: 'hip'),
  'back_ext': Move(Fig(Offset(58, 66), 150, Offset(24, 100), grip: Offset(-9, -4), toe: 135), Fig(Offset(58, 66), 45, Offset(24, 100), grip: Offset(-1, 10), toe: 135),
      badB: Fig(Offset(58, 66), 12, Offset(24, 100), grip: Offset(7, 9), toe: 135, bend: -6), fault: 'spine', load: 'none',
      scene: [(Offset(51, 85), Offset(63, 73)), (Offset(56, 79), Offset(56, 111)), (Offset(14, 96), Offset(29, 111))]),
  'hack_squat': Move(Fig(Offset(47, 63), 330, Offset(74, 103), grip: Offset(7, 5), toe: 60), Fig(Offset(58, 82), 330, Offset(74, 103), grip: Offset(7, 5), toe: 60),
      badB: Fig(Offset(50, 68), 330, Offset(74, 103), grip: Offset(7, 5), toe: 60), fault: 'knee', load: 'none', scene: [(Offset(24, 39), Offset(65, 110)), (Offset(68, 112), Offset(91, 98))]),
  'db_row': Move(Fig(Offset(40, 62), 78, Offset(31, 107), hand: Offset(69, 86), hand2: Offset(73, 83), foot2: Offset(17, 86), toe2: 270), Fig(Offset(40, 62), 78, Offset(31, 107), hand: Offset(58, 68), hand2: Offset(73, 83), foot2: Offset(17, 86), toe2: 270),
      badB: Fig(Offset(40, 62), 56, Offset(31, 107), hand: Offset(54, 54), hand2: Offset(73, 80), foot2: Offset(17, 86), toe2: 270, bend: 3), fault: 'shoulder', scene: [(Offset(6, 92), Offset(82, 92)), (Offset(14, 92), Offset(14, 111)), (Offset(74, 92), Offset(74, 111))]),
  'supported_row': Move(Fig(Offset(38, 72), 48, Offset(15, 106), hand: Offset(66, 82)), Fig(Offset(38, 72), 48, Offset(15, 106), hand: Offset(53, 68)),
      badB: Fig(Offset(38, 72), 16, Offset(15, 106), hand: Offset(47, 58), bend: -3), fault: 'spine', scene: [(Offset(45, 77), Offset(69, 55)), (Offset(56, 67), Offset(56, 111)), (Offset(42, 111), Offset(70, 111))]),
  'behind_curl': Move(Fig(Offset(56, 60), 5, Offset(62, 107), foot2: Offset(44, 104), el: Offset(50, 45), hand: Offset(43, 58)), Fig(Offset(56, 60), 5, Offset(62, 107), foot2: Offset(44, 104), el: Offset(50, 45), hand: Offset(61, 35)),
      badA: Fig(Offset(30, 60), 2, Offset(34, 107), foot2: Offset(20, 104), el: Offset(30, 47), hand: Offset(27, 62)), badB: Fig(Offset(30, 60), 2, Offset(34, 107), foot2: Offset(20, 104), el: Offset(30, 47), hand: Offset(40, 36)), fault: 'foot', pulley: Offset(4, 106)),
  'concentration': Move(Fig(Offset(36, 82), 40, Offset(62, 107), el: Offset(58, 76), hand: Offset(61, 91)), Fig(Offset(36, 82), 40, Offset(62, 107), el: Offset(58, 76), hand: Offset(70, 67)),
      badA: Fig(Offset(36, 82), 30, Offset(62, 107), el: Offset(54, 73), hand: Offset(58, 88)), badB: Fig(Offset(36, 82), 350, Offset(62, 107), el: Offset(38, 68), hand: Offset(50, 59), bend: -3), fault: 'spine', scene: _seat),
  'side_plank': Move(Fig(Offset(59, 93.5), 77.4, Offset(12, 104), el: Offset(88, 104), hand: Offset(102, 105), hand2: Offset(88, 55), toe: 257), Fig(Offset(59, 92.5), 77, Offset(12, 104), el: Offset(88, 104), hand: Offset(102, 105), hand2: Offset(88, 54), toe: 257),
      badA: Fig(Offset(59, 102), 60, Offset(12, 104), el: Offset(86, 104), hand: Offset(100, 105), hand2: Offset(85, 55), toe: 265), badB: Fig(Offset(59, 103), 59, Offset(12, 104), el: Offset(86, 104), hand: Offset(100, 105), hand2: Offset(85, 55), toe: 265), fault: 'hip'),
  'raise_cable': Move(Fig(Offset(60, 60), 0, Offset(67, 107), hand: Offset(70, 62), hand2: Offset(46, 58), elbow: -1), Fig(Offset(60, 60), 0, Offset(67, 107), hand: Offset(100, 32), hand2: Offset(46, 58), elbow: -1),
      badB: Fig(Offset(60, 60), 342, Offset(67, 107), hand: Offset(91, 28), hand2: Offset(38, 56), elbow: -1), fault: 'hip', front: true, pulley: Offset(6, 64), arc: 'arm'),
};

/// Muscle region -> the part of the figure that lights up.
String partFor(String head) {
  if (head.startsWith('quad') || head.startsWith('ham') || head.startsWith('add')) return 'thigh';
  if (head.startsWith('glute') || head.contains('hip') || head == 'iliopsoas') return 'hip';
  if (head.startsWith('calf') || head == 'soleus' || head == 'tibialis' || head == 'fibularis') return 'shin';
  if (head.startsWith('biceps') || head.startsWith('triceps') || head == 'brachialis') return 'upper';
  if (head.startsWith('forearm')) return 'fore';
  if (head.startsWith('delt') || head.startsWith('cuff')) return 'shoulder';
  if (head == 'neck') return 'neck';
  return 'torso';
}
