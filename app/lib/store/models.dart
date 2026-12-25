import 'dart:math';

import '../logic/training.dart';

String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime _d(Object? v) => DateTime.fromMillisecondsSinceEpoch(v as int);
int _m(DateTime d) => d.millisecondsSinceEpoch;
double _n(Object? v, [double or = 0]) => v == null ? or : (v as num).toDouble();

final _dice = Random.secure();

/// An id made on this device, so the same entry sent twice is still saved once.
String newId() {
  final b = [for (var i = 0; i < 16; i++) _dice.nextInt(256)];
  b[6] = b[6] & 15 | 64;
  b[8] = b[8] & 63 | 128;
  final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// Everyone in the app: athletes, learners, trainers and admins.
class Profile {
  String id, name, role, path, level, sport, sex, goal, diet, region, mode, gear, focus, city, bio;
  int age, budget, days, minutes;
  double cm, kg;
  Set<String> conditions;
  DateTime joined, seen;
  bool ready, premium, suspended, sample;

  // Trainers only
  List<String> skills;
  String proof, status; // status: none, pending, approved, declined
  int price, years, clients; // clients: how many people they coach, as the server counts it
  bool online, offline;

  Profile({required this.id, required this.name, this.role = 'athlete', this.path = 'coach', this.level = 'Beginner', this.sport = 'General gym training', this.sex = 'Male', this.goal = 'Get fitter',
      this.diet = 'Vegetarian', this.region = 'North', this.mode = 'None', this.gear = 'Full gym', this.focus = '', this.city = '', this.bio = '', this.age = 25, this.budget = 2, this.days = 3, this.minutes = 60,
      this.cm = 170, this.kg = 68, Set<String>? conditions, DateTime? joined, DateTime? seen, this.ready = false, this.premium = false, this.suspended = false, this.sample = false,
      this.skills = const [], this.proof = '', this.status = 'none', this.price = 0, this.years = 0, this.clients = 0, this.online = true, this.offline = false})
      : conditions = conditions ?? {}, joined = joined ?? DateTime.now(), seen = seen ?? DateTime.now();

  bool has(String c) => conditions.contains(c);
  String get regionCode => region[0];
  String get first => name.split(' ').first;
  bool get isTrainer => role == 'trainer';
  bool get listed => isTrainer && status == 'approved' && !suspended;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'role': role, 'path': path, 'level': level, 'sport': sport, 'sex': sex, 'goal': goal, 'diet': diet, 'region': region, 'mode': mode, 'gear': gear, 'focus': focus,
        'city': city, 'bio': bio, 'age': age, 'budget': budget, 'days': days, 'minutes': minutes, 'cm': cm, 'kg': kg, 'cond': conditions.toList(), 'joined': _m(joined), 'seen': _m(seen), 'ready': ready, 'premium': premium,
        'suspended': suspended, 'sample': sample, 'skills': skills, 'proof': proof, 'status': status, 'price': price, 'years': years, 'clients': clients, 'online': online, 'offline': offline};
  factory Profile.from(Map m) => Profile(id: m['id'], name: m['name'], role: m['role'], path: m['path'], level: m['level'], sport: m['sport'], sex: m['sex'], goal: m['goal'], diet: m['diet'], region: m['region'], mode: m['mode'],
      gear: m['gear'], focus: m['focus'], city: m['city'], bio: m['bio'], age: m['age'], budget: m['budget'], days: m['days'], minutes: m['minutes'], cm: _n(m['cm']), kg: _n(m['kg']), conditions: {...(m['cond'] as List).cast<String>()},
      joined: _d(m['joined']), seen: _d(m['seen']), ready: m['ready'], premium: m['premium'], suspended: m['suspended'], sample: m['sample'], skills: (m['skills'] as List).cast<String>(), proof: m['proof'], status: m['status'],
      price: m['price'], years: m['years'], clients: m['clients'] ?? 0, online: m['online'], offline: m['offline']);
}

class Workout {
  final DateTime at;
  final String title;
  final Map<String, List<SetEntry>> sets;
  String felt;
  late String id = newId();
  Workout(this.at, this.title, this.sets, [this.felt = '']);
  double get volume => sets.values.expand((s) => s).fold(0, (t, s) => t + s.kg * s.reps);
  int get count => sets.values.fold(0, (t, s) => t + s.length);
  Map<String, dynamic> toJson() => {'i': id, 'a': _m(at), 't': title, 'f': felt, 's': {for (final e in sets.entries) e.key: [for (final s in e.value) s.toJson()]}};
  factory Workout.from(Map m) => Workout(_d(m['a']), m['t'], {for (final e in (m['s'] as Map).entries) e.key: [for (final s in e.value) SetEntry.from(s)]}, m['f'])..id = m['i'] ?? newId();
}

class Run {
  final DateTime at;
  final double km;
  final int seconds;
  final String kind;
  late String id = newId();
  Run(this.at, this.km, this.seconds, this.kind);
  Map<String, dynamic> toJson() => {'i': id, 'a': _m(at), 'k': km, 's': seconds, 't': kind};
  factory Run.from(Map m) => Run(_d(m['a']), _n(m['k']), m['s'], m['t'])..id = m['i'] ?? newId();
}

class Ate {
  final DateTime at;
  final String food, slot;
  final double qty;
  String felt;
  late String id = newId();
  Ate(this.at, this.food, this.qty, this.slot, [this.felt = '']);
  Map<String, dynamic> toJson() => {'i': id, 'a': _m(at), 'f': food, 'q': qty, 's': slot, 'r': felt};
  factory Ate.from(Map m) => Ate(_d(m['a']), m['f'], _n(m['q']), m['s'], m['r'])..id = m['i'] ?? newId();
}

class CheckIn {
  final DateTime at;
  final double sleep;
  final int sore, energy, steps, pulse;
  const CheckIn(this.at, this.sleep, this.sore, this.energy, this.steps, this.pulse);

  /// 0 to 100. Sleep counts most, then energy, then soreness.
  int get ready => ((sleep / 8).clamp(0, 1) * 45 + (energy - 1) / 4 * 30 + (5 - sore) / 4 * 25).round();
  String get word => ready >= 75 ? 'Ready to push' : ready >= 50 ? 'Train as planned' : 'Go easy today';
  Map<String, dynamic> toJson() => {'a': _m(at), 'l': sleep, 'o': sore, 'e': energy, 's': steps, 'p': pulse};
  factory CheckIn.from(Map m) => CheckIn(_d(m['a']), _n(m['l']), m['o'], m['e'], m['s'], m['p']);
}

class Best {
  final String name, unit;
  final double value;
  final DateTime at;
  final bool low; // lower is better, such as a time
  late String id = newId();
  Best(this.name, this.value, this.unit, this.at, {this.low = false});
  Map<String, dynamic> toJson() => {'i': id, 'n': name, 'v': value, 'u': unit, 'a': _m(at), 'l': low};
  factory Best.from(Map m) => Best(m['n'], _n(m['v']), m['u'], _d(m['a']), low: m['l'])..id = m['i'] ?? newId();
}

class Goal {
  final String event, target;
  final DateTime start, date;
  final Set<String> done;
  Goal(this.event, this.start, this.date, this.target, [Set<String>? done]) : done = done ?? {};
  Map<String, dynamic> toJson() => {'e': event, 's': _m(start), 'd': _m(date), 't': target, 'x': done.toList()};
  factory Goal.from(Map m) => Goal(m['e'], _d(m['s']), _d(m['d']), m['t'], {...(m['x'] as List).cast<String>()});
}

class Alarm {
  bool on;
  int hour, minute, reps;
  String move, lastDay;
  Set<int> days;
  Alarm({this.on = false, this.hour = 6, this.minute = 0, this.reps = 10, this.move = 'pushup', this.lastDay = '', Set<int>? days}) : days = days ?? {1, 2, 3, 4, 5};
  Map<String, dynamic> toJson() => {'on': on, 'h': hour, 'm': minute, 'r': reps, 'v': move, 'l': lastDay, 'd': days.toList()};
  factory Alarm.from(Map m) => Alarm(on: m['on'], hour: m['h'], minute: m['m'], reps: m['r'], move: m['v'], lastDay: m['l'], days: {...(m['d'] as List).cast<int>()});

  DateTime? next(DateTime now) {
    if (!on || days.isEmpty) return null;
    for (var i = 0; i < 8; i++) {
      final d = DateTime(now.year, now.month, now.day + i, hour, minute);
      if (days.contains(d.weekday) && d.isAfter(now)) return d;
    }
    return null;
  }

  /// Rings for up to 30 minutes after the set time, once a day.
  bool due(DateTime now) {
    if (!on || !days.contains(now.weekday) || lastDay == dayKey(now)) return false;
    final t = DateTime(now.year, now.month, now.day, hour, minute);
    return !now.isBefore(t) && now.difference(t).inMinutes < 30;
  }
}

/// Everything one person records. Their trainer can read it while they are linked.
class Journal {
  final List<Workout> workouts;
  final List<Run> runs;
  final List<Ate> ate;
  final List<CheckIn> checks;
  final List<(DateTime, double)> weights;
  final List<Best> bests;
  final Map<String, double> taste;
  final Map<String, int> water, feedSeconds;

  /// Today's food plan, kept as made so a rating or swap never reshuffles the day.
  /// {'d': day, 'k': settings, 'm': [[slot, time, note, [[food, portions]]]]}
  Map menu;
  final Set<String> read, saved, follows, blocked, claimed;
  List<PlanDay> plan;
  String planBy, coachNote, warning;
  double lean, ease;
  int points, feedLimit;
  bool preview; // trying Premium without paying
  Goal? goal;
  Alarm alarm;

  Journal({List<Workout>? workouts, List<Run>? runs, List<Ate>? ate, List<CheckIn>? checks, List<(DateTime, double)>? weights, List<Best>? bests, Map<String, double>? taste, Map<String, int>? water, Map<String, int>? feedSeconds, Map? menu,
      Set<String>? read, Set<String>? saved, Set<String>? follows, Set<String>? blocked, Set<String>? claimed, List<PlanDay>? plan, this.planBy = '', this.coachNote = '', this.warning = '', this.lean = 0, this.ease = 1, this.points = 0, this.feedLimit = 0, this.preview = false, this.goal, Alarm? alarm})
      : workouts = workouts ?? [], runs = runs ?? [], ate = ate ?? [], checks = checks ?? [], weights = weights ?? [], bests = bests ?? [], taste = taste ?? {}, water = water ?? {}, feedSeconds = feedSeconds ?? {}, menu = menu ?? {},
        read = read ?? {}, saved = saved ?? {}, follows = follows ?? {}, blocked = blocked ?? {}, claimed = claimed ?? {}, plan = plan ?? [], alarm = alarm ?? Alarm();

  List<List<SetEntry>> history(String ex) => [for (final w in workouts) if (w.sets[ex]?.isNotEmpty ?? false) w.sets[ex]!];
  CheckIn? checkOn(DateTime d) => checks.where((c) => dayKey(c.at) == dayKey(d)).lastOrNull;
  List<Ate> ateOn(DateTime d) => ate.where((a) => dayKey(a.at) == dayKey(d)).toList();
  DateTime? get lastActive => [if (workouts.isNotEmpty) workouts.last.at, if (runs.isNotEmpty) runs.last.at, if (checks.isNotEmpty) checks.last.at].fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);

  /// Days in a row with something logged, counting back from today or yesterday.
  int streak(DateTime now) {
    final days = {...workouts.map((w) => dayKey(w.at)), ...runs.map((r) => dayKey(r.at)), ...checks.map((c) => dayKey(c.at)), ...ate.map((a) => dayKey(a.at))};
    var n = 0, d = DateTime(now.year, now.month, now.day);
    if (!days.contains(dayKey(d))) d = DateTime(d.year, d.month, d.day - 1);
    while (days.contains(dayKey(d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  Map<String, dynamic> toJson() => {'w': workouts, 'r': runs, 'e': ate, 'c': checks, 'k': [for (final w in weights) [_m(w.$1), w.$2]], 'b': bests, 'ta': taste, 'wa': water, 'fs': feedSeconds, 'mn': menu, 'rd': read.toList(), 'sv': saved.toList(), 'fo': follows.toList(),
        'bl': blocked.toList(), 'cl': claimed.toList(), 'p': plan, 'pb': planBy, 'cn': coachNote, 'wn': warning, 'l': lean, 'ea': ease, 'pt': points, 'fl': feedLimit, 'pv': preview, 'g': goal, 'al': alarm};
  factory Journal.from(Map m) => Journal(workouts: [for (final x in m['w']) Workout.from(x)], runs: [for (final x in m['r']) Run.from(x)], ate: [for (final x in m['e']) Ate.from(x)], checks: [for (final x in m['c']) CheckIn.from(x)],
      weights: [for (final x in m['k']) (_d(x[0]), _n(x[1]))], bests: [for (final x in m['b']) Best.from(x)], taste: {for (final e in (m['ta'] as Map).entries) e.key: _n(e.value)}, water: {...(m['wa'] as Map).cast<String, int>()},
      feedSeconds: {...(m['fs'] as Map).cast<String, int>()}, menu: m['mn'], read: {...(m['rd'] as List).cast<String>()}, saved: {...(m['sv'] as List).cast<String>()}, follows: {...(m['fo'] as List).cast<String>()}, blocked: {...(m['bl'] as List).cast<String>()},
      claimed: {...(m['cl'] as List).cast<String>()}, plan: [for (final x in m['p']) PlanDay.from(x)], planBy: m['pb'], coachNote: m['cn'], warning: m['wn'], lean: _n(m['l']), ease: _n(m['ea'], 1), points: m['pt'], feedLimit: m['fl'], preview: m['pv'] ?? false,
      goal: m['g'] == null ? null : Goal.from(m['g']), alarm: Alarm.from(m['al']));
}

/// Trainer and client. status: asked, active, ended.
class Link {
  final String trainer, client, kind, note;
  String status, private;
  String id = '';
  final DateTime since;
  Link(this.trainer, this.client, this.kind, this.status, this.since, [this.note = '', this.private = '']);
  Map<String, dynamic> toJson() => {'t': trainer, 'c': client, 'k': kind, 's': status, 'a': _m(since), 'n': note, 'p': private, 'i': id};
  factory Link.from(Map m) => Link(m['t'], m['c'], m['k'], m['s'], _d(m['a']), m['n'], m['p'])..id = m['i'] ?? '';
}

class Msg {
  final String id, from, to, text, photo;
  final DateTime at;
  bool seen;

  /// '' on the server, 'going' while it is sent, 'failed' when it did not arrive.
  String state = '';
  Msg(this.id, this.from, this.to, this.text, this.at, {this.photo = '', this.seen = false});
  Map<String, dynamic> toJson() => {'i': id, 'f': from, 't': to, 'x': text, 'a': _m(at), 'p': photo, 's': seen, 'w': state};
  factory Msg.from(Map m) => Msg(m['i'], m['f'], m['t'], m['x'], _d(m['a']), photo: m['p'], seen: m['s'])..state = (m['w'] ?? '') == '' ? '' : 'failed';
}

/// status: asked, booked, done, cancelled.
class Booking {
  final String id, trainer, client, kind;
  final DateTime at;
  final int minutes;
  String status, link;
  Booking(this.id, this.trainer, this.client, this.at, this.minutes, this.kind, this.status, [this.link = '']);
  Map<String, dynamic> toJson() => {'i': id, 't': trainer, 'c': client, 'a': _m(at), 'm': minutes, 'k': kind, 's': status, 'l': link};
  factory Booking.from(Map m) => Booking(m['i'], m['t'], m['c'], _d(m['a']), m['m'], m['k'], m['s'], m['l']);
}

class Reply {
  final String id, by, text;
  final DateTime at;
  const Reply(this.id, this.by, this.text, this.at);
  Map<String, dynamic> toJson() => {'i': id, 'b': by, 'x': text, 'a': _m(at)};
  factory Reply.from(Map m) => Reply(m['i'] ?? newId(), m['b'], m['x'], _d(m['a']));
}

class Post {
  final String id, by, text;
  final DateTime at;
  final bool question;
  final Set<String> likes;
  final List<Reply> replies;
  bool hidden;
  Post(this.id, this.by, this.text, this.at, {this.question = false, Set<String>? likes, List<Reply>? replies, this.hidden = false}) : likes = likes ?? {}, replies = replies ?? [];
  Map<String, dynamic> toJson() => {'i': id, 'b': by, 'x': text, 'a': _m(at), 'q': question, 'l': likes.toList(), 'r': replies, 'h': hidden};
  factory Post.from(Map m) => Post(m['i'], m['b'], m['x'], _d(m['a']), question: m['q'], likes: {...(m['l'] as List).cast<String>()}, replies: [for (final r in m['r']) Reply.from(r)], hidden: m['h']);
}

/// Only reported or auto-flagged text reaches an admin. status: open, warned, removed, suspended, cleared.
class Report {
  final String id, by, about, reason, text, where, ref;
  final DateTime at;
  String status;
  Report(this.id, this.by, this.about, this.reason, this.text, this.where, this.ref, this.at, [this.status = 'open']);
  Map<String, dynamic> toJson() => {'i': id, 'b': by, 'p': about, 'r': reason, 'x': text, 'w': where, 'f': ref, 'a': _m(at), 's': status};
  factory Report.from(Map m) => Report(m['i'], m['b'], m['p'], m['r'], m['x'], m['w'], m['f'], _d(m['a']), m['s']);
}

class Audit {
  final DateTime at;
  final String who, what;
  const Audit(this.at, this.who, this.what);
  Map<String, dynamic> toJson() => {'a': _m(at), 'w': who, 'x': what};
  factory Audit.from(Map m) => Audit(_d(m['a']), m['w'], m['x']);
}
