import '../logic/nutrition.dart';
import '../logic/running.dart';
import '../logic/training.dart';
import '../start.dart' show Dial, goals;
import '../store/store.dart';
import '../ui/kit.dart';

/// Six small calculators. Each answers one question and says what the number means.
class Tools extends StatefulWidget {
  const Tools({super.key});
  @override
  State<Tools> createState() => _ToolsState();
}

class _ToolsState extends State<Tools> {
  static const tools = [('pace', 'Pace'), ('race', 'Race time'), ('vo2', 'VO2 max'), ('zones', 'Heart zones'), ('max', 'One-rep max'), ('protein', 'Food targets'), ('sweat', 'Sweat rate')];
  String? open;
  double km = 5, sec = 1650, metres = 2300, rest = 62, kg = 60, reps = 6, goalKm = 10, before = 68, after = 67.3, drank = 400, hour = 60;
  double? age, weight, height;
  String goal = 'Get fitter';

  @override
  Widget build(BuildContext context) {
    final s = context.store, me = s.me;
    open ??= GoRouterState.of(context).uri.queryParameters['open'] ?? 'pace';
    age ??= (me?.age ?? 28).toDouble();
    weight ??= me?.kg ?? 65;
    height ??= me?.cm ?? 168;
    void set(VoidCallback f) => setState(f);
    final sex = me?.sex ?? 'Male';
    Widget answer(List<Widget> stats, String meaning) => Padding(
        padding: const EdgeInsets.only(top: 26),
        child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Wrap(spacing: 34, runSpacing: 18, children: stats), const SizedBox(height: 14), Text(meaning, style: T.body)])));
    final dist = Dial('Distance', km, .4, 42.2, (v) => set(() => km = v), unit: 'km', step: .1), time = Dial('Time', sec / 60, 1, 300, (v) => set(() => sec = v * 60), unit: 'min', step: .5);

    final (String title, List<Widget> body, String guide) = switch (open) {
      'race' => ('What could you run?', [
          dist, time, const H('Predict my', top: 24),
          Pick([for (final (n, d) in raceDistances.skip(2)) (d, n)], on: (v) => v == goalKm, tap: (v) => set(() => goalKm = v)),
          answer([Stat(clock(predict(km, sec.round(), goalKm)), 'predicted time', size: 38), Stat('${clock(predict(km, sec.round(), goalKm) / goalKm)} /km', 'pace')], 'Only true if you train for the longer distance. Best from a hard effort in the last 6 weeks.'),
        ], 'threshold'),
      'vo2' => ('How big is your engine?', [
          Text('Run as far as you can in 12 minutes on flat ground.', style: T.body),
          Dial('Distance covered', metres, 1000, 4000, (v) => set(() => metres = v), unit: 'm', step: 20),
          answer([Stat(cooperVo2(metres).toStringAsFixed(1), 'ml of oxygen per kg, per minute', size: 38), Stat(vo2Label(cooperVo2(metres), sex), 'for most adults')], 'An estimate, within about 10 percent of a lab test. Not sure your heart is ready for an all-out run? Ask a doctor first.'),
        ], 'vo2'),
      'zones' => ('Your heart rate zones', [
          Dial('Age', age!, 18, 85, (v) => set(() => age = v), unit: 'years'),
          answer([for (final (i, z) in zonesFor(maxHeartRate(age!.round())).indexed) Stat('${z.$1} to ${z.$2}', 'Zone ${i + 1}, ${zoneNames[i].toLowerCase()}', size: 22)], 'Based on a maximum of ${maxHeartRate(age!.round())} beats. Real maximums vary by 10 or more, so trust how you feel too.'),
        ], 'zones'),
      'max' => ('Your best for one rep', [
          Dial('Weight', kg, 2.5, 300, (v) => set(() => kg = v), unit: 'kg', step: 2.5), Dial('Reps', reps, 1, 12, (v) => set(() => reps = v)),
          answer([Stat('${oneRepMax(kg, reps.round()).round()} kg', 'one rep', size: 38), for (final (p, r) in const [(.87, '5 reps'), (.75, '10 reps')]) Stat('${(oneRepMax(kg, reps.round()) * p / 2.5).round() * 2.5} kg', 'for about $r')], 'Most accurate from sets of 2 to 6. No need to test a true single.'),
        ], 'strength'),
      'protein' => ('What to eat in a day', () {
          final p = Profile(id: 't', name: '', kg: weight!, cm: height!, age: age!.round(), sex: sex, goal: goal, sport: me?.sport ?? 'General gym training'), t = targetsFor(p, 1);
          return <Widget>[
            Dial('Weight', weight!, 35, 180, (v) => set(() => weight = v), unit: 'kg'), Dial('Height', height!, 130, 215, (v) => set(() => height = v), unit: 'cm'), Dial('Age', age!, 18, 85, (v) => set(() => age = v), unit: 'years'),
            const H('Goal', top: 22), Pick.words(goals, goal, (v) => set(() => goal = v)),
            answer([Stat('${t.kcal}', 'kcal on a training day', size: 38), Stat('${t.protein} g', 'protein'), Stat('${t.carbs} g', 'carbs'), Stat('${t.fat} g', 'fat')], 'A starting point. Weigh weekly and adjust by 150 kcal if nothing moves in 3 weeks.'),
          ];
        }(), 'calories'),
      'sweat' => ('How much do you sweat?', [
          Text('Weigh yourself before and after training, without wet clothes.', style: T.body),
          Dial('Before', before, 35, 150, (v) => set(() => before = v), unit: 'kg', step: .1), Dial('After', after, 35, 150, (v) => set(() => after = v), unit: 'kg', step: .1),
          Dial('Drank', drank, 0, 3000, (v) => set(() => drank = v), unit: 'ml', step: 50), Dial('Session', hour, 15, 240, (v) => set(() => hour = v), unit: 'min', step: 5),
          () {
            final lost = (before - after) * 1000 + drank, rate = lost / (hour / 60);
            return lost <= 0 ? answer([], 'You drank more than you lost. Drink a little less next time.') : answer([Stat('${(rate / 50).round() * 50} ml', 'lost in an hour', size: 38), Stat('${((before - after).clamp(0, 9) * 1250 / 50).round() * 50} ml', 'to drink after')], 'Aim to lose less than 2 percent of body weight. You lost ${((before - after) / before * 100).clamp(0, 99).toStringAsFixed(1)} percent.');
          }(),
        ], 'hydration'),
      _ => ('Pace and speed', [
          dist, time,
          answer([Stat('${clock(paceOf(km, sec.round()))} /km', 'pace', size: 38), Stat('${speedOf(km, sec.round()).toStringAsFixed(1)} km/h', 'speed')], 'Pace is minutes per kilometre. A lower number is faster.'),
        ], 'pace'),
    };
    return Screen(title: 'Tools', children: [
      Pick(tools, on: (v) => v == open, tap: (v) => set(() => open = v)),
      H(title, top: 28), ...body, const SizedBox(height: 14),
      TextButton(onPressed: () => context.push('/learn/guide/$guide'), child: const Text('What does this mean?')),
    ]);
  }
}
