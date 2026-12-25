import 'dart:math';

import '../content/exercises.dart';
import '../logic/training.dart';
import 'store.dart';

/// Made-up people and history, so every portal has something to show before the database exists.
void seed(Store s) {
  final now = s.now, r = Random(7);
  DateTime ago(int days, [int hour = 18, int minute = 0]) => DateTime(now.year, now.month, now.day - days, hour, minute);

  void add(Profile p) => s.people[p.id] = p..sample = true..ready = true;

  add(Profile(id: 'admin', name: 'Deltoid Admin', role: 'admin', joined: ago(200)));
  add(Profile(id: 'meera', name: 'Meera Iyer', role: 'trainer', path: 'trainer', level: 'Professional', sport: 'Olympic weightlifting', sex: 'Female', age: 33, cm: 164, kg: 61, city: 'Bengaluru', region: 'South', diet: 'Eggetarian', gear: 'Full gym', days: 4,
      bio: 'I help beginners lift their first real weights, safely.', skills: ['Strength', "Women's training", 'Fat loss'], proof: 'Strength coach certificate, level 2', status: 'approved', price: 2500, years: 9, offline: true, joined: ago(190)));
  add(Profile(id: 'kabir', name: 'Kabir Sethi', role: 'trainer', path: 'trainer', level: 'Professional', sport: 'Marathon', age: 38, cm: 176, kg: 66, city: 'Pune', region: 'West', bio: 'Running coach. From first 5K to first marathon.', skills: ['Running', 'Endurance', 'Race plans'],
      proof: 'Athletics coach certificate', status: 'approved', price: 2000, years: 12, joined: ago(170)));
  add(Profile(id: 'tenzin', name: 'Tenzin Wangmo', role: 'trainer', path: 'trainer', level: 'Professional', sport: 'Yoga', sex: 'Female', age: 41, cm: 160, kg: 55, city: 'Gangtok', region: 'East', bio: 'Movement, balance and pain-free training.', skills: ['Mobility', 'Yoga', 'Return from injury'],
      proof: 'Yoga teacher, 500 hours', status: 'approved', price: 1500, years: 15, offline: true, joined: ago(150)));
  add(Profile(id: 'farhan', name: 'Farhan Qureshi', role: 'trainer', path: 'trainer', level: 'Professional', sport: 'Bodybuilding', age: 35, cm: 178, kg: 84, city: 'Hyderabad', region: 'South', bio: 'Nutritionist. Real food, no crash diets.', skills: ['Nutrition', 'Muscle gain', 'Diabetes-friendly food'],
      proof: 'MSc Clinical Nutrition', status: 'approved', price: 1800, years: 10, joined: ago(120)));
  add(Profile(id: 'rohit', name: 'Rohit Bhalla', role: 'trainer', path: 'trainer', city: 'Delhi', bio: 'Combat sports and conditioning.', skills: ['Boxing', 'Conditioning'], proof: 'Boxing coach diploma', status: 'pending', price: 2200, years: 6, joined: ago(3)));
  add(Profile(id: 'lata', name: 'Lata Deshmukh', role: 'trainer', path: 'trainer', sex: 'Female', city: 'Nagpur', region: 'West', bio: 'Strength for women over 40.', skills: ["Women's training", 'Strength'], proof: 'Personal trainer certificate', status: 'pending', price: 1200, years: 4, joined: ago(1)));

  // Meera's clients: 3 in person, 10 online.
  const names = [
    ('aarav', 'Aarav Nair', 'Male', 27, 174, 71, 'Build muscle', 'Eggetarian', 'offline'), ('sana', 'Sana Khan', 'Female', 24, 162, 58, 'Get fitter', 'Everything', 'offline'), ('dev', 'Dev Malhotra', 'Male', 41, 172, 88, 'Lose fat', 'Vegetarian', 'offline'),
    ('isha', 'Isha Rao', 'Female', 29, 158, 54, 'Build muscle', 'Vegetarian', 'online'), ('vikram', 'Vikram Joshi', 'Male', 34, 180, 79, 'Get fitter', 'Everything', 'online'), ('neha', 'Neha Gill', 'Female', 31, 167, 66, 'Lose fat', 'Eggetarian', 'online'),
    ('arjun', 'Arjun Das', 'Male', 22, 176, 63, 'Build muscle', 'Everything', 'online'), ('pooja', 'Pooja Menon', 'Female', 38, 160, 62, 'Recover', 'Vegetarian', 'online'), ('imran', 'Imran Shaikh', 'Male', 30, 171, 74, 'Get fitter', 'Everything', 'online'),
    ('ritu', 'Ritu Bora', 'Female', 26, 155, 50, 'Build muscle', 'Everything', 'online'), ('manav', 'Manav Shah', 'Male', 45, 169, 81, 'Lose fat', 'Jain', 'online'), ('leela', 'Leela Thomas', 'Female', 35, 165, 60, 'Get fitter', 'Everything', 'online'),
    ('karan', 'Karan Bedi', 'Male', 28, 183, 90, 'Build muscle', 'Eggetarian', 'online'),
  ];
  const plate = [('moong_chilla', 1.5, 'Breakfast'), ('roti', 2.0, 'Lunch'), ('toor_dal', 1.5, 'Lunch'), ('banana', 1.0, 'Before training'), ('paneer_plain', 1.0, 'Dinner'), ('white_rice', 1.0, 'Dinner')];
  for (final (i, n) in names.indexed) {
    final (id, name, sex, age, cm, kg, goal, diet, kind) = n;
    final slipping = i == 5 || i == 10; // two people who have gone quiet
    final p = Profile(id: id, name: name, sex: sex, age: age, cm: cm.toDouble(), kg: kg.toDouble(), goal: goal, diet: diet, level: i % 3 == 0 ? 'Intermediate' : 'Beginner', days: 3 + i % 2, city: 'Bengaluru', region: 'South', premium: i < 6, joined: ago(140 - i * 9), seen: ago(slipping ? 11 : i % 4, 8), sport: id == 'vikram' ? 'Half marathon' : 'General gym training');
    add(p);
    final j = s.journals[id] = Journal(plan: buildPlan(days: p.days, gear: 'Full gym', level: p.level), planBy: 'meera', points: 180 + r.nextInt(400));
    final slots = weekSlots[p.days]!;
    final base = {for (final e in exercises) e.id: e.bodyweight ? 0.0 : (p.kg * switch (e.move) { 'squat' => .7, 'hinge' || 'sumo' => .85, 'front_squat' || 'hack_squat' => .55, 'good_morning' => .3, 'supported_row' => .4, 'db_row' => .25, 'rdl' => .65, 'thrust' => .8, 'leg_press' => 1.2, 'bench' => .55, 'row' => .45, 'press' => .35, 'pulldown' => .5, 'seated_row' => .5, _ => .16 } * (sex == 'Female' ? .72 : 1) / 2.5).round() * 2.5};
    for (var d = 56; d >= (slipping ? 12 : 1); d--) {
      final at = ago(d, 7 + i % 12), idx = slots.indexOf(at.weekday), week = (56 - d) ~/ 7;
      if (idx >= 0 && r.nextDouble() > (slipping ? .5 : .12)) {
        j.workouts.add(Workout(at, j.plan[idx].title, {
          for (final it in j.plan[idx].items)
            it.ex: [for (var k = 0; k < it.sets; k++) SetEntry(max(0, base[it.ex]! + (base[it.ex]! > 30 ? week ~/ 2 * 2.5 : 0)), repRange(exerciseById[it.ex]!).$1 + (week % 2) * 2 - (k == it.sets - 1 ? 1 : 0))],
        }, i == 3 && d < 4 ? 'Too hard' : 'Just right'));
      }
      if (d % 7 == 0) j.weights.add((at, p.kg + (goal == 'Lose fat' ? 3.2 * d / 56 : goal == 'Build muscle' ? -1.8 * d / 56 : 0) + r.nextDouble() * .5 - .25));
      if (d < 15) {
        j.checks.add(CheckIn(at, 5.5 + r.nextInt(6) * .5, 1 + r.nextInt(4), 2 + r.nextInt(4), 4000 + r.nextInt(70) * 100, 58 + r.nextInt(14)));
        for (final (f, q, slot) in plate) {
          if (diet == 'Jain' && f == 'banana') continue;
          j.ate.add(Ate(at, f, q, slot));
        }
      }
    }
    s.links.add(Link('meera', id, kind, 'active', p.joined.add(const Duration(days: 2)), '', id == 'dev' ? 'Old knee pain. Keep lunges light.' : ''));
  }

  final a = s.journals['aarav']!;
  for (final (d, km, pace, kind) in const [(50, 5.0, 372, 'Easy'), (43, 5.0, 361, 'Easy'), (36, 6.0, 366, 'Easy'), (29, 5.0, 342, 'Hard'), (22, 7.0, 362, 'Easy'), (15, 8.0, 358, 'Long'), (9, 5.0, 331, 'Hard'), (4, 9.0, 356, 'Long')]) {
    a.runs.add(Run(ago(d, 6), km, (km * pace).round(), kind));
  }
  a.goal = Goal('10k', ago(21), ago(-35), 'Under 55 minutes');
  a.coachNote = 'Great month. Keep the squat slow on the way down.';
  a.read.addAll(['muscle:biceps', 'guide:hypertrophy']);
  a.follows.addAll(['meera', 'kabir']);
  final v = s.journals['vikram']!;
  for (var w = 8; w > 0; w--) {
    v.runs.add(Run(ago(w * 7 - 1, 6), 8 + (8 - w) * 1.2, ((8 + (8 - w) * 1.2) * (352 - (8 - w) * 3)).round(), 'Long'));
  }
  v.goal = Goal('half', ago(40), ago(-44), 'Finish strong');

  // Two people asking Meera to coach them.
  for (final (id, name, note, sex) in const [('yash', 'Yash Pillai', 'I want to deadlift without back pain.', 'Male'), ('anita', 'Anita Kaul', 'New to the gym. Need a simple plan.', 'Female')]) {
    add(Profile(id: id, name: name, sex: sex, joined: ago(2), city: 'Bengaluru'));
    s.links.add(Link('meera', id, 'online', 'asked', ago(1), note));
  }
  // Athletes with no coach, so admin sees real gaps.
  for (final (i, n) in const ['Gaurav Sinha', 'Mitali Roy', 'Joseph Dsouza', 'Harpreet Kaur', 'Nikhil Reddy', 'Zoya Ali', 'Suresh Patil', 'Divya Pant'].indexed) {
    add(Profile(id: 'a$i', name: n, path: i.isEven ? 'learn' : 'coach', joined: ago(i * 6 + 1), seen: ago(min(i * 3, i * 6 + 1))));
  }
  s.links.add(Link('kabir', 'a1', 'online', 'active', ago(40)));
  s.links.add(Link('farhan', 'a3', 'online', 'active', ago(25)));

  var k = 0;
  void msg(String f, String t, String x, int d, int h, [bool seen = true]) => s.messages.add(Msg('m${k++}', f, t, x, ago(d, h), seen: seen));
  msg('aarav', 'meera', 'Squats felt solid today. 3 sets done.', 3, 19);
  msg('meera', 'aarav', 'Good. Stay at this weight until all sets hit 8.', 3, 20);
  msg('aarav', 'meera', 'Should I run the day after legs?', 1, 9);
  msg('meera', 'aarav', 'Yes, easy pace only. 30 minutes.', 1, 10, false);
  msg('isha', 'meera', 'Session felt too hard: Lower A', 1, 18, false);
  msg('neha', 'meera', 'Sorry, busy two weeks. Can we restart?', 1, 21, false);
  msg('meera', 'dev', 'Remember the 10 minute walk after dinner.', 2, 12);

  for (final (c, d, h, kind) in const [('aarav', 0, 19, 'In person'), ('isha', 1, 8, 'Video call'), ('vikram', 1, 18, 'Video call'), ('sana', 2, 7, 'In person'), ('karan', 3, 19, 'Video call')]) {
    s.bookings.add(Booking('b${k++}', 'meera', c, ago(-d, h), 60, kind, 'booked', kind == 'Video call' ? 'https://meet.example.com/deltoid-$c' : ''));
  }
  s.bookings.add(Booking('b${k++}', 'meera', 'leela', ago(-4, 18), 30, 'Video call', 'asked'));

  s.posts.addAll([
    Post('p1', 'meera', 'Weekly question time. Ask me anything about your first pull-up.', ago(0, 8), question: true, likes: {'aarav', 'isha', 'a1'}, replies: [Reply('r1', 'ritu', 'I can hang for 20 seconds. What next?', ago(0, 9)), Reply('r2', 'meera', 'Slow lowering. 5 sets of 1, take 5 seconds down.', ago(0, 10))]),
    Post('p2', 'kabir', 'Easy run rule: if you cannot chat, slow down. Yes, even slower.', ago(1, 7), likes: {'vikram', 'aarav', 'a3', 'a5'}),
    Post('p3', 'aarav', '5K in 27:35 today. Nearly a minute faster than last month!', ago(9, 8), likes: {'meera', 'kabir', 'sana'}, replies: [Reply('r3', 'sana', 'So good!', ago(9, 9))]),
    Post('p4', 'farhan', 'Dal alone is not enough protein. Two katoris of dal is about 19 g. Add curd, paneer, soya or eggs.', ago(2, 13), likes: {'manav', 'pooja', 'a4'}),
    Post('p5', 'a6', 'Only losers skip leg day. You are pathetic.', ago(1, 22)),
    Post('p6', 'tenzin', 'Stiff hips? 90 seconds a side in a deep lunge, after training, not before.', ago(3, 17), likes: {'leela'}),
  ]);
  s.reports.addAll([
    Report('r1', 'auto', 'a6', 'Abuse or bullying', 'Only losers skip leg day. You are pathetic.', 'Post', 'p5', ago(1, 22)),
    Report('r2', 'a3', 'a4', 'Unsafe advice', 'Dry fast for 3 days before the weigh-in, it works.', 'Message', 'none', ago(2, 15)),
    Report('r3', 'a5', 'a0', 'Spam', 'Best supplements, message me for rates.', 'Post', 'none', ago(8, 11), 'removed'),
  ]);
  s.audit.addAll([Audit(ago(30, 11), 'Deltoid Admin', 'Approved trainer Farhan Qureshi'), Audit(ago(8, 12), 'Deltoid Admin', 'Removed a post by Gaurav Sinha. Reason: Spam')]);
}
