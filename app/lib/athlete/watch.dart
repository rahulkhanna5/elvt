import 'package:flutter/services.dart';

import '../store/store.dart';
import '../ui/kit.dart';
import 'bell_phone.dart' show onAndroid;

// Sleep, steps, resting pulse and runs from a watch or another app. Android keeps them in Health Connect. See Health.kt.

const _line = MethodChannel('deltoid/health');

class WatchRun {
  final DateTime at;
  final double km;
  final int seconds;
  final bool walk;
  const WatchRun(this.at, this.km, this.seconds, this.walk);
  DateTime get end => at.add(Duration(seconds: seconds));
}

class WatchData {
  final double? sleep;
  final int? steps, pulse;
  final List<WatchRun> runs;
  const WatchData({this.sleep, this.steps, this.pulse, this.runs = const []});
  factory WatchData.from(Map m) => WatchData(
        sleep: (m['sleep'] as num?)?.toDouble(), steps: (m['steps'] as num?)?.toInt(), pulse: (m['pulse'] as num?)?.toInt(),
        runs: [for (final r in (m['runs'] as List? ?? const []).cast<Map>()) WatchRun(DateTime.fromMillisecondsSinceEpoch(r['at']), (r['km'] as num).toDouble(), (r['seconds'] as num).toInt(), r['walk'] == true)],
      );
}

/// Runs worth logging that are not logged yet. Two apps often save the same run, so overlapping ones count once.
List<WatchRun> newRuns(List<WatchRun> found, List<Run> logged) {
  final out = <WatchRun>[];
  for (final r in found) {
    if (r.km < .4 || r.km > 500 || r.seconds < 60 || r.seconds > 604800) continue;
    if (out.any((o) => o.at.isBefore(r.end) && r.at.isBefore(o.end))) continue;
    // A run typed in by hand carries the time it was saved, so the same day and distance also means the same run.
    if (logged.any((l) => l.at.isBefore(r.end) && r.at.isBefore(l.at.add(Duration(seconds: l.seconds))) || dayKey(l.at) == dayKey(r.at) && (l.km - r.km).abs() < r.km * .1)) continue;
    out.add(r);
  }
  return out;
}

void manageWatch() => _line.invokeMethod('manage').ignore();

/// Offers to fill a page from the watch. Fills it at once when that was allowed before. Shows nothing where it cannot work.
class FromWatch extends StatefulWidget {
  final ValueChanged<WatchData> onData;
  const FromWatch(this.onData, {super.key});
  @override
  State<FromWatch> createState() => _FromWatchState();
}

class _FromWatchState extends State<FromWatch> {
  String state = 'none';

  @override
  void initState() {
    super.initState();
    if (onAndroid) _go('state');
  }

  Future<void> _go(String how) async {
    try {
      final now = await _line.invokeMethod<String>(how) ?? 'none';
      if (!mounted) return;
      setState(() => state = now);
      if (now != 'ok') return;
      final m = await _line.invokeMapMethod('read');
      if (mounted && m != null) widget.onData(WatchData.from(m));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => switch (state) {
        'ask' => Row1('Fill in from your watch', line: 'Reads sleep, steps, resting pulse and runs from Health Connect. Nothing is saved until you press Save.', lead: const Icon(Icons.watch_outlined), onTap: () => _go('ask')),
        'install' => Row1('Get Health Connect', line: 'Google’s free app that shares your watch’s data with Deltoid', lead: const Icon(Icons.watch_outlined), onTap: manageWatch),
        _ => const SizedBox(),
      };
}
