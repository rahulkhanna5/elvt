import '../logic/nutrition.dart';
import '../start.dart';
import '../store/server.dart' show Refused;
import '../store/store.dart';
import '../ui/kit.dart';
import '../ui/visuals.dart';
import 'bell_phone.dart' show onAndroid;
import 'pay_none.dart' if (dart.library.js_interop) 'pay_web.dart' if (dart.library.io) 'pay_phone.dart' as pay;
import 'people.dart' show limitSheet;
import 'watch.dart';

class Me extends StatelessWidget {
  const Me({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, p = s.me!, j = s.mine, trains = p.role != 'admin' && j.plan.isNotEmpty;
    return Screen(title: p.name, line: switch (p.role) { 'admin' => 'Admin', 'trainer' => 'Trainer', _ => p.path == 'learn' ? 'Here to learn' : '${p.level}, ${p.sport.toLowerCase()}' }, wide: 820, action: Face(p.name, size: 56), children: [
      if (p.role != 'admin') Wrap(spacing: 34, runSpacing: 16, children: [Stat('${j.points}', 'points'), Stat('${j.streak(s.now)}', 'days in a row'), if (trains) Stat('${j.workouts.length}', 'sessions'), Stat('${j.read.length}', 'pages read')]),
      if (j.weights.length > 1) ...[const H('Body weight'), Trend(j.weights, label: (v) => '${v.toStringAsFixed(1)} kg')],
      if (trains && s.plus) ...[const H('Last 7 days'), WeekReport(p)],
      const SizedBox(height: 18),
      if (p.isTrainer) Row1('Your trainer page', line: switch (p.status) { 'approved' => 'Athletes can find you', 'declined' => 'Not approved. Update your certificate and try again', _ => 'An admin is checking it' }, lead: const Icon(Icons.badge_outlined), onTap: () => context.push('/people/trainer/${p.id}')),
      if (p.role != 'admin') Row1('Edit your details', line: '${p.cm.round()} cm, ${p.kg.toStringAsFixed(1)} kg, ${p.diet.toLowerCase()}', lead: const Icon(Icons.edit_outlined), onTap: () => context.push('/me/edit')),
      if (p.role == 'athlete' && p.path == 'learn') Row1('Start training or find a trainer', line: 'Adds plans, food and coaching to your tabs', lead: const Icon(Icons.fitness_center_rounded), onTap: () {
        p.path = 'coach';
        p.ready = false;
        s.changed();
      }),
      if (p.role == 'athlete' && p.path != 'learn') Row1('Just the library', line: 'Hide training and food. Your logs are kept', lead: const Icon(Icons.menu_book_outlined), onTap: () {
        p.path = 'learn';
        s.changed();
        context.go('/learn');
      }),
      if (p.role == 'athlete') Row1(p.premium ? 'Premium is on' : s.plus ? 'Premium preview is on' : 'Premium', line: 'Weekly food plan, reports, open chat', lead: const Icon(Icons.star_outline_rounded), onTap: () => context.push('/premium')),
      if (p.isTrainer) Row1('Community', line: 'Answer questions, share what works', lead: const Icon(Icons.group_outlined), onTap: () => context.push('/people')),
      if (onAndroid && trains) Row1('Watch and health apps', line: 'See or change what Deltoid can read', lead: const Icon(Icons.watch_outlined), onTap: manageWatch),
      Row1('Feed limit', line: j.feedLimit == 0 ? 'No limit' : '${j.feedLimit} minutes a day', lead: const Icon(Icons.timer_outlined), onTap: () => limitSheet(context)),
      Row1('Community rules', lead: const Icon(Icons.shield_outlined), onTap: () => context.push('/rules')),
      Row1('Privacy policy', line: 'What we save and who sees it', lead: const Icon(Icons.lock_outline_rounded), onTap: () => openPage(context, '/privacy')),
      Row1('Terms of use', line: 'The rules for using Deltoid', lead: const Icon(Icons.description_outlined), onTap: () => openPage(context, '/terms')),
      if (j.saved.isNotEmpty) ...[const H('Saved'), for (final k in j.saved) Row1(lookUp(k).title, line: lookUp(k).line, onTap: () => context.push(lookUp(k).path))],
      const SizedBox(height: 22),
      Wrap(spacing: 8, children: [
        TextButton(onPressed: () async {
          // What could not be saved yet would be lost with the copy on this device.
          if (!s.waiting || !s.offline || await sure(context, 'Log out now?', 'You are offline. What you logged since then is not saved yet and would be lost.', 'Log out anyway')) await s.leave();
        }, child: const Text('Log out')),
        TextButton(onPressed: () => showLicensePage(context: context, applicationName: 'Deltoid'), child: const Text('Licences')),
        if (p.role != 'admin') TextButton(onPressed: () async {
          if (await sure(context, 'Delete your account?', 'Your profile, logs, chats and posts are erased. This cannot be undone.', 'Delete everything')) await s.deleteMe();
        }, child: const Text('Delete account')),
        if (p.sample) TextButton(onPressed: () async {
          if (await sure(context, 'Reset the sample data?', 'The sample people and their logs go back to the start.', 'Reset')) s.startOver();
        }, child: const Text('Reset sample data')),
      ]),
    ]);
  }
}

/// The week in four numbers and one sentence.
class WeekReport extends StatelessWidget {
  final Profile p;
  const WeekReport(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, j = s.journalOf(p.id), from = s.now.subtract(const Duration(days: 7));
    final done = j.workouts.where((w) => w.at.isAfter(from)).length, checks = j.checks.where((c) => c.at.isAfter(from)).toList(), sleep = checks.isEmpty ? 0.0 : checks.fold(0.0, (a, c) => a + c.sleep) / checks.length;
    final (_, protein, days) = foodWeek(s, p);
    final want = s.targets(p, s.now).protein;
    final tip = sleep > 0 && sleep < 7 ? 'Sleep is the easiest win. Aim for 30 minutes more.' : days > 0 && protein < want * .8 ? 'Protein is low. Add ${(want - protein).round()} g a day.' : done < j.plan.length && p.joined.isAfter(from) ? 'Week one. Any session you finish is a good start.' : done < j.plan.length ? '${j.plan.length - done} planned ${j.plan.length - done == 1 ? 'session' : 'sessions'} missed. Shorter ones still count.' : 'Everything on track. Keep it boring.';
    return Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 34, runSpacing: 16, children: [Stat('$done of ${j.plan.length}', 'sessions'), Stat(sleep == 0 ? '–' : sleep.toStringAsFixed(1), 'hours of sleep'), Stat(days == 0 ? '–' : '${protein.round()} g', 'protein a day, of $want'), Stat(checks.isEmpty ? '–' : '${checks.fold(0, (a, c) => a + c.ready) ~/ checks.length}', 'readiness')]),
      const SizedBox(height: 14), Text(tip, style: T.bold),
    ]));
  }
}

/// Average kcal and protein over the days that were logged in the last week.
(double kcal, double protein, int days) foodWeek(Store s, Profile p) {
  final ate = s.journalOf(p.id).ate.where((a) => a.at.isAfter(s.now.subtract(const Duration(days: 7)))).toList(), n = ate.map((a) => dayKey(a.at)).toSet().length;
  double sum(double Function(Portion) f) => ate.fold(0, (t, a) => t + (portionOf(a) == null ? 0 : f(portionOf(a)!)));
  return n == 0 ? (0, 0, 0) : (sum((x) => x.kcal) / n, sum((x) => x.protein) / n, n);
}

class EditMe extends StatefulWidget {
  const EditMe({super.key});
  @override
  State<EditMe> createState() => _EditMeState();
}

class _EditMeState extends State<EditMe> {
  late final p = context.readStore.me!;
  late final name = TextEditingController(text: p.name), city = TextEditingController(text: p.city), bio = TextEditingController(text: p.bio), proof = TextEditingController(text: p.proof), price = TextEditingController(text: '${p.price}');
  late int age = p.age;
  late double cm = p.cm, kg = p.kg;
  late String sex = p.sex, goal = p.goal, level = p.level, sport = p.sport;
  late Set<String> cond = {...p.conditions};
  late List<String> skills = [...p.skills];

  @override
  Widget build(BuildContext context) {
    final s = context.store;
    return Screen(
      back: true, title: 'Your details', wide: 620,
      foot: Go('Save changes', () {
        if (name.text.trim().isEmpty) return say(context, 'Add your name.');
        p
          ..name = name.text.trim()
          ..city = city.text.trim()
          ..age = age
          ..cm = cm
          ..kg = kg
          ..sex = sex
          ..goal = goal
          ..level = level
          ..sport = sport
          ..conditions = cond;
        if (p.isTrainer) {
          // A new certificate has to be checked again.
          if (proof.text.trim() != p.proof || p.status == 'declined') p.status = 'pending';
          p
            ..bio = bio.text.trim()
            ..proof = proof.text.trim()
            ..skills = skills
            ..price = int.tryParse(price.text) ?? p.price;
        }
        s.changed();
        context.canPop() ? context.pop() : context.go('/me');
        say(context, 'Changes saved');
      }, full: true),
      children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')), const SizedBox(height: 14), TextField(controller: city, decoration: const InputDecoration(labelText: 'City')),
        if (p.isTrainer) ...[
          const H('Your trainer page'), TextField(controller: bio, maxLength: 120, decoration: const InputDecoration(labelText: 'One line about you')), const SizedBox(height: 6),
          TextField(controller: proof, decoration: const InputDecoration(labelText: 'Certificate or degree', helperText: 'Changing this sends your page back for a check')), const SizedBox(height: 14),
          TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '₹ a month')), const SizedBox(height: 16),
          Pick([for (final k in skillsList) (k, k)], on: skills.contains, tap: (k) => setState(() => skills.contains(k) ? skills.remove(k) : skills.add(k))),
        ],
        const H('Body'), Pick.words(const ['Male', 'Female'], sex, (v) => setState(() => sex = v)),
        Dial('Age', age.toDouble(), 18, 85, (v) => setState(() => age = v.round()), unit: 'years'), Dial('Height', cm, 130, 215, (v) => setState(() => cm = v), unit: 'cm'), Dial('Weight', kg, 35, 180, (v) => setState(() => kg = v), unit: 'kg', step: .5),
        const H('Goal'), Pick.words(goals, goal, (v) => setState(() => goal = v)), const H('Level'), Pick.words(levels, level, (v) => setState(() => level = v)), const H('Sport'), SportField(sport, (v) => setState(() => sport = v)),
        const H('Health'), Pick([for (final c in conditions) (c, c)], on: cond.contains, tap: (c) => setState(() => cond.contains(c) ? cond.remove(c) : cond.add(c))),
        const SizedBox(height: 10), Text('Only you, and a trainer you accept, can see this.', style: T.small),
      ],
    );
  }
}

class Premium extends StatefulWidget {
  const Premium({super.key});
  static const price = 299;
  @override
  State<Premium> createState() => _PremiumState();
}

class _PremiumState extends State<Premium> {
  late final s = context.readStore;
  String? price; // what Google Play charges here
  bool busy = false;

  @override
  void initState() {
    super.initState();
    if (s.real) _look();
  }

  Future<void> _look() async {
    await s.lookAtShop();
    if (s.shop[pay.till] != true) return;
    try {
      if (s.me?.premium != true) await pay.catchUp(s);
      price = await pay.price();
    } catch (_) {} // no Google Play here. The page then offers nothing to buy.
    if (mounted) setState(() {});
  }

  Future<void> _do(Future<String?> Function() f, String done) async {
    if (busy) return;
    setState(() => busy = true);
    String? wrong;
    try {
      wrong = await f();
      if (wrong == null) await s.paid();
    } on Refused catch (e) {
      wrong = e.say;
    } catch (_) {
      wrong = 'That did not work. Try again in a minute.';
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (wrong != '') say(context, wrong ?? done);
  }

  Future<void> _stop() async {
    if (s.shop['mine']['via'] == 'google') return openPage(context, 'https://play.google.com/store/account/subscriptions?sku=premium&package=com.deltoid.deltoid');
    if (await sure(context, 'Stop renewing?', 'You keep Premium until the month you paid for ends. Nothing more is charged.', 'Stop renewing')) await _do(() => s.pay({'do': 'stop'}).then((_) => null), 'Renewing is off');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.store, p = s.me!, mine = s.real ? s.shop['mine'] as Map? : null, paid = s.real && p.premium;
    final open = s.real && !paid && s.shop[pay.till] == true && (pay.till == 'web' || price != null);
    final month = '${price ?? '₹${Premium.price}'} a month';
    final (foot, note) = paid
        ? (mine?['renews'] == true ? Go(busy ? 'One moment' : 'Stop renewing', busy ? null : _stop, quiet: true, full: true) : null, mine == null ? 'Premium is on.' : '${mine['renews'] == true ? 'Renews' : 'Ends'} on ${dateText(DateTime.parse(mine['ends']).toLocal())}.')
        : open
            ? (Go(busy ? 'One moment' : 'Start Premium, $month', busy ? null : () => _do(() => pay.buy(s), 'Premium is on. Thank you.'), full: true), 'Renews every month until you stop it, here or in your account. After you stop, Premium stays on until the month you paid for ends.')
            : (Go(s.plus ? 'Turn the preview off' : 'Preview Premium, no payment', () {
                s.tryPlus(!s.plus);
                say(context, s.plus ? 'Preview is on' : 'Preview is off');
              }, full: true), 'Payments are not connected yet, so nothing is charged.${s.real ? ' The preview opens the food week and the report. Messages stay at 3 for each trainer until one coaches you.' : ''}');
    return Screen(back: true, title: 'Premium', line: paid ? 'It is on.' : '$month. Stop any time.', wide: 760, foot: foot, children: [
      Cols(min: 300, gap: 40, runGap: 0, const [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [H('Free, always', top: 8), Points(['The whole Learn library', 'Workout, run and food logging', 'Today’s and tomorrow’s meals', '3 messages to each trainer', 'Rep counting and the wake-up alarm'])]),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [H('With Premium', top: 8), Points(['A full week of meals and a shopping list', 'Weekly report on training, sleep and protein', 'Open chat with trainers and nutritionists', 'No ads, ever'])]),
      ]),
      const SizedBox(height: 20), Text('$note A trainer you hire sets their own price.', style: T.small),
      if (open) TextButton(onPressed: () => openPage(context, '/terms#premium'), child: const Text('Terms and refunds')),
    ]);
  }
}

class Rules extends StatelessWidget {
  const Rules({super.key});
  @override
  Widget build(BuildContext context) => const Screen(back: true, title: 'Community rules', wide: 720, children: [
        Points(['Be kind. No insults about bodies, gender, religion or caste.', 'No threats, and no sexual messages.', 'No steroids, crash fasting or advice to stop medicine.', 'Trainers list only certificates they hold.', 'No spam. No asking for money in posts.']),
        H('What happens if someone breaks them'),
        Points(['Anyone can report a post, message or profile.', 'Some words are flagged automatically. A person always decides.', 'An admin can warn, remove the text or suspend the account.', 'Admins see text that was reported or flagged, not the rest of your chats.']),
        H('Your health'),
        Points(['Deltoid teaches. It does not diagnose or treat.', 'Chest pain, fainting or sharp joint pain: stop and see a doctor.', 'Pregnant, recovering or on medicine: ask your doctor before you start.']),
      ]);
}
