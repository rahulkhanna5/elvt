import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:deltoid/logic/training.dart';
import 'package:deltoid/store/server.dart';
import 'package:deltoid/store/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Several real accounts on several phones, against the real database rules running on this computer.
// Needs: cd supabase/test && npm install. Skipped without it.
const _dir = '../supabase/test';
late Process _node;
late String _url;

class Phone {
  final Supabase server = Supabase(url: _url, key: 'sb_publishable_test');
  late final Store s = Store(server)
    ..startOver()
    ..tell = heard.add;
  final heard = <String>[];
  Phone() {
    phones.add(this);
  }
}

final phones = <Phone>[];
const pass = 'a long test password';

Future<String> post(String path, String body) async {
  final c = HttpClient(), r = await c.postUrl(Uri.parse('$_url/test/$path'));
  r.write(body);
  final text = await utf8.decodeStream(await r.close());
  c.close();
  return text;
}

Future<List> sql(String q) async => jsonDecode(await post('sql', q)) as List;

/// Waits until something is true, for at most five seconds.
Future<void> until(bool Function() f, String what) async {
  for (var i = 0; i < 100; i++) {
    if (f()) return;
    await Future.delayed(const Duration(milliseconds: 50));
  }
  fail('Waited too long for: $what');
}

/// Waits until this phone has nothing left to send.
Future<void> saved(Phone p) async {
  await Future.delayed(const Duration(milliseconds: 20));
  await until(() => !p.s.waiting, 'everything saved');
  await Future.delayed(const Duration(milliseconds: 150));
}

Future<Phone> join(String name, String path) async {
  final p = Phone();
  expect(await p.s.join(name: name, email: '${name.toLowerCase()}@example.test', password: pass, adult: true, path: path), null);
  expect(p.s.real, true);
  return p;
}

Future<Phone> login(String name) async {
  final p = Phone();
  expect(await p.s.login('${name.toLowerCase()}@example.test', pass), null);
  return p;
}

Future<void> see(Phone p) => p.s.reload();

void main() {
  final ready = Directory('$_dir/node_modules').existsSync();
  if (!ready) return test('live accounts', () {}, skip: 'Run npm install in supabase/test first');

  late Phone asha, coach, boss;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    _node = await Process.start('node', ['server.mjs'], workingDirectory: _dir);
    _node.stderr.transform(utf8.decoder).listen(stderr.write);
    _url = await _node.stdout.transform(utf8.decoder).transform(const LineSplitter()).first;
    asha = await join('Asha', 'coach');
    coach = await join('Vikram', 'trainer');
    boss = await join('Boss', 'learn');
    await sql("update public.profiles set role = 'admin' where name = 'Boss'");
    await see(boss);
  });
  tearDownAll(() {
    for (final p in phones) {
      p.server.close();
    }
    _node.kill();
  });

  test('signing up from inside a sample account gives a real, separate one', () async {
    final p = Phone();
    p.s.enterSample('meera');
    expect(await p.s.join(name: 'Sam', email: 'sam@example.test', password: pass, adult: true, path: 'learn'), null);
    expect(p.s.real, true);
    expect(p.s.me!.name, 'Sam');
    expect(p.s.me!.sample, false);
    expect(p.s.people.containsKey('meera'), false);
  });

  test('signing up: age, wrong password, taken email, confirming by email', () async {
    final p = Phone();
    Future<String?> go(String mail, {bool adult = true, String pw = pass}) => p.s.join(name: 'New', email: mail, password: pw, adult: adult, path: 'learn');
    expect(await go('a@b.test', adult: false), contains('18'));
    expect(await go('a@b.test', pw: 'short'), contains('8 characters'));
    expect(await go('ASHA@example.test '), contains('already has an account'));
    expect(await go('new@confirm.test'), contains('Open the link'));
    expect(p.s.signedIn, false);
    expect(await p.s.login('new@confirm.test', pass), contains('email we sent'));
    expect(await p.s.login('asha@example.test', 'wrong password'), 'Email or password is wrong.');
    expect(p.s.real, false);
    expect(jsonEncode(asha.s.dump()).contains(pass), false, reason: 'no password is kept');
  });

  test('forgot password: the emailed link sets a new one, once, and the old one stops working', () async {
    await join('Forgetful', 'coach');
    final p = Phone();
    expect(await p.s.forgot('nonsense'), contains('Type the email'));
    expect(await p.s.forgot('nobody@example.test'), null, reason: 'it must not tell a stranger who has an account');
    expect(jsonDecode(await post('mail', 'nobody@example.test')), null);
    expect(await p.s.forgot(' Forgetful@example.test '), null);
    final link = Uri.parse(jsonDecode(await post('mail', 'forgetful@example.test')));

    final web = Phone();
    await web.s.open(link);
    expect(web.s.resetting, true);
    expect(web.s.email, 'forgetful@example.test');
    expect(await web.s.newPassword('short'), contains('8 characters'));
    expect(await web.s.newPassword(pass), contains('old password'));
    expect(web.s.real, false);
    expect(await web.s.newPassword('a different password'), null);
    expect(web.s.resetting, false);
    expect(web.s.me!.name, 'Forgetful');
    expect(await p.s.login('forgetful@example.test', pass), 'Email or password is wrong.');
    expect(await p.s.login('forgetful@example.test', 'a different password'), null);
    await web.s.leave(); // these phones share one storage box, so this one must not keep writing to it
  });

  test('other links from emails never log anyone in', () async {
    SharedPreferences.setMockInitialValues({});
    final old = Phone();
    await old.s.open(Uri.parse('https://app.test/#error=access_denied&error_code=otp_expired&error_description=Email+link+is+invalid'));
    expect(old.s.note, contains('run out'));
    final made = Phone();
    await made.s.open(Uri.parse('https://app.test/#access_token=x&refresh_token=y&expires_in=3600&token_type=bearer&type=signup'));
    expect(made.s.note, contains('confirmed'));
    final bad = Phone();
    await bad.s.open(Uri.parse('https://app.test/#access_token=x.y.z&refresh_token=y&expires_in=3600&token_type=bearer&type=recovery'));
    expect(bad.s.note, isNotEmpty);
    for (final p in [old, made, bad]) {
      expect((p.s.real, p.s.resetting), (false, false));
    }
  });

  test('a new account starts empty, without the sample people', () {
    expect(asha.s.people.keys, contains(asha.s.myId));
    expect(asha.s.people.containsKey('aarav'), false);
    expect(asha.s.mine.workouts, isEmpty);
    expect(asha.s.me!.name, 'Asha');
    expect(boss.s.isAdmin, true);
    expect(asha.s.isAdmin, false);
  });

  test('everything a person logs is there on their next phone', () async {
    final s = asha.s, p = s.me!;
    p
      ..ready = true
      ..sex = 'Female'
      ..age = 31
      ..kg = 62.4
      ..city = 'Pune'
      ..conditions.add('Diabetes');
    s
      ..setPlan(s.myId!, buildPlan(days: 3, gear: 'Full gym', level: 'Beginner'))
      ..finishWorkout('Full body A', {'squat': [const SetEntry(60, 8), const SetEntry(60, 7)], 'bench_press': [const SetEntry(30, 10)]}, 'Just right')
      ..addRun(5.02, 1655, 'Easy')
      ..eat(s.meals(p, s.now)[0].items[0].food.id, 1.5, 'Breakfast');
    s.mine.checks.add(CheckIn(s.now, 7.5, 2, 4, 9000, 61));
    s.mine.weights.add((s.now, 62.1));
    p.kg = 62.1;
    s.mine.saved.add('biceps');
    s.mine.alarm.reps = 15;
    s.changed();
    await saved(asha);
    expect(asha.heard, isEmpty);

    final b = (await login('Asha')).s;
    expect(b.me!.city, 'Pune');
    expect(b.me!.kg, 62.1);
    expect(b.me!.conditions, {'Diabetes'});
    expect(jsonEncode([for (final d in b.mine.plan) d.toJson()]), jsonEncode([for (final d in s.mine.plan) d.toJson()]));
    expect(b.mine.workouts.single.sets.keys, ['squat', 'bench_press'], reason: 'in the order they were done');
    expect(b.mine.workouts.single.sets['squat']!.last.reps, 7);
    expect(b.mine.runs.single.km, 5.02);
    expect(b.mine.ate.single.qty, 1.5);
    expect(b.mine.checks.single.pulse, 61);
    expect(b.mine.saved, contains('biceps'));
    expect(b.mine.alarm.reps, 15);
    expect(b.mine.points, s.mine.points);
    expect(b.meals(b.me!, b.now).map((m) => m.items.map((i) => i.food.id).join()).join(), s.meals(p, s.now).map((m) => m.items.map((i) => i.food.id).join()).join());
  });

  test('deleting and changing an entry reaches the other phone', () async {
    final a = asha.s, before = a.mine.ate.length, food = a.mine.ate.first.food;
    a.eat(food, 2, 'Lunch');
    await saved(asha);
    final other = await login('Asha');
    expect(other.s.mine.ate.length, before + 1);
    a.mine.ate.removeLast();
    a.mine.ate.first.felt = 'Loved it';
    a.changed();
    await saved(asha);
    await see(other);
    expect(other.s.mine.ate.length, before);
    expect(other.s.mine.ate.first.felt, 'Loved it');
  });

  test('trainer: hidden until approved, then found, asked and accepted', () async {
    final c = coach.s, a = asha.s;
    c.me!
      ..ready = true
      ..proof = 'NSCA certificate 1234'
      ..price = 2500
      ..skills = ['Strength'];
    c.changed();
    await saved(coach);
    await see(asha);
    expect(a.people.containsKey(c.myId) && a.people[c.myId]!.listed, false);

    await see(boss);
    boss.s.decide(boss.s.people[c.myId]!, true);
    await until(() => boss.s.audit.isNotEmpty, 'the approval in the admin log');
    await see(asha);
    expect(a.people[c.myId]!.listed, true);
    expect(a.people[c.myId]!.price, 2500);

    a.askTrainer(c.myId!, 'online', 'First pull-up');
    await until(() => a.links.any((l) => l.id.isNotEmpty), 'the request sent');
    await see(coach);
    expect(c.links.single.note, 'First pull-up');
    expect(c.journals.containsKey(a.myId), false, reason: 'private until coaching starts');
    c.answerClient(c.links.single, true);
    await until(() => c.journals.containsKey(a.myId), 'the client journal');
    expect(c.journalOf(a.myId!).workouts.length, a.mine.workouts.length);
    expect(c.journalOf(a.myId!).plan.length, 3, reason: 'accepting must not wipe the plan');
    await see(asha);
    expect(a.coachLink?.trainer, c.myId);
    expect(a.mine.plan.length, 3);
  });

  test('chat goes both ways, with a photo and read marks', () async {
    final a = asha.s, c = coach.s, png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');
    a.send(c.myId!, 'My form today', photo: png);
    expect(a.messages.last.state, 'going', reason: 'on screen before it is sent');
    await until(() => a.messages.last.state == '' && int.tryParse(a.messages.last.id) != null, 'the message to arrive');
    await see(coach);
    final m = c.messages.last;
    expect(m.text, 'My form today');
    expect(await c.photoOf(m), png);
    c.markSeen(a.myId!);
    c.send(a.myId!, 'Looks strong');
    await until(() => c.messages.every((m) => m.state == ''), 'the reply to arrive');
    await see(asha);
    expect(a.messages.last.text, 'Looks strong');
    expect(a.messages.firstWhere((m) => m.text == 'My form today').seen, true);

    final outsider = await join('Tara', 'coach');
    expect(outsider.s.messages, isEmpty);
    await expectLater(outsider.server.photo(m.photo), throwsA(isA<Refused>()));
    a.send(c.myId!, 'x', photo: Uint8List.fromList(List.filled(40, 7)));
    await until(() => asha.heard.isNotEmpty, 'a word about the file');
    expect(asha.heard.removeLast(), contains('Only JPEG'));
  });

  test('a trainer’s plan, note and weigh-in reach the client, and nothing else can', () async {
    final a = asha.s, c = coach.s, id = a.myId!;
    c.journalOf(id)
      ..coachNote = 'Slow on the way down'
      ..plan = buildPlan(days: 4, gear: 'Home', level: 'Beginner');
    c.links.single.private = 'Nervous about the bar';
    c.changed();
    await saved(coach);
    final logged = a.mine.workouts.length;
    c.logFor(id, 0);
    c.journalOf(id).weights.add((c.now, 61.4));
    c.changed();
    await saved(coach);
    expect(coach.heard, isEmpty);
    await see(asha);
    expect(a.mine.workouts.length, logged + 1);
    expect(a.me!.kg, 61.4, reason: 'the newest weight counts');
    expect(a.mine.coachNote, 'Slow on the way down');
    expect(a.mine.plan.length, 4);
    expect(a.mine.planBy, c.myId);
    expect(a.links.single.private, '');
    await see(coach);
    expect(c.links.single.private, 'Nervous about the bar');
    // A trainer with their own tools cannot touch the day's meals, and a broken plan does not stop the client's app.
    final days = (await sql("select days from public.plans where person = '$id'")).single['days'];
    await coach.server.change('plans', {'person': id}, {'menu': {'m': 'broken'}, 'days': [{'t': 5}]});
    expect((await sql("select menu->>'m' m from public.plans where person = '$id'")).single['m'], isNot('broken'));
    await see(asha);
    expect(a.mine.workouts, isNotEmpty);
    await coach.server.change('plans', {'person': id}, {'days': days});
    await see(asha);
    expect(a.mine.plan.length, 4);
  });

  test('sessions: booking, a taken hour, cancelling', () async {
    final a = asha.s, c = coach.s, day = DateTime.now().add(const Duration(days: 2)), at = DateTime(day.year, day.month, day.day, 18);
    a.book(c.myId!, a.myId!, at, 45, 'Video call');
    await until(() => a.bookings.isNotEmpty && int.tryParse(a.bookings.single.id) != null, 'the session booked');
    await see(coach);
    c.setBooking(c.bookings.single, 'booked');
    for (var i = 0; i < 40 && a.bookings.single.status != 'booked'; i++) {
      await Future.delayed(const Duration(milliseconds: 50));
      await see(asha);
    }
    expect(a.bookings.single.status, 'booked');

    final tara = phones.last.s;
    expect(tara.me!.name, 'Tara');
    await see(phones.last);
    tara.askTrainer(c.myId!, 'online', '');
    await until(() => tara.links.any((l) => l.id.isNotEmpty), 'the second request');
    await see(coach);
    c.answerClient(c.links.firstWhere((l) => l.status == 'asked'), true);
    await until(() => c.journals.containsKey(tara.myId), 'the second client');
    await see(phones.last);
    await tara.findBusy(c.myId!);
    expect(tara.slotFree(c.myId!, at, 45), false, reason: 'the hour shows as taken to others');
    expect(tara.bookings, isEmpty, reason: 'without saying by whom');

    c.addClient('Mohan', 'Lose fat');
    await until(() => c.clientsOf(c.myId!).length == 3, 'the offline client');
    final mohan = c.clientsOf(c.myId!).firstWhere((l) => l.kind == 'offline').client;
    c.book(c.myId!, mohan, at.add(const Duration(minutes: 15)), 45, 'In person');
    await until(() => coach.heard.isNotEmpty, 'word that the hour is taken');
    expect(coach.heard.removeLast(), contains('just taken'));
    expect(c.bookings.length, 1, reason: 'the clashing session is gone again');
    a.setBooking(a.bookings.single, 'cancelled');
    await Future.delayed(const Duration(milliseconds: 300));
    await see(coach);
    expect(c.bookings.single.status, 'cancelled');
  });

  test('posts, replies, likes, follows and blocks', () async {
    final a = asha.s, c = coach.s;
    a.post('First unbroken set of ten!', false);
    await until(() => a.posts.isNotEmpty && int.tryParse(a.posts.single.id) != null, 'the post');
    await see(coach);
    final p = c.posts.single;
    p.likes.add(c.myId!);
    c.changed();
    c.reply(p, 'Brilliant');
    await until(() => c.posts.single.replies.any((r) => int.tryParse(r.id) != null), 'the reply');
    await saved(coach);
    a.mine.follows.add(c.myId!);
    a.changed();
    await saved(asha);
    await see(asha);
    expect(a.posts.single.likes, {c.myId});
    expect(a.posts.single.replies.single.text, 'Brilliant');
    expect(await sql('select count(*)::int n from public.follows'), [{'n': 1}]);
    a.mine.follows.clear();
    a.changed();
    await saved(asha);
    expect(await sql('select count(*)::int n from public.follows'), [{'n': 0}]);
  });

  test('no connection: work goes on, and is saved when it is back', () async {
    final a = asha.s, before = a.mine.runs.length;
    await post('away', 'yes');
    a.addRun(3, 1100, 'Easy');
    await until(() => a.offline, 'the app to notice');
    expect(a.mine.runs.length, before + 1);
    a.send(coach.s.myId!, 'Are you there?');
    await until(() => a.messages.any((m) => m.state == 'failed'), 'the message marked as not sent');
    expect(a.waiting, true);
    await post('away', 'no');
    await see(asha);
    expect(a.offline, false);
    expect(a.waiting, false);
    expect(a.mine.runs.length, before + 1);
    await a.sendAgain(a.messages.firstWhere((m) => m.state == 'failed'));
    expect(a.messages.where((m) => m.text == 'Are you there?').length, 1);
    expect(a.messages.every((m) => m.state == ''), true);
    final other = await login('Asha');
    expect(other.s.mine.runs.length, before + 1);
    asha.heard.clear();
  });

  test('two phones at once: neither loses the other’s work', () async {
    final b = await login('Asha'), a = asha.s, before = a.mine.runs.length;
    a.addRun(4, 1500, 'Easy');
    b.s.addRun(6, 2200, 'Tempo');
    await saved(asha);
    await saved(b);
    await see(asha);
    await see(b);
    expect(a.mine.runs.length, before + 2);
    expect(b.s.mine.runs.length, before + 2);
  });

  test('admin: totals, a report, a warning and a suspension', () async {
    final tara = phones.firstWhere((p) => p.s.me?.name == 'Tara');
    tara.s.post('you are an idiot', false);
    await until(() => tara.s.posts.any((p) => p.by == tara.s.myId && int.tryParse(p.id) != null), 'the post');
    await see(boss);
    final b = boss.s;
    expect(b.counts['messages_this_week'], greaterThan(1));
    expect(b.messages, isEmpty, reason: 'admins cannot read chats');
    expect(b.reports.where((r) => r.status == 'open').single.by, 'auto');
    asha.s.report(tara.s.myId!, 'Abuse or bullying', 'words that were never said', 'Chat', '');
    await until(() => asha.heard.isEmpty, 'the report');
    await Future.delayed(const Duration(milliseconds: 300));
    await see(boss);
    expect(b.reports.length, 2);
    expect(b.reports.any((r) => r.text.contains('never said')), false);
    b.settle(b.reports.firstWhere((r) => r.by == 'auto'), 'warned');
    await Future.delayed(const Duration(milliseconds: 400));
    await see(tara);
    expect(tara.s.mine.warning, isNotEmpty);
    tara.s.readWarning();
    await Future.delayed(const Duration(milliseconds: 400));
    await see(tara);
    expect(tara.s.mine.warning, '');
    b.suspend(b.people[tara.s.myId]!, true);
    await Future.delayed(const Duration(milliseconds: 400));
    await see(tara);
    expect(tara.s.me!.suspended, true);
    tara.s.post('still here', false);
    await until(() => tara.heard.isNotEmpty, 'a refusal');
    expect(tara.s.posts.any((p) => p.text == 'still here'), false);
  });

  test('when coaching ends the trainer loses the journal and the client loses nothing', () async {
    final a = asha.s, c = coach.s, logged = a.mine.workouts.length, days = a.mine.plan.length;
    expect(logged, greaterThan(0));
    c.endCoaching(c.links.firstWhere((l) => l.client == a.myId));
    await until(() => !c.journals.containsKey(a.myId), 'the journal gone from the trainer');
    await saved(coach);
    await see(asha);
    expect(a.coachLink, null);
    expect(a.mine.workouts.length, logged);
    expect(a.mine.plan.length, days);
    expect((await sql("select count(*)::int n from public.workouts where person = '${a.myId}'")).single['n'], logged);
    expect(coach.heard, isEmpty);
  });

  test('the app opens again signed in, even with no connection', () async {
    final p = Phone();
    await p.s.open();
    expect(await p.s.login('asha@example.test', pass), null);
    p.s.addRun(1, 400, 'Easy');
    await saved(p);
    final n = p.s.mine.runs.length;
    await post('away', 'yes');
    final q = Phone();
    await q.s.open();
    expect(q.s.real, true);
    expect(q.s.me!.name, 'Asha');
    expect(q.s.mine.runs.length, n);
    await post('away', 'no');
    await see(q);
    await q.s.leave();
    expect(q.s.real, false);
    expect(q.s.people.containsKey('aarav'), true, reason: 'the samples are back');
    final r = Phone();
    await r.s.open();
    expect(r.s.real, false, reason: 'logged out stays logged out');
    final box = await SharedPreferences.getInstance();
    final left = [for (final k in box.getKeys()) if (RegExp('${asha.s.myId}|asha@example').hasMatch(box.get(k) as String)) k];
    expect(left, isEmpty, reason: 'nothing of theirs is left behind');
  });

  test('Premium: hidden until switched on, then paid, stopped, and gone with the account', () async {
    final p = await join('Payal', 'coach');
    await p.s.lookAtShop();
    expect(p.s.shop, isEmpty);
    await expectLater(p.s.pay({'do': 'start'}), throwsA(isA<Closed>()));

    await post('shop', 'open');
    addTearDown(() => post('shop', 'closed'));
    await p.s.lookAtShop();
    expect((p.s.shop['web'], p.s.shop['google'], p.s.shop['mine']), (true, true, null));
    final order = await p.s.pay({'do': 'start'});
    expect((await p.s.pay({'do': 'check', 'id': order['id']}))['until'], null);
    expect(p.s.me!.premium, false);
    await post('pay', order['id']);
    expect((await p.s.pay({'do': 'check', 'id': order['id']}))['until'], isNotNull);
    await p.s.paid();
    expect((p.s.me!.premium, p.s.plus, p.s.shop['mine']['renews']), (true, true, true));
    await expectLater(p.s.pay({'do': 'start'}), throwsA(isA<Refused>().having((e) => e.say, 'say', 'You already have Premium.')));

    // With the payment part out of reach the account stays, or the payments would run on with nobody to stop them.
    final id = p.s.myId;
    await post('shop', 'closed');
    expect(await p.s.deleteMe(), false);
    expect(p.heard.last, contains('Premium payments are still running'));
    expect(p.s.real, true);
    await post('shop', 'open');
    await p.s.pay({'do': 'stop'});
    await p.s.paid();
    expect((p.s.me!.premium, p.s.shop['mine']['renews']), (true, false), reason: 'the paid month stays');
    expect(await p.s.deleteMe(), true);
    expect((await sql("select count(*)::int n from public.subscriptions where person = '$id'")).single['n'], 0);
  });

  test('deleting an account erases it everywhere', () async {
    final id = asha.s.myId!;
    expect(await asha.s.deleteMe(), true);
    expect(asha.s.real, false);
    for (final t in ['profiles where id', 'workouts where person', 'messages where sender', 'posts where author']) {
      expect((await sql("select count(*)::int n from public.$t = '$id'")).single['n'], 0, reason: t);
    }
    expect((await sql("select count(*)::int n from storage.objects where name like '$id/%'")).single['n'], 0);
    await see(coach);
    expect(coach.s.messages, isEmpty);
  });
}
