import 'package:deltoid/content/sports.dart';
import 'package:deltoid/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  ready();
    testWidgets('every athlete page on desktop', (t) async {
      final s = await fresh();
      s.enterSample('aarav');
      for (final p in [...athlete, ...learn, for (final e in events) '/train/event/${e.id}']) {
        await show(t, s, p, size: desk);
        expect(t.takeException(), isNull, reason: p);
        expect(find.byType(Text), findsWidgets, reason: p);
      }
    });
    testWidgets('every trainer and admin page on desktop', (t) async {
      final s = await fresh();
      s.enterSample('meera');
      for (final p in ['/clients', '/clients/aarav', '/clients/neha', '/clients/nobody', '/schedule', '/chats', '/chats/isha', '/today', '/train', '/fuel', '/people', '/people/trainer/meera', '/me', '/me/edit', '/learn']) {
        await show(t, s, p, size: desk);
        expect(t.takeException(), isNull, reason: p);
      }
      for (final tab in ['Plan', 'Food', 'Notes']) {
        await show(t, s, '/clients/dev', size: desk);
        await t.tap(find.text(tab));
        await t.pump(const Duration(milliseconds: 700));
        expect(t.takeException(), isNull, reason: 'client $tab');
      }
      s.enterSample('admin');
      for (final p in ['/admin', '/admin/people', '/admin/reports', '/admin/trainers', '/people', '/learn', '/me']) {
        await show(t, s, p, size: desk);
        expect(t.takeException(), isNull, reason: p);
      }
    });
    testWidgets('front door on desktop', (t) async {
      final s = await fresh();
      for (final p in ['/', '/login', '/join', '/join?as=trainer', '/rules']) {
        await show(t, s, p, size: desk);
        expect(t.takeException(), isNull, reason: p);
      }
    });
}
