import 'dart:math';
import '../content/exercises.dart';

class SetEntry {
  final double kg;
  final int reps; // seconds or minutes for timed work
  const SetEntry(this.kg, this.reps);
  Map<String, dynamic> toJson() => {'k': kg, 'r': reps};
  factory SetEntry.from(Map m) => SetEntry((m['k'] as num).toDouble(), (m['r'] as num).toInt());
}

enum Change { up, same, down, first }

String num1(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(v * 10 == (v * 10).roundToDouble() ? 1 : 2);

/// More weight beats less weight. At the same weight, more reps wins.
({Change change, String text}) compareSets(SetEntry now, SetEntry? last, {String unit = 'rep'}) {
  if (last == null) return (change: Change.first, text: 'First time');
  final dk = now.kg - last.kg, dr = now.reps - last.reps;
  String reps(int n) => '$n $unit${n == 1 || unit == 'sec' || unit == 'min' ? '' : 's'}';
  if (dk.abs() > .01) return (change: dk > 0 ? Change.up : Change.down, text: '${num1(dk.abs())} kg ${dk > 0 ? 'more' : 'less'}');
  if (dr == 0) return (change: Change.same, text: 'Same as last time');
  return (change: dr > 0 ? Change.up : Change.down, text: '${reps(dr.abs())} ${dr > 0 ? 'more' : 'fewer'}');
}

/// Epley estimate. Past 12 reps it stops being useful, so it is capped there.
double oneRepMax(double kg, int reps) => reps <= 1 ? kg : kg * (1 + min(reps, 12) / 30);

(int, int) repRange(Exercise e) {
  final m = RegExp(r'(\d+)(?: to (\d+))?').firstMatch(e.reps)!;
  final a = int.parse(m[1]!);
  return (a, int.parse(m[2] ?? m[1]!));
}

double stepFor(Exercise e) => switch (e.gear) { 'Barbell' => 2.5, 'Dumbbells' => 2, 'Bodyweight' => 0, _ => 2.5 };

/// Double progression: fill the rep range, then add weight. Two bad sessions in a row means back off.
({SetEntry aim, String why}) suggest(Exercise e, List<List<SetEntry>> history, int set, {double ease = 1}) {
  final (lo, hi) = repRange(e);
  if (history.isEmpty || history.last.isEmpty) return (aim: SetEntry(0, lo), why: 'First time. Pick a weight you could lift 2 more times than asked.');
  final last = history.last, prev = last[min(set, last.length - 1)];
  final step = stepFor(e);
  if (ease < 1) return (aim: SetEntry(_round(prev.kg * ease, step), prev.reps), why: 'Easier today, based on your feedback.');
  if (last.every((s) => s.reps >= hi) && step > 0) return (aim: SetEntry(prev.kg + step, lo), why: 'You filled the rep range. Add ${num1(step)} kg.');
  bool missed(List<SetEntry> s) => s.isNotEmpty && s.where((x) => x.reps < lo).length * 2 > s.length;
  if (history.length >= 2 && missed(last) && missed(history[history.length - 2]) && step > 0) {
    return (aim: SetEntry(_round(prev.kg * .9, step), lo), why: 'Two tough sessions. Drop 10 percent and rebuild.');
  }
  return (aim: SetEntry(prev.kg, min(prev.reps + 1, max(hi, prev.reps))), why: 'Same weight, one more ${e.timed ? 'step' : 'rep'}.');
}

double _round(double v, double step) => step == 0 ? v : (v / step).floor() * step;

class PlanItem {
  final String ex;
  final int sets;
  const PlanItem(this.ex, this.sets);
  Map<String, dynamic> toJson() => {'e': ex, 's': sets};
  factory PlanItem.from(Map m) => PlanItem(m['e'], m['s']);
}

class PlanDay {
  final String title;
  final List<PlanItem> items;
  const PlanDay(this.title, this.items);
  int get minutes => 8 + items.fold(0, (t, i) => t + i.sets * 3);
  Map<String, dynamic> toJson() => {'t': title, 'i': [for (final i in items) i.toJson()]};
  factory PlanDay.from(Map m) => PlanDay(m['t'], [for (final i in m['i']) PlanItem.from(i)]);
}

const _split = {
  'Full body A': ['squat', 'bench_press', 'one_arm_row', 'romanian_deadlift', 'lateral_raise', 'plank'],
  'Full body B': ['hip_thrust', 'overhead_press', 'lat_pulldown', 'lunge', 'face_pull', 'dead_bug'],
  'Full body C': ['leg_press', 'incline_db_press', 'seated_row', 'seated_leg_curl', 'incline_curl', 'overhead_extension'],
  'Upper A': ['bench_press', 'barbell_row', 'overhead_press', 'lat_pulldown', 'incline_curl', 'overhead_extension'],
  'Lower A': ['squat', 'romanian_deadlift', 'leg_extension', 'seated_leg_curl', 'standing_calf_raise', 'cable_crunch'],
  'Upper B': ['incline_db_press', 'chest_supported_row', 'lateral_raise', 'pull_up', 'preacher_curl', 'pushdown'],
  'Lower B': ['hip_thrust', 'bulgarian_split_squat', 'leg_press', 'seated_leg_curl', 'seated_calf_raise', 'side_plank'],
  'Push': ['bench_press', 'db_shoulder_press', 'incline_db_press', 'lateral_raise', 'overhead_extension', 'pushdown'],
  'Pull': ['pull_up', 'barbell_row', 'chest_supported_row', 'face_pull', 'incline_curl', 'hammer_curl'],
  'Legs': ['squat', 'romanian_deadlift', 'leg_extension', 'seated_leg_curl', 'standing_calf_raise', 'hanging_leg_raise'],
};

const _week = {
  1: ['Full body A'], 2: ['Full body A', 'Full body B'], 3: ['Full body A', 'Full body B', 'Full body C'], 4: ['Upper A', 'Lower A', 'Upper B', 'Lower B'],
  5: ['Upper A', 'Lower A', 'Push', 'Pull', 'Legs'], 6: ['Push', 'Pull', 'Legs', 'Upper A', 'Lower B', 'Pull'],
};

/// Weekday (1 Monday to 7 Sunday) for each session in a week of n sessions.
const weekSlots = {1: [3], 2: [1, 4], 3: [1, 3, 5], 4: [1, 2, 4, 5], 5: [1, 2, 3, 5, 6], 6: [1, 2, 3, 4, 5, 6]};

bool gearFits(Exercise e, String gear) => switch (gear) { 'Full gym' => true, 'Dumbbells' => e.gear == 'Dumbbells' || e.bodyweight, _ => e.bodyweight };

const _rank = {'Beginner': 0, 'Intermediate': 1, 'Professional': 2};
bool levelFits(Exercise e, String level) => _rank[e.level]! <= _rank[level]!;

List<PlanDay> buildPlan({required int days, required String gear, required String level, String? focus}) {
  final out = <PlanDay>[];
  final sets = 2 + _rank[level]!.clamp(0, 2) + (level == 'Beginner' ? 1 : 0);
  for (final title in _week[days.clamp(1, 6)]!) {
    final used = <String>{};
    final items = <PlanItem>[];
    for (final id in _split[title]!) {
      final e = exerciseById[id]!;
      bool ok(Exercise x) => gearFits(x, gear) && levelFits(x, level) && !used.contains(x.id) && x.id != 'easy_run';
      final pick = ok(e)
          ? e
          : swapsFor(e).where(ok).firstOrNull ??
              exercises.where((x) => ok(x) && x.main.any((h) => e.main.contains(h) || e.also.contains(h))).firstOrNull;
      if (pick == null) continue;
      used.add(pick.id);
      items.add(PlanItem(pick.id, min(sets, 4)));
    }
    // Little equipment? Fill the day with other moves that fit, least used first.
    final seen = {for (final d in out) for (final i in d.items) i.ex};
    final spare = exercises.where((x) => gearFits(x, gear) && levelFits(x, level) && !used.contains(x.id) && x.id != 'easy_run').toList()..sort((a, b) => (seen.contains(a.id) ? 1 : 0) - (seen.contains(b.id) ? 1 : 0));
    for (final x in spare.take(max(0, 5 - items.length))) {
      used.add(x.id);
      items.add(PlanItem(x.id, min(sets, 4)));
    }
    if (focus != null) {
      final extra = exercises.where((x) => gearFits(x, gear) && levelFits(x, level) && !used.contains(x.id) && x.main.contains(focus)).firstOrNull;
      if (extra != null) items.insert(min(1, items.length), PlanItem(extra.id, 3));
    }
    out.add(PlanDay(title, items));
  }
  return out;
}

/// Where someone stands in the run-up to an event.
({int stage, int week, int weeks, double progress}) journeyAt(DateTime start, DateTime event, DateTime now, List<double> shares) {
  final weeks = max(1, (event.difference(start).inDays / 7).ceil());
  final p = (now.difference(start).inHours / max(1, event.difference(start).inHours)).clamp(0.0, 1.0);
  var acc = 0.0, stage = shares.length - 1;
  for (var i = 0; i < shares.length; i++) {
    acc += shares[i];
    if (p < acc - 1e-9) {
      stage = i;
      break;
    }
  }
  return (stage: stage, week: min(weeks, (p * weeks).floor() + 1), weeks: weeks, progress: p);
}
