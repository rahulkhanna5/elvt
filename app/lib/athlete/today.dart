import '../content/exercises.dart';
import '../content/sports.dart';
import '../learn/learn.dart';
import '../logic/nutrition.dart';
import '../logic/training.dart';
import '../start.dart' show Dial;
import '../store/store.dart';
import '../ui/figure_view.dart';
import '../ui/kit.dart';
import 'bell_phone.dart' show onAndroid;
import 'watch.dart';

class Today extends StatelessWidget {
  const Today({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.store, p = s.me!, j = s.mine, now = s.now, i = s.planIndex(p, now), check = j.checkOn(now), t = s.targets(p, now), ate = j.ateOn(now);
    final done = j.workouts.any((w) => dayKey(w.at) == dayKey(now)) || j.runs.any((r) => dayKey(r.at) == dayKey(now));
    double sum(double Function(Portion) f) => ate.fold(0, (a, x) => a + (portionOf(x) == null ? 0 : f(portionOf(x)!)));
    final next = s.bookings.where((b) => b.client == p.id && (b.status == 'booked' || b.status == 'asked') && b.at.isAfter(now.subtract(const Duration(hours: 1)))).toList()..sort((a, b) => a.at.compareTo(b.at));
    final note = s.coachLink == null ? '' : j.coachNote;

    final session = i == null
        ? Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Rest day', style: T.h1), const SizedBox(height: 6), Text('This is when you grow. A walk and good food count.', style: T.body), const SizedBox(height: 16),
            Wrap(spacing: 10, runSpacing: 10, children: [Go('Log a run or walk', () => context.push('/train/run')), Go('Train anyway', () => context.go('/train'), quiet: true)]),
          ]))
        : Panel(
            round: 80, pad: const EdgeInsets.fromLTRB(22, 22, 44, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(j.plan[i].title, style: T.h1), const SizedBox(height: 4),
              Text('${j.plan[i].items.length} exercises, about ${j.plan[i].minutes} minutes${j.planBy.isEmpty ? '' : '. Set by ${s.people[j.planBy]?.first ?? 'your trainer'}'}', style: T.small),
              const SizedBox(height: 12),
              SizedBox(height: 84, child: ListView(scrollDirection: Axis.horizontal, children: [for (final x in j.plan[i].items) Semantics(label: exerciseById[x.ex]!.name, child: ExcludeSemantics(child: SizedBox(width: 78, child: FigureView(exerciseById[x.ex]!, play: false, at: .8, height: 84))))])),
              const SizedBox(height: 14),
              done ? const Tag('Done today', icon: Icons.check_rounded, color: C.coral) : Go(s.draftFor == '${dayKey(now)}/$i' && s.draft.isNotEmpty ? 'Carry on' : 'Start', () => context.push('/train/day/$i')),
            ]),
          );

    final tasks = [('train', 'Train or run', i == null ? '/train/run' : '/train/day/$i', 10), ('checkin', 'Check in', '/checkin', 5), ('food', 'Log a meal', '/fuel', 5), ('learn', 'Learn one thing', '/learn/lessons', 5)];
    return Screen(
      title: when(now, now) == 'Today' ? weekdays[now.weekday - 1] : '', line: '${dateText(now)}. Hello, ${p.first}.', wide: 960,
      action: Row(children: [IconButton(tooltip: 'Wake-up alarm', onPressed: () => context.push('/alarm'), icon: Icon(j.alarm.on ? Icons.alarm_on_rounded : Icons.alarm_rounded)), InkWell(borderRadius: dee(24), onTap: () => context.push('/me'), child: Semantics(label: 'Your profile', button: true, child: Face(p.name, size: 38)))]),
      children: [
        if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: Panel(color: C.sky, round: 34, onTap: () => context.push('/chats/${s.coachLink!.trainer}'), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Face(s.people[s.coachLink!.trainer]!.name, size: 34, onPanel: true), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s.people[s.coachLink!.trainer]!.first, style: T.small), Text(note, style: T.bold)]))]))),
        Cols(min: 380, [
          session,
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (check == null)
              Row1('How did you sleep?', line: 'A 20 second check-in sets today up', lead: const Icon(Icons.bedtime_outlined), onTap: () => context.push('/checkin'))
            else
              Row1(check.word, line: 'Slept ${num1(check.sleep)} hours, soreness ${check.sore} of 5', lead: SizedBox(width: 52, child: FittedBox(child: Text('${check.ready}', style: T.num(34)))), onTap: () => context.push('/checkin')),
            Row1('Food', line: '${sum((x) => x.kcal).round()} of ${t.kcal} kcal, ${sum((x) => x.protein).round()} of ${t.protein} g protein', lead: const Icon(Icons.restaurant_rounded), onTap: () => context.go('/fuel')),
            if (j.goal != null) () {
              final e = eventById[j.goal!.event]!, g = journeyAt(j.goal!.start, j.goal!.date, now, [for (final x in e.stages) x.$2]), left = j.goal!.date.difference(now).inDays;
              return Row1(e.name, line: left < 0 ? 'Event day has passed. How did it go?' : '$left days to go. ${e.stages[g.stage].$1}, week ${g.week} of ${g.weeks}', lead: const Icon(Icons.flag_outlined), onTap: () => context.push('/train/journey'));
            }() else Row1('Train for an event', line: 'A race, a meet, a tournament', lead: const Icon(Icons.flag_outlined), onTap: () => context.push('/train/events')),
            for (final b in next.take(1)) Row1('${b.kind} with ${s.people[b.trainer]?.first ?? 'your trainer'}', line: '${when(b.at, now)}, ${timeText(b.at.hour, b.at.minute)}${b.status == 'asked' ? '. Waiting for a yes' : ''}', lead: Icon(b.kind == 'Video call' ? Icons.videocam_outlined : Icons.place_outlined), onTap: () => context.push('/people/trainer/${b.trainer}')),
          ]),
        ]),
        H('Four small things', end: Text('${j.points} points', style: T.bold)),
        Cols(min: 210, gap: 10, runGap: 10, [
          for (final (id, name, to, pts) in tasks)
            () {
              final ok = s.claimedToday(id);
              return Panel(color: ok ? C.coral : C.blush, round: 30, pad: const EdgeInsets.fromLTRB(14, 13, 18, 13), onTap: () => context.push(to), child: Row(children: [Icon(ok ? Icons.check_rounded : Icons.circle_outlined, size: 21, color: C.wine), const SizedBox(width: 10), Expanded(child: Text(name, style: T.bold)), Text(ok ? 'Done' : '$pts', style: T.small.copyWith(color: C.wine))]));
            }(),
        ]),
        if (j.streak(now) > 1) Padding(padding: const EdgeInsets.only(top: 12), child: Text('${j.streak(now)} days in a row.', style: T.body)),
        const H('Worth a minute'),
        LessonHint(i == null ? 'rest' : 'log'),
      ],
    );
  }
}

class CheckInPage extends StatefulWidget {
  const CheckInPage({super.key});
  @override
  State<CheckInPage> createState() => _CheckInPageState();
}

class _CheckInPageState extends State<CheckInPage> {
  double sleep = 7, steps = 6000, pulse = 0;
  int sore = 2, energy = 3;
  double? kg;
  bool more = false;
  String filled = '';

  void _fill(WatchData w) => setState(() {
        final got = [if (w.sleep != null) 'sleep', if (w.steps != null) 'steps', if (w.pulse != null) 'pulse'];
        if (w.sleep != null) sleep = (w.sleep!.clamp(0, 12) * 2).round() / 2;
        if (w.steps != null) steps = w.steps!.clamp(0, 30000).toDouble();
        if (w.pulse != null) pulse = w.pulse!.clamp(0, 110).toDouble();
        more = more || w.steps != null || w.pulse != null;
        filled = got.isEmpty ? 'Your watch has shared nothing new yet.' : 'Your watch filled in ${got.join(', ')}. Change what looks wrong.';
      });

  @override
  Widget build(BuildContext context) {
    final s = context.store, now = CheckIn(s.now, sleep, sore, energy, more ? steps.round() : 0, pulse.round());
    kg ??= s.mine.weights.lastOrNull?.$2 ?? s.me!.kg;
    return Screen(
      back: true, title: 'Check in', wide: 560,
      foot: Go('Save', () {
        s.mine.checks.removeWhere((c) => dayKey(c.at) == dayKey(s.now));
        s.mine.checks.add(now);
        if (more && kg != null) {
          s.mine.weights.removeWhere((w) => dayKey(w.$1) == dayKey(s.now));
          s.mine.weights.add((s.now, kg!));
          s.me!.kg = double.parse(kg!.toStringAsFixed(1));
        }
        s.award('checkin', 5);
        s.changed();
        context.canPop() ? context.pop() : context.go('/today');
      }, full: true),
      children: [
        Panel(child: Row(children: [Stretch('${now.ready}', size: 54, up: now.ready >= 75), const SizedBox(width: 18), Expanded(child: Text(now.word, style: T.h2))])),
        FromWatch(_fill), if (filled.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text(filled, style: T.small)),
        Dial('Sleep', sleep, 0, 12, (v) => setState(() => sleep = v), unit: 'hours', step: .5),
        const H('Energy', top: 20), _Five(energy, const ['Flat', 'Low', 'Okay', 'Good', 'Great'], (v) => setState(() => energy = v)),
        const H('Soreness', top: 24), _Five(sore, const ['None', 'A little', 'Some', 'A lot', 'Very sore'], (v) => setState(() => sore = v)),
        const SizedBox(height: 14),
        if (!more) TextButton(onPressed: () => setState(() => more = true), child: const Text('Add weight, steps and pulse')) else ...[
          Dial('Weight', kg!, 35, 180, (v) => setState(() => kg = v), unit: 'kg', step: .1),
          Dial('Steps yesterday', steps, 0, 30000, (v) => setState(() => steps = v), step: 500),
          Dial('Resting pulse', pulse, 0, 110, (v) => setState(() => pulse = v), unit: 'beats'),
          if (!onAndroid) Text('In the Android app, a watch can fill these in. Here, type what it says.', style: T.small),
        ],
        const SizedBox(height: 20), LessonHint(now.ready < 50 ? 'rest' : 'log'),
      ],
    );
  }
}

class _Five extends StatelessWidget {
  final int now;
  final List<String> words;
  final ValueChanged<int> tap;
  const _Five(this.now, this.words, this.tap);
  @override
  Widget build(BuildContext context) => Pick([for (var i = 1; i <= 5; i++) (i, words[i - 1])], on: (v) => v == now, tap: tap);
}
