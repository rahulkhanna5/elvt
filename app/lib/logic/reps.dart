import 'dart:math';
import 'dart:ui' show Offset;

/// One camera frame. Points are in any consistent unit with y pointing down.
/// Names: nose, shoulderL/R, elbowL/R, wristL/R, hipL/R, kneeL/R, ankleL/R.
class PoseFrame {
  final Map<String, Offset> points;
  final Map<String, double> sure;
  final int ms;
  const PoseFrame(this.points, this.ms, [this.sure = const {}]);
  double trust(String p) => points.containsKey(p) ? (sure[p] ?? 1) : 0;
}

double angleAt(Offset a, Offset b, Offset c) {
  final u = a - b, v = c - b;
  final m = u.distance * v.distance;
  return m == 0 ? 180 : acos(((u.dx * v.dx + u.dy * v.dy) / m).clamp(-1.0, 1.0)) * 180 / pi;
}

class CountedMove {
  final String id, name, setup;

  /// The joint that opens and closes: outer, middle, outer.
  final (String, String, String) joint;
  final double open, closed;
  const CountedMove(this.id, this.name, this.setup, this.joint, this.open, this.closed);
}

const countedMoves = [
  CountedMove('squat', 'Squats', 'Stand side on, whole body in view', ('hip', 'knee', 'ankle'), 155, 105),
  CountedMove('pushup', 'Push-ups', 'Phone on the floor, side on', ('shoulder', 'elbow', 'wrist'), 150, 100),
  CountedMove('curl', 'Curls', 'Stand side on, elbow visible', ('shoulder', 'elbow', 'wrist'), 145, 65),
  CountedMove('press', 'Overhead press', 'Face the camera, leave room above', ('shoulder', 'elbow', 'wrist'), 155, 95),
  CountedMove('lunge', 'Lunges', 'Stand side on, whole body in view', ('hip', 'knee', 'ankle'), 155, 110),
];

class RepResult {
  final int reps, clean;
  final double angle, depth;
  final String cue;
  final bool visible, counted;
  const RepResult(this.reps, this.clean, this.angle, this.depth, this.cue, this.visible, this.counted);
}

/// Counts a rep only after a full trip: open, closed, open again.
/// The gap between the two thresholds stops shaky joints from double counting.
class RepCounter {
  final CountedMove move;
  int reps = 0, clean = 0;
  bool _down = false;
  double _smooth = -1, _lowest = 180;
  int _lastMs = -99999;
  String _fault = '';
  final Map<String, int> faults = {};
  RepCounter(this.move);

  RepResult add(PoseFrame f) {
    final (a, b, c) = move.joint;
    double seen(String s) => [a, b, c].map((j) => f.trust('$j$s')).reduce(min);
    final side = seen('L') >= seen('R') ? 'L' : 'R';
    if (seen(side) < .5) return RepResult(reps, clean, _smooth, 0, 'Step back so your whole body shows', false, false);
    Offset p(String j) => f.points['$j$side']!;
    final raw = angleAt(p(a), p(b), p(c));
    _smooth = _smooth < 0 ? raw : _smooth * .45 + raw * .55;
    var counted = false, cue = _form(f, side);
    if (cue.isNotEmpty) _fault = cue;
    _lowest = min(_lowest, _smooth);
    if (!_down && _smooth < move.closed) {
      _down = true;
    } else if (_down && _smooth > move.open && f.ms - _lastMs > 450) {
      _down = false;
      reps++;
      counted = true;
      if (_fault.isEmpty) {
        clean++;
      } else {
        faults[_fault] = (faults[_fault] ?? 0) + 1;
      }
      _lastMs = f.ms;
      _lowest = 180;
      _fault = '';
    } else if (!_down && _smooth > move.open && _lowest < move.open - 18 && _lowest >= move.closed) {
      cue = move.id == 'squat' || move.id == 'lunge' || move.id == 'pushup' ? 'Go a little lower' : 'Use the full range';
      _lowest = 180;
    }
    final depth = ((move.open - _smooth) / (move.open - move.closed)).clamp(0.0, 1.0);
    return RepResult(reps, clean, _smooth, depth, cue.isNotEmpty ? cue : (counted ? 'Good rep' : ''), true, counted);
  }

  String _form(PoseFrame f, String s) {
    bool has(List<String> j) => j.every((x) => f.trust('$x$s') > .5);
    Offset p(String j) => f.points['$j$s']!;
    double lean() {
      final v = p('shoulder') - p('hip');
      return (atan2(v.dx, -v.dy) * 180 / pi).abs();
    }

    switch (move.id) {
      case 'pushup':
        if (has(['shoulder', 'hip', 'ankle']) && angleAt(p('shoulder'), p('hip'), p('ankle')) < 155) {
          final line = Offset.lerp(p('shoulder'), p('ankle'), .45)!;
          return p('hip').dy > line.dy ? 'Lift your hips' : 'Lower your hips';
        }
      case 'squat' || 'lunge':
        if (has(['shoulder', 'hip']) && lean() > 55) return 'Keep your chest up';
        final both = ['kneeL', 'kneeR', 'ankleL', 'ankleR'].every((x) => f.trust(x) > .6);
        if (both && move.id == 'squat' && _down) {
          final k = (f.points['kneeL']!.dx - f.points['kneeR']!.dx).abs(), a = (f.points['ankleL']!.dx - f.points['ankleR']!.dx).abs();
          final leg = (p('hip') - p('ankle')).distance;
          if (a > leg * .3 && k < a * .7) return 'Push your knees out';
        }
      case 'curl':
        if (has(['shoulder', 'hip', 'elbow'])) {
          if (angleAt(p('hip'), p('shoulder'), p('elbow')) > 40) return 'Keep your elbow by your side';
          if (lean() > 18) return 'Stand still, no swinging';
        }
      case 'press':
        if (has(['shoulder', 'hip']) && lean() > 18) return 'Do not lean back';
    }
    return '';
  }
}
