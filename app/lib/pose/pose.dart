import 'package:flutter/widgets.dart';

import '../content/exercises.dart';
import '../logic/figure.dart';
import '../logic/reps.dart';
import 'pose_none.dart' if (dart.library.js_interop) 'pose_web.dart' if (dart.library.io) 'pose_phone.dart' as here;

/// The camera on this device. Frames are read here and never leave it.
abstract class PoseSource {
  /// Starts the camera. Returns a plain sentence if it could not.
  Future<String?> start(void Function(PoseFrame frame, Size size) onFrame);
  void stop();
  Widget get view;
}

PoseSource? cameraPose() => here.camera();

const _joints = {'nose', 'shoulderL', 'shoulderR', 'elbowL', 'elbowR', 'wristL', 'wristR', 'hipL', 'hipR', 'kneeL', 'kneeR', 'ankleL', 'ankleR'};
const bones = [('shoulderL', 'elbowL'), ('elbowL', 'wristL'), ('shoulderR', 'elbowR'), ('elbowR', 'wristR'), ('shoulderL', 'hipL'), ('shoulderR', 'hipR'), ('hipL', 'kneeL'), ('kneeL', 'ankleL'), ('hipR', 'kneeR'), ('kneeR', 'ankleR'), ('shoulderL', 'shoulderR'), ('hipL', 'hipR')];

/// Reads {"w":640,"h":480,"t":123,"p":{"hipL":[x,y,sure]}} from the browser or the phone.
(PoseFrame, Size) readFrame(Map m) {
  final pts = <String, Offset>{}, sure = <String, double>{};
  for (final e in (m['p'] as Map).entries) {
    if (!_joints.contains(e.key)) continue;
    final v = e.value as List;
    pts[e.key] = Offset((v[0] as num).toDouble(), (v[1] as num).toDouble());
    sure[e.key] = (v[2] as num).toDouble();
  }
  return (PoseFrame(pts, (m['t'] as num).toInt(), sure), Size((m['w'] as num).toDouble(), (m['h'] as num).toDouble()));
}

/// The drawn athlete as if a camera saw them. Used for the demo and for tests.
PoseFrame demoFrame(CountedMove move, double t, int ms) {
  final m = moves[move.id]!, j = solve(m.pose(t), front: m.front);
  return PoseFrame({'nose': j.head, 'shoulderL': j.shoulder, 'elbowL': j.elbow, 'wristL': j.hand, 'hipL': j.hip, 'kneeL': j.knee, 'ankleL': j.foot}, ms);
}

Exercise demoExercise(CountedMove move) => exercises.firstWhere((e) => e.move == move.id);
