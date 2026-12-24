import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../content/exercises.dart';
import '../content/foods.dart';
import '../logic/moderation.dart';
import '../logic/nutrition.dart';
import '../logic/training.dart';
import 'models.dart';
import 'seed.dart';

export 'models.dart';

/// All app state. It lives on this device until the database is connected.
class Store extends ChangeNotifier {
  Map<String, Profile> people = {};
  Map<String, Journal> journals = {};
  Map<String, Map> logins = {};
  List<Link> links = [];
  List<Msg> messages = [];
  List<Booking> bookings = [];
  List<Post> posts = [];
  List<Report> reports = [];
  List<Audit> audit = [];
  String? myId;
  bool guest = false;

  /// The session being logged right now, kept if the app closes halfway.
  Map<String, List<SetEntry>> draft = {};
  String draftFor = '';

  DateTime Function() clock = DateTime.now;
  SharedPreferences? _box;
  Timer? _timer;
  int _seq = 0;
  static const _key = 'deltoid.v1';

  DateTime get now => clock();
  Profile? get me => people[myId];
  bool get signedIn => me != null;
  String get myKey => myId ?? 'guest';
  Journal get mine => journalOf(myKey);
  Journal journalOf(String id) => journals.putIfAbsent(id, Journal.new);
  String _id() => '${now.microsecondsSinceEpoch.toRadixString(36)}${(_seq++).toRadixString(36)}';

  Future<void> open() async {
    _box = await SharedPreferences.getInstance();
    final raw = _box!.getString(_key);
    var ok = false;
    if (raw != null) {
      try {
        load(jsonDecode(raw));
        ok = true;
      } catch (e) {
        debugPrint('Saved data could not be read, keeping a copy: $e');
        await _box!.setString('$_key.broken', raw);
      }
    }
    if (!ok) seed(this);
    notifyListeners();
  }

  void load(Map m) {
    people = {for (final x in m['people']) x['id']: Profile.from(x)};
    journals = {for (final e in (m['journals'] as Map).entries) e.key: Journal.from(e.value)};
    logins = {...(m['logins'] as Map).cast<String, Map>()};
    links = [for (final x in m['links']) Link.from(x)];
    messages = [for (final x in m['messages']) Msg.from(x)];
    bookings = [for (final x in m['bookings']) Booking.from(x)];
    posts = [for (final x in m['posts']) Post.from(x)];
    reports = [for (final x in m['reports']) Report.from(x)];
    audit = [for (final x in m['audit']) Audit.from(x)];
    myId = m['me'];
    guest = m['guest'];
    draftFor = m['draftFor'];
    draft = {for (final e in (m['draft'] as Map).entries) e.key: [for (final x in e.value) SetEntry.from(x)]};
  }

  Map<String, dynamic> dump() => {'people': people.values.toList(), 'journals': journals, 'logins': logins, 'links': links, 'messages': messages, 'bookings': bookings, 'posts': posts, 'reports': reports, 'audit': audit, 'me': myId, 'guest': guest, 'draft': draft, 'draftFor': draftFor};

  /// Call after any change.
  void changed() {
    notifyListeners();
    _timer?.cancel();
    if (_box != null) _timer = Timer(const Duration(milliseconds: 250), save);
  }

  Future<void> save() async => _box?.setString(_key, jsonEncode(dump()));

  // ---- Accounts ----
  static String _hash(String password, String salt) {
    final mac = Hmac(sha256, utf8.encode(password));
    var h = mac.convert(utf8.encode(salt)).bytes;
    for (var i = 0; i < 4000; i++) {
      h = mac.convert(h).bytes;
    }
    return base64Encode(h);
  }

  /// Returns an error in plain words, or null when it worked.
  String? join({required String name, required String email, required String password, required bool adult, required String path}) {
    final mail = email.trim().toLowerCase();
    if (name.trim().isEmpty) return 'Add your name.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(mail)) return 'That email does not look right.';
    if (password.length < 8) return 'Use at least 8 characters for the password.';
    if (!adult) return 'Accounts are for people aged 18 and over. You can still read the library as a guest.';
    if (logins.containsKey(mail)) return 'That email already has an account. Log in instead.';
    final id = _id(), salt = base64Encode(List.generate(16, (_) => Random.secure().nextInt(256)));
    people[id] = Profile(id: id, name: name.trim(), role: path == 'trainer' ? 'trainer' : 'athlete', path: path, joined: now, seen: now, status: path == 'trainer' ? 'pending' : 'none');
    logins[mail] = {'id': id, 'salt': salt, 'hash': _hash(password, salt)};
    if (journals.containsKey('guest')) {
      journals[id] = Journal(read: journals['guest']!.read, saved: journals['guest']!.saved);
      journals.remove('guest');
    }
    _enter(id);
    return null;
  }

  String? login(String email, String password) {
    final l = logins[email.trim().toLowerCase()];
    if (l == null || _hash(password, l['salt']) != l['hash']) return 'Email or password is wrong.';
    if (people[l['id']]!.suspended) return 'This account is suspended. Write to support to appeal.';
    _enter(l['id']);
    return null;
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

  void leave() {
    myId = null;
    guest = false;
    changed();
  }

  void deleteMe() {
    final id = myId!;
    people.remove(id);
    journals.remove(id);
    logins.removeWhere((_, l) => l['id'] == id);
    links.removeWhere((l) => l.client == id || l.trainer == id);
    messages.removeWhere((m) => m.from == id || m.to == id);
    bookings.removeWhere((b) => b.client == id || b.trainer == id);
    posts.removeWhere((p) => p.by == id);
    for (final p in posts) {
      p.replies.removeWhere((r) => r.by == id);
    }
    leave();
  }

  void startOver() {
    people = {};
    journals = {};
    logins = {};
    links = [];
    messages = [];
    bookings = [];
    posts = [];
    reports = [];
    audit = [];
    seed(this);
    leave();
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
    if (l != null) messages.add(Msg(_id(), myId!, l.trainer, text, now));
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
    links.add(Link(trainer, myId!, kind, 'asked', now, note));
    changed();
  }

  void answerClient(Link l, bool yes) {
    if (yes) {
      for (final o in links.where((o) => o.client == l.client && o.status == 'active')) {
        o.status = 'ended';
      }
    }
    l.status = yes ? 'active' : 'ended';
    changed();
  }

  /// Someone the trainer already coaches in person, added by hand.
  void addClient(String name, String goal) {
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
    return last.keys.toList()..sort((a, b) => last[b]!.compareTo(last[a]!));
  }

  void markSeen(String other) {
    var any = false;
    for (final m in messages.where((m) => m.from == other && m.to == myId && !m.seen)) {
      any = m.seen = true;
    }
    if (any) changed();
  }

  /// First 3 messages to a trainer are free. After that it needs Premium, unless they coach you.
  bool canMessage(String other) {
    final m = me;
    if (m == null) return false;
    if (m.role != 'athlete' || m.premium || linkBetween(other, m.id)?.status == 'active') return true;
    return messages.where((x) => x.from == myId && x.to == other).length < 3;
  }

  void send(String to, String text, {String photo = ''}) {
    final msg = Msg(_id(), myId!, to, text, now, photo: photo);
    messages.add(msg);
    _autoFlag(text, 'Message', msg.id);
    changed();
  }

  void book(String trainer, String client, DateTime at, int minutes, String kind, {String link = ''}) {
    bookings.add(Booking(_id(), trainer, client, at, minutes, kind, myId == trainer ? 'booked' : 'asked', link));
    changed();
  }

  bool slotFree(String trainer, DateTime at, int minutes) => !bookings.any((b) => b.trainer == trainer && (b.status == 'booked' || b.status == 'asked') && b.at.isBefore(at.add(Duration(minutes: minutes))) && at.isBefore(b.at.add(Duration(minutes: b.minutes))));

  // ---- Community ----
  List<Post> get feed => posts.where((p) => !p.hidden && !(people[p.by]?.suspended ?? true) && !mine.blocked.contains(p.by)).toList()..sort((a, b) => b.at.compareTo(a.at));

  void post(String text, bool question) {
    final p = Post(_id(), myId!, text, now, question: question);
    posts.add(p);
    _autoFlag(text, 'Post', p.id);
    changed();
  }

  void reply(Post p, String text) {
    p.replies.add(Reply(myId!, text, now));
    _autoFlag(text, 'Reply', p.id);
    changed();
  }

  void _autoFlag(String text, String where, String ref) {
    final why = flagText(text);
    if (why != null) reports.add(Report(_id(), 'auto', myId!, why, text, where, ref, now));
  }

  void report(String about, String reason, String text, String where, String ref) {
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
    if (action == 'removed') {
      if (r.where == 'Post') posts.where((p) => p.id == r.ref).firstOrNull?.hidden = true;
      if (r.where == 'Reply') posts.where((p) => p.id == r.ref).firstOrNull?.replies.removeWhere((x) => x.by == r.about && x.text == r.text);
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
    _log('${yes ? 'Suspended' : 'Restored'} ${p.name}');
    changed();
  }

  void decide(Profile p, bool yes) {
    if (!isAdmin) return;
    p.status = yes ? 'approved' : 'declined';
    _log('${yes ? 'Approved' : 'Declined'} trainer ${p.name}');
    changed();
  }
}

const raceDistances = [('1 km', 1.0), ('1.6 km', 1.6), ('5K', 5.0), ('10K', 10.0), ('Half marathon', 21.1), ('Marathon', 42.2)];

class Scope extends InheritedNotifier<Store> {
  const Scope({super.key, required Store store, required super.child}) : super(notifier: store);
}

extension StoreOf on BuildContext {
  Store get store => dependOnInheritedWidgetOfExactType<Scope>()!.notifier!;
  Store get readStore => getInheritedWidgetOfExactType<Scope>()!.notifier!;
}
