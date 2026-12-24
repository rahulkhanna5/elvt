import '../content/exercises.dart';
import '../content/foods.dart';
import '../content/guides.dart';
import '../content/muscles.dart';
import '../content/sports.dart';
import '../store/store.dart';
import '../ui/kit.dart';
import 'learn.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  String q = '';
  static final _all = <(String, String, String)>[
    for (final m in muscles) ('muscle:${m.id}', '${m.name} ${m.latin}', 'Muscle'),
    for (final m in muscles) for (final h in m.heads) ('head:${h.id}', '${h.name} ${h.plain}', m.name),
    for (final e in exercises) ('move:${e.id}', '${e.name} ${e.gear}', 'Exercise'),
    for (final g in guides) ('guide:${g.id}', '${g.title} ${g.line} ${g.parts.map((p) => p.$1).join(' ')}', 'Guide'),
    for (final l in lessons) ('lesson:${l.id}', l.question, 'Lesson'),
    for (final r in recipes) ('recipe:${r.id}', r.name, 'Recipe'),
    for (final s in sports) ('sport:${s.name}', s.name, 'Sport'),
  ];

  @override
  Widget build(BuildContext context) {
    final words = q.toLowerCase().split(' ').where((w) => w.isNotEmpty).toList();
    final hits = words.isEmpty ? <(String, String, String)>[] : _all.where((x) => words.every(x.$2.toLowerCase().contains)).take(30).toList();
    return Screen(back: true, title: 'Search', children: [
      TextField(autofocus: true, onChanged: (v) => setState(() => q = v), decoration: const InputDecoration(hintText: 'Long head, squat, VO2, iron', prefixIcon: Icon(Icons.search_rounded))),
      const SizedBox(height: 12),
      if (words.isEmpty) ...[const H('People often look for', top: 12), Pick([for (final x in ['long head', 'glutes', 'pull-up', 'protein', 'pace', 'period']) (x, x)], on: (_) => false, tap: (x) => context.push(switch (x) { 'long head' => '/learn/muscle/biceps', 'glutes' => '/learn/muscle/glutes', 'pull-up' => '/learn/move/pull_up', 'protein' => '/learn/guide/protein', 'pace' => '/learn/guide/pace', _ => '/learn/guide/cycle' }))]
      else if (hits.isEmpty) const Empty('Nothing matches. Try a muscle, a move or a sport.'),
      for (final (id, _, kind) in hits)
        if (id.startsWith('head:')) Row1(headById[id.substring(5)]!.name, line: '$kind, ${headById[id.substring(5)]!.plain.toLowerCase()}', onTap: () => context.push('/learn/muscle/${muscleOfHead[id.substring(5)]!.id}?head=${id.substring(5)}'))
        else if (id.startsWith('sport:')) Row1(id.substring(6), line: kind, onTap: () => context.push('/learn/sport/${Uri.encodeComponent(id.substring(6))}'))
        else Row1(lookUp(id).title, line: kind, onTap: () => context.push(lookUp(id).path)),
    ]);
  }
}

class MovesPage extends StatefulWidget {
  final String? head;
  const MovesPage({super.key, this.head});
  @override
  State<MovesPage> createState() => _MovesPageState();
}

class _MovesPageState extends State<MovesPage> {
  late String area = widget.head == null ? 'All' : muscleOfHead[widget.head]?.name ?? 'All';
  late String? head = headById.containsKey(widget.head) ? widget.head : null;
  String gear = 'Any';

  @override
  Widget build(BuildContext context) {
    final m = muscles.where((m) => m.name == area).firstOrNull;
    final list = (head != null ? exercisesFor(head!) : exercises.where((e) => m == null || m.heads.any((h) => e.main.contains(h.id))).toList()).where((e) => gear == 'Any' || e.gear == gear).toList();
    return Screen(back: true, title: 'Exercises', line: 'Tap one to see the right way and the wrong way.', wide: 1040, children: [
      Row(children: [
        Expanded(child: _Drop('Muscle', area, ['All', for (final m in muscles) m.name], (v) => setState(() {
              area = v;
              head = null;
            }))),
        const SizedBox(width: 12),
        Expanded(child: _Drop('Equipment', gear, const ['Any', 'Bodyweight', 'Dumbbells', 'Barbell', 'Cable', 'Machine'], (v) => setState(() => gear = v))),
      ]),
      if (m != null && m.heads.length > 1) Padding(padding: const EdgeInsets.only(top: 14), child: Pick<String?>([(null, 'Whole muscle'), for (final h in m.heads) (h.id, h.name)], on: (v) => v == head, tap: (v) => setState(() => head = v))),
      const SizedBox(height: 18),
      if (list.isEmpty) Empty('No match with that equipment.', label: 'Show any equipment', onTap: () => setState(() => gear = 'Any')) else Cols(min: 158, [for (final e in list) MoveTile(e)]),
    ]);
  }
}

class _Drop extends StatelessWidget {
  final String label, now;
  final List<String> options;
  final ValueChanged<String> tap;
  const _Drop(this.label, this.now, this.options, this.tap);
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(initialValue: now, isExpanded: true, decoration: InputDecoration(labelText: label), style: T.body, dropdownColor: C.white, borderRadius: dee(24), items: [for (final o in options) DropdownMenuItem(value: o, child: Text(o))], onChanged: (v) => tap(v!));
}

class SportsPage extends StatefulWidget {
  const SportsPage({super.key});
  @override
  State<SportsPage> createState() => _SportsPageState();
}

class _SportsPageState extends State<SportsPage> {
  String q = '', kind = 'All';
  @override
  Widget build(BuildContext context) {
    final list = sports.where((s) => s.name.toLowerCase().contains(q) && (kind == 'All' || s.plan.name == kind)).toList();
    return Screen(back: true, title: 'Sports', line: '${sports.length} sports, from cricket to mallakhamb.', wide: 960, children: [
      TextField(onChanged: (v) => setState(() => q = v.toLowerCase()), decoration: const InputDecoration(hintText: 'Find your sport', prefixIcon: Icon(Icons.search_rounded))),
      const SizedBox(height: 14),
      Pick.words(['All', for (final t in sportTemplates.values) t.name], kind, (v) => setState(() => kind = v)),
      const SizedBox(height: 12),
      if (list.isEmpty) const Empty('Not listed yet. Pick the closest kind above; the advice is the same.'),
      Cols(min: 280, gap: 28, runGap: 0, [for (final s in list) Row1(s.name, onTap: () => context.push('/learn/sport/${Uri.encodeComponent(s.name)}'))]),
    ]);
  }
}

class SportPage extends StatelessWidget {
  final String name;
  const SportPage(this.name, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = sportByName[name], st = context.store;
    if (s == null) return Screen(back: true, title: 'Not listed', children: [Go('All sports', () => context.go('/learn/sports'))]);
    final p = s.plan, kg = st.me?.kg ?? 65;
    String c(double g) => '${(g * kg / 5).round() * 5} g';
    final event = events.where((e) => {'Marathon': 'marathon', 'Half marathon': 'half', '10K run': '10k', '5K run': '5k', 'Kabaddi': 'kabaddi', 'Powerlifting': 'powerlifting', 'Road cycling': 'cyclathon', 'Bodybuilding': 'physique', 'Army fitness test': 'forces', 'Police physical test': 'forces', 'Hybrid fitness race': 'hybrid', 'Trekking': 'trek'}[name] == e.id || name.startsWith('Cricket') && e.id == 'cricket').firstOrNull;
    return Screen(back: true, title: s.name, line: p.line, wide: 860, children: [
      Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('For ${kg.round()} kg of body weight', style: T.small), const SizedBox(height: 12),
        Wrap(spacing: 32, runSpacing: 16, children: [Stat('${(s.met * kg * 1.0).round()}', 'kcal burned in an hour'), Stat('${(p.protein * kg).round()} g', 'protein a day'), Stat(c(p.carbs.$1), 'carbs, easy day'), Stat(c(p.carbs.$2), 'carbs, normal day'), Stat(c(p.carbs.$3), 'carbs, hard day')]),
      ])),
      Cols(min: 330, gap: 40, runGap: 0, [for (final (t, x) in [('Fuel', p.fuel), ('Water', p.water), ('Recover', p.recover), ('Train', p.train)]) Column(crossAxisAlignment: CrossAxisAlignment.start, children: [H(t, top: 26), Points(x)])]),
      const SizedBox(height: 24),
      if (event != null) Go('Plan for a ${event.name.toLowerCase()}', () => context.push('/train/event/${event.id}')),
      if (st.signedIn && st.me!.sport != s.name) TextButton(onPressed: () {
        st.me!.sport = s.name;
        st.changed();
        say(context, '${s.name} is now your main sport');
      }, child: const Text('Make this my main sport')),
    ]);
  }
}
