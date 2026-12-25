import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../learn/learn.dart';
import '../logic/reps.dart';
import '../logic/training.dart';
import '../pose/pose.dart';
import '../start.dart' show Dial;
import '../store/store.dart';
import '../ui/figure_view.dart';
import '../ui/kit.dart';
import 'bell_none.dart' if (dart.library.js_interop) 'bell_web.dart' as browser;
import 'bell_phone.dart';

/// Two sounds. Silent in tests.
abstract final class Sound {
  static bool mute = false;
  static AudioPlayer? _loop;
  static Future<void> rep() async {
    if (mute) return;
    try {
      final p = AudioPlayer();
      p.onPlayerComplete.listen((_) => p.dispose());
      await p.play(AssetSource('sound/rep.wav'));
    } catch (_) {}
  }

  static Future<void> ring() async {
    if (mute || _loop != null) return;
    if (kIsWeb) return browser.ring();
    try {
      _loop = AudioPlayer();
      await _loop!.setReleaseMode(ReleaseMode.loop);
      // On the alarm volume, so a silent phone still rings.
      if (onAndroid) await _loop!.setAudioContext(AudioContext(android: const AudioContextAndroid(usageType: AndroidUsageType.alarm, contentType: AndroidContentType.sonification)));
      await _loop!.play(AssetSource('sound/alarm.wav'));
      if (onAndroid) phoneLine.invokeMethod('hush').ignore(); // the notification can stop now
    } catch (_) {}
  }

  static void hush() {
    browser.hush();
    _loop?.dispose();
    _loop = null;
  }
}

enum Via { camera, demo, tap }

/// The camera, the demo figure or a tap pad, all feeding the same counter.
class RepStage extends StatefulWidget {
  final CountedMove move;
  final Via via;
  final ValueChanged<RepCounter> onRep;
  final ValueChanged<String> onProblem;
  const RepStage(this.move, this.via, {super.key, required this.onRep, required this.onProblem});
  @override
  State<RepStage> createState() => _RepStageState();
}

class _RepStageState extends State<RepStage> {
  late final counter = RepCounter(widget.move);
  PoseSource? cam;
  PoseFrame? frame;
  Size size = const Size(4, 3);
  RepResult? now;
  Timer? _demo;
  double _t = 0;
  DateTime _tapped = DateTime(2000);
  bool loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.via == Via.camera) _camera();
    if (widget.via == Via.demo) {
      final from = DateTime.now();
      _demo = Timer.periodic(const Duration(milliseconds: 40), (_) {
        final ms = DateTime.now().difference(from).inMilliseconds;
        _t = (1 - cos(ms / 2600 * 2 * pi)) / 2;
        _take(demoFrame(widget.move, _t, ms), const Size(120, 126));
      });
    }
  }

  Future<void> _camera() async {
    cam = cameraPose();
    if (cam == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onProblem('This device has no camera counter yet. Tap once for each rep.'));
      return;
    }
    loading = true;
    final wrong = await cam!.start(_take);
    if (!mounted) return;
    if (wrong != null) widget.onProblem(wrong);
    setState(() => loading = false);
  }

  void _take(PoseFrame f, Size s) {
    if (!mounted) return;
    final r = counter.add(f);
    setState(() {
      frame = f;
      size = s;
      now = r;
    });
    if (r.counted) _counted();
  }

  void _counted() {
    HapticFeedback.mediumImpact();
    Sound.rep();
    widget.onRep(counter);
  }

  @override
  void dispose() {
    _demo?.cancel();
    cam?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = counter.reps, tall = min(460.0, MediaQuery.sizeOf(context).height * .46);
    if (widget.via == Via.tap) {
      return Semantics(
        button: true, label: 'Tap once for each rep. $n so far', excludeSemantics: true,
        child: Material(color: C.sky, borderRadius: dee(110, 6), child: InkWell(
          borderRadius: dee(110, 6),
          onTap: () {
            // A real rep takes longer than this, so tapping fast does not help.
            if (DateTime.now().difference(_tapped).inMilliseconds < 1400) return;
            _tapped = DateTime.now();
            setState(() {
              counter.reps++;
              counter.clean++;
            });
            _counted();
          },
          child: SizedBox(height: tall * .8, width: double.infinity, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Stretch('$n', key: ValueKey(n), size: 110, up: n > 0), const SizedBox(height: 8), Text('Tap here once for each rep', style: T.h3)])),
        )),
      );
    }
    final cue = loading ? 'Starting the camera. The first time takes a few seconds.' : now == null ? 'Looking for you' : now!.cue.isEmpty ? (now!.depth > .6 ? 'Now push back up' : widget.move.setup) : now!.cue;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: dee(60, 6),
        child: Container(
          height: tall, width: double.infinity, color: C.blush,
          child: Stack(fit: StackFit.expand, children: [
            Center(
              child: AspectRatio(
                aspectRatio: size.width / size.height,
                child: Stack(fit: StackFit.expand, children: [
                  if (widget.via == Via.demo) FigureView(demoExercise(widget.move), at: _t, height: tall) else if (cam != null) cam!.view,
                  if (frame != null && widget.via == Via.camera) CustomPaint(painter: _Joints(frame!, size, widget.move, now!)),
                ]),
              ),
            ),
            Positioned(left: 18, top: 14, child: Stretch('$n', key: ValueKey(n), size: 84, up: n > 0)),
            if (now != null && now!.angle >= 0) Positioned(right: 26, top: 18, child: Tag('${now!.angle.round()}° at the ${widget.move.joint.$2}', color: C.white)),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Bar(now?.depth ?? 0, height: 14), const SizedBox(height: 10),
      Semantics(liveRegion: true, child: Text(cue, style: T.h2)),
    ]);
  }
}

class _Joints extends CustomPainter {
  final PoseFrame f;
  final Size from;
  final CountedMove move;
  final RepResult now;
  const _Joints(this.f, this.from, this.move, this.now);
  @override
  void paint(Canvas canvas, Size s) {
    // Mirrored, like the picture.
    Offset at(String j) => Offset(s.width - f.points[j]!.dx / from.width * s.width, f.points[j]!.dy / from.height * s.height);
    bool ok(String j) => f.trust(j) > .5;
    final busy = {move.joint.$1, move.joint.$2, move.joint.$3};
    for (final (a, b) in bones) {
      if (!ok(a) || !ok(b)) continue;
      final hot = busy.contains(a.substring(0, a.length - 1)) && busy.contains(b.substring(0, b.length - 1)) && a[a.length - 1] == b[b.length - 1];
      canvas.drawLine(at(a), at(b), Paint()..color = C.white..strokeWidth = 11..strokeCap = StrokeCap.round);
      canvas.drawLine(at(a), at(b), Paint()..color = hot ? C.coral : C.sky..strokeWidth = 7..strokeCap = StrokeCap.round);
    }
    for (final j in f.points.keys.where(ok)) {
      canvas.drawCircle(at(j), 5, Paint()..color = C.wine);
    }
  }

  @override
  bool shouldRepaint(_Joints o) => o.f != f;
}

class CountPage extends StatefulWidget {
  final String? move;
  const CountPage({super.key, this.move});
  @override
  State<CountPage> createState() => _CountPageState();
}

class _CountPageState extends State<CountPage> {
  late CountedMove move = countedMoves.firstWhere((m) => m.id == widget.move, orElse: () => countedMoves.first);
  Via? via;
  int reps = 0, clean = 0;
  Map<String, int> faults = {};
  bool done = false;
  String problem = '';
  double kg = 0;

  void _start(Via v) => setState(() {
        via = v;
        reps = clean = 0;
        faults = {};
        done = false;
        problem = '';
      });

  @override
  Widget build(BuildContext context) {
    if (done) return _result(context);
    return Screen(
      back: true, title: via == null ? 'Count my reps' : move.name, line: via == null ? 'The camera watches your joints, counts full reps and tells you what to fix.' : null, wide: 720,
      foot: via == null ? null : Row(children: [Expanded(child: Go('Finish', () => setState(() => reps > 0 ? done = true : via = null), full: true)), if (via != Via.tap) TextButton(onPressed: () => _start(Via.tap), child: const Text('Tap instead'))]),
      children: [
        if (via == null) ...[
          Pick([for (final m in countedMoves) (m, m.name)], on: (m) => m == move, tap: (m) => setState(() => move = m)), const SizedBox(height: 18),
          Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [FigureView(demoExercise(move), height: 210), const SizedBox(height: 8), Text('${move.setup}.', style: T.h2), Text('Stand about 2 metres away, in good light.', style: T.body)])), const SizedBox(height: 18),
          Wrap(spacing: 10, runSpacing: 10, children: [Go('Start the camera', () => _start(Via.camera), icon: Icons.videocam_outlined), Go('Watch a demo', () => _start(Via.demo), quiet: true), TextButton(onPressed: () => _start(Via.tap), child: const Text('Count by tapping'))]), const SizedBox(height: 14),
          Text('The picture is read on this device. It is never saved or sent.', style: T.small),
        ] else ...[
          if (problem.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(problem, style: T.bold)),
          RepStage(move, via!, key: ValueKey((move.id, via)), onRep: (c) => setState(() {
                reps = c.reps;
                clean = c.clean;
                faults = {...c.faults};
              }), onProblem: (p) => setState(() {
                problem = p;
                via = Via.tap;
              })),
        ],
      ],
    );
  }

  Widget _result(BuildContext context) {
    final s = context.store, body = move.id == 'pushup', worst = (faults.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).firstOrNull;
    return Screen(back: true, wide: 620, foot: via == Via.demo ? Go('Now you', () => setState(() => via = null), full: true) : Row(children: [Expanded(child: Go('Save', () => _save(context), full: true)), TextButton(onPressed: () => _start(via!), child: const Text('Go again'))]), children: [
      Stretch('$reps', size: 120, up: true), Text(reps == 1 ? move.name.replaceFirst(RegExp(r's$'), '').toLowerCase() : move.name.toLowerCase(), style: T.h1), const SizedBox(height: 16),
      if (via != Via.tap) ...[Bar(clean / max(1, reps), height: 16), const SizedBox(height: 8), Text('$clean of $reps with clean form', style: T.bold), const SizedBox(height: 14), if (worst != null) Panel(color: C.sky, child: Text('${worst.key}. That came up ${worst.value} ${worst.value == 1 ? 'time' : 'times'}.', style: T.h3))],
      if (!body && via != Via.demo) ...[Dial('Weight you used', kg, 0, 150, (v) => setState(() => kg = v), unit: 'kg', step: 2.5)],
      const SizedBox(height: 12), LinkRow('move:${demoExercise(move).id}'), Text('A camera sees angles, not effort or pain. If something hurts, stop.', style: T.small.copyWith(height: 2.4)),
      if (!s.signedIn) const SizedBox.shrink(),
    ]);
  }

  void _save(BuildContext context) {
    final s = context.readStore;
    if (kg > 0 || move.id == 'pushup') {
      s.finishWorkout('${move.name}, counted', {demoExercise(move).id: [SetEntry(kg, reps)]}, 'Just right');
    } else {
      s.addBest('${move.name} without weight', reps.toDouble(), 'reps', false);
      s.award('train', 10);
    }
    say(context, 'Saved');
    context.canPop() ? context.pop() : context.go('/train');
  }
}

/// Watches the clock while the app is open and opens the alarm when it is time.
class AlarmWatch extends StatefulWidget {
  final GoRouter router;
  final Widget child;
  const AlarmWatch({super.key, required this.router, required this.child});
  @override
  State<AlarmWatch> createState() => _AlarmWatchState();
}

class _AlarmWatchState extends State<AlarmWatch> {
  late final Store s = context.readStore;
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 5), (_) => _look());
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
    s.addListener(_tell);
    browser.ready(_wanted, (t) => trouble.value = t);
  }

  /// True when a tap should also get the browser ready to ring.
  bool _wanted() {
    if (!mounted) return false;
    return s.me != null && (s.mine.alarm.on || const ['/alarm', '/ring'].contains(widget.router.state.uri.path));
  }

  /// Keeps the phone's copy of the alarm the same as this one. It is off for someone who logged out.
  void _tell() => tellPhone(s.me?.ready == true ? s.mine.alarm : Alarm(), s.now);

  void _look() {
    if (!mounted) return;
    _tell();
    if (s.me?.ready == true && s.mine.alarm.due(s.now) && widget.router.state.uri.path != '/ring') widget.router.go('/ring');
  }

  @override
  void dispose() {
    _t?.cancel();
    s.removeListener(_tell);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// What stands between a web alarm and a sound, in a plain sentence. Empty when nothing does.
final trouble = ValueNotifier('');

class Trouble extends StatelessWidget {
  const Trouble({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: trouble,
        builder: (_, t, _) => t.isEmpty ? const SizedBox() : Padding(padding: const EdgeInsets.only(top: 14), child: Semantics(liveRegion: true, child: Panel(color: C.sky, child: Text(t, style: T.bold)))),
      );
}

/// Keeps the screen lit while this is showing, on Android and in browsers. A sleeping browser cannot ring.
class Awake extends StatefulWidget {
  final bool on;
  final Widget child;
  const Awake({super.key, this.on = true, required this.child});
  @override
  State<Awake> createState() => _AwakeState();
}

class _AwakeState extends State<Awake> {
  static int _holding = 0; // the next page can start before this one ends
  bool _held = false;

  void _hold(bool on) {
    if (on == _held) return;
    _held = on;
    _holding += on ? 1 : -1;
    browser.awake(_holding > 0);
    if (onAndroid) phoneLine.invokeMethod('awake', _holding > 0).ignore();
  }

  @override
  void initState() {
    super.initState();
    _hold(widget.on);
  }

  @override
  void didUpdateWidget(Awake old) {
    super.didUpdateWidget(old);
    _hold(widget.on);
  }

  @override
  void dispose() {
    _hold(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class AlarmPage extends StatelessWidget {
  const AlarmPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, a = s.mine.alarm, next = a.next(s.now);
    void put(VoidCallback f) {
      f();
      a.lastDay = '';
      s.changed();
    }

    final left = next?.difference(s.now);
    return Awake(on: a.on && kIsWeb, child: Screen(back: true, title: 'Wake-up alarm', line: 'It stops when you have done your reps. Not before.', wide: 620, children: [
      Panel(
        color: a.on ? C.coral : C.blush, round: 90, pad: const EdgeInsets.fromLTRB(22, 20, 34, 20),
        child: Row(children: [
          Expanded(child: InkWell(onTap: () async {
            final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: a.hour, minute: a.minute));
            if (t != null) {
              put(() => a
                ..hour = t.hour
                ..minute = t.minute
                ..on = true);
            }
          }, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [FittedBox(fit: BoxFit.scaleDown, child: Text(timeText(a.hour, a.minute), style: T.num(54))), const SizedBox(height: 6), Text(!a.on ? 'Off. Tap the time to change it' : left == null ? 'Pick at least one day' : 'Rings in ${left.inHours} h ${left.inMinutes % 60} min', style: T.bold)]))),
          const SizedBox(width: 14), Switch(value: a.on, onChanged: (v) => put(() => a.on = v)),
        ]),
      ),
      const Trouble(),
      if (a.on && onAndroid) const Permits(),
      const H('Days'), Pick([for (var d = 1; d <= 7; d++) (d, weekdays[d - 1].substring(0, 3))], on: a.days.contains, tap: (d) => put(() => a.days.contains(d) ? a.days.remove(d) : a.days.add(d))),
      const H('To turn it off'), Pick(const [('pushup', 'Push-ups'), ('squat', 'Squats')], on: (v) => v == a.move, tap: (v) => put(() => a.move = v)),
      Dial('How many', a.reps.toDouble(), 5, 30, (v) => put(() => a.reps = v.round())), const SizedBox(height: 20),
      Go('Try it now', () => context.push('/ring'), quiet: true),
      const H('So that it works'),
      Points([
        if (onAndroid) ...[
          'It rings with Deltoid closed, and again every minute for half an hour. Tap it to start your reps.',
          'It uses the alarm volume, so a silent phone still rings. Turn that volume up.',
          'Some phones stop closed apps, often Xiaomi, Vivo, Oppo and Realme. In the phone’s settings, let Deltoid start by itself and use the battery freely.',
        ] else ...[
          if (kIsWeb) 'Keep this page open overnight. The screen stays on, because Deltoid cannot ring when it is closed.' else 'Allow notifications. A closed app can only send you one; tap it to open the counter.',
          'Plug the phone in and turn the volume up.',
        ],
        'Lean the phone against a wall, facing the floor space you will use.', 'Need to be somewhere important? Set a normal alarm too.',
      ]),
    ]));
  }
}

/// The alarm itself.
class Ring extends StatefulWidget {
  const Ring({super.key});
  @override
  State<Ring> createState() => _RingState();
}

class _RingState extends State<Ring> {
  late final s = context.readStore;
  late final a = s.mine.alarm;
  late final real = a.due(s.now);
  late final CountedMove move = countedMoves.firstWhere((m) => m.id == a.move);
  Via? via;
  int reps = 0;
  bool up = false, excused = false;
  String problem = '';
  double held = 0;
  Timer? _hold;

  @override
  void initState() {
    super.initState();
    Sound.ring();
  }

  @override
  void dispose() {
    _hold?.cancel();
    Sound.hush();
    super.dispose();
  }

  void _stop({bool skipped = false}) {
    Sound.hush();
    _hold?.cancel();
    if (real) {
      a.lastDay = dayKey(s.now);
      if (!skipped) s.award('train', 5);
    }
    s.changed();
    setState(() {
      up = true;
      excused = skipped;
    });
  }

  @override
  Widget build(BuildContext context) {
    final home = s.me?.path == 'learn' ? '/learn' : '/today';
    if (up) {
      return Screen(wide: 620, foot: Row(children: [Expanded(child: Go('Check in for today', () => context.go('/checkin'), full: true)), TextButton(onPressed: () => context.go(home), child: const Text('Later'))]), children: [
        const SizedBox(height: 30), Text(excused ? 'Alarm off' : 'Good morning', style: T.hero), const SizedBox(height: 10), Text(excused ? 'Rest if you need to. It is set again for next time.' : '$reps ${move.name.toLowerCase()} before breakfast. The hard part is done.', style: type(20, weight: 520)),
      ]);
    }
    return PopScope(
      canPop: false,
      child: Awake(child: Screen(wide: 620, children: [
        Row(children: [const Icon(Icons.alarm_rounded, size: 30), const SizedBox(width: 10), Text(timeText(a.hour, a.minute), style: T.num(30)), const Spacer(), if (!real) TextButton(onPressed: () => context.canPop() ? context.pop() : context.go('/alarm'), child: const Text('End the test'))]), const SizedBox(height: 14),
        Text(via == null ? '${a.reps} ${move.name.toLowerCase()} to stop' : '${a.reps - reps} to go', style: T.hero), const SizedBox(height: 18),
        const Trouble(),
        if (problem.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(problem, style: T.bold)),
        if (via == null) ...[
          Panel(color: C.coral, round: 100, child: FigureView(demoExercise(move), height: 230)), const SizedBox(height: 18),
          Go('Open the camera', () => setState(() => via = Via.camera), icon: Icons.videocam_outlined, full: true), const SizedBox(height: 6),
          TextButton(onPressed: () => setState(() => via = Via.tap), child: const Text('No camera? Tap once for each rep')),
        ] else
          RepStage(move, via!, key: ValueKey(via), onRep: (c) {
            setState(() => reps = c.reps);
            if (c.reps >= a.reps) _stop();
          }, onProblem: (p) => setState(() {
                problem = p;
                via = Via.tap;
              })),
        const SizedBox(height: 22),
        // A way out for illness, injury or an emergency. Slow on purpose.
        GestureDetector(
          onTapDown: (_) => _hold = Timer.periodic(const Duration(milliseconds: 100), (_) {
            setState(() => held += 1 / 60);
            if (held >= 1) _stop(skipped: true);
          }),
          onTapUp: (_) => _let(), onTapCancel: _let,
          child: Semantics(button: true, label: 'Hurt or unwell? Turn the alarm off', onTap: () => _stop(skipped: true), excludeSemantics: true, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('Hurt or unwell? Hold here for 6 seconds', style: T.bold)), Bar(held, height: 8, color: C.wine)])),
        ),
      ])),
    );
  }

  void _let() {
    _hold?.cancel();
    if (mounted && !up) setState(() => held = 0);
  }
}
