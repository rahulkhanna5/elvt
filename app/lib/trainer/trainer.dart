import '../athlete/me.dart' show WeekReport, foodWeek;
import '../athlete/people.dart' show SessionRow, bookSheet;
import '../athlete/train.dart' show bestText, weekly;
import '../content/exercises.dart';
import '../content/foods.dart';
import '../content/sports.dart';
import '../logic/training.dart';
import '../start.dart' show goals;
import '../store/store.dart';
import '../ui/kit.dart';
import '../ui/visuals.dart';

/// The one thing a trainer should know about a client today, and how urgent it is (3 high, 0 fine).
(int, String) clientState(Store s, Profile p) {
  final j = s.journalOf(p.id), last = j.lastActive, quiet = last == null ? 999 : s.now.difference(last).inDays, hard = j.workouts.lastOrNull;
  if (last == null) return (1, 'Nothing logged yet');
  if (quiet >= 7) return (3, 'Quiet for $quiet days');
  if (hard?.felt == 'Too hard' && s.now.difference(hard!.at).inDays < 5) return (2, 'Last session felt too hard');
  if (j.ate.where((a) => a.felt == 'Bloated' && s.now.difference(a.at).inDays < 4).isNotEmpty) return (2, 'Felt bloated after a meal');
  final c = j.checks.lastOrNull;
  if (c != null && s.now.difference(c.at).inDays < 2 && c.ready < 40) return (2, 'Low energy: slept ${num1(c.sleep)} hours');
  final week = j.workouts.where((w) => s.now.difference(w.at).inDays < 7).length;
  return (0, '$week of ${j.plan.length} sessions this week');
}

class Clients extends StatefulWidget {
  const Clients({super.key});
  @override
  State<Clients> createState() => _ClientsState();
}

class _ClientsState extends State<Clients> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final s = context.store, me = s.me!, all = s.clientsOf(me.id), asked = s.clientsOf(me.id, 'asked');
    final off = all.where((l) => l.kind == 'offline').length, shown = all.where((l) => tab == 0 || (tab == 1) == (l.kind == 'offline')).toList();
    final rows = [for (final l in shown) if (s.people[l.client] != null) (l, s.people[l.client]!, clientState(s, s.people[l.client]!))]..sort((a, b) => b.$3.$1.compareTo(a.$3.$1));
    final need = rows.where((r) => r.$3.$1 >= 2).toList(), fine = rows.where((r) => r.$3.$1 < 2).toList();
    final next = s.bookings.where((b) => b.trainer == me.id && b.status == 'booked' && b.at.isAfter(s.now.subtract(const Duration(minutes: 60)))).toList()..sort((a, b) => a.at.compareTo(b.at));
    Widget row((Link, Profile, (int, String)) r) => Row1(r.$2.name, line: r.$3.$2, lead: Face(r.$2.name), end: Row(mainAxisSize: MainAxisSize.min, children: [
          if (s.unreadFrom(r.$2.id) > 0) const Padding(padding: EdgeInsets.only(right: 8), child: Tag('New message', color: C.coral)) else Text(r.$1.kind == 'offline' ? 'In person' : 'Online', style: T.small),
        ]), onTap: () => context.push('/clients/${r.$2.id}'));
    return Screen(
      title: 'Clients', line: all.isEmpty ? null : '$off in person, ${all.length - off} online', wide: 960, action: Go('Add', () => _add(context), icon: Icons.person_add_alt_rounded, quiet: true),
      children: [
        if (me.status != 'approved') Padding(padding: const EdgeInsets.only(bottom: 16), child: Panel(color: C.sky, onTap: () => context.push('/me/edit'), child: Text(me.status == 'declined' ? 'Your page was not approved. Update your certificate and send it again.' : 'An admin is checking your page. Until then athletes cannot find you, but you can add people you coach in person.', style: T.bold))),
        for (final l in asked)
          if (s.people[l.client] != null)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: Panel(color: C.coral, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s.people[l.client]!.name} wants you as a trainer', style: T.h3), if (l.note.isNotEmpty) Text('“${l.note}”', style: T.body), const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                Go('Accept', () {
                  s.answerClient(l, true);
                  say(context, '${s.people[l.client]!.first} is now your client');
                }, quiet: true),
                TextButton(onPressed: () => s.answerClient(l, false), child: const Text('Decline')), TextButton(onPressed: () => context.push('/chats/${l.client}'), child: const Text('Message')),
              ]),
            ]))),
        if (next.isNotEmpty) ...[const H('Next session', top: 14), SessionRow(next.first)],
        const SizedBox(height: 20),
        Tabs(const ['All', 'In person', 'Online'], tab, (i) => setState(() => tab = i)),
        if (all.isEmpty) Padding(padding: const EdgeInsets.only(top: 16), child: Empty('No clients yet. Add someone you coach in person, or wait for requests.', label: 'Add a client', onTap: () => _add(context))),
        if (need.isNotEmpty) ...[const H('Check on them', top: 24), for (final r in need) row(r)],
        if (fine.isNotEmpty) ...[H(need.isEmpty ? 'Everyone' : 'On track'), for (final r in fine) row(r)],
      ],
    );
  }

  void _add(BuildContext context) {
    final name = TextEditingController();
    var goal = goals.first;
    sheet(context, 'Add someone you coach in person', (c) => StatefulBuilder(builder: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('They do not need the app. You log for them.', style: T.body), const SizedBox(height: 14),
          TextField(controller: name, autofocus: true, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name')), const SizedBox(height: 14),
          Pick.words(goals, goal, (v) => set(() => goal = v)), const SizedBox(height: 18),
          Go('Add client', () {
            if (name.text.trim().isEmpty) return;
            context.readStore.addClient(name.text.trim(), goal);
            Navigator.pop(c);
          }, full: true),
        ])));
  }
}

class ClientPage extends StatefulWidget {
  final String id;
  const ClientPage(this.id, {super.key});
  @override
  State<ClientPage> createState() => _ClientPageState();
}

class _ClientPageState extends State<ClientPage> {
  int tab = 0;
  late final note = TextEditingController(text: context.readStore.linkBetween(context.readStore.myId!, widget.id)?.private);
  late final focus = TextEditingController(text: context.readStore.journalOf(widget.id).coachNote);

  @override
  Widget build(BuildContext context) {
    final s = context.store, p = s.people[widget.id], link = s.linkBetween(s.myId!, widget.id);
    if (p == null || link?.status != 'active') return Screen(back: true, title: 'Not your client', line: 'You can see someone’s training only while you coach them.', children: [Go('Your clients', () => context.go('/clients'))]);
    final j = s.journalOf(p.id), state = clientState(s, p);
    return Screen(
      back: true, title: p.name, line: '${p.goal}. ${p.age} years, ${p.cm.round()} cm, ${(j.weights.lastOrNull?.$2 ?? p.kg).toStringAsFixed(1)} kg. ${p.diet}.', wide: 860,
      action: Row(mainAxisSize: MainAxisSize.min, children: [IconButton(tooltip: 'Message', onPressed: () => context.push('/chats/${p.id}'), icon: const Icon(Icons.chat_bubble_outline_rounded)), IconButton(tooltip: 'Book a session', onPressed: () => bookSheet(context, s.myId!, p.id), icon: const Icon(Icons.event_available_outlined))]),
      children: [
        if (state.$1 >= 2) Padding(padding: const EdgeInsets.only(bottom: 14), child: Panel(color: C.sky, round: 34, onTap: () => context.push('/chats/${p.id}'), child: Text('${state.$2}. Send a message?', style: T.bold))),
        if (p.conditions.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text('Health: ${p.conditions.join(', ').toLowerCase()}', style: T.bold)),
        Tabs(const ['Progress', 'Plan', 'Food', 'Notes'], tab, (i) => setState(() => tab = i)), const SizedBox(height: 18),
        ...switch (tab) { 0 => _progress(s, p, j), 1 => _plan(s, p, j), 2 => _food(s, p, j), _ => _notes(s, p, j, link!) },
      ],
    );
  }

  List<Widget> _progress(Store s, Profile p, Journal j) {
    final bests = s.bestsOf(p.id), lifts = <String, int>{};
    for (final e in j.workouts.expand((w) => w.sets.keys)) {
      lifts[e] = (lifts[e] ?? 0) + 1;
    }
    final top = (lifts.entries.where((e) => !exerciseById[e.key]!.bodyweight && e.value > 1).toList()..sort((a, b) => b.value.compareTo(a.value))).take(2);
    return [
      WeekReport(p),
      const H('Sessions each week'), Columns(weekly(j, s.now, (a, b) => (j.workouts.where((w) => !w.at.isBefore(a) && w.at.isBefore(b)).length + j.runs.where((r) => !r.at.isBefore(a) && r.at.isBefore(b)).length).toDouble()), mark: 7, label: (v) => '${v.round()}'),
      if (j.weights.length > 1) ...[const H('Body weight'), Trend(j.weights, label: (v) => '${v.toStringAsFixed(1)} kg', lowIsGood: p.goal == 'Lose fat')],
      for (final e in top) ...[H(exerciseById[e.key]!.name), Trend([for (final w in j.workouts) if (w.sets[e.key]?.isNotEmpty ?? false) (w.at, w.sets[e.key]!.map((x) => x.kg).reduce((a, b) => a > b ? a : b))], label: (v) => '${num1(v)} kg')],
      if (j.goal != null) ...[const H('Training for'), Row1(eventById[j.goal!.event]!.name, line: '${dateText(j.goal!.date)}. ${j.goal!.target}')],
      if (bests.isNotEmpty) ...[const H('Personal bests'), Cols(min: 150, gap: 20, runGap: 20, [for (final b in bests.take(8)) Stat(bestText(b), '${b.name}, ${dateText(b.at)}')])],
      const H('Recent sessions'),
      if (j.workouts.isEmpty) Text('Nothing logged yet.', style: T.body),
      for (final w in j.workouts.reversed.take(6)) Row1(w.title, line: '${when(w.at, s.now)}. ${w.count} sets, ${w.volume.round()} kg lifted in total', end: w.felt == 'Too hard' ? const Tag('Too hard') : null),
      const SizedBox(height: 14), TextButton.icon(onPressed: () => _weigh(s, p, j), icon: const Icon(Icons.monitor_weight_outlined), label: const Text('Log body weight')),
    ];
  }

  void _weigh(Store s, Profile p, Journal j) {
    final c = TextEditingController();
    sheet(context, 'Weight today', (x) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: c, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(suffixText: 'kg')), const SizedBox(height: 14),
          Go('Save', () {
            final v = double.tryParse(c.text);
            if (v == null || v < 30 || v > 300) return;
            j.weights.removeWhere((w) => dayKey(w.$1) == dayKey(s.now));
            j.weights.add((s.now, v));
            p.kg = v;
            s.changed();
            Navigator.pop(x);
          }, full: true),
        ]));
  }

  List<Widget> _plan(Store s, Profile p, Journal j) {
    void put(int d, List<PlanItem> items) => s.setPlan(p.id, [for (final (i, x) in j.plan.indexed) i == d ? PlanDay(x.title, items) : x]);
    return [
      Text('${p.first} sees every change straight away.', style: T.body),
      for (final (d, day) in j.plan.indexed) ...[
        H('${weekdays[weekSlots[j.plan.length.clamp(1, 6)]![d] - 1]}: ${day.title}', end: TextButton(onPressed: () async {
          if (await sure(context, 'Save ${day.title} as done?', 'It logs today’s session with the planned sets and weights.', 'Save session')) s.logFor(p.id, d);
        }, child: const Text('Done together'))),
        for (final (i, it) in day.items.indexed)
          Container(
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: C.ink(.08)))),
            child: Row(children: [
              Expanded(child: InkWell(onTap: () => context.push('/learn/move/${it.ex}'), child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(exerciseById[it.ex]!.name, style: T.h3), Text('${it.sets} sets of ${exerciseById[it.ex]!.reps}', style: T.small)])))),
              IconButton(tooltip: 'One set less', onPressed: it.sets <= 1 ? null : () => put(d, [for (final (k, x) in day.items.indexed) k == i ? PlanItem(x.ex, x.sets - 1) : x]), icon: const Icon(Icons.remove_rounded, size: 20)),
              IconButton(tooltip: 'One set more', onPressed: it.sets >= 10 ? null : () => put(d, [for (final (k, x) in day.items.indexed) k == i ? PlanItem(x.ex, x.sets + 1) : x]), icon: const Icon(Icons.add_rounded, size: 20)),
              IconButton(tooltip: 'Remove ${exerciseById[it.ex]!.name}', onPressed: day.items.length <= 1 ? null : () => put(d, [...day.items]..removeAt(i)), icon: const Icon(Icons.close_rounded, size: 20)),
            ]),
          ),
        TextButton.icon(onPressed: () async {
          final e = await sheet<Exercise>(context, 'Add an exercise', (c) => _PickMove({for (final x in day.items) x.ex}));
          if (e != null) put(d, [...day.items, PlanItem(e.id, 3)]);
        }, icon: const Icon(Icons.add_rounded, size: 20), label: const Text('Add an exercise')),
      ],
      const H('Start again from a template'),
      Pick([for (final d in [2, 3, 4, 5]) (d, '$d days')], on: (v) => v == j.plan.length, tap: (d) async {
        if (!await sure(context, 'Replace this plan?', 'A new $d-day plan takes over. Past sessions stay.', 'Replace plan')) return;
        p.days = d;
        s.setPlan(p.id, buildPlan(days: d, gear: p.gear, level: p.level, focus: p.focus.isEmpty ? null : p.focus));
      }),
    ];
  }

  List<Widget> _food(Store s, Profile p, Journal j) {
    final (kcal, protein, days) = foodWeek(s, p);
    final t = s.targets(p, s.now), felt = j.ate.where((a) => a.felt.isNotEmpty && a.felt != 'Loved it').toList().reversed.take(5).toList();
    return [
      if (days == 0) Text('No meals logged in the last 7 days.', style: T.body) else ...[
        Text('Average over the $days days logged this week', style: T.small), const SizedBox(height: 12),
        Wrap(spacing: 34, runSpacing: 14, children: [Stat('${kcal.round()}', 'kcal a day, of ${t.kcal}'), Stat('${protein.round()} g', 'protein a day, of ${t.protein}')]), const SizedBox(height: 14), Bar(protein / t.protein),
        const SizedBox(height: 10), Text(protein < t.protein * .8 ? 'Protein is ${(t.protein - protein).round()} g short.' : 'Protein is on target.', style: T.bold),
      ],
      if (felt.isNotEmpty) ...[const H('How meals felt'), for (final a in felt) Row1(foodById[a.food]?.name ?? 'A food', line: '${a.felt}, ${when(a.at, s.now).toLowerCase()}')],
      const H('Today’s plan'),
      for (final m in s.meals(p, s.now)) Row1(m.slot, line: m.items.map((i) => '${i.food.name}, ${i.label}').join('\n')),
      const H('Calories'),
      Text('Nudge the daily target. Now ${j.lean == 0 ? 'at the standard plan' : '${(j.lean * 100).round() > 0 ? '+' : ''}${(j.lean * 100).round()} percent'}.', style: T.body), const SizedBox(height: 10),
      Wrap(spacing: 8, children: [for (final (v, n) in const [(-.02, '2% less'), (.02, '2% more')]) Go(n, () {
        j.lean = (j.lean + v).clamp(-.1, .1);
        s.changed();
      }, quiet: true)]),
    ];
  }

  List<Widget> _notes(Store s, Profile p, Journal j, Link link) => [
        TextField(controller: focus, maxLength: 120, decoration: InputDecoration(labelText: 'Note on ${p.first}’s Today page')), const SizedBox(height: 16),
        TextField(controller: note, minLines: 4, maxLines: 8, decoration: const InputDecoration(labelText: 'Private notes. Only you see these', alignLabelWithHint: true)), const SizedBox(height: 16),
        Go('Save notes', () {
          j.coachNote = focus.text.trim();
          link.private = note.text.trim();
          s.changed();
          say(context, 'Notes saved');
        }),
        const SizedBox(height: 26),
        TextButton(onPressed: () async {
          if (await sure(context, 'Stop coaching ${p.first}?', 'You will no longer see their training or food.', 'Stop coaching')) {
            link.status = 'ended';
            s.changed();
            if (mounted) context.go('/clients');
          }
        }, child: Text('Stop coaching ${p.first}')),
      ];
}

class _PickMove extends StatefulWidget {
  final Set<String> have;
  const _PickMove(this.have);
  @override
  State<_PickMove> createState() => _PickMoveState();
}

class _PickMoveState extends State<_PickMove> {
  String q = '';
  @override
  Widget build(BuildContext context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .6,
        child: Column(children: [
          TextField(autofocus: true, decoration: const InputDecoration(hintText: 'Search exercises', prefixIcon: Icon(Icons.search_rounded)), onChanged: (v) => setState(() => q = v.toLowerCase())),
          Expanded(child: ListView(children: [for (final e in exercises.where((e) => !widget.have.contains(e.id) && '${e.name} ${e.gear}'.toLowerCase().contains(q))) Row1(e.name, line: '${e.gear}, ${e.level.toLowerCase()}', onTap: () => Navigator.pop(context, e))])),
        ]),
      );
}

class Schedule extends StatelessWidget {
  const Schedule({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, all = s.bookings.where((b) => b.trainer == s.myId && b.status != 'cancelled' && !b.at.isBefore(DateTime(s.now.year, s.now.month, s.now.day))).toList()..sort((a, b) => a.at.compareTo(b.at));
    final asked = all.where((b) => b.status == 'asked').toList(), days = <String, List<Booking>>{};
    for (final b in all.where((b) => b.status == 'booked')) {
      (days[dayKey(b.at)] ??= []).add(b);
    }
    return Screen(title: 'Schedule', line: 'Booked times are never offered twice.', wide: 860, action: Go('Add', () async {
      final id = await sheet<String>(context, 'Who is it with?', (c) => Column(children: [for (final l in s.clientsOf(s.myId!)) if (s.people[l.client] != null) Row1(s.people[l.client]!.name, line: l.kind == 'offline' ? 'In person' : 'Online', lead: Face(s.people[l.client]!.name), onTap: () => Navigator.pop(c, l.client))]));
      if (id != null && context.mounted) bookSheet(context, s.myId!, id);
    }, icon: Icons.add_rounded, quiet: true), children: [
      if (asked.isNotEmpty) ...[const H('Waiting for you', top: 6), for (final b in asked) SessionRow(b)],
      if (days.isEmpty && asked.isEmpty) const Empty('Nothing booked. Add a session, or let clients ask for one.'),
      for (final d in days.values)
        Padding(padding: const EdgeInsets.only(top: 22), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 78, child: Padding(padding: const EdgeInsets.only(top: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${d.first.at.day}', style: T.num(30)), Text(when(d.first.at, s.now), style: T.small)]))),
          Expanded(child: Column(children: [for (final b in d) _slot(context, s, b)])),
        ])),
    ]);
  }

  Widget _slot(BuildContext context, Store s, Booking b) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Panel(
          color: b.kind == 'Video call' ? C.sky : C.blush, round: 38, pad: const EdgeInsets.fromLTRB(14, 4, 8, 4), onTap: s.people[b.client] == null ? null : () => context.push('/clients/${b.client}'),
          child: SessionRow(b, bare: true),
        ),
      );
}
