import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' hide Row;
import 'package:shared_preferences/shared_preferences.dart';

import '../content/exercises.dart';
import '../content/foods.dart';
import '../logic/moderation.dart';
import '../logic/nutrition.dart';
import '../logic/training.dart';
import 'live.dart';
import 'models.dart';
import 'seed.dart';
import 'server.dart';

export 'models.dart';

/// All app state. Real accounts live on the server, with a copy here so the app opens at once and works offline.
/// The sample people and the guest live on this device only.
class Store extends ChangeNotifier {
  /// With no server there are only the samples and the guest.
  Store([Server? server]) {
    if (server != null) _link = Live(this, server);
  }

  Live? _link;
  Map<String, Profile> people = {};
  Map<String, Journal> journals = {};
  List<Link> links = [];
  List<Msg> messages = [];
  List<Booking> bookings = [];
  List<Post> posts = [];
  List<Report> reports = [];
  List<Audit> audit = [];
  String? myId;
  bool guest = false;

  /// True after opening the link from a "forgot password" email, until a new password is saved.
  bool resetting = false;

  /// What a link from an email led to, for the login page to show.
  String note = '';
  String get email => _link?.server.email ?? '';

  /// True while a real account is signed in.
  bool real = false;

  /// Totals for the admin that no single person can see, such as messages sent.
  Map<String, dynamic> counts = {};

  /// What the server says about paying: `web` and `google` are true once switched on, `mine` is what this person pays for.
  Map shop = const {};

  /// Hours other people have taken, for a trainer you want to book.
  final busy = <String, List<(DateTime, DateTime)>>{};

  /// Shows a short message on screen. The app sets this.
  void Function(String) tell = (_) {};

  /// The session being logged right now, kept if the app closes halfway.
  Map<String, List<SetEntry>> draft = {};
  String draftFor = '';

  DateTime Function() clock = DateTime.now;
  SharedPreferences? _box;
  Timer? _timer;
  int _seq = 0;
  static const _samples = 'deltoid.v1', _account = 'deltoid.account.v1';

  DateTime get now => clock();
  Profile? get me => people[myId];
  bool get signedIn => me != null;
  String get myKey => myId ?? 'guest';
  Journal get mine => journalOf(myKey);
  Journal journalOf(String id) => journals.putIfAbsent(id, Journal.new);
  String _id() => '${now.microsecondsSinceEpoch.toRadixString(36)}${(_seq++).toRadixString(36)}';

  Live get _live => _link!;
  bool get offline => real && _live.offline;

  /// Changes made here that the server does not have yet.
  bool get waiting => real && _live.waiting;

  /// [link] is the address the website was opened with. Links in our emails carry a login after the # sign.
  Future<void> open([Uri? link]) async {
    _box = await SharedPreferences.getInstance();
    await _link?.server.wake();
    if (link != null && _link != null && await _arrive(link)) return notifyListeners();
    final user = _link?.server.user;
    if (user != null && _read(_account)) {
      if (myId == user) {
        real = true;
        _live.start();
        return notifyListeners();
      }
    }
    if (user != null) {
      // Signed in, but the copy on this device is gone. Fetch it, or start at the front door.
      if (await _enterReal(fromSamples: false) == null) return;
      await _live.server.logOut();
    }
    await _box!.remove(_account); // a copy nobody is logged in to
    _openSamples();
    notifyListeners();
  }

  /// True when a new password has to be chosen before anything else.
  Future<bool> _arrive(Uri link) async {
    final Map<String, String> say;
    try {
      say = Uri.splitQueryString(link.fragment);
    } catch (_) {
      return false;
    }
    if (say.containsKey('error_code')) note = 'That link has run out or was used already. Log in, or ask for a new one.';
    // Confirming an email does not log in here: a link someone else sent could open their account.
    if (say['type'] == 'signup') note = 'Your email is confirmed. Log in to start.';
    if (say['type'] != 'recovery' || !say.containsKey('access_token')) return false;
    try {
      await _live.server.openLink(link);
    } on Refused catch (e) {
      note = e.say;
      return false;
    }
    _openSamples();
    return resetting = true;
  }

  void _openSamples() {
    if (!_read(_samples)) startOver();
  }

  bool _read(String key) {
    final raw = _box?.getString(key);
    if (raw == null) return false;
    try {
      final m = jsonDecode(raw);
      load(m);
      if (key == _account) _live.restore(m['live']);
      return true;
    } catch (e) {
      debugPrint('Saved data could not be read, keeping a copy: $e');
      unawaited(_box!.setString('$key.broken', raw));
      return false;
    }
  }

  void load(Map m) {
    people = {for (final x in m['people']) x['id']: Profile.from(x)};
    journals = {for (final e in (m['journals'] as Map).entries) e.key: Journal.from(e.value)};
    links = [for (final x in m['links']) Link.from(x)];
    messages = [for (final x in m['messages']) Msg.from(x)];
    bookings = [for (final x in m['bookings']) Booking.from(x)];
    posts = [for (final x in m['posts']) Post.from(x)];
    reports = [for (final x in m['reports']) Report.from(x)];
    audit = [for (final x in m['audit']) Audit.from(x)];
    counts = {...(m['counts'] as Map? ?? {}).cast<String, dynamic>()};
    myId = m['me'];
    guest = m['guest'];
    draftFor = m['draftFor'];
    draft = {for (final e in (m['draft'] as Map).entries) e.key: [for (final x in e.value) SetEntry.from(x)]};
  }

  Map<String, dynamic> dump() => {'people': people.values.toList(), 'journals': journals, 'counts': counts, 'links': links, 'messages': messages, 'bookings': bookings, 'posts': posts, 'reports': reports, 'audit': audit, 'me': myId, 'guest': guest, 'draft': draft, 'draftFor': draftFor};

  /// Call after any change.
  void changed() {
    notifyListeners();
    if (real) _live.changed();
    _timer?.cancel();
    if (_box != null) _timer = Timer(const Duration(milliseconds: 250), save);
  }

  /// Draws again without saving anything.
  void refresh() => notifyListeners();

  Future<void> save() async {
    try {
      await _box?.setString(real ? _account : _samples, jsonEncode({...dump(), if (real) 'live': _live.toJson()}));
    } catch (e) {
      debugPrint('This device is out of room for a copy: $e');
    }
  }

  /// The app came to the front, or a page with other people on it was opened.
  void resume() => real ? _live.resume() : null;
  void look({required bool others, required bool chat}) => real ? _live.look(others: others, chat: chat) : null;
  Future<void> reload() async => real ? await _live.pull(Live.all) : null;

  /// The app went to the back. Send what is left now.
  void pause() => real ? unawaited(_live.push()) : null;

  // ---- Accounts ----
  /// Returns what is wrong in plain words, or null when it worked.
  Future<String?> join({required String name, required String email, required String password, required bool adult, required String path}) async {
    final mail = email.trim().toLowerCase();
    if (name.trim().isEmpty) return 'Add your name.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(mail)) return 'That email does not look right.';
    if (password.length < 8) return 'Use at least 8 characters for the password.';
    if (!adult) return 'Accounts are for people aged 18 and over. You can still read the library as a guest.';
    if (_link == null) return const Offline().say;
    try {
      final next = await _live.server.signUp(name: name.trim(), email: mail, password: password, path: path);
      return next ?? await _enterReal();
    } on Refused catch (e) {
      return e.say;
    }
  }

  Future<String?> login(String email, String password) async {
    if (email.trim().isEmpty || password.isEmpty) return 'Type your email and password.';
    if (_link == null) return const Offline().say;
    try {
      await _live.server.logIn(email.trim().toLowerCase(), password);
      return await _enterReal();
    } on Refused catch (e) {
      return e.say;
    }
  }

  Future<String?> forgot(String email) async {
    final mail = email.trim().toLowerCase();
    if (!mail.contains('@')) return 'Type the email you signed up with.';
    if (_link == null) return const Offline().say;
    try {
      await _live.server.forgot(mail);
      return null;
    } on Refused catch (e) {
      return e.say;
    }
  }

  /// Saves the new password, then opens the account.
  Future<String?> newPassword(String password) async {
    if (password.length < 8) return 'Use at least 8 characters for the password.';
    try {
      await _live.server.newPassword(password);
    } on Refused catch (e) {
      return e.say;
    }
    resetting = false;
    final wrong = await _enterReal();
    if (wrong != null) {
      note = 'Your new password is saved. Log in with it.';
      await _live.server.logOut();
      notifyListeners();
    }
    return null;
  }

  /// Swaps the samples for the signed-in person's own data.
  Future<String?> _enterReal({bool fromSamples = true}) async {
    final Row data;
    final id = _live.server.user;
    try {
      data = await _live.server.load(Live.all);
    } on Refused catch (e) {
      return e.say;
    }
    if (id == null) return const Offline().say;
    if (!(data['people'] as List).any((p) => p['id'] == id)) return 'This account was never finished. Create a new one.';
    final guest = fromSamples && myId == null ? journals.remove('guest') : null;
    if (fromSamples) await save();
    _clear();
    note = '';
    real = true;
    _live.take(data, id, everyone: true);
    if (guest != null) {
      // What they read and saved before joining comes along.
      mine.read.addAll(guest.read);
      mine.saved.addAll(guest.saved);
    }
    _live.start();
    changed();
    return null;
  }

  void _clear() {
    people = {};
    journals = {};
    links = [];
    messages = [];
    bookings = [];
    posts = [];
    reports = [];
    audit = [];
    counts = {};
    shop = const {};
    busy.clear();
    draft = {};
    draftFor = '';
    myId = null;
    guest = false;
  }

  /// The server ended this login, or the person logged out.
  void loggedOut() {
    if (!real) return;
    _timer?.cancel();
    _live.stop();
    real = false;
    unawaited(_box?.remove(_account));
    _clear();
    _openSamples();
    myId = null;
    guest = false;
    changed();
  }

  void enterSample(String id) => _enter(id);
  void _enter(String id) {
    myId = id;
    guest = false;
    me!.seen = now;
    changed();
  }

  void enterGuest() {
    myId = null;
    guest = true;
    changed();
  }

  Future<void> leave() async {
    if (real) {
      await _live.push();
      final server = _live.server;
      loggedOut();
      return server.logOut();
    }
    myId = null;
    guest = false;
    changed();
  }

  /// Erases everything about this person. False when it did not work.
  Future<bool> deleteMe() async {
    final id = myId!;
    if (real) {
      final server = _live.server;
      try {
        // First, or someone would keep paying for an account that is gone.
        await server.pay({'do': 'stop', 'now': true});
      } on Refused {
        // The database refuses below if a payment is still running.
      }
      try {
        await server.dropPhotos(id);
        await server.run('delete_my_account');
      } on Refused catch (e) {
        tell(e.say);
        return false;
      }
      loggedOut();
      await server.logOut();
      return true;
    }
    people.remove(id);
    journals.remove(id);
    links.removeWhere((l) => l.client == id || l.trainer == id);
    messages.removeWhere((m) => m.from == id || m.to == id);
    bookings.removeWhere((b) => b.client == id || b.trainer == id);
    posts.removeWhere((p) => p.by == id);
    for (final p in posts) {
      p.replies.removeWhere((r) => r.by == id);
    }
    await leave();
    return true;
  }

  /// Puts the sample people back to how they started.
  void startOver() {
    if (real) return;
    _clear();
    seed(this);
    changed();
  }

  /// Premium features on, either paid for or tried out. Real accounts keep the message limit until it is paid for.
  bool get plus => signedIn && (me!.premium || mine.preview);
  void tryPlus(bool on) {
    real ? mine.preview = on : me!.premium = on;
    changed();
  }

  Future<Map> pay(Map<String, dynamic> ask) => _live.server.pay(ask);

  /// Asks what can be bought. Payments stay hidden when the server does not know them.
  Future<void> lookAtShop() async {
    if (!real) return;
    try {
      shop = await pay({'do': 'state'});
    } on Refused {
      shop = const {};
    }
    notifyListeners();
  }

  /// Fetches what a payment changed.
  Future<void> paid() async {
    await reload();
    await lookAtShop();
  }

  void readWarning() {
    mine.warning = '';
    if (real) unawaited(_live.act((x) => x.run('dismiss_warning'), const ['me'], quiet: true));
    changed();
  }

  void finishSetup() {
    final p = me!;
    p.ready = true;
    mine.weights.add((now, p.kg));
    if (mine.plan.isEmpty) mine.plan = buildPlan(days: p.days, gear: p.gear, level: p.level, focus: p.focus.isEmpty ? null : p.focus);
    changed();
  }

  void rebuildPlan() {
    final p = me!;
    mine
      ..plan = buildPlan(days: p.days, gear: p.gear, level: p.level, focus: p.focus.isEmpty ? null : p.focus)
      ..planBy = '';
    changed();
  }

  // ---- Training ----
  /// Index of the plan day for a date, or null on a rest day.
  int? planIndex(Profile p, DateTime d) {
    final plan = journalOf(p.id).plan;
    if (plan.isEmpty) return null;
    final slots = weekSlots[plan.length.clamp(1, 6)]!;
    final i = slots.indexOf(d.weekday);
    return i < 0 ? null : i;
  }

  int loadOn(Profile p, DateTime d) {
    final i = planIndex(p, d);
    final j = journalOf(p.id);
    if (j.runs.any((r) => dayKey(r.at) == dayKey(d) && (r.km >= 15 || r.kind == 'Hard'))) return 2;
    if (i == null) return j.runs.any((r) => dayKey(r.at) == dayKey(d)) ? 1 : 0;
    return j.plan[i].title.contains('Lower') || j.plan[i].title == 'Legs' ? 2 : 1;
  }

  Targets targets(Profile p, DateTime d) => targetsFor(p, loadOn(p, d), lean: journalOf(p.id).lean, check: journalOf(p.id).checkOn(d));

  void award(String task, int points) {
    if (mine.claimed.add('${dayKey(now)} $task')) mine.points += points;
  }

  bool claimedToday(String task) => mine.claimed.contains('${dayKey(now)} $task');

  /// Saves a session and returns the lifts that beat every earlier one.
  List<String> finishWorkout(String title, Map<String, List<SetEntry>> sets, String felt) {
    sets.removeWhere((_, s) => s.isEmpty);
    final beaten = [for (final e in sets.entries) if (_isBest(e.key, e.value)) e.key];
    mine.workouts.add(Workout(now, title, sets, felt));
    if (felt == 'Too hard') mine.ease = max(.85, mine.ease - .05);
    if (felt == 'Just right' || felt == 'Easy') mine.ease = 1;
    draft = {};
    draftFor = '';
    award('train', 10);
    if (felt == 'Too hard') _tellCoach('Session felt too hard: $title');
    changed();
    return beaten;
  }

  bool _isBest(String ex, List<SetEntry> s) {
    final old = mine.history(ex).expand((x) => x);
    if (old.isEmpty) return false;
    double score(SetEntry x) => x.kg > 0 ? oneRepMax(x.kg, x.reps) : x.reps.toDouble();
    return s.map(score).reduce(max) > old.map(score).reduce(max) + .01;
  }

  void _tellCoach(String text) {
    final l = coachLink;
    if (l != null) send(l.trainer, text);
  }

  void addRun(double km, int seconds, String kind, [DateTime? at]) {
    mine.runs.add(Run(at ?? now, km, seconds, kind));
    mine.runs.sort((a, b) => a.at.compareTo(b.at));
    award('train', 10);
    changed();
  }

  void addBest(String name, double value, String unit, bool low) {
    mine.bests.add(Best(name, value, unit, now, low: low));
    changed();
  }

  /// Best of every lift, run distance and anything typed in by hand, newest first.
  List<Best> bestsOf(String id) {
    final j = journalOf(id), out = <String, Best>{};
    void offer(Best b) {
      final o = out[b.name];
      if (o == null || (b.low ? b.value < o.value : b.value > o.value)) out[b.name] = b;
    }

    for (final w in j.workouts) {
      for (final e in w.sets.entries) {
        final ex = exerciseById[e.key];
        if (ex == null) continue;
        for (final s in e.value) {
          offer(s.kg > 0 ? Best(ex.name, s.kg, 'kg', w.at) : Best(ex.name, s.reps.toDouble(), ex.reps.contains('min') ? 'min' : ex.timed ? 'sec' : 'reps', w.at));
        }
      }
    }
    for (final r in j.runs) {
      for (final (name, km) in raceDistances) {
        if (r.km >= km && r.km < km * 1.12) offer(Best(name, r.seconds * km / r.km, 'time', r.at, low: true));
      }
      offer(Best('Longest run', r.km, 'km', r.at));
    }
    j.bests.forEach(offer);
    return out.values.toList()..sort((a, b) => b.at.compareTo(a.at));
  }

  // ---- Food ----
  List<Meal> _makeMeals(Profile p, DateTime d) => planDay(p, targets(p, d), seed: DateTime(d.year, d.month, d.day).difference(DateTime(2026)).inDays, load: loadOn(p, d), taste: journalOf(p.id).taste);

  /// Meals for a day. Today's are made once and kept, with any swaps.
  List<Meal> meals(Profile p, DateTime d) {
    if (dayKey(d) != dayKey(now)) return _makeMeals(p, d);
    final j = journalOf(p.id), key = [p.diet, p.mode, p.goal, p.budget, p.region, p.conditions.toList()..sort()].join('|');
    if (j.menu['d'] != dayKey(d) || j.menu['k'] != key) {
      j.menu = {
        'd': dayKey(d), 'k': key,
        'm': [for (final m in _makeMeals(p, d)) [m.slot, m.time, m.note, [for (final i in m.items) [i.food.id, i.qty]]]],
      };
    }
    return [for (final m in j.menu['m']) Meal(m[0], m[1], m[2], [for (final i in m[3]) Portion(foodById[i[0]]!, (i[1] as num).toDouble())])];
  }

  void swap(int meal, int item, Portion to) {
    mine.menu['m'][meal][3][item] = [to.food.id, to.qty];
    changed();
  }

  void uneat(Ate a) {
    mine.ate.remove(a);
    changed();
  }

  void drink(int ml) {
    mine.water[dayKey(now)] = ((mine.water[dayKey(now)] ?? 0) + ml).clamp(0, 9000);
    changed();
  }

  void eat(String food, double qty, String slot) {
    mine.ate.add(Ate(now, food, qty, slot));
    award('food', 5);
    changed();
  }

  /// One tap after a meal. It changes tomorrow's plan.
  void rateMeal(List<String> foodsEaten, String felt) {
    final j = mine;
    for (final f in foodsEaten) {
      j.taste[f] = ((j.taste[f] ?? 0) + (felt == 'Loved it' ? .5 : felt == 'Bloated' ? -.6 : felt == 'Did not like it' ? -1 : 0)).clamp(-2, 2);
    }
    for (final a in j.ateOn(now).where((a) => foodsEaten.contains(a.food))) {
      a.felt = felt;
    }
    if (felt == 'Still hungry') j.lean = min(.08, j.lean + .02);
    if (felt == 'Too full') j.lean = max(-.06, j.lean - .02);
    if (felt == 'Bloated') _tellCoach('Felt bloated after ${foodsEaten.map((f) => foodById[f]?.name ?? f).join(', ')}');
    changed();
  }

  // ---- Coaching ----
  Link? get coachLink => links.where((l) => l.client == myId && l.status == 'active').firstOrNull;
  List<Link> clientsOf(String trainer, [String status = 'active']) => links.where((l) => l.trainer == trainer && l.status == status).toList();
  Link? linkBetween(String trainer, String client) => links.where((l) => l.trainer == trainer && l.client == client && l.status != 'ended').firstOrNull;

  void askTrainer(String trainer, String kind, String note) {
    if (linkBetween(trainer, myId!) != null) return;
    final l = Link(trainer, myId!, kind, 'asked', now, note);
    links.add(l);
    if (real) unawaited(_live.act((x) => x.run('ask_trainer', {'trainer': trainer, 'kind': kind, 'note': note}), const ['me', 'talk'], undo: () => links.remove(l)));
    changed();
  }

  void answerClient(Link l, bool yes) {
    if (yes) {
      for (final o in links.where((o) => o.client == l.client && o.status == 'active')) {
        o.status = 'ended';
      }
    }
    l.status = yes ? 'active' : 'ended';
    if (real) unawaited(_live.act((x) => x.run('answer_client', {'link': int.parse(l.id), 'accept': yes}), const ['me', 'talk'], undo: () => l.status = 'asked'));
    changed();
  }

  /// Either side can stop at any moment.
  void endCoaching(Link l) {
    l.status = 'ended';
    if (real) unawaited(_live.act((x) => x.run('end_coaching', {'link': int.parse(l.id)}), const ['me', 'talk'], undo: () => l.status = 'active'));
    changed();
  }

  /// Someone the trainer already coaches in person, added by hand.
  Future<void> addClient(String name, String goal) async {
    if (real) {
      String? id;
      await _live.act((x) async => id = await x.run('add_offline_client', {'name': name, 'goal': goal}) as String, const ['me', 'talk']);
      if (id == null || !people.containsKey(id)) return;
      journalOf(id!).plan = buildPlan(days: 3, gear: 'Full gym', level: 'Beginner');
      return changed();
    }
    final id = _id();
    people[id] = Profile(id: id, name: name, goal: goal, joined: now, seen: now, ready: true);
    journals[id] = Journal(plan: buildPlan(days: 3, gear: 'Full gym', level: 'Beginner'), planBy: myId!);
    links.add(Link(myId!, id, 'offline', 'active', now));
    changed();
  }

  /// A session done together in the gym, saved by the trainer with the planned weights.
  void logFor(String client, int day) {
    final j = journalOf(client), d = j.plan[day];
    j.workouts.add(Workout(now, d.title, {
      for (final i in d.items)
        i.ex: [for (var k = 0; k < i.sets; k++) suggest(exerciseById[i.ex]!, j.history(i.ex), k, ease: j.ease).aim],
    }, 'Just right'));
    changed();
  }

  void setPlan(String client, List<PlanDay> plan) {
    journalOf(client)
      ..plan = plan
      ..planBy = myId!;
    changed();
  }

  List<Msg> chat(String a, String b) => messages.where((m) => m.from == a && m.to == b || m.from == b && m.to == a).toList();
  int unreadFrom(String other) => messages.where((m) => m.from == other && m.to == myId && !m.seen).length;
  int get unread => messages.where((m) => m.to == myId && !m.seen).length;
  List<String> get chatPartners {
    final last = <String, DateTime>{};
    for (final m in messages) {
      final o = m.from == myId ? m.to : m.to == myId ? m.from : null;
      if (o != null && people.containsKey(o) && !mine.blocked.contains(o)) last[o] = m.at;
    }
    final l = coachLink; // your trainer is always one tap away
    if (l != null && people.containsKey(l.trainer)) last.putIfAbsent(l.trainer, () => l.since);
    return last.keys.toList()..sort((a, b) => last[b]!.compareTo(last[a]!));
  }

  void markSeen(String other) {
    var any = false;
    for (final m in messages.where((m) => m.from == other && m.to == myId && !m.seen)) {
      any = m.seen = true;
    }
    if (any && real) unawaited(_live.act((x) => x.change('messages', {'sender': other, 'recipient': myId, 'seen_at': null}, {'seen_at': DateTime.now().toUtc().toIso8601String()}), const ['talk'], quiet: true));
    if (any) changed();
  }

  /// First 3 messages to a trainer are free. After that it needs Premium, unless they coach you.
  bool canMessage(String other) {
    final m = me;
    if (m == null) return false;
    if (m.role != 'athlete' || m.premium || linkBetween(other, m.id)?.status == 'active') return true;
    return messages.where((x) => x.from == myId && x.to == other).length < 3;
  }

  void send(String to, String text, {Uint8List? photo}) {
    if (real) return unawaited(_send(to, text, photo));
    final msg = Msg(_id(), myId!, to, text, now, photo: photo == null ? '' : base64Encode(photo));
    messages.add(msg);
    _autoFlag(text, 'Message', msg.id);
    changed();
  }

  Future<void> _send(String to, String text, Uint8List? photo) async {
    var path = '';
    if (photo != null) {
      final kind = photoKind(photo);
      if (kind == null) return tell('Only JPEG, PNG and WebP photos can be sent.');
      path = '$myId/$to/${newId()}.${kind.split('/').last}';
      _live.keepPhoto(path, photo);
    }
    final msg = Msg(_id(), myId!, to, text, now, photo: path)..state = 'going';
    messages.add(msg);
    await _deliver(msg, photo);
  }

  Future<void> _deliver(Msg msg, Uint8List? photo) async {
    changed();
    final ok = await _live.act((x) async {
      if (photo != null) await x.savePhoto(msg.photo, photo, photoKind(photo)!);
      await x.add('messages', {'sender': msg.from, 'recipient': msg.to, 'text': msg.text, 'photo': msg.photo});
      msg.state = '';
    }, const ['talk'], undo: () => msg.state = 'failed');
    if (!ok) changed();
  }

  /// Tries a message again that did not arrive.
  Future<void> sendAgain(Msg m) async {
    Uint8List? photo;
    if (m.photo.isNotEmpty) {
      try {
        photo = await _live.photo(m.photo);
      } catch (_) {
        return tell('That photo is no longer here. Pick it again.');
      }
    }
    final again = Msg(m.id, m.from, m.to, m.text, now, photo: photo == null ? '' : '$myId/${m.to}/${newId()}.${m.photo.split('.').last}')..state = 'going';
    if (photo != null) _live.keepPhoto(again.photo, photo);
    messages
      ..remove(m)
      ..add(again);
    await _deliver(again, photo);
  }

  void unsend(Msg m) {
    messages.remove(m);
    changed();
  }

  /// The picture in a message: kept in the message for samples, in a private store for real chats.
  Future<Uint8List> photoOf(Msg m) => real ? _live.photo(m.photo) : Future.value(base64Decode(m.photo));

  void book(String trainer, String client, DateTime at, int minutes, String kind, {String link = ''}) {
    final b = Booking(_id(), trainer, client, at, minutes, kind, myId == trainer ? 'booked' : 'asked', link);
    bookings.add(b);
    if (real) {
      unawaited(_live.act((x) => x.add('bookings', {'trainer': trainer, 'client': client, 'starts_at': at.toUtc().toIso8601String(), 'ends_at': at.add(Duration(minutes: minutes)).toUtc().toIso8601String(), 'kind': kind, 'status': b.status, 'link': link}), const ['talk'], undo: () => bookings.remove(b)));
    }
    changed();
  }

  /// Accepts or cancels a session.
  void setBooking(Booking b, String status) {
    final was = b.status;
    b.status = status;
    if (real) unawaited(_live.act((x) => x.change('bookings', {'id': int.parse(b.id)}, {'status': status}), const ['talk'], undo: () => b.status = was));
    changed();
  }

  /// Asks which hours of this trainer are taken by others.
  Future<void> findBusy(String trainer) async {
    if (!real || trainer == myId) return;
    try {
      final rows = await _live.server.run('busy_times', {'trainer': trainer, 'from_at': now.toUtc().toIso8601String(), 'to_at': now.add(const Duration(days: 40)).toUtc().toIso8601String()}) as List;
      busy[trainer] = [for (final r in rows) (DateTime.parse(r['starts_at']).toLocal(), DateTime.parse(r['ends_at']).toLocal())];
    } on Refused {
      // The server still refuses a taken hour when they book.
    }
  }

  bool slotFree(String trainer, DateTime at, int minutes) => !bookings.any((b) => b.trainer == trainer && (b.status == 'booked' || b.status == 'asked') && b.at.isBefore(at.add(Duration(minutes: minutes))) && at.isBefore(b.at.add(Duration(minutes: b.minutes)))) && !(busy[trainer] ?? const []).any((b) => b.$1.isBefore(at.add(Duration(minutes: minutes))) && at.isBefore(b.$2));

  // ---- Community ----
  List<Post> get feed => posts.where((p) => !p.hidden && !(people[p.by]?.suspended ?? true) && !mine.blocked.contains(p.by)).toList()..sort((a, b) => b.at.compareTo(a.at));

  void post(String text, bool question) {
    final p = Post(_id(), myId!, text, now, question: question);
    posts.add(p);
    real ? unawaited(_live.act((x) => x.add('posts', {'author': myId, 'text': text, 'question': question}), const ['feed'], undo: () => posts.remove(p))) : _autoFlag(text, 'Post', p.id);
    changed();
  }

  void reply(Post p, String text) {
    final r = Reply(_id(), myId!, text, now), post = int.tryParse(p.id);
    p.replies.add(r);
    real && post != null ? unawaited(_live.act((x) => x.add('replies', {'post': post, 'author': myId, 'text': text}), const ['feed'], undo: () => p.replies.remove(r))) : _autoFlag(text, 'Reply', r.id);
    changed();
  }

  void _autoFlag(String text, String where, String ref) {
    final why = flagText(text);
    if (why != null) reports.add(Report(_id(), 'auto', myId!, why, text, where, ref, now));
  }

  void report(String about, String reason, String text, String where, String ref) {
    if (real) {
      // The server looks up what was really written, so nobody can report made-up words.
      final item = {'Post', 'Reply', 'Message'}.contains(where) ? int.tryParse(ref) : null;
      return unawaited(_live.act((x) => item == null ? x.run('report_person', {'who': about, 'reason': reason}) : x.run('report_item', {'place': where, 'ref': item, 'reason': reason}), const ['admin']));
    }
    reports.add(Report(_id(), myId!, about, reason, text, where, ref, now));
    changed();
  }

  // ---- Admin ----
  bool get isAdmin => me?.role == 'admin';
  void _log(String what) => audit.add(Audit(now, me!.name, what));

  void settle(Report r, String action) {
    if (!isAdmin) return;
    final who = people[r.about];
    r.status = action;
    if (real) {
      unawaited(_live.act((x) => x.run('settle_report', {'report': int.parse(r.id), 'action': action}), const ['feed', 'admin'], undo: () => r.status = 'open'));
      return changed();
    }
    if (action == 'removed') {
      if (r.where == 'Post') posts.where((p) => p.id == r.ref).firstOrNull?.hidden = true;
      if (r.where == 'Reply') {
        for (final p in posts) {
          p.replies.removeWhere((x) => x.id == r.ref);
        }
      }
      if (r.where == 'Message') messages.removeWhere((m) => m.id == r.ref);
    }
    if (action == 'suspended') who?.suspended = true;
    if (action == 'warned' || action == 'removed') journalOf(r.about).warning = '${action == 'removed' ? 'We removed your ${r.where.toLowerCase()}' : 'A warning about your ${r.where.toLowerCase()}'}. Reason: ${r.reason.toLowerCase()}.';
    _log('${{'cleared': 'Cleared a report about', 'warned': 'Warned', 'removed': 'Removed a ${r.where.toLowerCase()} by', 'suspended': 'Suspended'}[action]} ${who?.name ?? 'a deleted account'}. Reason: ${r.reason}');
    changed();
  }

  void suspend(Profile p, bool yes) {
    if (!isAdmin || p.id == myId) return;
    p.suspended = yes;
    if (real) {
      unawaited(_live.act((x) => x.run('set_suspended', {'who': p.id, 'suspend': yes}), const ['admin'], undo: () => p.suspended = !yes));
      return changed();
    }
    _log('${yes ? 'Suspended' : 'Restored'} ${p.name}');
    changed();
  }

  void decide(Profile p, bool yes) {
    if (!isAdmin) return;
    final was = p.status;
    p.status = yes ? 'approved' : 'declined';
    if (real) {
      unawaited(_live.act((x) => x.run('decide_trainer', {'who': p.id, 'approve': yes}), const ['admin'], undo: () => p.status = was));
      return changed();
    }
    _log('${yes ? 'Approved' : 'Declined'} trainer ${p.name}');
    changed();
  }
}

/// What a photo really is, read from its first bytes.
String? photoKind(Uint8List b) => b.length < 12
    ? null
    : b[0] == 0xff && b[1] == 0xd8
        ? 'image/jpeg'
        : b[0] == 0x89 && b[1] == 0x50
            ? 'image/png'
            : b[0] == 0x52 && b[1] == 0x49 && b[8] == 0x57 && b[9] == 0x45
                ? 'image/webp'
                : null;

const raceDistances = [('1 km', 1.0), ('1.6 km', 1.6), ('5K', 5.0), ('10K', 10.0), ('Half marathon', 21.1), ('Marathon', 42.2)];

class Scope extends InheritedNotifier<Store> {
  const Scope({super.key, required Store store, required super.child}) : super(notifier: store);
}

extension StoreOf on BuildContext {
  Store get store => dependOnInheritedWidgetOfExactType<Scope>()!.notifier!;
  Store get readStore => getInheritedWidgetOfExactType<Scope>()!.notifier!;
}
