import 'dart:convert';
import 'package:deltoid/app.dart';
import 'package:deltoid/athlete/count.dart';
import 'package:deltoid/store/store.dart';
import 'package:deltoid/ui/body.dart';
import 'package:deltoid/ui/kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Store> fresh() async {
  SharedPreferences.setMockInitialValues({});
  final s = Store();
  await s.open();
  return s;
}

const phone = Size(360, 740), desk = Size(1280, 860);

Future<GoRouter> show(WidgetTester t, Store s, String path, {Size size = phone}) async {
  await t.binding.setSurfaceSize(size);
  await t.pumpWidget(DeltoidApp(s, at: path, key: UniqueKey()));
  await t.pump(const Duration(milliseconds: 800));
  return GoRouter.of(t.element(find.byType(Scaffold).first));
}

const athlete = ['/today', '/checkin', '/alarm', '/ring', '/count', '/count?move=pushup', '/train', '/train/day/0', '/train/day/99', '/train/run', '/train/bests', '/train/events', '/train/journey', '/fuel', '/fuel/foods', '/fuel/week', '/people', '/people/trainer/meera', '/people/trainer/rohit', '/people/post/p1', '/people/post/none', '/chats', '/chats/meera', '/chats/nobody', '/me', '/me/edit', '/premium', '/rules', '/tools', '/nowhere'];
const learn = ['/learn', '/learn/search', '/learn/moves', '/learn/moves?head=biceps_long', '/learn/lessons', '/learn/sports', '/learn/muscle/none', '/learn/move/none', '/learn/guide/none'];

/// Lets sheets and page changes finish. Looping figures mean pumpAndSettle never ends.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

/// Scrolls a thing to the middle of the page, then taps it.
Future<void> press(WidgetTester t, Finder f) async {
  await Scrollable.ensureVisible(t.element(f), alignment: .5);
  await t.pump(const Duration(milliseconds: 50));
  await t.tap(f);
  await settle(t);
}

/// What saving and opening the app again would give back.
Map roundTrip(Store s) => jsonDecode(jsonEncode(s.dump()));

void ready() => setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      Sound.mute = true;
      await (FontLoader('Archivo')..addFont(rootBundle.load('assets/fonts/Archivo.ttf'))).load();
      await BodyArt.load();
    });
