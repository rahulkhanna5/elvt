import 'dart:io';
import 'package:deltoid/app.dart';
import 'package:deltoid/athlete/watch.dart';
import 'package:deltoid/logic/reps.dart';
import 'package:deltoid/pose/pose.dart';
import 'package:deltoid/store/store.dart';
import 'package:deltoid/ui/kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'helpers.dart';
import 'pretend.dart';

void main() {
  ready();
  testWidgets('big text still fits on a phone', (t) async {
    final s = await fresh();
    s.enterSample('aarav');
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    for (final p in ['/today', '/learn', '/learn/muscle/biceps', '/learn/move/squat', '/train', '/train/day/0', '/fuel', '/people', '/me', '/alarm']) {
      await show(t, s, p);
      expect(t.takeException(), isNull, reason: p);
    }
  });

  testWidgets('a screen reader finds the way to your profile', (t) async {
    final hear = t.ensureSemantics(), s = await fresh();
    s.enterSample('aarav');
    for (final p in ['/today', '/learn']) {
      final go = await show(t, s, p);
      await t.tap(find.bySemanticsLabel(RegExp(r'^Your profile$')));
      await settle(t);
      expect(go.state.uri.path, '/me', reason: p);
    }
    hear.dispose();
  });

  test('each role stays in its own portal', () async {
    final s = await fresh();
    expect(guard(s, '/today'), '/join');
    expect(guard(s, '/admin'), '/join');
    expect(guard(s, '/learn/muscle/biceps'), null);
    s.enterSample('aarav');
    expect(guard(s, '/admin'), '/today');
    expect(guard(s, '/admin/reports'), '/today');
    expect(guard(s, '/clients/sana'), '/today');
    expect(guard(s, '/'), '/today');
    expect(guard(s, '/join'), null, reason: 'someone on a sample can still sign up');
    expect(guard(s, '/login'), null);
    s.enterSample('meera');
    expect(guard(s, '/admin'), '/clients');
    expect(guard(s, '/clients/aarav'), null);
    s.enterSample('admin');
    expect(guard(s, '/clients'), '/admin');
    expect(guard(s, '/chats/aarav'), '/admin');
    s.suspend(s.people['aarav']!, true);
    s.enterSample('aarav');
    expect(guard(s, '/today'), '/stopped');
  });

  testWidgets('join, set up and land on Today with a plan', (t) async {
    final cloud = Pretend(), s = Store(cloud)
      ..clock = (await fresh()).clock
      ..startOver();
    await show(t, s, '/join?as=coach');
    await t.enterText(find.byType(TextField).at(0), 'Test Person');
    await t.enterText(find.byType(TextField).at(1), 'test@example.com');
    await t.enterText(find.byType(TextField).at(2), 'long enough');
    await press(t, find.text('Create account'));
    expect(s.signedIn, false, reason: 'the age box is not ticked');
    expect(find.textContaining('18 and over'), findsWidgets);
    await press(t, find.byType(Checkbox));
    await press(t, find.text('Create account'));
    for (var i = 0; i < 3; i++) {
      await t.tap(find.text('Next'));
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Finish'));
    await t.pump(const Duration(seconds: 1));
    expect(s.me!.ready, true);
    expect(s.mine.plan.length, 3);
    expect(GoRouter.of(t.element(find.byType(Scaffold).first)).state.uri.path, '/today');
    expect(cloud.saved, containsAll(['person_details', 'plans']));
    await t.runAsync(s.leave);
    await settle(t);
    expect(s.real, false);
  });

  testWidgets('login offers a new password and two samples, but no sample admin', (t) async {
    SharedPreferences.setMockInitialValues({});
    final cloud = Pretend(), s = Store(cloud);
    await s.open();
    s.note = 'Your email is confirmed.';
    await show(t, s, '/login');
    expect(find.text(s.note), findsOneWidget);
    expect(find.text('Admin'), findsNothing);
    expect(find.textContaining('Aarav'), findsOneWidget);
    await press(t, find.text('Forgot password?'));
    await t.enterText(find.byType(TextField), 'Me@example.test');
    await press(t, find.text('Email me a link'));
    expect(cloud.saved, ['forgot me@example.test']);
    expect(find.text('Check your email'), findsOneWidget);
    expect(guard(s, '/new-password'), '/login');
    s.resetting = true;
    for (final path in ['/', '/learn', '/login', '/today']) {
      expect(guard(s, path), '/new-password', reason: path);
    }
    await show(t, s, '/new-password');
    expect(find.text('Save password'), findsOneWidget);
  });

  testWidgets('the privacy policy and the terms are one tap from sign-up and from every profile', (t) async {
    final s = await fresh();
    await show(t, s, '/join');
    await t.scrollUntilVisible(find.text('Privacy policy'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Terms of use'), findsOneWidget);
    for (final id in ['aarav', 'meera', 'admin']) {
      s.enterSample(id);
      await show(t, s, '/me');
      await t.scrollUntilVisible(find.text('Privacy policy'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Privacy policy'), findsOneWidget, reason: id);
      expect(find.text('Terms of use'), findsOneWidget, reason: id);
    }
    final policy = File('web/privacy.html').readAsStringSync(), leaving = File('web/delete-account.html').readAsStringSync();
    expect(policy, allOf(contains('Privacy policy</h1>'), contains('href="/delete-account"')));
    expect(File('web/terms.html').readAsStringSync(), allOf(contains('Terms of use</h1>'), contains('not a medical device'), contains('href="/privacy"')));
    expect(leaving, allOf(contains('Deltoid'), contains('mailto:'), contains('id="stays"')));
  });

  /// Plays the phone's side of one of our channels, and keeps what the app asked it.
  List<MethodCall> phonePlays(String name, Object? Function(MethodCall c) answer) {
    final heard = <MethodCall>[], line = MethodChannel(name), phone = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    phone.setMockMethodCallHandler(line, (c) async {
      heard.add(c);
      return answer(c);
    });
    addTearDown(() => phone.setMockMethodCallHandler(line, null));
    return heard;
  }

  testWidgets('Android is given the alarm to ring by itself, and told when it is done', (t) async {
    final has = {'notes': false, 'exact': true, 'full': true, 'loud': true};
    final heard = phonePlays('deltoid/alarm', (c) => c.method == 'check' ? has : null);
    Map last() => heard.lastWhere((c) => c.method == 'set').arguments as Map;
    final s = await fresh()
      ..enterSample('aarav');
    s.mine.alarm
      ..on = false
      ..hour = 5
      ..minute = 40
      ..move = 'squat'
      ..reps = 10;
    final router = await show(t, s, '/alarm');
    expect(last()['on'], false);
    await t.tap(find.byType(Switch));
    await settle(t);
    expect(last(), {'on': true, 'hour': 5, 'minute': 40, 'days': s.mine.alarm.days.toList()..sort(), 'done': false, 'task': '10 squats'});
    expect(heard.where((c) => c.method == 'awake'), isEmpty, reason: 'the phone rings by itself, so the screen may sleep');

    expect(find.text('One more step'), findsOneWidget);
    await press(t, find.text('Let it make a sound'));
    expect(heard.last.method, 'allow');
    expect(heard.last.arguments, 'notes');
    final sets = heard.where((c) => c.method == 'set').length;
    router.go('/ring');
    await settle(t);
    expect(heard.lastWhere((c) => c.method == 'awake').arguments, true, reason: 'the screen stays on while it rings');
    router.go('/today');
    await settle(t);
    expect(heard.lastWhere((c) => c.method == 'awake').arguments, false);
    expect(heard.where((c) => c.method == 'set').length, sets, reason: 'nothing changed, so nothing is sent');
    s.mine.alarm.lastDay = dayKey(s.now);
    s.changed();
    await settle(t);
    expect(last()['done'], true);
    await s.leave();
    await settle(t);
    expect(last()['on'], false, reason: 'logging out takes the alarm with it');
  });

  testWidgets('a watch fills in the check-in, and nothing is saved before Save', (t) async {
    phonePlays('deltoid/health', (c) => c.method == 'read' ? {'sleep': 6.4, 'steps': 11240, 'pulse': 52, 'runs': []} : 'ok');
    final s = await fresh()
      ..enterSample('aarav');
    s.mine.checks.clear();
    await show(t, s, '/checkin', size: const Size(360, 1700));
    await settle(t);
    expect(find.textContaining('Your watch filled in sleep, steps, pulse'), findsOneWidget);
    expect(s.mine.checks, isEmpty);
    await t.tap(find.text('Save'));
    await settle(t);
    final c = s.mine.checks.single;
    expect((c.sleep, c.steps, c.pulse), (6.5, 11240, 52));
  });

  testWidgets('a run from a watch is logged once, with its own time', (t) async {
    final s = await fresh()
      ..enterSample('aarav');
    s.mine.runs.clear();
    final at = DateTime.fromMillisecondsSinceEpoch(s.now.subtract(const Duration(hours: 5)).millisecondsSinceEpoch);
    final heard = phonePlays('deltoid/health', (c) => switch (c.method) { 'state' => 'ask', 'ask' => 'ok', _ => {'runs': [{'at': at.millisecondsSinceEpoch, 'km': 6.02, 'seconds': 2110, 'walk': false}]} });
    await show(t, s, '/train/run', size: const Size(360, 1700));
    await settle(t);
    expect(heard.map((c) => c.method), ['state'], reason: 'nothing is read before they say yes');
    await t.tap(find.text('Fill in from your watch'));
    await settle(t);
    await t.tap(find.textContaining(' km run'));
    await settle(t);
    await t.tap(find.text('Save run'));
    await settle(t);
    final r = s.mine.runs.single;
    expect((r.km, r.seconds, r.at), (6.0, 2110, at));
    expect(newRuns([WatchRun(at, 6.02, 2110, false)], s.mine.runs), isEmpty);
  });

  test('watch runs: copies, ones already typed in, and odd ones are left out', () {
    final at = DateTime(2026, 3, 4, 6), day = DateTime(2026, 3, 4, 21);
    WatchRun run(DateTime at, double km, [int seconds = 1800]) => WatchRun(at, km, seconds, false);
    expect(newRuns([run(at, 5), run(at.add(const Duration(minutes: 2)), 5.1)], []).length, 1, reason: 'two apps saved the same run');
    expect(newRuns([run(at, 5)], [Run(day, 5.2, 1790, 'Easy')]), isEmpty, reason: 'typed in that evening');
    expect(newRuns([run(at, 5)], [Run(day, 10, 3600, 'Easy')]).length, 1, reason: 'a different run that day');
    expect(newRuns([run(at, .1), run(at, 5, 20)], []), isEmpty);
  });

  testWidgets('logging a session compares with last time and saves', (t) async {
    final s = await fresh();
    s.enterSample('aarav');
    final before = s.mine.workouts.length, sets = s.mine.plan[0].items.fold(0, (a, i) => a + i.sets);
    await show(t, s, '/train/day/0');
    for (var i = 0; i < sets; i++) {
      await t.tap(find.textContaining('Done, set'));
      await t.pump(const Duration(milliseconds: 300));
    }
    await t.tap(find.text('Finish'));
    await settle(t);
    await t.tap(find.text('Just right'));
    await settle(t);
    expect(s.mine.workouts.length, before + 1);
    expect(s.mine.workouts.last.count, sets);
    expect(s.draft, isEmpty);
    expect(find.textContaining('beat last time'), findsOneWidget);
  });

  testWidgets('a half-logged session survives leaving the page', (t) async {
    final s = await fresh();
    s.enterSample('aarav');
    await show(t, s, '/train/day/0');
    await t.tap(find.textContaining('Done, set'));
    await t.pump(const Duration(milliseconds: 300));
    await show(t, s, '/today');
    await show(t, s, '/train/day/0');
    expect(s.draft.values.expand((x) => x).length, 1);
    expect(find.textContaining('Done, set 2'), findsOneWidget);
    await show(t, s, '/today'); // stops the rest timer
  });

  test('today’s meals hold still while you swap and rate', () async {
    final s = await fresh();
    s.enterSample('aarav');
    String text() => s.meals(s.me!, s.now).map((m) => m.items.map((i) => i.food.id).join(',')).join('|');
    final a = text();
    s.eat(s.meals(s.me!, s.now)[0].items[0].food.id, 1, 'Breakfast');
    s.rateMeal([s.meals(s.me!, s.now)[0].items[0].food.id], 'Did not like it');
    expect(text(), a);
    final again = Store()..load(roundTrip(s));
    expect(again.meals(again.me!, again.now).map((m) => m.items.map((i) => i.food.id).join(',')).join('|'), a);
  });

  test('the camera counter counts the drawn athlete for every move', () {
    for (final m in countedMoves) {
      final c = RepCounter(m);
      for (var ms = 0; ms < 2600 * 5 + 200; ms += 40) {
        final v = (ms % 2600) / 2600;
        c.add(demoFrame(m, v < .5 ? v * 2 : 2 - v * 2, ms));
      }
      expect(c.reps, 5, reason: m.id);
      expect(c.clean, 5, reason: '${m.id} ${c.faults}');
    }
  });

  testWidgets('the alarm opens by itself and stops only after the reps', (t) async {
    final s = await fresh();
    s.enterSample('aarav');
    s.clock = () => DateTime(2026, 6, 1, 6, 1); // a Monday
    s.mine.alarm
      ..on = true
      ..hour = 6
      ..minute = 0
      ..reps = 5
      ..days = {1};
    await show(t, s, '/today');
    await t.pump(const Duration(seconds: 6));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('5 push-ups to stop'), findsOneWidget);
    await press(t, find.textContaining('No camera?'));
    for (var i = 0; i < 5; i++) {
      expect(find.text('Good morning'), findsNothing);
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 1450)));
      await t.tap(find.text('Tap here once for each rep'));
      await t.pump(const Duration(milliseconds: 100));
      if (i < 4) await t.tap(find.text('Tap here once for each rep')); // too fast, ignored
      await t.pump(const Duration(milliseconds: 100));
    }
    await settle(t);
    expect(find.text('Good morning'), findsOneWidget);
    expect(s.mine.alarm.due(s.now), false);
  });

  testWidgets('a trainer request, an approval and a report go all the way round', (t) async {
    final s = await fresh();
    s.enterSample('admin');
    await show(t, s, '/admin/trainers');
    await press(t, find.text('Approve').first);
    expect(s.people.values.where((p) => p.status == 'pending').length, 1);
    s.enterSample('a5');
    s.askTrainer('meera', 'online', 'Please help');
    s.enterSample('meera');
    await show(t, s, '/clients');
    await press(t, find.text('Accept').last);
    expect(s.linkBetween('meera', 'a5')!.status, 'active');
    s.enterSample('a5');
    s.post('You are all idiots', false);
    expect(s.reports.last.reason, 'Abuse or bullying');
    s.enterSample('admin');
    await show(t, s, '/admin/reports');
    await press(t, find.text('Remove the text').first);
    expect(s.feed.any((p) => p.text.contains('idiots')), false);
    expect(s.journalOf('a5').warning, isNotEmpty);
    expect(s.audit.last.what, contains('Zoya Ali'));
  });

  test('messages are free three times, then need Premium or coaching', () async {
    final s = await fresh();
    s.enterSample('a5');
    for (var i = 0; i < 3; i++) {
      expect(s.canMessage('kabir'), true);
      s.send('kabir', 'Hello $i');
    }
    expect(s.canMessage('kabir'), false);
    s.me!.premium = true;
    expect(s.canMessage('kabir'), true);
  });

  test('colours are named in one file only', () {
    final other = [for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) if (f.path.endsWith('.dart') && !f.path.endsWith('ui/theme.dart') && RegExp(r'\bColor\(0x|Colors\.').hasMatch(f.readAsStringSync())) f.path];
    expect(other, isEmpty);
    final theme = File('lib/ui/theme.dart').readAsStringSync();
    expect(RegExp(r'0xFF[0-9A-F]{6}').allMatches(theme).map((m) => m[0]).toSet().length, 5);
  });
}
