import 'package:deltoid/content/exercises.dart';
import 'package:deltoid/content/foods.dart';
import 'package:deltoid/content/guides.dart';
import 'package:deltoid/content/muscles.dart';
import 'package:deltoid/content/sports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  ready();
    testWidgets('all teaching content on desktop', (t) async {
      final s = await fresh();
      s.enterGuest();
      final all = [
        for (final m in muscles) '/learn/muscle/${m.id}', for (final m in muscles) '/learn/muscle/${m.id}?head=${m.heads.last.id}', for (final e in exercises) '/learn/move/${e.id}', for (final g in guides) '/learn/guide/${g.id}',
        for (final l in lessons) '/learn/lesson/${l.id}', for (final r in recipes) '/fuel/recipe/${r.id}', for (final x in sportTemplates.keys) '/learn/sport/${Uri.encodeComponent(sports.firstWhere((s) => s.template == x).name)}',
        for (final x in ['pace', 'race', 'vo2', 'zones', 'max', 'protein', 'sweat']) '/tools?open=$x',
      ];
      for (final p in all) {
        final r = await show(t, s, p, size: desk);
        expect(t.takeException(), isNull, reason: p);
        expect(r.state.uri.path, Uri.parse(p).path, reason: 'guest may open $p');
      }
    });
}
