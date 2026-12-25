// Draws the Play Store pictures from the real app with the made-up sample people. Run: flutter test tool/store_pictures.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:deltoid/app.dart';
import 'package:deltoid/athlete/count.dart';
import 'package:deltoid/ui/body.dart';
import 'package:deltoid/ui/kit.dart';
import 'package:deltoid/ui/wordmark.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/helpers.dart';

const _pages = [('1-learn', '/learn'), ('2-muscle', '/learn/muscle/biceps'), ('3-today', '/today'), ('4-train', '/train/day/0'), ('5-food', '/fuel'), ('6-run', '/train/journey'), ('7-alarm', '/alarm'), ('8-trainers', '/people')];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Sound.mute = true;
    await (FontLoader('Archivo')..addFont(rootBundle.load('assets/fonts/Archivo.ttf'))).load();
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await BodyArt.load();
  });

  Future<void> shoot(WidgetTester t, Finder f, String name, double scale) async {
    final box = t.renderObject(f);
    RenderObject at = box;
    while (!at.isRepaintBoundary) {
      at = at.parent!;
    }
    await t.runAsync(() async {
      final image = await (at as RenderRepaintBoundary).toImage(pixelRatio: scale), png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('../store/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('feature graphic', (t) async {
    await t.binding.setSurfaceSize(const Size(1024, 500));
    await t.pumpWidget(RepaintBoundary(
        key: const Key('all'),
        child: MaterialApp(
          theme: buildTheme(), debugShowCheckedModeBanner: false,
          home: Scaffold(backgroundColor: C.blush, body: Row(children: [
            const SizedBox(width: 84),
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Wordmark(height: 62), const SizedBox(height: 30),
              Text('Know your body.\nBeat last time.', style: type(47, weight: 780, width: 114, line: 1.1, track: -1)),
            ])),
            const SizedBox(width: 210, child: BodyMap(view: 'mf', main: {'delt_front', 'delt_side'}, also: {'chest_upper', 'chest_lower', 'quad_rf', 'quad_vl', 'quad_vm'}, height: 440)),
            const SizedBox(width: 210, child: BodyMap(view: 'fb', main: {'delt_rear', 'delt_side'}, also: {'glute_max', 'lats', 'calf_lat', 'calf_med'}, height: 440)),
            const SizedBox(width: 48),
          ])),
        )));
    await settle(t);
    await shoot(t, find.byKey(const Key('all')), 'feature-1024x500', 1);
  });
  for (final (name, path) in _pages) {
    testWidgets(name, (t) async {
      debugDisableShadows = false;
      final s = await fresh()
        ..enterSample('aarav');
      s.mine.alarm.on = true;
      await t.binding.setSurfaceSize(const Size(432, 768));
      await t.pumpWidget(RepaintBoundary(key: const Key('all'), child: DeltoidApp(s, at: path)));
      await t.pump(const Duration(milliseconds: 900));
      await settle(t);
      await shoot(t, find.byKey(const Key('all')), 'screens/$name', 2.5);
      debugDisableShadows = true;
    });
  }
}
