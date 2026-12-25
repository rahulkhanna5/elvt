import 'dart:convert';

import '../content/exercises.dart';
import '../content/foods.dart';
import '../content/sports.dart';
import '../logic/training.dart';
import 'server.dart';
import 'store.dart';

/// Tables this device writes by comparing what it has with what the server had, and how a row is found in each.
const keys = {
  'profiles': ['id'], 'person_details': ['person'], 'trainers': ['person'], 'settings': ['person'], 'plans': ['person'], 'goals': ['person'],
  'workouts': ['id'], 'runs': ['id'], 'food_log': ['id'], 'bests': ['id'], 'check_ins': ['person', 'day'], 'weights': ['person', 'day'],
  'client_notes': ['trainer', 'client'], 'follows': ['person', 'trainer'], 'blocks': ['person', 'blocked'], 'likes': ['post', 'person'],
};

/// Rows the server makes at sign-up. They are only ever changed.
const fixed = {'profiles', 'person_details', 'trainers', 'settings', 'plans'};

/// Rows that are either there or not.
const marks = {'follows', 'blocks', 'likes'};

typedef Rows = Map<String, Map<String, Row>>;

String keyOf(String table, Row r) => keys[table]!.map((k) => r[k]).join('|');
String _t(DateTime d) => d.toUtc().toIso8601String();
DateTime _at(Object? v) => DateTime.parse(v as String).toLocal();
double _n(Object? v) => (v as num).toDouble();
String _cut(String s, int n) => s.length > n ? s.substring(0, n) : s;
List<Row> _list(Object? v) => [for (final x in v as List? ?? const []) Map<String, dynamic>.from(x as Map)];
Map<String, V> _recent<V>(Map<String, V> m, DateTime now) {
  final from = dayKey(now.subtract(const Duration(days: 30)));
  return {for (final e in m.entries) if (e.key.compareTo(from) >= 0) e.key: e.value};
}

/// What this device would like the server to hold for the signed-in person, and for the people they coach.
Rows rowsOf(Store s) {
  final Rows out = {for (final t in keys.keys) t: {}};
  final me = s.me;
  if (me == null) return out;
  void put(String table, Row r) => out[table]![keyOf(table, r)] = r;

  put('profiles', {'id': me.id, 'name': _cut(me.name, 80), 'path': me.path, 'city': _cut(me.city, 80), 'bio': _cut(me.bio, 600), 'sport': me.sport, 'level': me.level});
  put('person_details', {
    'person': me.id, 'ready': me.ready,
    // Until setup is finished these are only starting points on the sliders, not answers.
    if (me.ready) ...{'sex': me.sex, 'age': me.age, 'cm': _r1(me.cm), 'kg': _r1(me.kg), 'goal': me.goal, 'diet': me.diet, 'region': me.region, 'food_mode': me.mode, 'gear': me.gear, 'focus': me.focus, 'budget': me.budget, 'days_a_week': me.days, 'minutes': me.minutes, 'conditions': me.conditions.toList()..sort()},
  });
  if (me.isTrainer) put('trainers', {'person': me.id, 'skills': me.skills, 'proof': _cut(me.proof, 200), 'price_month': me.price.clamp(0, 500000), 'years': me.years, 'takes_online': me.online, 'takes_offline': me.offline});

  final j = s.mine;
  put('settings', {'person': me.id, 'data': {
    'alarm': j.alarm.toJson(), 'taste': j.taste, 'water': _recent(j.water, s.now), 'feedSeconds': _recent(j.feedSeconds, s.now), 'read': j.read.toList(), 'saved': j.saved.toList(),
    'claimed': j.claimed.where((c) => c.compareTo(dayKey(s.now.subtract(const Duration(days: 30)))) >= 0).toList(), 'points': j.points, 'feedLimit': j.feedLimit, 'ease': j.ease, 'preview': j.preview,
  }});
  for (final x in j.follows) {
    put('follows', {'person': me.id, 'trainer': x});
  }
  for (final x in j.blocked) {
    put('blocks', {'person': me.id, 'blocked': x});
  }
  for (final p in s.posts) {
    final id = int.tryParse(p.id);
    if (id != null && p.likes.contains(me.id)) put('likes', {'post': id, 'person': me.id});
  }

  final mineToo = {me.id, for (final l in s.clientsOf(me.id)) l.client};
  for (final id in mineToo) {
    final j = s.journals[id], own = id == me.id;
    if (j == null) continue;
    put('plans', {'person': id, 'days': [for (final d in j.plan) d.toJson()], 'coach_note': _cut(j.coachNote, 1000), 'lean': (j.lean * 1000).round() / 1000, if (own) 'menu': j.menu});
    for (final w in j.workouts) {
      put('workouts', {'id': w.id, 'person': id, 'at': _t(w.at), 'title': _cut(w.title, 80), 'sets': [for (final e in w.sets.entries) {'e': e.key, 's': [for (final x in e.value) x.toJson()]}], 'felt': w.felt});
    }
    for (final w in j.weights) {
      put('weights', {'person': id, 'day': dayKey(w.$1), 'at': _t(w.$1), 'kg': _r1(w.$2)});
    }
    if (!own) continue;
    for (final r in j.runs) {
      put('runs', {'id': r.id, 'person': id, 'at': _t(r.at), 'km': (r.km * 100).round() / 100, 'seconds': r.seconds, 'kind': r.kind});
    }
    for (final a in j.ate) {
      put('food_log', {'id': a.id, 'person': id, 'at': _t(a.at), 'food': a.food, 'portions': (a.qty * 100).round() / 100, 'slot': a.slot, 'felt': a.felt});
    }
    for (final b in j.bests) {
      put('bests', {'id': b.id, 'person': id, 'name': _cut(b.name, 80), 'value': b.value, 'unit': b.unit, 'lower_is_better': b.low, 'at': _t(b.at)});
    }
    for (final c in j.checks) {
      put('check_ins', {'person': id, 'day': dayKey(c.at), 'at': _t(c.at), 'sleep': _r1(c.sleep), 'sore': c.sore, 'energy': c.energy, 'steps': c.steps, 'pulse': c.pulse});
    }
    final g = j.goal;
    if (g != null) put('goals', {'person': id, 'event': g.event, 'target': _cut(g.target, 120), 'starts_on': dayKey(g.start), 'event_on': dayKey(g.date), 'done': g.done.toList()..sort()});
  }
  for (final l in s.clientsOf(me.id)) {
    if (l.private.isNotEmpty) put('client_notes', {'trainer': me.id, 'client': l.client, 'text': _cut(l.private, 4000)});
  }
  return out;
}

double _r1(double v) => (v * 10).round() / 10;

/// Puts what the server sent into the app. Tables in [mine] have changes here that are not saved yet, so they are left alone.
/// People are changed in place, because open pages may be holding on to them.
void apply(Store s, Row data, String myId, {Set<String> mine = const {}, bool everyone = false}) {
  final people = _list(data['people']);
  for (final r in people) {
    final p = s.people.putIfAbsent(r['id'], () => Profile(id: r['id'], name: r['name'], path: 'learn')), own = p.id == myId, t = r['trainer'] as Map?, a = r['account'] as Map?;
    p
      ..role = r['role']
      ..joined = _at(r['joined_at'])
      ..clients = r['clients']
      ..status = t?['status'] ?? 'none';
    if (!(own && mine.contains('profiles'))) {
      p
        ..name = r['name']
        ..path = r['path']
        ..city = r['city']
        ..bio = r['bio']
        ..sport = r['sport']
        ..level = r['level'];
    }
    if (t != null && !(own && mine.contains('trainers'))) {
      p
        ..skills = (t['skills'] as List).cast<String>()
        ..proof = t['proof']
        ..price = t['price_month']
        ..years = t['years']
        ..online = t['takes_online']
        ..offline = t['takes_offline'];
    }
    if (a != null) {
      p
        ..seen = _at(a['seen_at'])
        ..suspended = a['suspended']
        ..premium = a['premium_until'] != null && _at(a['premium_until']).isAfter(s.now);
      if (own) s.journalOf(myId).warning = a['warning'];
    }
  }
  if (everyone) {
    final here = {for (final r in people) r['id']};
    s.people.removeWhere((id, _) => !here.contains(id));
  }

  if (!mine.contains('person_details')) {
    for (final r in _list(data['details'])) {
      final p = s.people[r['person']];
      if (p == null) continue;
      p
        ..ready = r['ready']
        ..goal = r['goal']
        ..diet = r['diet']
        ..region = r['region']
        ..mode = r['food_mode']
        ..gear = r['gear']
        ..focus = r['focus']
        ..budget = r['budget']
        ..days = r['days_a_week']
        ..minutes = r['minutes']
        ..conditions = {...(r['conditions'] as List).cast<String>()};
      if (r['sex'] != '') p.sex = r['sex'];
      if (r['age'] != null) p.age = r['age'];
      if (r['cm'] != null) p.cm = _n(r['cm']);
      if (r['kg'] != null) p.kg = _n(r['kg']);
    }
  }

  if (data.containsKey('plans')) {
    final who = {for (final r in _list(data['plans'])) r['person'] as String, myId};
    s.journals.removeWhere((id, _) => !who.contains(id));
    void each(String table, void Function(Journal) clear, void Function(Journal, Row) add) {
      if (mine.contains(table)) return;
      for (final id in who) {
        clear(s.journalOf(id));
      }
      for (final r in _list(data[table])) {
        if (who.contains(r['person'])) _try(() => add(s.journalOf(r['person']), r));
      }
    }

    each('plans', (_) {}, (j, r) {
      j
        ..plan = [for (final d in r['days']) PlanDay(d['t'], [for (final i in d['i']) if (exerciseById.containsKey(i['e'])) PlanItem.from(i)])]
        ..planBy = r['set_by'] == null || r['set_by'] == r['person'] ? '' : r['set_by']
        ..coachNote = r['coach_note']
        ..lean = _n(r['lean'])
        ..menu = _menu(r['menu']);
    });
    each('goals', (j) => j.goal = null, (j, r) {
      if (eventById.containsKey(r['event'])) j.goal = Goal(r['event'], DateTime.parse(r['starts_on']), DateTime.parse(r['event_on']), r['target'], {...(r['done'] as List).cast<String>()});
    });
    // Skips exercises this version of the app does not know yet.
    each('workouts', (j) => j.workouts.clear(), (j, r) => j.workouts.add(Workout(_at(r['at']), r['title'], {for (final e in r['sets'] as List) if (exerciseById.containsKey(e['e'])) e['e'] as String: [for (final x in e['s']) SetEntry.from(x)]}, r['felt'])..id = r['id']));
    each('runs', (j) => j.runs.clear(), (j, r) => j.runs.add(Run(_at(r['at']), _n(r['km']), r['seconds'], r['kind'])..id = r['id']));
    each('food_log', (j) => j.ate.clear(), (j, r) => j.ate.add(Ate(_at(r['at']), r['food'], _n(r['portions']), r['slot'], r['felt'])..id = r['id']));
    each('bests', (j) => j.bests.clear(), (j, r) => j.bests.add(Best(r['name'], _n(r['value']), r['unit'], _at(r['at']), low: r['lower_is_better'])..id = r['id']));
    each('check_ins', (j) => j.checks.clear(), (j, r) => j.checks.add(CheckIn(_at(r['at']), _n(r['sleep']), r['sore'], r['energy'], r['steps'], r['pulse'])));
    each('weights', (j) => j.weights.clear(), (j, r) => j.weights.add((_at(r['at']), _n(r['kg']))));

    final j = s.journalOf(myId);
    if (!mine.contains('settings')) {
      final d = Map<String, dynamic>.from(_list(data['settings']).firstOrNull?['data'] ?? const {});
      void set(Set<String> to, String k) => to..clear()..addAll([...?(d[k] as List?)?.cast<String>()]);
      void nums(Map<String, int> to, String k) => to..clear()..addAll({...?(d[k] as Map?)?.cast<String, int>()});
      set(j.read, 'read');
      set(j.saved, 'saved');
      set(j.claimed, 'claimed');
      nums(j.water, 'water');
      nums(j.feedSeconds, 'feedSeconds');
      j.taste..clear()..addAll({for (final e in (d['taste'] as Map? ?? const {}).entries) e.key: _n(e.value)});
      j
        ..points = d['points'] ?? 0
        ..feedLimit = d['feedLimit'] ?? 0
        ..ease = _n(d['ease'] ?? 1)
        ..preview = d['preview'] ?? false;
      final a = Alarm.from(d['alarm'] ?? Alarm().toJson());
      j.alarm
        ..on = a.on
        ..hour = a.hour
        ..minute = a.minute
        ..reps = a.reps
        ..move = a.move
        ..lastDay = a.lastDay
        ..days = a.days;
    }
    if (!mine.contains('follows')) j.follows..clear()..addAll([for (final r in _list(data['follows'])) r['trainer']]);
    if (!mine.contains('blocks')) j.blocked..clear()..addAll([for (final r in _list(data['blocks'])) r['blocked']]);
  }

  if (data.containsKey('links')) {
    final notes = mine.contains('client_notes') ? {for (final l in s.links) l.client: l.private} : {for (final r in _list(data['client_notes'])) r['client'] as String: r['text'] as String};
    // Admins see every pair. Everyone else sees only their own.
    s.links = [for (final r in _list(data['all_links'] ?? data['links'])) Link(r['trainer'], r['client'], r['kind'], r['status'], _at(r['since']), r['note'], r['trainer'] == myId ? notes[r['client']] ?? '' : '')..id = '${r['id']}'];
    s.messages = [
      for (final r in _list(data['messages'])) Msg('${r['id']}', r['sender'], r['recipient'], r['text'], _at(r['at']), photo: r['photo'], seen: r['seen_at'] != null),
      ...s.messages.where((m) => m.state.isNotEmpty),
    ];
    s.bookings = [for (final r in _list(data['bookings'])) () {
      final at = _at(r['starts_at']);
      return Booking('${r['id']}', r['trainer'], r['client'], at, _at(r['ends_at']).difference(at).inMinutes, r['kind'], r['status'], r['link']);
    }()];
  }

  if (data.containsKey('posts')) {
    final liked = {for (final p in s.posts) if (p.likes.contains(myId)) p.id}, keep = mine.contains('likes');
    s.posts = [for (final r in _list(data['posts'])) Post('${r['id']}', r['author'], r['text'], _at(r['at']), question: r['question'], hidden: r['hidden'])];
    final byId = {for (final p in s.posts) p.id: p};
    for (final r in _list(data['replies'])) {
      byId['${r['post']}']?.replies.add(Reply('${r['id']}', r['author'], r['text'], _at(r['at'])));
    }
    for (final r in _list(data['likes'])) {
      if (!(keep && r['person'] == myId)) byId['${r['post']}']?.likes.add(r['person']);
    }
    if (keep) {
      for (final id in liked) {
        byId[id]?.likes.add(myId);
      }
    }
  }

  if (data.containsKey('reports')) {
    s.reports = [for (final r in _list(data['reports'])) Report('${r['id']}', r['reporter'] ?? 'auto', r['about'], r['reason'], r['text'], r['place'], '${r['ref'] ?? ''}', _at(r['at']), r['status'])];
    s.audit = [for (final r in _list(data['admin_log'])) Audit(_at(r['at']), s.people[r['admin']]?.name ?? 'An admin', r['what'])];
    s.counts = Map<String, dynamic>.from(data['overview']);
  }
}

/// One row this version of the app cannot read must not stop the rest from opening.
void _try(void Function() f) {
  try {
    f();
  } catch (_) {}
}

/// Today's meals, or none if they use a food this version of the app does not know.
Map _menu(Object? v) {
  final m = jsonDecode(jsonEncode(v ?? {})) as Map;
  try {
    final known = (m['m'] as List).every((x) => x[0] is String && x[1] is String && x[2] is String && (x[3] as List).every((i) => foodById.containsKey(i[0]) && i[1] is num));
    return known ? m : {};
  } catch (_) {
    return {};
  }
}
