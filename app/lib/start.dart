import 'dart:async';

import 'content/muscles.dart';
import 'content/sports.dart';
import 'store/store.dart';
import 'ui/body.dart';
import 'ui/kit.dart';
import 'ui/wordmark.dart';

const paths = [('learn', 'I want to learn', 'Muscles, exercises, running, food'), ('coach', 'I want a trainer', 'Chat, plans and live sessions'), ('trainer', 'I am a trainer', 'Clients, schedule, progress')];

/// The front door. A body you can touch, and three ways in.
class Welcome extends StatefulWidget {
  const Welcome({super.key});
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  static const _tour = [('mf', 'delt_side'), ('mf', 'quad_rf'), ('mb', 'lats'), ('mb', 'glute_max'), ('mf', 'biceps_long')];
  int i = 0;
  Timer? _t;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _t ??= calm(context) ? null : Timer.periodic(const Duration(milliseconds: 2600), (t) {
      if (!mounted) return;
      setState(() => i++);
      if (i == _tour.length - 1) t.cancel();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _guest(String to) {
    context.readStore.enterGuest();
    context.go(to);
  }

  @override
  Widget build(BuildContext context) {
    final (view, head) = _tour[i];
    final wide = isWide(context), h = headById[head]!, screen = MediaQuery.of(context);
    // Leaves room for the three choices and both buttons on one screen.
    final tall = (screen.size.height - screen.padding.vertical - 505).clamp(170.0, 360.0);
    final body = Column(mainAxisSize: MainAxisSize.min, children: [
      BodyMap(view: view, main: {head}, height: wide ? 620 : tall, onTap: (r) => _guest('/learn/muscle/${muscleOfHead[r]!.id}?head=$r')),
      const SizedBox(height: 10),
      InkWell(
        borderRadius: dee(20), onTap: () => _guest('/learn/muscle/${muscleOfHead[head]!.id}?head=$head'),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: Row(mainAxisSize: MainAxisSize.min, children: [const Delta(), const SizedBox(width: 8), Text(h.name.contains('head') ? '${muscleOfHead[head]!.name}, ${h.name.toLowerCase()}' : h.name, style: T.bold), const SizedBox(width: 8), Text('Touch any muscle', style: T.small)])),
      ),
    ]);
    final words = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Semantics(header: true, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Know your body.\nBeat last time.', style: T.hero.copyWith(fontSize: wide ? 58 : 35)))),
      SizedBox(height: wide ? 34 : 18),
      for (final (id, name, line) in paths) Row1(name, line: line, onTap: () => context.push('/join?as=$id')),
      const SizedBox(height: 20),
      Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [Go('Look around as a guest', () => _guest('/learn')), TextButton(onPressed: () => context.push('/login'), child: const Padding(padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4), child: Text('Log in')))]),
    ]);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: ListView(padding: EdgeInsets.symmetric(horizontal: wide ? 48 : 22, vertical: wide ? 36 : 18), children: [
              const Align(alignment: Alignment.centerLeft, child: Wordmark(height: 21)),
              SizedBox(height: wide ? 26 : 16),
              if (wide) Row(children: [Expanded(flex: 6, child: words), const SizedBox(width: 40), Expanded(flex: 5, child: body)]) else ...[body, const SizedBox(height: 20), words],
            ]),
          ),
        ),
      ),
    );
  }
}

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final mail = TextEditingController(), pass = TextEditingController();
  String? wrong;
  bool busy = false;
  Future<void> _go() async {
    if (busy) return;
    setState(() => busy = true);
    final e = await context.readStore.login(mail.text, pass.text);
    if (mounted) {
      setState(() {
        wrong = e;
        busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Screen(back: true, title: 'Log in', wide: 460, children: [
        if (context.store.note.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 18), child: Panel(child: Text(context.store.note, style: T.bold))),
        AutofillGroup(child: Column(children: [
          TextField(controller: mail, decoration: const InputDecoration(labelText: 'Email'), keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email], textInputAction: TextInputAction.next),
          const SizedBox(height: 14),
          TextField(controller: pass, decoration: InputDecoration(labelText: 'Password', errorText: wrong, errorMaxLines: 3), obscureText: true, autofillHints: const [AutofillHints.password], onSubmitted: (_) => _go()),
        ])),
        const SizedBox(height: 18),
        Go(busy ? 'Logging in' : 'Log in', busy ? null : _go, full: true),
        const SizedBox(height: 6),
        Wrap(children: [
          TextButton(onPressed: () => context.push('/forgot'), child: const Text('Forgot password?')),
          TextButton(onPressed: () => context.push('/join'), child: const Text('Create an account')),
        ]),
        const H('Try a sample account', top: 26),
        Text('Made-up people, ready to explore. No password.', style: T.small),
        const SizedBox(height: 6),
        for (final (id, name, line) in const [('aarav', 'Aarav, an athlete', 'Two months of training, a 10K coming up'), ('meera', 'Meera, a trainer', '13 clients, 3 in person and 10 online')])
          Row1(name, line: line, lead: Face(name), onTap: () {
            context.readStore.enterSample(id);
            context.go('/');
          }),
      ]);
}

/// Asks for a link by email. The link opens the website, on a phone too.
class Forgot extends StatefulWidget {
  const Forgot({super.key});
  @override
  State<Forgot> createState() => _ForgotState();
}

class _ForgotState extends State<Forgot> {
  final mail = TextEditingController();
  String? wrong;
  bool busy = false, sent = false;

  Future<void> _go() async {
    if (busy) return;
    setState(() => busy = true);
    final e = await context.readStore.forgot(mail.text);
    if (mounted) {
      setState(() {
        wrong = e;
        busy = false;
        sent = e == null;
      });
    }
  }

  @override
  Widget build(BuildContext context) => sent
      ? Screen(back: true, title: 'Check your email', wide: 460, children: [
          Text('If ${mail.text.trim()} has an account, a link is on its way.', style: T.body), const SizedBox(height: 18),
          const Points(['Open the link. It works once, for an hour.', 'Choose a new password on the page that opens.', 'Come back here and log in.', 'Nothing after a few minutes? Look in spam.']), const SizedBox(height: 18),
          Go('Back to log in', () => context.go('/login'), full: true),
        ])
      : Screen(back: true, title: 'Forgot password', line: 'We will email you a link to choose a new one.', wide: 460, children: [
          TextField(controller: mail, decoration: InputDecoration(labelText: 'Email', errorText: wrong, errorMaxLines: 3), keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email], onSubmitted: (_) => _go()),
          const SizedBox(height: 18),
          Go(busy ? 'Sending' : 'Email me a link', busy ? null : _go, full: true),
        ]);
}

/// Opened from the link in that email.
class NewPassword extends StatefulWidget {
  const NewPassword({super.key});
  @override
  State<NewPassword> createState() => _NewPasswordState();
}

class _NewPasswordState extends State<NewPassword> {
  final pass = TextEditingController();
  String? wrong;
  bool busy = false;

  Future<void> _go() async {
    if (busy) return;
    setState(() => busy = true);
    final e = await context.readStore.newPassword(pass.text);
    if (mounted) {
      setState(() {
        wrong = e;
        busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Screen(title: 'New password', line: 'For ${context.store.email}', wide: 460, children: [
        TextField(controller: pass, decoration: InputDecoration(labelText: 'New password, 8 characters or more', errorText: wrong, errorMaxLines: 3), obscureText: true, autofillHints: const [AutofillHints.newPassword], onSubmitted: (_) => _go()),
        const SizedBox(height: 18),
        Go(busy ? 'Saving' : 'Save password', busy ? null : _go, full: true),
        const SizedBox(height: 10),
        Text('This logs you out on your other devices.', style: T.small),
      ]);
}

class Join extends StatefulWidget {
  final String? path;
  const Join({super.key, this.path});
  @override
  State<Join> createState() => _JoinState();
}

class _JoinState extends State<Join> {
  late String? path = widget.path;
  final name = TextEditingController(), mail = TextEditingController(), pass = TextEditingController();
  bool adult = false, busy = false;
  String? wrong;

  Future<void> _go() async {
    if (busy) return;
    if (path == null) return setState(() => wrong = 'Choose what brings you here.');
    setState(() => busy = true);
    final e = await context.readStore.join(name: name.text, email: mail.text, password: pass.text, adult: adult, path: path!);
    if (mounted) {
      setState(() {
        wrong = e;
        busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Screen(back: true, title: 'Join Deltoid', line: 'Free. The whole library stays open without an account too.', wide: 520, children: [
        Pick([for (final (id, n, _) in paths) (id, n)], on: (v) => v == path, tap: (v) => setState(() => path = v)),
        const SizedBox(height: 20),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Name'), textCapitalization: TextCapitalization.words, autofillHints: const [AutofillHints.name], textInputAction: TextInputAction.next),
        const SizedBox(height: 14),
        TextField(controller: mail, decoration: const InputDecoration(labelText: 'Email'), keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email], textInputAction: TextInputAction.next),
        const SizedBox(height: 14),
        TextField(controller: pass, decoration: const InputDecoration(labelText: 'Password, 8 characters or more'), obscureText: true, autofillHints: const [AutofillHints.newPassword]),
        const SizedBox(height: 8),
        CheckboxListTile(value: adult, onChanged: (v) => setState(() => adult = v!), title: Text('I am 18 or older', style: T.body), controlAffinity: ListTileControlAffinity.leading, contentPadding: EdgeInsets.zero),
        Text('Under 18? You can read everything in Learn as a guest.', style: T.small),
        const SizedBox(height: 10),
        Text('Your account saves what you enter, health details too. Only a trainer you choose sees your logs. Creating one means you agree to the terms and the privacy policy.', style: T.small),
        if (wrong != null) Padding(padding: const EdgeInsets.only(top: 14), child: Semantics(liveRegion: true, child: Panel(color: C.sky, child: Text(wrong!, style: T.bold)))),
        const SizedBox(height: 18),
        Go(busy ? 'Creating your account' : 'Create account', busy ? null : _go, full: true),
        const SizedBox(height: 6),
        Wrap(children: [
          TextButton(onPressed: () => openPage(context, '/terms'), child: const Text('Terms of use')),
          TextButton(onPressed: () => openPage(context, '/privacy'), child: const Text('Privacy policy')),
          TextButton(onPressed: () => context.push('/rules'), child: const Text('Community rules')),
          TextButton(onPressed: () => context.push('/login'), child: const Text('I have an account')),
        ]),
      ]);
}

/// One question per screen. Only what changes the plan.
class Setup extends StatefulWidget {
  const Setup({super.key});
  @override
  State<Setup> createState() => _SetupState();
}

const goals = ['Get fitter', 'Build muscle', 'Lose fat', 'Perform better', 'Recover'];
const levels = ['Beginner', 'Intermediate', 'Professional'];
const conditions = ['Diabetes', 'High blood pressure', 'Obesity', 'Muscle strain', 'Low iron', 'Low vitamin B12', 'Low vitamin D', 'Pregnancy'];
const diets = ['Vegetarian', 'Eggetarian', 'Everything', 'Vegan', 'Jain'];
const regions = ['North', 'South', 'East', 'West'];
const skillsList = ['Strength', 'Fat loss', 'Muscle gain', 'Running', 'Mobility', 'Nutrition', "Women's training", 'Return from injury', 'Yoga', 'Combat sports'];

class _SetupState extends State<Setup> {
  int step = 0;
  final bio = TextEditingController(), proof = TextEditingController(), city = TextEditingController(), price = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final s = context.store, p = s.me!;
    void set(VoidCallback f) => setState(f);
    final trainer = p.isTrainer;
    final about = ('A little about you', 'Used for calories, heart rate and starting weights.', <Widget>[
      Pick.words(const ['Male', 'Female'], p.sex, (v) => set(() => p.sex = v)),
      Dial('Age', p.age.toDouble(), 18, 85, (v) => set(() => p.age = v.round()), unit: 'years'),
      Dial('Height', p.cm, 130, 215, (v) => set(() => p.cm = v), unit: 'cm'),
      Dial('Weight', p.kg, 35, 180, (v) => set(() => p.kg = v), unit: 'kg'),
    ]);
    final steps = <(String, String, List<Widget>)>[
      if (trainer) ('Your trainer page', 'An admin checks this before athletes can find you.', [
        TextField(controller: bio, maxLength: 120, decoration: const InputDecoration(labelText: 'What you help people do, in one line')),
        const SizedBox(height: 6),
        TextField(controller: proof, decoration: const InputDecoration(labelText: 'Certificate or degree')),
        const SizedBox(height: 14),
        Row(children: [Expanded(child: TextField(controller: city, decoration: const InputDecoration(labelText: 'City'))), const SizedBox(width: 12), Expanded(child: TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '₹ a month')))]),
        const H('What you teach', top: 24),
        Pick([for (final k in skillsList) (k, k)], on: p.skills.contains, tap: (k) => set(() => p.skills = p.skills.contains(k) ? ([...p.skills]..remove(k)) : [...p.skills, k])),
        const H('How you coach', top: 24),
        Pick(const [('on', 'Online'), ('off', 'In person')], on: (v) => v == 'on' ? p.online : p.offline, tap: (v) => set(() => v == 'on' ? p.online = !p.online : p.offline = !p.offline)),
      ]),
      about,
      if (p.path != 'learn') ...[
        ('What are you after?', 'You can change this any time.', [
          Pick.words(goals, p.goal, (v) => set(() => p.goal = v)),
          const H('Your level', top: 28),
          Pick.words(levels, p.level, (v) => set(() => p.level = v)),
          const H('Main sport', top: 28),
          SportField(p.sport, (v) => set(() => p.sport = v)),
        ]),
        ('Your training week', 'Three good days beat six rushed ones.', [
          Dial('Days a week', p.days.toDouble(), 1, 6, (v) => set(() => p.days = v.round())),
          const H('What you have', top: 24),
          Pick(const [('Full gym', 'Full gym'), ('Dumbbells', 'Dumbbells'), ('None', 'Just my body')], on: (v) => v == p.gear, tap: (v) => set(() => p.gear = v)),
          const H('Weak point to bring up', top: 24),
          Pick([('', 'Nothing special'), for (final h in ['biceps_long', 'triceps_long', 'delt_side', 'chest_upper', 'lats', 'glute_max', 'quad_rf', 'calf_med']) (h, headById[h]!.name)], on: (v) => v == p.focus, tap: (v) => set(() => p.focus = v)),
        ]),
        ('Your food', 'Plans use Indian food from your region.', [
          Pick.words(diets, p.diet, (v) => set(() => p.diet = v)),
          const H('Region', top: 24),
          Pick.words(regions, p.region, (v) => set(() => p.region = v)),
          const H('Budget', top: 24),
          Pick(const [(1, 'Tight'), (2, 'Medium'), (3, 'Easy')], on: (v) => v == p.budget, tap: (v) => set(() => p.budget = v)),
          const H('Anything we should know? Optional', top: 24),
          Pick([for (final c in conditions) (c, c)], on: p.has, tap: (c) => set(() => p.has(c) ? p.conditions.remove(c) : p.conditions.add(c))),
          if (p.conditions.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text('We adjust food ideas for this. It does not replace your doctor.', style: T.small)),
        ]),
      ],
    ];
    final (title, line, body) = steps[step];
    final last = step == steps.length - 1;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) => set(() => step = step > 0 ? step - 1 : 0),
      child: Screen(
        title: title, line: line, wide: 560,
        head: Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 26), child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: Bar((step + 1) / steps.length)))),
        foot: Row(children: [
          if (step > 0) TextButton(onPressed: () => set(() => step--), child: const Text('Back')),
          const Spacer(),
          Go(last ? 'Finish' : 'Next', () {
            if (trainer && step == 0) {
              if (bio.text.trim().isEmpty || proof.text.trim().isEmpty) return say(context, 'Add your one line and your certificate.');
              p.bio = bio.text.trim();
              p.proof = proof.text.trim();
              p.city = city.text.trim();
              p.price = int.tryParse(price.text) ?? 0;
            }
            last ? s.finishSetup() : set(() => step++);
          }),
        ]),
        children: body,
      ),
    );
  }
}

/// A big number with a slider and fine buttons.
class Dial extends StatelessWidget {
  final String name, unit;
  final double value, low, high, step;
  final ValueChanged<double> onChanged;
  const Dial(this.name, this.value, this.low, this.high, this.onChanged, {super.key, this.unit = '', this.step = 1});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(name, style: T.h3)),
            Text(value == value.roundToDouble() ? '${value.round()}' : value.toStringAsFixed(1), style: T.num(26)),
            if (unit.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 5), child: Text(unit, style: T.small)),
          ]),
          Row(children: [
            IconButton(tooltip: 'Less', onPressed: value <= low ? null : () => onChanged((value - step).clamp(low, high)), icon: const Icon(Icons.remove_rounded)),
            Expanded(child: Slider(value: value.clamp(low, high), min: low, max: high, divisions: ((high - low) / step).round(), semanticFormatterCallback: (v) => '$name ${v.toStringAsFixed(step < 1 ? 1 : 0)} $unit', onChanged: onChanged)),
            IconButton(tooltip: 'More', onPressed: value >= high ? null : () => onChanged((value + step).clamp(low, high)), icon: const Icon(Icons.add_rounded)),
          ]),
        ]),
      );
}

class SportField extends StatelessWidget {
  final String now;
  final ValueChanged<String> tap;
  const SportField(this.now, this.tap, {super.key});
  @override
  Widget build(BuildContext context) => Panel(
        onTap: () async {
          final v = await sheet<String>(context, 'Choose a sport', (c) => _SportList(now));
          if (v != null) tap(v);
        },
        pad: const EdgeInsets.fromLTRB(16, 14, 20, 14), round: 28,
        child: Row(children: [Expanded(child: Text(now, style: T.bold)), Text('Change', style: T.small)]),
      );
}

class _SportList extends StatefulWidget {
  final String now;
  const _SportList(this.now);
  @override
  State<_SportList> createState() => _SportListState();
}

class _SportListState extends State<_SportList> {
  String q = '';
  @override
  Widget build(BuildContext context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .6,
        child: Column(children: [
          TextField(decoration: InputDecoration(hintText: 'Search ${sports.length} sports', prefixIcon: const Icon(Icons.search_rounded)), onChanged: (v) => setState(() => q = v.toLowerCase())),
          Expanded(child: ListView(children: [for (final s in sports.where((s) => s.name.toLowerCase().contains(q))) Row1(s.name, line: s.plan.name, end: s.name == widget.now ? const Icon(Icons.check_rounded) : const SizedBox.shrink(), onTap: () => Navigator.pop(context, s.name))])),
        ]),
      );
}

class Stopped extends StatelessWidget {
  const Stopped({super.key});
  @override
  Widget build(BuildContext context) => Screen(title: 'This account is paused', line: 'An admin suspended it for breaking the community rules.', children: [Go('Read the library as a guest', () => context.readStore.enterGuest()), TextButton(onPressed: () => context.readStore.leave(), child: const Text('Log out'))]);
}
