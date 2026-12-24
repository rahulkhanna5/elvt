import 'dart:convert';
import 'dart:io';

import 'package:deltoid/content/exercises.dart';
import 'package:deltoid/content/foods.dart';
import 'package:deltoid/content/guides.dart';
import 'package:deltoid/content/muscles.dart';
import 'package:deltoid/content/sports.dart';
import 'package:deltoid/logic/figure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final heads = {for (final m in muscles) for (final h in m.heads) h.id};

  test('every muscle link points at something real', () {
    expect(heads.length, [for (final m in muscles) ...m.heads].length, reason: 'duplicate head id');
    for (final m in muscles) {
      expect(m.setsLow < m.setsHigh, true, reason: m.id);
      for (final h in m.heads) {
        for (final e in h.best) {
          expect(exerciseById, contains(e), reason: '${h.id} -> $e');
        }
        expect(exercisesFor(h.id), isNotEmpty, reason: 'no exercise trains ${h.id}');
      }
    }
  });

  test('every exercise targets real heads, moves, and shows a right and wrong way', () {
    expect(exerciseById.length, exercises.length, reason: 'duplicate exercise id');
    for (final e in exercises) {
      expect(e.main, isNotEmpty, reason: e.id);
      for (final h in [...e.main, ...e.also]) {
        expect(heads, contains(h), reason: '${e.id} -> $h');
      }
      expect(e.main.toSet().intersection(e.also.toSet()), isEmpty, reason: e.id);
      expect(moves, contains(e.move), reason: e.id);
      expect(e.how.length, greaterThanOrEqualTo(3), reason: e.id);
      expect(e.wrong, isNotEmpty, reason: e.id);
      expect(RegExp(r'\d').hasMatch(e.reps), true, reason: e.id);
    }
  });

  test('every head can be shown on the body map', () {
    final map = jsonDecode(File('assets/body/body.json').readAsStringSync()) as Map;
    final drawn = {for (final v in map.values) for (final r in v) r[0] as String};
    for (final h in heads) {
      final seen = drawn.contains(h) || drawn.contains(coveredBy[h]);
      expect(seen, true, reason: '$h is not on the map');
    }
    for (final r in drawn.where((r) => r.isNotEmpty)) {
      expect(heads, contains(r), reason: 'map region $r has no page');
    }
  });

  test('guides and lessons link up and stay short', () {
    for (final g in guides) {
      expect(guideGroups, contains(g.group), reason: g.id);
      for (final n in g.next) {
        expect(guideById, contains(n), reason: '${g.id} -> $n');
      }
      for (final (_, points) in g.parts) {
        for (final p in points) {
          expect(p.split(' ').length, lessThanOrEqualTo(22), reason: '${g.id}: $p');
        }
      }
    }
    expect(lessons.length, greaterThanOrEqualTo(20));
  });

  test('foods add up', () {
    expect(foods.length, greaterThanOrEqualTo(100));
    expect(foodById.length, foods.length);
    for (final f in foods) {
      final sum = f.protein * 4 + f.carbs * 4 + f.fat * 9;
      expect((sum - f.kcal).abs(), lessThanOrEqualTo(f.kcal * .15 + 4), reason: '${f.name}: ${f.kcal} vs $sum');
      expect('vdem', contains(f.diet));
    }
    for (final r in recipes) {
      expect(foodById, contains(r.foodId), reason: r.id);
    }
  });

  test('sports and events line up', () {
    expect(sports.length, greaterThanOrEqualTo(100));
    expect(sportByName.length, sports.length, reason: 'duplicate sport');
    for (final s in sports) {
      expect(sportTemplates, contains(s.template), reason: s.name);
    }
    for (final e in events) {
      expect(e.stages.fold(0.0, (t, s) => t + s.$2), closeTo(1, .001), reason: e.id);
      for (final l in e.learn) {
        expect(guideById, contains(l), reason: '${e.id} -> $l');
      }
    }
  });
}
