// Draws screens to PNG without a browser. Run: SHOTS=/some/folder flutter test tool/shots.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:deltoid/content/exercises.dart';
import 'package:deltoid/logic/figure.dart';
import 'package:deltoid/ui/body.dart';
import 'package:deltoid/ui/figure_view.dart';
import 'package:deltoid/ui/kit.dart';
import 'package:deltoid/app.dart';
import 'package:deltoid/athlete/count.dart';
import 'package:deltoid/store/store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> fonts() async {
  await (FontLoader('Archivo')..addFont(rootBundle.load('assets/fonts/Archivo.ttf'))).load();
  final m = File('${Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/development/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(m.readAsBytesSync())))).load();
}

Future<void> snap(WidgetTester t, String name, {double scale = 1.5}) async {
  final b = t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
  await t.runAsync(() async {
    final img = await b.toImage(pixelRatio: scale);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    File('${Platform.environment['SHOTS'] ?? '/tmp'}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Widget frame(Widget child) => RepaintBoundary(key: const Key('shot'), child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Scaffold(body: child)));

void main() {
  testWidgets('moves', (t) async {
    await fonts();
    await t.binding.setSurfaceSize(const Size(1500, 580));
    final one = {for (final e in exercises.reversed) e.move: e}.values.toList().reversed.toList();
    for (final (n, part) in [one.take(28).toList(), one.skip(28).toList()].indexed) {
      await t.pumpWidget(frame(Wrap(children: [
        for (final e in part)
          SizedBox(width: 250, height: 112, child: Column(children: [
            Text('${e.move}: ${e.name}', style: type(10, line: 1.2), maxLines: 1),
            Row(children: [
              for (final (wrong, at) in [(false, 0.0), (false, 1.0), if (moves[e.move]!.badB != null) (true, 1.0)]) SizedBox(width: 82, child: FigureView(e, at: at, wrong: wrong, height: 90)),
            ]),
          ])),
      ])));
      await t.pump();
      await snap(t, 'moves$n');
    }
  });

  testWidgets('one', (t) async {
    await fonts();
    await t.binding.setSurfaceSize(const Size(900, 300));
    await t.pumpWidget(frame(Row(children: [for (final e in ['lateral_raise', 'cable_fly', 'squat']) Expanded(child: FigureView(exerciseById[e]!, at: .5, height: 300))])));
    await snap(t, 'one', scale: 1);
  });

  testWidgets('body', (t) async {
    await fonts();
    await t.runAsync(BodyArt.load);
    await t.binding.setSurfaceSize(const Size(1400, 560));
    await t.pumpWidget(frame(const Row(children: [
      Expanded(child: BodyMap(view: 'mf', main: {'biceps_long', 'delt_side'}, also: {'chest_upper'}, height: 540)),
      Expanded(child: BodyMap(view: 'mb', main: {'triceps_long'}, also: {'lats'}, height: 540)),
      Expanded(child: BodyMap(view: 'ff', main: {'quad_rf'}, also: {'abs'}, height: 540)),
      Expanded(child: BodyMap(view: 'fb', main: {'glute_max'}, also: {'ham_long'}, height: 540)),
      Expanded(child: BodyMap(view: 'mf', main: {'biceps_long'}, also: {'biceps_short'}, zoom: {'biceps_long', 'biceps_short'}, height: 540)),
    ])));
    await t.pumpAndSettle();
    await snap(t, 'body', scale: 1);
  });

  // One run draws many sheets. SETS="name|390x844|0|aarav:/today guest:/learn;wide|1200x860|700|meera:/clients"
  // Each set: file name, page size, how far to scroll, then who:path for each page.
  final sets = (Platform.environment['SETS'] ?? '').split(';').where((x) => x.contains('|')).map((x) => x.split('|')).toList();
  for (final [name, size, down, pages] in sets) {
    testWidgets('sheet $name', (t) async {
      await fonts();
      Sound.mute = true;
      await t.runAsync(BodyArt.load);
      final list = pages.split(' '), wh = size.split('x').map(double.parse).toList(), scroll = double.parse(down);
      await t.binding.setSurfaceSize(Size(wh[0] * list.length + 14 * (list.length - 1), wh[1]));
      final stores = <Store>[];
      for (final p in list) {
        // ignore: invalid_use_of_visible_for_testing_member
        SharedPreferences.setMockInitialValues({});
        final s = Store();
        await s.open();
        final who = p.substring(0, p.indexOf(':'));
        who == 'guest' ? s.enterGuest() : s.enterSample(who);
        stores.add(s);
      }
      await t.pumpWidget(RepaintBoundary(key: const Key('shot'), child: Directionality(textDirection: TextDirection.ltr, child: ColoredBox(color: C.ink(1), child: Row(children: [
        for (final (i, p) in list.indexed) Padding(padding: EdgeInsets.only(left: i == 0 ? 0 : 14), child: SizedBox(width: wh[0], height: wh[1], child: MediaQuery(data: MediaQueryData(size: Size(wh[0], wh[1])), child: DeltoidApp(stores[i], at: p.substring(p.indexOf(':') + 1))))),
      ])))));
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
      if (scroll > 0) {
        for (final s in t.stateList<ScrollableState>(find.byType(Scrollable))) {
          if (s.position.axis == Axis.vertical && s.position.maxScrollExtent > 0) s.position.jumpTo(scroll.clamp(0, s.position.maxScrollExtent));
        }
        await t.pump(const Duration(milliseconds: 300));
      }
      await snap(t, name, scale: 1);
    });
  }
}
