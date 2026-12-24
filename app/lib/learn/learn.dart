import '../content/exercises.dart';
import '../content/guides.dart';
import '../content/muscles.dart';
import '../content/sports.dart';
import '../logic/reps.dart';
import '../logic/training.dart';
import '../store/store.dart';
import '../ui/body.dart';
import '../ui/figure_view.dart';
import '../ui/kit.dart';
import '../ui/visuals.dart';

/// Marks something as read, once, after the page has opened.
void markRead(BuildContext context, String key) {
  final s = context.readStore;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!s.mine.read.add(key)) return;
    if (s.signedIn) s.award('learn', 5);
    s.changed();
  });
}

class SaveButton extends StatelessWidget {
  final String id;
  const SaveButton(this.id, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, on = s.mine.saved.contains(id);
    return IconButton(tooltip: on ? 'Remove from saved' : 'Save', isSelected: on, icon: Icon(on ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded, color: C.wine), onPressed: () {
      on ? s.mine.saved.remove(id) : s.mine.saved.add(id);
      s.changed();
      say(context, on ? 'Removed from saved' : 'Saved');
    });
  }
}

/// Front or back, man or woman.
class BodyPicker extends StatelessWidget {
  final String view;
  final ValueChanged<String> tap;
  const BodyPicker(this.view, this.tap, {super.key});
  @override
  Widget build(BuildContext context) => Wrap(spacing: 10, runSpacing: 8, children: [
        Tabs(const ['Front', 'Back'], view[1] == 'f' ? 0 : 1, (i) => tap(view[0] + (i == 0 ? 'f' : 'b'))),
        Tabs(const ['Man', 'Woman'], view[0] == 'm' ? 0 : 1, (i) => tap((i == 0 ? 'm' : 'f') + view[1])),
      ]);
}

class Learn extends StatefulWidget {
  const Learn({super.key});
  @override
  State<Learn> createState() => _LearnState();
}

class _LearnState extends State<Learn> {
  String? view, head;
  String group = guideGroups.first;

  @override
  Widget build(BuildContext context) {
    final s = context.store, wide = isWide(context);
    view ??= s.me?.sex == 'Female' ? 'ff' : 'mf';
    final m = head == null ? null : muscleOfHead[head]!;
    final map = Stack(children: [
      BodyMap(view: view!, main: {?head}, also: {if (m != null) for (final h in m.heads) if (h.id != head) h.id}, zoom: {if (m != null) for (final h in m.heads) h.id}, height: wide ? 600 : 430, onTap: (h) => setState(() => head = h)),
      if (head != null) Positioned(right: 0, top: 0, child: IconButton(tooltip: 'Show the whole body', onPressed: () => setState(() => head = null), icon: const Icon(Icons.zoom_out_map_rounded), style: IconButton.styleFrom(backgroundColor: C.blush))),
    ]);
    final side = AnimatedSwitcher(
      duration: Duration(milliseconds: calm(context) ? 0 : 220),
      child: m == null
          ? Panel(key: const ValueKey('none'), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Touch a muscle', style: T.h2), const SizedBox(height: 4), Text('See its heads, what they do, and the exercises that reach each one.', style: T.body), const SizedBox(height: 14), Text('Weak spot? Go straight there.', style: T.small), const SizedBox(height: 8), Pick([for (final i in ['biceps', 'triceps', 'chest', 'glutes', 'quads', 'calves']) (i, muscleById[i]!.name)], on: (_) => false, fill: C.white, tap: (i) => context.push('/learn/muscle/$i'))]))
          : Panel(
              key: ValueKey(m.id),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.name, style: T.h1), Text(m.latin, style: T.small), const SizedBox(height: 8),
                Text(m.line, style: T.body), const SizedBox(height: 14),
                for (final h in m.heads) HeadLine(h, on: h.id == head, onTap: () => setState(() {
                      head = h.id;
                      final region = coveredBy[h.id] ?? h.id;
                      if (!BodyArt.shows(view!, region)) view = BodyArt.side([region], view![0] == 'f');
                    })),
                const SizedBox(height: 14),
                Go('Learn the ${m.name.toLowerCase()}', () => context.push('/learn/muscle/${m.id}?head=$head')),
              ]),
            ),
    );
    final lesson = lessons[(DateTime(s.now.year, s.now.month, s.now.day).difference(DateTime(2026)).inDays) % lessons.length];
    final list = guides.where((g) => g.group == group).toList();
    return Screen(
      title: 'Learn', wide: 1040,
      action: Row(children: [IconButton(tooltip: 'Search', onPressed: () => context.push('/learn/search'), icon: const Icon(Icons.search_rounded, size: 27)), if (s.me != null && !wide) InkWell(borderRadius: dee(24), onTap: () => context.push('/me'), child: Face(s.me!.name, size: 38))]),
      children: [
        BodyPicker(view!, (v) => setState(() {
              view = v;
              if (head != null && !BodyArt.shows(v, coveredBy[head] ?? head!)) head = null;
            })),
        const SizedBox(height: 10),
        if (wide) Row(crossAxisAlignment: CrossAxisAlignment.center, children: [Expanded(flex: 5, child: map), const SizedBox(width: 30), Expanded(flex: 6, child: side)]) else ...[map, const SizedBox(height: 12), side],
        const H('One minute today'),
        Panel(color: C.sky, onTap: () => context.push('/learn/lesson/${lesson.id}'), child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(lesson.question, style: T.h2), const SizedBox(height: 4), Text('Myth or truth? All ${lessons.length} lessons are inside.', style: T.small)])), const Delta(size: 18, color: C.wine)])),
        const H('The library'),
        Pick.words(guideGroups, group, (g) => setState(() => group = g)),
        const SizedBox(height: 10),
        Cols(min: 340, runGap: 0, gap: 28, [for (final g in list) Row1(g.title, line: g.line, end: s.mine.read.contains('guide:${g.id}') ? Icon(Icons.check_rounded, color: C.ink(.6), semanticLabel: 'Read') : null, onTap: () => context.push('/learn/guide/${g.id}'))]),
        const H('Look something up'),
        Cols(min: 340, runGap: 0, gap: 28, [
          Row1('Every exercise', line: '${exercises.length} moves, right form and wrong form', onTap: () => context.push('/learn/moves')),
          Row1('Sports', line: '${sports.length} sports: fuel, water and training', onTap: () => context.push('/learn/sports')),
          Row1('Races and events', line: s.signedIn ? 'Pick a date and follow the plan' : 'Step by step plans, with a free account', onTap: () => context.push('/train/events')),
          Row1('Calculators', line: 'Pace, VO2 max, one-rep max, protein', onTap: () => context.go('/tools')),
        ]),
      ],
    );
  }
}

class HeadLine extends StatelessWidget {
  final Head h;
  final bool on;
  final VoidCallback onTap;
  const HeadLine(this.h, {super.key, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, selected: on,
        child: InkWell(
          onTap: onTap, borderRadius: dee(22),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48), padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              AnimatedContainer(duration: Duration(milliseconds: calm(context) ? 0 : 200), width: on ? 30 : 16, height: 16, decoration: BoxDecoration(color: on ? C.coral : C.sky, borderRadius: dee(12, 2))),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(h.name, style: on ? T.bold : T.body), Text(h.deep ? '${h.plain}. Sits deep' : h.plain, style: T.small)])),
            ]),
          ),
        ),
      );
}

/// A muscle, head by head.
class MusclePage extends StatefulWidget {
  final String id;
  final String? head;
  const MusclePage(this.id, {super.key, this.head});
  @override
  State<MusclePage> createState() => _MusclePageState();
}

class _MusclePageState extends State<MusclePage> {
  late final Muscle? m = muscleById[widget.id];
  late Head? h = m?.heads.where((x) => x.id == widget.head).firstOrNull ?? m?.heads.first;

  @override
  void initState() {
    super.initState();
    if (m != null) markRead(context, 'muscle:${m!.id}');
  }

  @override
  Widget build(BuildContext context) {
    if (m == null) return const _Gone();
    final m1 = m!, h1 = h!, s = context.store, wide = isWide(context);
    final view = BodyArt.side([h1.id], s.me?.sex == 'Female');
    final map = BodyMap(view: view, main: {h1.id}, also: {for (final x in m1.heads) if (x.id != h1.id) x.id}, zoom: {for (final x in m1.heads) x.id}, height: wide ? 460 : 300, onTap: (r) {
      final hit = m1.heads.where((x) => x.id == r).firstOrNull;
      if (hit != null) setState(() => h = hit);
    });
    final detail = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final x in m1.heads) HeadLine(x, on: x.id == h1.id, onTap: () => setState(() => h = x)),
      const SizedBox(height: 14),
      Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('To reach the ${h1.name.toLowerCase()}', style: T.h3), const SizedBox(height: 4), Text(h1.bias, style: T.body), const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Starts at', style: T.small), Text(h1.from, style: type(14, weight: 560, line: 1.3))])), const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Ends at', style: T.small), Text(h1.to, style: type(14, weight: 560, line: 1.3))])),
        ]),
      ])),
    ]);
    return Screen(
      back: true, title: m1.name, line: '${m1.latin}. ${m1.line}', wide: 960, action: SaveButton('muscle:${m1.id}'),
      children: [
        if (wide) Row(crossAxisAlignment: CrossAxisAlignment.center, children: [Expanded(child: map), const SizedBox(width: 30), Expanded(child: detail)]) else ...[map, const SizedBox(height: 14), detail],
        H('Best for the ${h1.name.toLowerCase()}'),
        Cols(min: 210, [for (final e in h1.best.map((e) => exerciseById[e]!)) MoveTile(e)]),
        TextButton(onPressed: () => context.push('/learn/moves?head=${h1.id}'), child: Text('All ${exercisesFor(h1.id).length} exercises for this head')),
        const H('How much to train it'),
        Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 34, runSpacing: 16, children: [Stat('${m1.setsLow} to ${m1.setsHigh}', 'hard sets a week'), Stat(m1.perWeek, 'a week'), Stat(m1.recovery, 'to recover')]),
          const SizedBox(height: 20), FibreBar(m1.slowTwitch, 'Slow fibres, high reps', 'Fast fibres, heavy reps'),
        ])),
        Cols(min: 300, gap: 36, runGap: 0, [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const H('What it does'), Points(m1.jobs)]),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const H('If it is weak'), Points(m1.weak)]),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const H('Avoid'), Points(m1.avoid, mark: C.wine)]),
        ]),
        const H('How long it takes'),
        const Timeline(),
        const H('Read next', top: 14),
        for (final g in ['hypertrophy', 'fibres', 'recovery']) LinkRow('guide:$g'),
        Text('Averages from research on adults. Your numbers will differ a little.', style: T.small.copyWith(height: 3)),
      ],
    );
  }
}

class LinkRow extends StatelessWidget {
  final String id;
  const LinkRow(this.id, {super.key});
  @override
  Widget build(BuildContext context) {
    final l = lookUp(id);
    return Row1(l.title, line: l.line, onTap: () => context.push(l.path));
  }
}

class MoveTile extends StatelessWidget {
  final Exercise e;
  const MoveTile(this.e, {super.key});
  @override
  Widget build(BuildContext context) => Panel(
        onTap: () => context.push('/learn/move/${e.id}'), pad: const EdgeInsets.fromLTRB(14, 10, 18, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [ExcludeSemantics(child: IgnorePointer(child: FigureView(e, play: false, at: .85, height: 120))), const SizedBox(height: 8), Text(e.name, style: T.h3), Text('${e.gear}, ${e.reps} reps'.replaceAll(RegExp(r'(sec|min)( each side)? reps'), r'sec'), style: T.small)]),
      );
}

/// One exercise. The right way beside the wrong way.
class MovePage extends StatefulWidget {
  final String id;
  const MovePage(this.id, {super.key});
  @override
  State<MovePage> createState() => _MovePageState();
}

class _MovePageState extends State<MovePage> {
  int side = 0;
  @override
  void initState() {
    super.initState();
    if (exerciseById.containsKey(widget.id)) markRead(context, 'move:${widget.id}');
  }

  @override
  Widget build(BuildContext context) {
    final e = exerciseById[widget.id];
    if (e == null) return const _Gone();
    final s = context.store, past = s.mine.history(e.id), wide = isWide(context);
    Widget stage(bool wrong) => Panel(
          color: wrong ? C.sky : C.blush, pad: const EdgeInsets.fromLTRB(18, 14, 24, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Icon(wrong ? Icons.close_rounded : Icons.check_rounded, size: 22, color: C.wine), const SizedBox(width: 6), Expanded(child: Text(wrong ? 'Not like this: ${e.wrong.first.$1.toLowerCase()}' : 'Like this', style: T.bold))]),
            FigureView(e, wrong: wrong, height: 230),
          ]),
        );
    final heads = [for (final h in e.main) (h, true), for (final h in e.also) (h, false)];
    final counted = countedMoves.where((c) => switch (c.id) { 'squat' => ['squat', 'front_squat'].contains(e.move), 'pushup' => e.move == 'pushup', 'curl' => e.move == 'curl', 'press' => e.move == 'press', 'lunge' => ['lunge', 'split'].contains(e.move), _ => false }).firstOrNull;
    return Screen(
      back: true, title: e.name, wide: 960, action: SaveButton('move:${e.id}'), line: '${e.gear == 'Bodyweight' ? 'No equipment' : e.gear}. ${e.level}. ${e.reps}${e.timed ? '' : ' reps'}.',
      children: [
        if (wide)
          Row(children: [Expanded(child: stage(false)), const SizedBox(width: 14), Expanded(child: stage(true))])
        else ...[
          Tabs(const ['Right way', 'Wrong way'], side, (i) => setState(() => side = i)), const SizedBox(height: 10), stage(side == 1),
        ],
        const H('Do it'),
        for (final (i, x) in e.how.indexed) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [SizedBox(width: 30, child: Text('${i + 1}', style: T.num(18))), Expanded(child: Text(x, style: T.body))])),
        const H('Common mistakes'),
        for (final (bad, fix) in e.wrong)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.close_rounded, size: 20, color: C.wine), const SizedBox(width: 10), Expanded(child: Text(bad, style: T.bold))]),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.check_rounded, size: 20, color: C.wine), const SizedBox(width: 10), Expanded(child: Text(fix, style: T.body))]),
          ])),
        const H('Muscles it works'),
        Row(children: [for (final v in ['f', 'b']) Expanded(child: BodyMap(view: '${s.me?.sex == 'Female' ? 'f' : 'm'}$v', main: e.main.toSet(), also: e.also.toSet(), height: wide ? 360 : 270, onTap: (h) => context.push('/learn/muscle/${muscleOfHead[h]!.id}?head=$h')))]),
        const SizedBox(height: 14),
        Cols(min: 160, gap: 18, runGap: 0, [
          for (final (h, main) in heads)
            InkWell(borderRadius: dee(20), onTap: () => context.push('/learn/muscle/${muscleOfHead[h]!.id}?head=$h'), child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 46), child: Row(children: [Container(width: main ? 26 : 14, height: 14, decoration: BoxDecoration(color: main ? C.coral : C.sky, borderRadius: dee(10, 2))), const SizedBox(width: 10), Expanded(child: Text(headById[h]!.name, style: main ? T.bold : T.body))]))),
        ]),
        const SizedBox(height: 6), Text('Coral does most of the work. Blue helps.', style: T.small),
        const SizedBox(height: 14),
        Text('You should feel it here: ${e.feel.toLowerCase()}.', style: T.body),
        if (counted != null) ...[const SizedBox(height: 18), Go('Count my reps with the camera', s.signedIn ? () => context.push('/count?move=${counted.id}') : () => context.push('/join'), icon: Icons.videocam_outlined)],
        if (past.isNotEmpty) ...[
          const H('Your record'),
          Trend([for (final w in s.mine.workouts) if (w.sets[e.id]?.isNotEmpty ?? false) (w.at, w.sets[e.id]!.map((x) => x.kg > 0 ? oneRepMax(x.kg, x.reps) : x.reps.toDouble()).reduce((a, b) => a > b ? a : b))], label: (v) => past.last.first.kg > 0 ? '${v.round()} kg' : '${v.round()}'),
          if (past.last.first.kg > 0) Text('Estimated best for one rep.', style: T.small),
        ],
        const H('Swap it for'),
        Cols(min: 210, [for (final x in swapsFor(e).take(4)) MoveTile(x)]),
      ],
    );
  }
}

class GuidePage extends StatefulWidget {
  final String id;
  const GuidePage(this.id, {super.key});
  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  @override
  void initState() {
    super.initState();
    if (guideById.containsKey(widget.id)) markRead(context, 'guide:${widget.id}');
  }

  @override
  Widget build(BuildContext context) {
    final g = guideById[widget.id];
    if (g == null) return const _Gone();
    final tool = {'pace': 'pace', 'vo2': 'vo2', 'zones': 'zones', 'threshold': 'race', 'strength': 'max', 'overload': 'max', 'protein': 'protein', 'calories': 'protein', 'hydration': 'sweat', 'race_day': 'race'}[g.id];
    return Screen(
      back: true, title: g.title, line: g.line, wide: 860, action: SaveButton('guide:${g.id}'),
      children: [
        if (g.visual.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 6, top: 4), child: GuideArt(g.visual)),
        Cols(min: 330, gap: 40, runGap: 0, [for (final (t, p) in g.parts) Column(crossAxisAlignment: CrossAxisAlignment.start, children: [H(t, top: 24), Points(p)])]),
        if (tool != null) Padding(padding: const EdgeInsets.only(top: 24), child: Go('Work out your numbers', () => context.push('/tools?open=$tool'), icon: Icons.straighten_rounded)),
        if (g.id == 'conditions' || g.id == 'pregnancy' || g.id == 'injury' || g.id == 'reds') Padding(padding: const EdgeInsets.only(top: 22), child: Panel(color: C.sky, child: Text('This is general teaching, not medical advice. See a doctor about your own case.', style: T.body))),
        if (g.next.isNotEmpty) ...[const H('Read next'), for (final n in g.next) LinkRow('guide:$n')],
        if (g.sources.isNotEmpty) ...[const H('Where this comes from'), for (final x in g.sources) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(x, style: T.small))],
      ],
    );
  }
}

/// Twenty one-minute lessons, swiped like reels.
class Lessons extends StatefulWidget {
  final String? first;
  const Lessons({super.key, this.first});
  @override
  State<Lessons> createState() => _LessonsState();
}

class _LessonsState extends State<Lessons> {
  late final start = lessons.indexWhere((l) => l.id == widget.first).clamp(0, lessons.length - 1);
  late final pages = PageController(initialPage: start);
  late int now = start;
  final open = <String>{};

  void _step(int d) => calm(context) ? pages.jumpToPage((now + d).clamp(0, lessons.length - 1)) : pages.animateToPage((now + d).clamp(0, lessons.length - 1), duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(children: [
                Padding(padding: const EdgeInsets.fromLTRB(10, 6, 20, 0), child: Row(children: [const Back(), Expanded(child: Bar((now + 1) / lessons.length)), const SizedBox(width: 12), Text('${now + 1} of ${lessons.length}', style: T.small), SaveButton('lesson:${lessons[now].id}')])),
                Expanded(child: PageView.builder(controller: pages, scrollDirection: Axis.vertical, itemCount: lessons.length, onPageChanged: (i) => setState(() => now = i), itemBuilder: (_, i) => _card(lessons[i]))),
                Padding(padding: const EdgeInsets.fromLTRB(20, 6, 20, 14), child: Row(children: [
                  IconButton(tooltip: 'Previous lesson', onPressed: now == 0 ? null : () => _step(-1), icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 30)),
                  IconButton(tooltip: 'Next lesson', onPressed: now == lessons.length - 1 ? null : () => _step(1), icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30)),
                  const SizedBox(width: 6), Text('Swipe up for the next one', style: T.small),
                ])),
              ]),
            ),
          ),
        ),
      );

  Widget _card(Lesson l) {
    final show = open.contains(l.id);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Panel(
        color: show ? C.blush : C.sky, round: 90, pad: const EdgeInsets.fromLTRB(24, 26, 40, 26),
        child: LayoutBuilder(builder: (_, box) => SingleChildScrollView(child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(l.question, style: T.h1), const SizedBox(height: 18),
                Text('“${l.myth}”', style: type(19, weight: 460, line: 1.35).copyWith(decoration: show ? TextDecoration.lineThrough : null, color: show ? C.ink(.6) : C.wine)),
                const SizedBox(height: 22),
                if (!show) Go('Is that true?', () {
                  setState(() => open.add(l.id));
                  markRead(context, 'lesson:${l.id}');
                }) else ...[
                  Text(l.truth, style: type(21, weight: 680, line: 1.3)), const SizedBox(height: 16), Points(l.points), const SizedBox(height: 18),
                  Container(padding: const EdgeInsets.fromLTRB(16, 12, 20, 12), decoration: BoxDecoration(color: C.white, borderRadius: dee(28)), child: Text('Try it: ${l.action}', style: T.bold)),
                ],
              ]),
            ))),
      ),
    );
  }
}

/// A lesson that fits the moment: logging, a rest day, setup.
class LessonHint extends StatelessWidget {
  final String moment;
  const LessonHint(this.moment, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, fit = lessons.where((l) => l.when.contains(moment)).toList();
    if (fit.isEmpty) return const SizedBox.shrink();
    final l = fit.where((l) => !s.mine.read.contains('lesson:${l.id}')).firstOrNull ?? fit[s.now.day % fit.length];
    return Panel(color: C.sky, onTap: () => context.push('/learn/lesson/${l.id}'), pad: const EdgeInsets.fromLTRB(18, 14, 22, 14), round: 34, child: Row(children: [Expanded(child: Text(l.question, style: T.bold)), Text('1 min', style: T.small)]));
  }
}

class _Gone extends StatelessWidget {
  const _Gone();
  @override
  Widget build(BuildContext context) => Screen(back: true, title: 'That page moved', children: [Go('Open Learn', () => context.go('/learn'))]);
}
