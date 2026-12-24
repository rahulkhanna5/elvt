import 'dart:math';
import '../content/foods.dart';
import '../content/sports.dart';
import '../store/models.dart';

class Targets {
  final int kcal, protein, carbs, fat, water;
  final String day, why;
  const Targets(this.kcal, this.protein, this.carbs, this.fat, this.water, this.day, this.why);
}

double restingBurn(Profile p) => 10 * p.kg + 6.25 * p.cm - 5 * p.age + (p.sex == 'Female' ? -161 : 5);

/// load: 0 rest, 1 normal, 2 hard. lean: small nudge learned from meal feedback.
Targets targetsFor(Profile p, int load, {double lean = 0, CheckIn? check}) {
  final sport = sportByName[p.sport]?.plan ?? sportTemplates['strength']!;
  final met = sportByName[p.sport]?.met ?? 5;
  final hours = [0.0, 1.0, 1.75][load] * (p.level == 'Professional' ? 1.3 : 1);
  final steps = check?.steps ?? 0;
  final move = steps > 0 ? steps * .0005 * p.kg : restingBurn(p) * .25;
  final burn = restingBurn(p) * 1.12 + move + max(0, met - 1.3) * p.kg * hours;
  final goal = switch (p.goal) { 'Lose fat' => .85, 'Build muscle' => 1.08, 'Recover' => 1.02, _ => 1.0 };
  // Never plan below resting burn: under-fuelling costs more than it saves.
  final kcal = max(restingBurn(p), burn * goal * (1 + lean));
  final heavy = p.kg / pow(p.cm / 100, 2) > 30;
  final ref = heavy ? 27 * pow(p.cm / 100, 2) : p.kg; // use a healthy-weight reference at higher body weights
  final protein = ref * (p.goal == 'Lose fat' || p.goal == 'Build muscle' ? max(1.8, sport.protein) : sport.protein);
  final (a, b, c) = sport.carbs;
  final wantCarb = [a, b, c][load] * ref;
  final fatFloor = max(kcal * .22 / 9, ref * .7); // grams
  final carbs = min(wantCarb, (kcal - protein * 4 - fatFloor * 9) / 4).clamp(80, 900);
  final fat = max(fatFloor, (kcal - protein * 4 - carbs * 4) / 9);
  final total = protein * 4 + carbs * 4 + fat * 9;
  final water = p.kg * 33 + hours * 600;
  return Targets(_to(total, 10), protein.round(), carbs.round(), fat.round(), _to(water, 50), ['Rest day', 'Training day', 'Hard day'][load],
      ['Fewer carbs, same protein.', 'Carbs go around your session.', 'More carbs to fuel the work.'][load]);
}

int _to(num v, int step) => (v / step).round() * step;

bool allowed(Food f, Profile p) {
  final diet = switch (p.diet) { 'Vegan' => 'v', 'Vegetarian' => 'vd', 'Jain' => 'vd', 'Eggetarian' => 'vde', _ => 'vdem' };
  if (!diet.contains(f.diet)) return false;
  if (p.diet == 'Jain' && !f.flags.contains('j')) return false;
  if ((p.mode == 'Navratri' || p.mode == 'Ekadashi') && !f.flags.contains('n')) return false;
  if (p.mode == 'Jain days' && !f.flags.contains('j')) return false;
  return true;
}

class Portion {
  final Food food;
  final double qty;
  const Portion(this.food, this.qty);
  double get kcal => food.kcal * qty;
  double get protein => food.protein * qty;
  double get carbs => food.carbs * qty;
  double get fat => food.fat * qty;

  /// "2 eggs, 1 katori" at 1.5 portions reads "3 eggs, 1.5 katori".
  String get label => food.measure.replaceAllMapped(RegExp(r'\d+(\.\d+)?'), (m) {
        final v = double.parse(m[0]!) * qty;
        return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
      });
}

class Meal {
  final String slot, time, note;
  final List<Portion> items;
  const Meal(this.slot, this.time, this.note, this.items);
  double get kcal => items.fold(0, (t, i) => t + i.kcal);
  double get protein => items.fold(0, (t, i) => t + i.protein);
  double get carbs => items.fold(0, (t, i) => t + i.carbs);
}

class _Slot {
  final String key, name, time, note;
  final double kcal, carbs;
  final List<String> roles;
  const _Slot(this.key, this.name, this.time, this.note, this.kcal, this.carbs, this.roles);
}

/// Tries many plates for each meal and keeps the closest to target.
/// Protein is split evenly; carbs lean towards the meals around training.
List<Meal> planDay(Profile p, Targets t, {int seed = 0, int load = 1, Map<String, double> taste = const {}}) {
  final ramadan = p.mode == 'Ramadan';
  final train = load > 0;
  final slots = ramadan
      ? [
          _Slot('b', 'Suhoor', '4:30 am', 'Slow carbs, protein and water before dawn', .3, .28, ['B', 'P', 'R']),
          _Slot('s', 'Iftar', 'Sunset', 'Dates and fluid first, then something light', .15, .2, ['R', 'S', 'D']),
          _Slot('d', 'Dinner', '8:00 pm', train ? 'Main fuel. Train 1 to 2 hours after iftar' : 'Your main meal', .38, .37, ['G', 'P', 'V', 'P']),
          _Slot('b', 'Late snack', '10:30 pm', 'Protein before sleep', .17, .15, ['P', 'R']),
        ]
      : [
          _Slot('b', 'Breakfast', '8:00 am', 'Protein early keeps you full', .25, .25, ['B', 'P', 'D']),
          _Slot('l', 'Lunch', '1:00 pm', 'Half the plate vegetables, a quarter protein', .32, train ? .3 : .34, ['G', 'P', 'V', 'P']),
          _Slot('s', train ? 'Before training' : 'Snack', '4:30 pm', train ? 'Easy carbs 60 to 90 minutes before' : 'Something with protein', .15, train ? .18 : .14, ['R', 'S', 'P']),
          _Slot('d', 'Dinner', '8:30 pm', train ? 'Carbs and protein to rebuild' : 'Lighter on carbs tonight', .28, train ? .27 : .27, ['G', 'P', 'V', 'P']),
        ];
  final rng = Random(seed * 7919 + p.kg.round() * 31 + p.diet.length * 97);
  final used = <String>{};
  final meals = <Meal>[];
  for (final s in slots) {
    List<Food> pool(String role) {
      final base = foods.where((f) => f.slots.contains(s.key) && allowed(f, p) && f.price <= p.budget + (f.role == 'G' ? 1 : 0)).toList();
      final exact = base.where((f) => f.role == role).toList();
      return exact.isNotEmpty ? exact : base.where((f) => f.role != 'F').toList();
    }

    final wantK = t.kcal * s.kcal, wantP = t.protein / slots.length, wantC = t.carbs * s.carbs;
    final pools = [for (final r in s.roles) pool(r)];
    List<Portion> best = [];
    var bestScore = double.infinity;
    for (var i = 0; i < 500; i++) {
      final items = <Portion>[];
      final names = <String>{};
      for (var r = 0; r < pools.length; r++) {
        if (pools[r].isEmpty) continue;
        final f = pools[r][rng.nextInt(pools[r].length)];
        if (!names.add(f.id)) continue;
        final most = switch (s.roles[r]) { 'G' => 4, 'B' => 2, 'P' => 2, _ => 1 };
        items.add(Portion(f, (1 + rng.nextInt(most * 2)) / 2 < 1 ? 1 : (1 + rng.nextInt(most * 2)) / 2));
      }
      if (items.isEmpty) continue;
      final m = Meal(s.name, s.time, s.note, items);
      var score = (m.kcal - wantK).abs() / wantK * 2.2 + max(0, wantP - m.protein) / wantP * 2.4 + max(0, m.protein - wantP * 1.5) / wantP + (m.carbs - wantC).abs() / max(wantC, 1);
      for (final x in items) {
        final f = x.food;
        if (used.contains(f.id)) score += .5;
        if (f.region != 'A' && f.region != p.regionCode) score += .18;
        score -= (taste[f.id] ?? 0) * .4;
        if (p.has('Diabetes') && f.carbs > 25 && f.fibre < 2.5) score += .35;
        if (p.has('Low iron')) score -= min(f.iron, 5) * .05;
        if (p.has('Low vitamin B12') && f.diet != 'v') score -= .1;
        if (p.has('Low vitamin D') && (f.name.startsWith('Milk') || f.diet == 'e' || f.name.contains('fish'))) score -= .15;
        if (p.has('High blood pressure') && (f.name == 'Samosa' || f.name.contains('Chaas') || f.name.contains('Nimbu'))) score += .4;
      }
      if (score < bestScore) {
        bestScore = score;
        best = items;
      }
    }
    used.addAll(best.map((x) => x.food.id));
    meals.add(Meal(s.name, s.time, s.note, best));
  }
  return meals;
}

/// Turns a logged food back into numbers. Null if the food was removed from the table.
Portion? portionOf(Ate a) => foodById[a.food] == null ? null : Portion(foodById[a.food]!, a.qty);

/// Nearest foods by nutrition for the same energy, then nudged by price, region and what you liked.
List<({Portion portion, String why, double match})> swapFood(Food from, Profile p, {double qty = 1, Map<String, double> taste = const {}, bool cheaper = false}) {
  final k = from.kcal * qty;
  double pct(double grams, double cals) => cals <= 0 ? 0 : grams / cals * 100;
  final out = <({Portion portion, String why, double match})>[];
  for (final f in foods) {
    if (f.id == from.id || !allowed(f, p) || f.slots.intersection(from.slots).isEmpty) continue;
    final sameJob = f.role == from.role || {f.role, from.role}.containsAll(['P', 'B']) && from.protein > 9;
    if (!sameJob || (cheaper && f.price >= from.price)) continue;
    final q = max(.5, (k / f.kcal * 2).round() / 2);
    if (q > 4) continue;
    final gap = (pct(f.protein, f.kcal) - pct(from.protein, from.kcal)).abs() / 6 + (pct(f.carbs, f.kcal) - pct(from.carbs, from.kcal)).abs() / 14 + (pct(f.fat, f.kcal) - pct(from.fat, from.kcal)).abs() / 7 + (f.kcal * q - k).abs() / max(k, 1);
    var match = 1 / (1 + gap * .35);
    if (f.region != 'A' && f.region != p.regionCode) match -= .06;
    match += (taste[f.id] ?? 0) * .05 - max(0, f.price - p.budget) * .1;
    final dp = f.protein * q - from.protein * qty;
    final why = [
      if (dp.abs() < 3) 'same protein' else '${dp.abs().round()} g ${dp > 0 ? 'more' : 'less'} protein',
      if (f.price < from.price) 'costs less',
      if (f.region == p.regionCode) 'common near you',
    ].join(', ');
    out.add((portion: Portion(f, q), why: why[0].toUpperCase() + why.substring(1), match: match.clamp(0, 1)));
  }
  out.sort((a, b) => b.match.compareTo(a.match));
  return out.take(5).toList();
}
