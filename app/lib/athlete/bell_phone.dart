import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../store/store.dart';
import '../ui/kit.dart';

// The phone's side of the alarm, for when the app is closed. Written in Alarm.kt for Android and PoseCamera.swift for iPhone.

const phoneLine = MethodChannel('deltoid/alarm');
bool get onAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

String _told = '';

/// Gives the phone the alarm to ring by itself. Does nothing when it already has this one.
void tellPhone(Alarm a, DateTime now) {
  if (kIsWeb || !(onAndroid || defaultTargetPlatform == TargetPlatform.iOS)) return;
  final m = {'on': a.on, 'hour': a.hour, 'minute': a.minute, 'days': a.days.toList()..sort(), 'done': a.lastDay == dayKey(now), 'task': '${a.reps} ${a.move == 'squat' ? 'squats' : 'push-ups'}'};
  if ('$m' == _told) return;
  _told = '$m';
  phoneLine.invokeMethod('set', m).ignore();
}

/// What the phone still has to allow before the alarm can ring in a closed app. Empty when all is well.
class Permits extends StatefulWidget {
  const Permits({super.key});
  @override
  State<Permits> createState() => _PermitsState();
}

class _PermitsState extends State<Permits> {
  static const _all = [('notes', 'Let it make a sound', 'Allow notifications'), ('exact', 'Let it ring on time', 'Allow alarms and reminders'), ('full', 'Let it open on the lock screen', 'Allow full screen notifications')];
  Map _has = const {};
  late final _life = AppLifecycleListener(onResume: _check);

  @override
  void initState() {
    super.initState();
    _life;
    _check();
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      final m = await phoneLine.invokeMapMethod('check');
      if (mounted && m != null) setState(() => _has = m);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final need = [for (final x in _all) if (_has[x.$1] == false) x], quiet = _has['loud'] == false;
    if (need.isEmpty && !quiet) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Panel(color: C.sky, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(need.isEmpty ? 'Check your volume' : need.length == 1 ? 'One more step' : '${need.length} more steps', style: T.h2),
        for (final (id, what, how) in need) Row1(what, line: how, onTap: () => phoneLine.invokeMethod('allow', id).ignore()),
        if (quiet) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Your alarm volume is low. Turn it up in the phone’s sound settings.', style: T.bold)),
      ])),
    );
  }
}
