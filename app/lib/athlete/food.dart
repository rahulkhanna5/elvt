import '../content/foods.dart';
import '../logic/nutrition.dart';
import '../start.dart' show Dial, diets, regions;
import '../store/store.dart';
import '../ui/kit.dart';

const modes = ['None', 'Navratri', 'Ekadashi', 'Ramadan', 'Jain days'];

class Fuel extends StatelessWidget {
  const Fuel({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.store, p = s.me!, j = s.mine, now = s.now, t = s.targets(p, now), meals = s.meals(p, now), ate = j.ateOn(now);
    double sum(double Function(Portion) f) => ate.fold(0, (a, x) => a + (portionOf(x) == null ? 0 : f(portionOf(x)!)));
    final kcal = sum((x) => x.kcal).round(), left = t.kcal - kcal, planned = meals.fold(0.0, (a, m) => a + m.protein), water = j.water[dayKey(now)] ?? 0;
    final short = planned < t.protein * .8;
    final extra = short ? (foods.where((f) => allowed(f, p) && f.protein >= 9 && f.role == 'P' && f.price <= p.budget + 1).toList()..sort((a, b) => (b.protein / b.kcal).compareTo(a.protein / a.kcal))).take(3).map((f) => f.name.toLowerCase()).join(', ') : '';
    Widget macro(String name, double have, int want) => Padding(padding: const EdgeInsets.only(top: 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Expanded(child: Text(name, style: T.bold)), Text('${have.round()} of $want g', style: T.small.copyWith(color: C.wine))]), const SizedBox(height: 6), Bar(have / want, track: C.white)]));

    final numbers = Column(children: [
      Panel(
        round: 80, pad: const EdgeInsets.fromLTRB(22, 22, 40, 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('${left.abs()}', style: T.num(50)))), const SizedBox(width: 8), Text(left >= 0 ? 'kcal left' : 'kcal over', style: T.h3)]),
          const SizedBox(height: 4), Text('${t.day}, ${t.kcal} kcal. ${t.why}', style: T.small),
          macro('Protein', sum((x) => x.protein), t.protein), macro('Carbs', sum((x) => x.carbs), t.carbs), macro('Fat', sum((x) => x.fat), t.fat),
        ]),
      ),
      const SizedBox(height: 12),
      Panel(color: C.sky, round: 40, pad: const EdgeInsets.fromLTRB(20, 12, 12, 12), child: Row(children: [
        const Icon(Icons.water_drop_outlined), const SizedBox(width: 10), Expanded(child: Text('${(water / 1000).toStringAsFixed(2)} of ${(t.water / 1000).toStringAsFixed(1)} litres', style: T.bold)),
        if (water > 0) IconButton(tooltip: 'Take back one glass', onPressed: () => s.drink(-250), icon: const Icon(Icons.remove_rounded)), IconButton(tooltip: 'Add a glass, 250 ml', onPressed: () => s.drink(250), icon: const Icon(Icons.add_rounded), style: IconButton.styleFrom(backgroundColor: C.white)),
      ])),
    ]);

    final plan = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (i, m) in meals.indexed) _MealCard(i, m, ate.where((a) => a.slot == m.slot).toList()),
      for (final a in ate.where((a) => !meals.any((m) => m.slot == a.slot && m.items.any((x) => x.food.id == a.food)))) if (portionOf(a) != null) Row1(a.food == '' ? '' : foodById[a.food]!.name, line: '${a.slot}, ${portionOf(a)!.label}, ${portionOf(a)!.kcal.round()} kcal', end: IconButton(tooltip: 'Remove ${foodById[a.food]!.name}', onPressed: () => s.uneat(a), icon: const Icon(Icons.close_rounded, size: 20))),
    ]);

    return Screen(
      title: 'Food', line: p.mode == 'None' ? null : '${p.mode} is on. Every idea below fits it.', wide: 1000, action: TextButton(onPressed: () => _settings(context), child: const Text('Change plan')),
      children: [
        if (short) Padding(padding: const EdgeInsets.only(bottom: 14), child: Panel(color: C.sky, round: 34, child: Text('Today’s meals reach ${planned.round()} of ${t.protein} g protein. ${extra.isEmpty ? 'Ask a nutritionist how to close the gap.' : 'Add one of these: $extra.'}', style: T.bold))),
        if (isWide(context)) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 5, child: numbers), const SizedBox(width: 36), Expanded(flex: 6, child: plan)]) else ...[numbers, const SizedBox(height: 14), plan],
        const SizedBox(height: 18),
        Cols(min: 300, gap: 28, runGap: 0, [
          Row1('Find a food', line: '${foods.length} Indian foods, in katori, roti and spoons', lead: const Icon(Icons.search_rounded), onTap: () => context.push('/fuel/foods')),
          Row1('Your week', line: 'Seven days and a shopping list', lead: const Icon(Icons.calendar_view_week_rounded), onTap: () => context.push('/fuel/week')),
        ]),
        const H('Cook something'),
        Cols(min: 300, gap: 28, runGap: 0, [for (final r in recipes.where((r) => foodById[r.foodId] != null && allowed(foodById[r.foodId]!, p)).take(6)) Row1(r.name, line: '${r.time}, ${foodById[r.foodId]!.protein.round()} g protein', onTap: () => context.push('/fuel/recipe/${r.id}'))]),
        if (p.conditions.isNotEmpty) ...[const SizedBox(height: 18), Panel(color: C.sky, onTap: () => context.push('/learn/guide/conditions'), child: Text('Adjusted for: ${p.conditions.join(', ').toLowerCase()}. General advice only, so check it with your doctor.', style: T.body))],
      ],
    );
  }

  void _settings(BuildContext context) {
    final s = context.readStore, p = s.me!;
    sheet(context, 'Your food plan', (c) => StatefulBuilder(builder: (c, set) {
          void put(VoidCallback f) {
            set(f);
            s.changed();
          }

          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Festival or fast', style: T.h3), const SizedBox(height: 8), Pick(const [('None', 'None'), ('Navratri', 'Navratri'), ('Ekadashi', 'Ekadashi'), ('Ramadan', 'Ramadan'), ('Jain days', 'Jain days')], on: (v) => v == p.mode, tap: (v) => put(() => p.mode = v)), const SizedBox(height: 18),
            Text('Diet', style: T.h3), const SizedBox(height: 8), Pick.words(diets, p.diet, (v) => put(() => p.diet = v)), const SizedBox(height: 18),
            Text('Region', style: T.h3), const SizedBox(height: 8), Pick.words(regions, p.region, (v) => put(() => p.region = v)), const SizedBox(height: 18),
            Text('Budget', style: T.h3), const SizedBox(height: 8), Pick(const [(1, 'Tight'), (2, 'Medium'), (3, 'Easy')], on: (v) => v == p.budget, tap: (v) => put(() => p.budget = v)), const SizedBox(height: 22),
            Go('Done', () => Navigator.pop(c), full: true),
          ]);
        }));
  }
}

class _MealCard extends StatelessWidget {
  final int index;
  final Meal m;
  final List<Ate> ate;
  const _MealCard(this.index, this.m, this.ate);

  @override
  Widget build(BuildContext context) {
    final s = context.store, all = m.items.every((i) => ate.any((a) => a.food == i.food.id)), felt = ate.map((a) => a.felt).where((f) => f.isNotEmpty).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Semantics(header: true, child: Text(m.slot, style: T.h2)), Text([m.time, if (m.note.isNotEmpty) m.note].join('. '), style: T.small)])),
          if (!all) TextButton(onPressed: () {
            for (final i in m.items.where((i) => !ate.any((a) => a.food == i.food.id))) {
              s.eat(i.food.id, i.qty, m.slot);
            }
          }, child: const Text('Ate it all')),
        ]),
        for (final (n, i) in m.items.indexed)
          () {
            final done = ate.where((a) => a.food == i.food.id).firstOrNull;
            return Container(
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: C.ink(.08)))),
              child: Row(children: [
                Transform.translate(offset: const Offset(-10, 0), child: IconButton(tooltip: done == null ? 'I ate ${i.food.name}' : 'Undo ${i.food.name}', onPressed: () => done == null ? s.eat(i.food.id, i.qty, m.slot) : s.uneat(done), icon: Icon(done == null ? Icons.circle_outlined : Icons.check_circle_rounded, color: done == null ? C.ink(.5) : C.coral))),
                Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 9), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(i.food.name, style: T.h3), Text('${i.label}, ${i.kcal.round()} kcal, ${i.protein.round()} g protein', style: T.small)]))),
                if (done == null) TextButton(onPressed: () => _swap(context, n, i), child: const Text('Swap')),
              ]),
            );
          }(),
        if (all) Padding(padding: const EdgeInsets.only(top: 10), child: felt != null ? Text(switch (felt) { 'Bloated' => 'Bloated. We will use these less.', 'Still hungry' => 'Still hungry. Tomorrow gets a little more.', 'Too full' => 'Too full. Tomorrow gets a little less.', 'Loved it' => 'Loved it. You will see it again.', _ => 'Noted. You will see it less.' }, style: T.bold) : Pick([for (final f in const ['Loved it', 'Still hungry', 'Too full', 'Bloated', 'Did not like it']) (f, f)], on: (_) => false, tap: (f) => s.rateMeal([for (final i in m.items) i.food.id], f))),
      ]),
    );
  }

  void _swap(BuildContext context, int n, Portion i) {
    final s = context.readStore, p = s.me!;
    var cheap = false;
    sheet(context, 'Instead of ${i.food.name.toLowerCase()}', (c) => StatefulBuilder(builder: (c, set) {
          final list = swapFood(i.food, p, qty: i.qty, taste: s.mine.taste, cheaper: cheap);
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Close to the same energy, and fits your diet.', style: T.small), const SizedBox(height: 10),
            Tabs(const ['Closest', 'Cheaper'], cheap ? 1 : 0, (x) => set(() => cheap = x == 1)), const SizedBox(height: 6),
            if (list.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Text(cheap ? 'Nothing cheaper does the same job. This one is already low cost.' : 'Nothing close enough fits your diet.', style: T.body)),
            for (final x in list) Row1(x.portion.food.name, line: '${x.portion.label}. ${x.why}', end: Text('${x.portion.kcal.round()} kcal', style: T.small), onTap: () {
              s.swap(index, n, x.portion);
              Navigator.pop(c);
            }),
          ]);
        }));
  }
}

class FoodsPage extends StatefulWidget {
  const FoodsPage({super.key});
  @override
  State<FoodsPage> createState() => _FoodsPageState();
}

class _FoodsPageState extends State<FoodsPage> {
  String q = '';
  bool fits = true;
  @override
  Widget build(BuildContext context) {
    final p = context.store.me!, list = foods.where((f) => (!fits || allowed(f, p)) && '${f.name} ${f.alt}'.toLowerCase().contains(q)).toList();
    return Screen(back: true, title: 'Find a food', wide: 860, children: [
      TextField(onChanged: (v) => setState(() => q = v.toLowerCase().trim()), decoration: const InputDecoration(hintText: 'Dal, roti, paneer, dosa', prefixIcon: Icon(Icons.search_rounded))), const SizedBox(height: 10),
      Tabs(const ['Fits my plan', 'Everything'], fits ? 0 : 1, (i) => setState(() => fits = i == 0)), const SizedBox(height: 8),
      if (list.isEmpty) const Empty('Not in the table yet. Try the closest dish.'),
      Cols(min: 340, gap: 28, runGap: 0, [for (final f in list) Row1(f.name, line: '${f.measure}. ${f.kcal.round()} kcal, ${f.protein.round()} g protein', onTap: () => foodSheet(context, f))]),
    ]);
  }
}

void foodSheet(BuildContext context, Food f) {
  final s = context.readStore, meals = s.meals(s.me!, s.now), recipe = recipes.where((r) => r.foodId == f.id).firstOrNull;
  var qty = 1.0, slot = meals.first.slot;
  sheet(context, f.name, (c) => StatefulBuilder(builder: (c, set) {
        final x = Portion(f, qty);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (f.alt.isNotEmpty) Text(f.alt, style: T.small), Text('${f.measure}, about ${(f.grams * qty).round()} g', style: T.body), const SizedBox(height: 16),
          Wrap(spacing: 28, runSpacing: 14, children: [Stat('${x.kcal.round()}', 'kcal'), Stat('${x.protein.round()} g', 'protein'), Stat('${x.carbs.round()} g', 'carbs'), Stat('${x.fat.round()} g', 'fat'), Stat('${(f.fibre * qty).round()} g', 'fibre'), Stat('${(f.iron * qty).toStringAsFixed(1)} mg', 'iron'), Stat('${(f.calcium * qty).round()} mg', 'calcium')]),
          Dial('Portions', qty, .5, 6, (v) => set(() => qty = v), step: .5), const SizedBox(height: 12),
          Pick.words([for (final m in meals) m.slot], slot, (v) => set(() => slot = v)), const SizedBox(height: 18),
          Go('Add to $slot', () {
            s.eat(f.id, qty, slot);
            Navigator.pop(c);
            say(context, '${f.name} added to $slot');
          }, full: true),
          if (recipe != null) TextButton(onPressed: () {
            Navigator.pop(c);
            context.push('/fuel/recipe/${recipe.id}');
          }, child: const Text('See the recipe')),
          Text('Home cooking varies, mostly with the oil.', style: T.small),
        ]);
      }));
}

class RecipePage extends StatelessWidget {
  final String id;
  const RecipePage(this.id, {super.key});
  @override
  Widget build(BuildContext context) {
    final r = recipes.where((r) => r.id == id).firstOrNull, s = context.store;
    if (r == null) return Screen(back: true, title: 'That recipe moved', children: [Go('Go back', () => context.go('/'))]);
    final f = foodById[r.foodId]!;
    return Screen(back: true, title: r.name, line: '${r.time}. One portion: ${f.kcal.round()} kcal, ${f.protein.round()} g protein, ${f.carbs.round()} g carbs, ${f.fat.round()} g fat.', wide: 820, foot: s.signedIn ? Go('Add to today', () => foodSheet(context, f), full: true) : null, children: [
      Cols(min: 300, gap: 40, runGap: 0, [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const H('You need', top: 8), Points(r.need)]),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const H('Do this', top: 8), for (final (i, x) in r.steps.indexed) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 28, child: Text('${i + 1}', style: T.num(18))), Expanded(child: Text(x, style: T.body))]))]),
      ]),
      const H('Make it fit you'),
      for (final (goal, change) in r.variants) Row1(goal, line: change),
    ]);
  }
}

class WeekPage extends StatefulWidget {
  const WeekPage({super.key});
  @override
  State<WeekPage> createState() => _WeekPageState();
}

class _WeekPageState extends State<WeekPage> {
  int open = 0;
  @override
  Widget build(BuildContext context) {
    final s = context.store, p = s.me!, n = p.premium ? 7 : 2, days = [for (var i = 0; i < n; i++) DateTime(s.now.year, s.now.month, s.now.day + i)], all = [for (final d in days) s.meals(p, d)];
    final need = <String, double>{};
    for (final i in all.expand((d) => d).expand((m) => m.items)) {
      need[i.food.id] = (need[i.food.id] ?? 0) + i.qty;
    }
    final list = need.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Screen(back: true, title: 'Your week', line: 'Harder days get more carbs. Protein stays even.', wide: 820, children: [
      for (final (i, d) in days.indexed)
        () {
          final kcal = all[i].fold(0.0, (a, m) => a + m.kcal), protein = all[i].fold(0.0, (a, m) => a + m.protein);
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row1(when(d, s.now), line: '${s.targets(p, d).day}. ${kcal.round()} kcal, ${protein.round()} g protein', end: Icon(open == i ? Icons.expand_less_rounded : Icons.expand_more_rounded), onTap: () => setState(() => open = open == i ? -1 : i)),
            if (open == i) Padding(padding: const EdgeInsets.only(top: 10, bottom: 14), child: Cols(min: 230, gap: 10, runGap: 10, [for (final m in all[i]) Panel(round: 34, pad: const EdgeInsets.fromLTRB(16, 13, 20, 13), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(m.slot, style: T.bold), for (final x in m.items) Text('${x.food.name}, ${x.label}', style: T.small)]))])),
          ]);
        }(),
      if (!p.premium) Padding(padding: const EdgeInsets.only(top: 18), child: Empty('Premium plans all seven days and one shopping list.', label: 'See Premium', onTap: () => context.push('/premium'))),
      const H('Shopping list'),
      Cols(min: 230, gap: 28, runGap: 0, [for (final e in list) Row1(foodById[e.key]!.name, line: Portion(foodById[e.key]!, e.value).label)]),
    ]);
  }
}
