import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';

import '../content/exercises.dart';
import '../content/sports.dart';
import '../learn/learn.dart';
import '../logic/running.dart';
import '../logic/training.dart';
import '../start.dart' show Dial;
import '../store/store.dart';
import '../ui/figure_view.dart';
import '../ui/kit.dart';
import '../ui/visuals.dart';
import 'watch.dart';

String bestText(Best b) => b.unit == 'time' ? clock(b.value) : '${num1(b.value)} ${b.unit}';

/// Sessions per week for the last eight weeks, oldest first.
List<(String, double)> weekly(Journal j, DateTime now, double Function(DateTime from, DateTime to) f) => [
      for (var w = 7; w >= 0; w--)
        () {
          final monday = DateTime(now.year, now.month, now.day - now.weekday + 1 - w * 7);
          return (w == 0 ? 'Now' : dateText(monday), f(monday, DateTime(monday.year, monday.month, monday.day + 7)));
        }(),
    ];

class Train extends StatelessWidget {
  const Train({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, p = s.me!, j = s.mine, now = s.now, slots = j.plan.isEmpty ? const <int>[] : weekSlots[j.plan.length.clamp(1, 6)]!;
    final bests = s.bestsOf(p.id);
    bool within(DateTime d, DateTime a, DateTime b) => !d.isBefore(a) && d.isBefore(b);
    return Screen(title: 'Train', wide: 960, action: TextButton(onPressed: () => _settings(context), child: const Text('Change plan')), children: [
      if (j.planBy.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Your week, set by ${s.people[j.planBy]?.name ?? 'your trainer'}.', style: T.body)),
      for (final (i, d) in j.plan.indexed)
        () {
          final done = j.workouts.where((w) => w.title == d.title && now.difference(w.at).inDays < 7 && within(w.at, DateTime(now.year, now.month, now.day - now.weekday + 1), now.add(const Duration(days: 1)))).isNotEmpty, today = slots[i] == now.weekday;
          return Row1(d.title, line: d.items.map((x) => exerciseById[x.ex]!.name).take(3).join(', '), lead: SizedBox(width: 44, child: Text(weekdays[slots[i] - 1].substring(0, 3), style: today ? T.bold : T.small)),
              end: done ? const Icon(Icons.check_rounded, semanticLabel: 'Done') : today ? const Tag('Today', color: C.coral) : null, onTap: () => context.push('/train/day/$i'));
        }(),
      const SizedBox(height: 18),
      Wrap(spacing: 10, runSpacing: 10, children: [Go('Log a run', () => context.push('/train/run'), icon: Icons.directions_run_rounded), Go('Count reps', () => context.push('/count'), icon: Icons.videocam_outlined, quiet: true)]),
      const H('Sessions each week'),
      Columns(weekly(j, now, (a, b) => (j.workouts.where((w) => within(w.at, a, b)).length + j.runs.where((r) => within(r.at, a, b)).length).toDouble()), mark: 7, label: (v) => '${v.round()}'),
      H('Personal bests', end: TextButton(onPressed: () => context.push('/train/bests'), child: const Text('See all'))),
      if (bests.isEmpty) Text('Your first session sets the first ones.', style: T.body) else Cols(min: 150, gap: 20, runGap: 20, [for (final b in bests.take(6)) Stat(bestText(b), '${b.name}, ${dateText(b.at)}')]),
      const H('Aim for something'),
      if (j.goal != null) Row1(eventById[j.goal!.event]!.name, line: '${dateText(j.goal!.date)}. ${j.goal!.target}', lead: const Icon(Icons.flag_outlined), onTap: () => context.push('/train/journey')) else Row1('Pick a race or event', line: 'A step by step plan up to the day', lead: const Icon(Icons.flag_outlined), onTap: () => context.push('/train/events')),
    ]);
  }

  void _settings(BuildContext context) {
    final s = context.readStore, p = s.me!;
    sheet(context, 'Your training week', (c) => StatefulBuilder(builder: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (s.mine.planBy.isNotEmpty) Text('A new plan replaces the one your trainer set.', style: T.body),
          Dial('Days a week', p.days.toDouble(), 1, 6, (v) => set(() => p.days = v.round())), const SizedBox(height: 12),
          Pick(const [('Full gym', 'Full gym'), ('Dumbbells', 'Dumbbells'), ('None', 'Just my body')], on: (v) => v == p.gear, tap: (v) => set(() => p.gear = v)), const SizedBox(height: 14),
          Pick.words(const ['Beginner', 'Intermediate', 'Professional'], p.level, (v) => set(() => p.level = v)), const SizedBox(height: 20),
          Go('Build my plan', () {
            s.rebuildPlan();
            Navigator.pop(c);
          }, full: true),
        ])));
  }
}

/// Logging a session. One lift at a time, always beside last time.
class LogDay extends StatefulWidget {
  final int day;
  const LogDay(this.day, {super.key});
  @override
  State<LogDay> createState() => _LogDayState();
}

class _LogDayState extends State<LogDay> {
  late final Store s = context.readStore;
  late final PlanDay? plan = s.mine.plan.elementAtOrNull(widget.day);
  late final List<PlanItem> items = [...?plan?.items];
  late final Map<String, List<SetEntry>> sets = s.draft;
  int at = 0, rest = 0;
  double kg = 0;
  int reps = 0;
  String why = '';
  Timer? _clock;
  SetEntry? last;
  bool finished = false;

  Exercise get e => exerciseById[items[at].ex]!;
  List<SetEntry> get mine => sets.putIfAbsent(e.id, () => []);

  @override
  void initState() {
    super.initState();
    final key = '${dayKey(s.now)}/${widget.day}';
    if (s.draftFor != key) {
      sets.clear();
      s.draftFor = key;
    }
    if (items.isEmpty) return;
    at = items.indexWhere((i) => (sets[i.ex]?.length ?? 0) < i.sets);
    if (at < 0) at = items.length - 1;
    _aim();
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void _aim() {
    final past = s.mine.history(e.id), a = suggest(e, past, mine.length, ease: s.mine.ease);
    last = past.isEmpty ? null : past.last[min(mine.length, past.last.length - 1)];
    kg = mine.isNotEmpty && past.isEmpty ? mine.last.kg : a.aim.kg;
    reps = mine.isNotEmpty && past.isEmpty ? mine.last.reps : a.aim.reps;
    why = a.why;
  }

  void _rest() {
    _clock?.cancel();
    rest = e.compound ? 150 : 75;
    _clock = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || rest <= 1) {
        t.cancel();
        if (mounted) HapticFeedback.heavyImpact();
      }
      if (mounted) setState(() => rest = max(0, rest - 1));
    });
  }

  void _done() {
    HapticFeedback.mediumImpact();
    setState(() {
      mine.add(SetEntry(kg, reps));
      _rest();
      if (mine.length >= items[at].sets && at < items.length - 1) at++;
      _aim();
    });
    s.changed();
  }

  int get total => items.fold(0, (t, i) => t + i.sets);
  int get logged => sets.values.fold(0, (t, x) => t + x.length);

  Future<void> _finish() async {
    if (logged == 0) return context.canPop() ? context.pop() : context.go('/train');
    final felt = await sheet<String>(context, 'How was that?', (c) => Pick.words(const ['Easy', 'Just right', 'Too hard'], '', (v) => Navigator.pop(c, v)));
    if (felt == null || !mounted) return;
    final before = {for (final x in sets.entries) if (x.value.isNotEmpty) x.key: s.mine.history(x.key).lastOrNull};
    final kept = {for (final x in sets.entries) if (x.value.isNotEmpty) x.key: [...x.value]};
    final beaten = s.finishWorkout(plan!.title, {...kept}, felt);
    setState(() {
      finished = true;
      _clock?.cancel();
      _summary = (kept, before, beaten, felt);
    });
  }

  (Map<String, List<SetEntry>>, Map<String, List<SetEntry>?>, List<String>, String)? _summary;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return Screen(back: true, title: 'Nothing planned here', children: [Go('Open Train', () => context.go('/train'))]);
    if (finished) return _end(context);
    final v = compareSets(SetEntry(kg, reps), last, unit: e.timed ? (e.reps.contains('min') ? 'min' : 'sec') : 'rep'), up = v.change == Change.up;
    final unit = e.reps.contains('min') ? 'min' : e.timed ? 'sec' : reps == 1 ? 'rep' : 'reps', full = mine.length >= items[at].sets, weights = !e.bodyweight;
    return Screen(
      wide: 620,
      head: Padding(padding: const EdgeInsets.fromLTRB(8, 0, 20, 8), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: Row(children: [IconButton(tooltip: 'Leave. Your sets are kept', onPressed: () => context.canPop() ? context.pop() : context.go('/train'), icon: const Icon(Icons.close_rounded)), Expanded(child: Bar(logged / total)), const SizedBox(width: 12), Text('$logged of $total sets', style: T.small)])))),
      foot: Row(children: [
        Expanded(child: Go(full ? 'Add another set' : 'Done, set ${mine.length + 1} of ${items[at].sets}', _done, full: true, quiet: full)),
        const SizedBox(width: 8),
        at == items.length - 1 && full ? Go('Finish', _finish) : TextButton(onPressed: _finish, child: const Text('Finish')),
      ]),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Semantics(header: true, child: Text(e.name, style: T.h1)), const SizedBox(height: 4), Text(last == null ? 'First time' : 'Last time: ${weights ? '${num1(last!.kg)} kg for ' : ''}${last!.reps} $unit', style: T.body)])),
          SizedBox(width: 118, child: FigureView(e, height: 112)),
        ]),
        const SizedBox(height: 14),
        AnimatedContainer(
          duration: Duration(milliseconds: calm(context) ? 0 : 260), padding: const EdgeInsets.fromLTRB(18, 18, 26, 18), decoration: BoxDecoration(color: up ? C.coral : C.blush, borderRadius: dee(86, 6)),
          child: Column(children: [
            if (weights) _Knob(num1(kg), 'kg', up, () => setState(() => kg = max(0, kg - max(stepFor(e), 1))), () => setState(() => kg += max(stepFor(e), 1)), (t) => setState(() => kg = double.tryParse(t) ?? kg)),
            _Knob('$reps', unit, up, () => setState(() => reps = max(1, reps - (e.timed && unit == 'sec' ? 5 : 1))), () => setState(() => reps += e.timed && unit == 'sec' ? 5 : 1), (t) => setState(() => reps = int.tryParse(t) ?? reps)),
            const SizedBox(height: 8),
            Semantics(liveRegion: true, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [if (up) const Padding(padding: EdgeInsets.only(right: 8), child: Delta(turns: -.25, color: C.wine, size: 14)), Text(v.text, style: T.h3)])),
          ]),
        ),
        const SizedBox(height: 10),
        Text(why, style: T.small),
        if (rest > 0) Padding(padding: const EdgeInsets.only(top: 14), child: Panel(color: C.sky, round: 34, pad: const EdgeInsets.fromLTRB(18, 12, 14, 12), child: Row(children: [Text(clock(rest), style: T.num(26)), const SizedBox(width: 12), Expanded(child: Text('Rest', style: T.body)), TextButton(onPressed: () => setState(() {
              _clock?.cancel();
              rest = 0;
            }), child: const Text('Skip'))]))),
        if (mine.isNotEmpty) ...[
          const H('This lift today', top: 22),
          for (final (i, x) in mine.indexed)
            () {
              final past = s.mine.history(e.id).lastOrNull, c = compareSets(x, past?.elementAtOrNull(i), unit: e.timed ? unit : 'rep');
              return Row1('${weights ? '${num1(x.kg)} kg for ' : ''}${x.reps} $unit', lead: Text('${i + 1}', style: T.num(16)), end: Row(mainAxisSize: MainAxisSize.min, children: [Versus(switch (c.change) { Change.up => 1, Change.down => -1, _ => 0 }, c.text), IconButton(tooltip: 'Remove set ${i + 1}', onPressed: () {
                    setState(() => mine.removeAt(i));
                    s.changed();
                  }, icon: Icon(Icons.close_rounded, size: 19, color: C.ink(.6)))]));
            }(),
        ],
        const H('Today', top: 26),
        for (final (i, x) in items.indexed)
          () {
            final n = sets[x.ex]?.length ?? 0;
            return Row1(exerciseById[x.ex]!.name, line: '$n of ${x.sets} sets', lead: i == at ? const Delta(size: 14) : Icon(n >= x.sets ? Icons.check_rounded : Icons.circle_outlined, size: 16, color: C.ink(.6)), onTap: () => setState(() {
                  at = i;
                  _aim();
                }));
          }(),
        const SizedBox(height: 14),
        Wrap(spacing: 6, children: [TextButton(onPressed: () => context.push('/learn/move/${e.id}'), child: const Text('How to do it')), TextButton(onPressed: _swap, child: const Text('Swap this exercise'))]),
        const SizedBox(height: 14),
        const LessonHint('log'),
      ],
    );
  }

  Future<void> _swap() async {
    final x = await sheet<Exercise>(context, 'Swap ${e.name.toLowerCase()}', (c) => Column(children: [for (final x in swapsFor(e).where((x) => gearFits(x, s.me!.gear) && !items.any((i) => i.ex == x.id)).take(6)) Row1(x.name, line: '${x.gear}, ${x.level.toLowerCase()}', onTap: () => Navigator.pop(c, x))]));
    if (x != null && mounted) {
      setState(() {
        items[at] = PlanItem(x.id, items[at].sets);
        _aim();
      });
    }
  }

  Widget _end(BuildContext context) {
    final (done, before, beaten, felt) = _summary!;
    final better = done.entries.where((x) => compareSets(x.value.reduce((a, b) => b.kg > a.kg || b.kg == a.kg && b.reps > a.reps ? b : a), before[x.key]?.reduce((a, b) => b.kg > a.kg || b.kg == a.kg && b.reps > a.reps ? b : a)).change == Change.up).toList();
    return Screen(wide: 620, foot: Go('Done', () => context.go('/today'), full: true), children: [
      const SizedBox(height: 10), Stretch('${better.length}', size: 120, up: better.isNotEmpty),
      Text(better.isEmpty ? 'No lifts beat last time. You still showed up, and that is what builds it.' : '${better.length == 1 ? 'lift' : 'lifts'} beat last time', style: T.h1), const SizedBox(height: 20),
      if (beaten.isNotEmpty) Panel(color: C.coral, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('New personal best', style: T.h2), for (final b in beaten) Text(exerciseById[b]!.name, style: T.bold)])),
      const SizedBox(height: 8),
      for (final x in done.entries)
        () {
          SetEntry top(List<SetEntry> l) => l.reduce((a, b) => b.kg > a.kg || b.kg == a.kg && b.reps > a.reps ? b : a);
          final c = compareSets(top(x.value), before[x.key] == null ? null : top(before[x.key]!));
          return Row1(exerciseById[x.key]!.name, line: '${x.value.length} sets, best ${top(x.value).kg > 0 ? '${num1(top(x.value).kg)} kg for ' : ''}${top(x.value).reps}', end: Versus(switch (c.change) { Change.up => 1, Change.down => -1, _ => 0 }, c.text));
        }(),
      if (felt == 'Too hard') Padding(padding: const EdgeInsets.only(top: 18), child: Panel(color: C.sky, child: Text('Next session starts about 5 percent lighter.${s.coachLink == null ? '' : ' Your trainer has been told.'}', style: T.body))),
      const SizedBox(height: 18), const LessonHint('hard'),
    ]);
  }
}

/// Minus, a huge number you can also type, plus.
class _Knob extends StatelessWidget {
  final String value, unit;
  final bool up;
  final VoidCallback less, more;
  final ValueChanged<String> type_;
  const _Knob(this.value, this.unit, this.up, this.less, this.more, this.type_);
  @override
  Widget build(BuildContext context) => Row(children: [
        _round(Icons.remove_rounded, 'Less $unit', less),
        Expanded(
          child: Semantics(
            button: true, label: '$value $unit. Tap to type.', excludeSemantics: true,
            child: InkWell(
              borderRadius: dee(30),
              onTap: () async {
                final c = TextEditingController(text: value)..selection = TextSelection(baseOffset: 0, extentOffset: value.length);
                final t = await sheet<String>(context, 'Type it', (x) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [TextField(controller: c, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(suffixText: unit), onSubmitted: (v) => Navigator.pop(x, v)), const SizedBox(height: 14), Go('Set', () => Navigator.pop(x, c.text))]));
                if (t != null) type_(t);
              },
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12), child: FittedBox(fit: BoxFit.scaleDown, child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [Stretch(value, key: ValueKey(up), size: 62, up: up), const SizedBox(width: 8), Text(unit, style: T.h3)]))),
            ),
          ),
        ),
        _round(Icons.add_rounded, 'More $unit', more),
      ]);
  Widget _round(IconData i, String tip, VoidCallback f) => IconButton(tooltip: tip, onPressed: f, icon: Icon(i, size: 28), style: IconButton.styleFrom(backgroundColor: C.white, foregroundColor: C.wine, minimumSize: const Size(54, 54), shape: RoundedRectangleBorder(borderRadius: dee(28, 6))));
}

class RunPage extends StatefulWidget {
  const RunPage({super.key});
  @override
  State<RunPage> createState() => _RunPageState();
}

class _RunPageState extends State<RunPage> {
  double km = 5;
  String kind = 'Easy';
  final time = TextEditingController(text: '30:00');
  List<WatchRun> watch = const [];
  WatchRun? from; // the watch run being logged

  void _use(WatchRun r) => setState(() {
        from = r;
        km = (r.km * 10).round() / 10;
        time.text = clock(r.seconds.toDouble());
        if (r.walk) kind = 'Walk';
      });

  @override
  Widget build(BuildContext context) {
    final s = context.store, runs = s.mine.runs, sec = parseClock(time.text), past = runs.where((r) => r.kind == kind).lastOrNull;
    final pace = sec == null ? 0.0 : paceOf(km, sec), diff = past == null || sec == null ? 0.0 : paceOf(past.km, past.seconds) - pace;
    final easy = kind == 'Easy' || kind == 'Long';
    return Screen(
      back: true, title: 'Log a run', wide: 620,
      foot: Go('Save run', sec == null || sec == 0 ? null : () {
        s.addRun(double.parse(km.toStringAsFixed(1)), sec, kind, from?.at);
        say(context, 'Saved. ${num1(km)} km at ${clock(pace)} per km.');
        context.canPop() ? context.pop() : context.go('/train');
      }, full: true),
      children: [
        FromWatch((w) => setState(() => watch = w.runs)),
        for (final r in newRuns(watch, runs).take(4)) Row1('${num1(r.km)} km ${r.walk ? 'walk' : 'run'}, ${when(r.at, s.now)}', line: from == r ? 'Filled in below. Pick the kind and save' : 'From your watch. Tap to fill it in', lead: Icon(from == r ? Icons.check_rounded : Icons.watch_outlined), onTap: () => _use(r)),
        if (watch.isNotEmpty) const SizedBox(height: 16),
        Pick.words(const ['Easy', 'Long', 'Hard', 'Race', 'Walk'], kind, (v) => setState(() => kind = v)),
        Dial('Distance', km, .4, 45, (v) => setState(() => km = v), unit: 'km', step: .1), const SizedBox(height: 16),
        TextField(controller: time, keyboardType: TextInputType.datetime, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: 'Time, like 27:35 or 1:45:00', errorText: sec == null ? 'Use minutes:seconds' : null)),
        const SizedBox(height: 18),
        Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 34, runSpacing: 14, children: [Stat(sec == null ? '–' : clock(pace), 'minutes per km', size: 40), Stat(sec == null ? '–' : speedOf(km, sec).toStringAsFixed(1), 'km per hour')]), const SizedBox(height: 14),
          if (past == null) Text('Your first ${kind.toLowerCase()} run here.', style: T.small)
          else if (easy) Text('Last ${kind.toLowerCase()} run: ${num1(past.km)} km at ${clock(paceOf(past.km, past.seconds))}. Easy days are not for racing.', style: T.small)
          else Versus(diff.abs() < 1 ? 0 : diff > 0 ? 1 : -1, diff.abs() < 1 ? 'Same pace as last time' : '${clock(diff.abs())} per km ${diff > 0 ? 'faster' : 'slower'} than last time'),
        ])),
        if (runs.length > 1) ...[
          const H('Distance each week'), Columns(weekly(s.mine, s.now, (a, b) => runs.where((r) => !r.at.isBefore(a) && r.at.isBefore(b)).fold(0, (t, r) => t + r.km)), mark: 7, label: (v) => v.toStringAsFixed(v < 10 ? 1 : 0)),
          const H('Recent'), for (final r in runs.reversed.take(6)) Row1('${num1(r.km)} km, ${clock(paceOf(r.km, r.seconds))} per km', line: '${r.kind}, ${when(r.at, s.now)}'),
        ],
        const H('Learn while you rest'), const LinkRow('guide:easyhard'), const LinkRow('guide:pace'),
      ],
    );
  }
}

class BestsPage extends StatelessWidget {
  const BestsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, bests = s.bestsOf(s.myId!);
    return Screen(back: true, title: 'Personal bests', line: 'Found in your logs. Add older ones by hand.', wide: 760, children: [
      Go('Add one', () => _add(context), quiet: true), const SizedBox(height: 10),
      if (bests.isEmpty) const Empty('Log a session or a run and your first bests appear here.'),
      for (final b in bests) Row1(b.name, line: when(b.at, s.now), lead: s.now.difference(b.at).inDays < 8 ? const Delta(size: 14, turns: -.25) : const SizedBox(width: 14), end: Text(bestText(b), style: T.num(20))),
    ]);
  }

  void _add(BuildContext context) {
    final name = TextEditingController(), value = TextEditingController();
    var unit = 'kg';
    String? wrong;
    sheet(context, 'Add a personal best', (c) => StatefulBuilder(builder: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Pick(const [('kg', 'Weight'), ('time', 'Time'), ('km', 'Distance'), ('reps', 'Reps')], on: (v) => v == unit, tap: (v) => set(() => unit = v)), const SizedBox(height: 14),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'What? Bench press, 5K, 400 m swim')), const SizedBox(height: 12),
          TextField(controller: value, decoration: InputDecoration(labelText: unit == 'time' ? 'Time, like 24:10' : 'Number', suffixText: unit == 'time' ? null : unit, errorText: wrong)), const SizedBox(height: 16),
          Go('Save', () {
            final v = unit == 'time' ? parseClock(value.text)?.toDouble() : double.tryParse(value.text);
            if (name.text.trim().isEmpty || v == null || v <= 0) return set(() => wrong = 'Add a name and a number.');
            context.readStore.addBest(name.text.trim(), v, unit, unit == 'time');
            Navigator.pop(c);
          }, full: true),
        ])));
  }
}

class EventsPage extends StatelessWidget {
  const EventsPage({super.key});
  @override
  Widget build(BuildContext context) => Screen(back: true, title: 'Pick your event', line: 'Learn this, track that, week by week, up to the day.', wide: 900, children: [
        Cols(min: 340, gap: 28, runGap: 0, [for (final e in events) Row1(e.name, line: '${e.line} From ${e.minWeeks} weeks.', onTap: () => context.push('/train/event/${e.id}'))]),
      ]);
}

/// The stages of a plan, drawn as widening D steps.
class Stages extends StatelessWidget {
  final GoalEvent e;
  final int now, weeks;
  const Stages(this.e, {super.key, this.now = -1, required this.weeks});
  @override
  Widget build(BuildContext context) => Column(children: [
        for (final (i, (name, share, todo)) in e.stages.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(alignment: Alignment.centerLeft, child: FractionallySizedBox(widthFactor: .76 + .08 * i, child: Panel(
                  color: i == now ? C.coral : i < now ? C.sky : C.blush, pad: const EdgeInsets.fromLTRB(18, 14, 28, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Expanded(child: Text(name, style: T.h3)), if (i < now) const Icon(Icons.check_rounded, size: 18), Text(' ${max(1, (weeks * share).round())} weeks'.replaceFirst(' 1 weeks', ' 1 week'), style: T.small.copyWith(color: C.wine))]),
                    if (now < 0 || i == now) Padding(padding: const EdgeInsets.only(top: 6), child: Points(todo, mark: C.wine)),
                  ]),
                )))),
      ]);
}

class EventPage extends StatefulWidget {
  final String id;
  const EventPage(this.id, {super.key});
  @override
  State<EventPage> createState() => _EventPageState();
}

class _EventPageState extends State<EventPage> {
  final target = TextEditingController();
  DateTime? date;
  @override
  Widget build(BuildContext context) {
    final e = eventById[widget.id], s = context.store;
    if (e == null) return const EventsPage();
    final weeks = date == null ? e.minWeeks : max(1, (date!.difference(s.now).inDays / 7).ceil()), short = weeks < e.minWeeks;
    return Screen(
      back: true, title: e.name, line: e.line, wide: 720,
      foot: Go(date == null ? 'Choose the date' : 'Start this plan', () async {
        if (date == null) {
          final d = await showDatePicker(context: context, initialDate: s.now.add(Duration(days: e.minWeeks * 7)), firstDate: s.now.add(const Duration(days: 7)), lastDate: s.now.add(const Duration(days: 500)));
          if (d != null) setState(() => date = d);
          return;
        }
        s.mine.goal = Goal(e.id, s.now, date!, target.text.trim().isEmpty ? 'Finish strong' : target.text.trim());
        s.changed();
        context.go('/train/journey');
      }, full: true),
      children: [
        if (date != null) ...[
          Panel(color: short ? C.sky : C.blush, child: Row(children: [Expanded(child: Text(short ? '$weeks weeks is tight. Most people need ${e.minWeeks}. Aim to finish, not to race.' : '${dateText(date!)}. $weeks weeks from now.', style: T.bold)), TextButton(onPressed: () => setState(() => date = null), child: const Text('Change'))])),
          const SizedBox(height: 14), TextField(controller: target, decoration: InputDecoration(labelText: 'Your target', hintText: e.unit == 'kg' ? 'Total of 300 kg' : 'Under 55 minutes')), const SizedBox(height: 18),
        ],
        Stages(e, weeks: weeks),
        const H('What you will learn'), for (final g in e.learn) LinkRow('guide:$g'),
        const H('What you will track'), Points(e.track),
      ],
    );
  }
}

/// From today to the day itself.
class JourneyPage extends StatelessWidget {
  const JourneyPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, g = s.mine.goal;
    if (g == null) return const EventsPage();
    final e = eventById[g.event]!, at = journeyAt(g.start, g.date, s.now, [for (final x in e.stages) x.$2]), left = DateTime(g.date.year, g.date.month, g.date.day).difference(DateTime(s.now.year, s.now.month, s.now.day)).inDays;
    final runs = s.mine.runs.where((r) => r.km >= 3 && s.now.difference(r.at).inDays < 50 && (r.kind == 'Hard' || r.kind == 'Race')).toList()..sort((a, b) => predict(a.km, a.seconds, 10).compareTo(predict(b.km, b.seconds, 10)));
    final unread = e.learn.where((x) => !s.mine.read.contains('guide:$x')).toList();
    return Screen(back: true, title: e.name, line: '${dateText(g.date)}. ${g.target}.', wide: 760, action: TextButton(onPressed: () async {
      if (await sure(context, 'Stop this plan?', 'Your logs stay. The countdown goes.', 'Stop plan')) {
        s.mine.goal = null;
        s.changed();
        if (context.mounted) context.go('/train');
      }
    }, child: const Text('Stop plan')), children: [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Stretch('${max(0, left)}', size: 88, up: true), const SizedBox(width: 12), Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(left < 0 ? 'days. It has been' : left == 1 ? 'day to go' : 'days to go', style: T.h2))]),
      const SizedBox(height: 12), Bar(at.progress, height: 16), const SizedBox(height: 6), Text('Week ${at.week} of ${at.weeks}', style: T.small),
      if (left < 0) Padding(padding: const EdgeInsets.only(top: 18), child: Empty('How did it go? Save your result as a personal best.', label: 'Add my result', onTap: () => context.push(e.km > 0 ? '/train/run' : '/train/bests'))),
      if (e.km > 0 && e.kind == 'Running') Padding(padding: const EdgeInsets.only(top: 22), child: Panel(child: runs.isEmpty ? Text('Log one hard run of 3 km or more to see your predicted time.', style: T.body) : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Stat(clock(predict(runs.first.km, runs.first.seconds, e.km)), 'if you raced today', size: 40), const SizedBox(height: 8), Text('From your ${num1(runs.first.km)} km on ${dateText(runs.first.at)}.', style: T.small)]))),
      const H('Where you are'), Stages(e, now: at.stage, weeks: at.weeks),
      H(unread.isEmpty ? 'All read' : 'Read before the day'), for (final x in [...unread, ...e.learn.where((x) => !unread.contains(x))]) Row1(lookUp('guide:$x').title, end: unread.contains(x) ? null : const Icon(Icons.check_rounded, semanticLabel: 'Read'), onTap: () => context.push('/learn/guide/$x')),
      const H('Keep an eye on'), Points(e.track),
    ]);
  }
}
