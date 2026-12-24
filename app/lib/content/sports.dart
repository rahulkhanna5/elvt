/// 100+ sports, each tied to a fuelling and training template.
/// name | template | effort (MET, rough session average)
const _sports = '''
Cricket, batting|mixed|5.5
Cricket, fast bowling|power|6.5
Cricket, spin bowling|mixed|5
Cricket, wicketkeeping|mixed|5.5
Gully cricket|mixed|5
Football|team|8
Futsal|team|8.5
Hockey|team|8
Basketball|team|7.5
3x3 basketball|team|8
Volleyball|power|5.5
Beach volleyball|power|7
Throwball|mixed|4.5
Handball|team|8
Rugby sevens|team|9
Rugby union|team|8.3
Kabaddi|combat|7.5
Kho kho|team|8.5
Atya patya|team|7.5
Langdi|power|7
Ultimate frisbee|team|8
Netball|team|7
Lagori, seven stones|mixed|6
Gilli danda|mixed|5
Mud wrestling, kushti|combat|8
Freestyle wrestling|combat|8
Greco-Roman wrestling|combat|8
Mallakhamb|strength|7
Rope mallakhamb|strength|7
Kalaripayattu|combat|8
Silambam|combat|7
Gatka|combat|6.5
Thang-ta|combat|6.5
Boxing|combat|9
Kickboxing|combat|9
Muay Thai|combat|9.5
Judo|combat|9
Karate|combat|8.5
Taekwondo|combat|8.5
Brazilian jiu-jitsu|combat|8
Mixed martial arts|combat|9.5
Fencing|racket|6
Sambo|combat|8.5
Arm wrestling|strength|4
100 m sprint|power|8.5
200 m sprint|power|8.5
400 m sprint|power|9
800 m run|endurance|10
1500 m run|endurance|10.5
5K run|endurance|9.8
10K run|endurance|10
Half marathon|endurance|10
Marathon|endurance|10
Ultra running|endurance|8.5
Trail running|endurance|9
Race walking|endurance|6.5
Hurdles|power|8.5
Steeplechase|endurance|10
Long jump|power|6
High jump|power|6
Triple jump|power|6
Pole vault|power|6
Shot put|strength|4.5
Discus|strength|4.5
Javelin|power|5.5
Hammer throw|strength|4.5
Decathlon|mixed|7.5
Swimming, sprint|power|9.5
Swimming, distance|endurance|8.5
Open water swimming|endurance|8.5
Water polo|team|10
Diving|power|4
Triathlon|endurance|9.5
Duathlon|endurance|9.5
Road cycling|endurance|8.5
Track cycling|power|10
Mountain biking|endurance|8.5
Rowing|endurance|9
Dragon boat|endurance|8.5
Vallam kali, snake boat|endurance|8.5
Canoeing|endurance|8
Kayaking|endurance|7
Sailing|mixed|4
Surfing|mixed|5
Badminton|racket|7
Tennis|racket|7.5
Table tennis|racket|5
Squash|racket|9
Pickleball|racket|5.5
Padel|racket|6.5
Ball badminton|racket|6.5
Roller skating|mixed|7
Speed skating|power|9
Skateboarding|mixed|5
Olympic weightlifting|strength|6
Powerlifting|strength|5.5
Bodybuilding|strength|5.5
CrossFit|mixed|8.5
Hybrid fitness race|mixed|9
Calisthenics|strength|6.5
Strongman|strength|7
General gym training|strength|5
Artistic gymnastics|strength|6
Rhythmic gymnastics|mind|5
Yoga|mind|3
Power yoga|mind|4
Pilates|mind|3.5
Dance fitness|mixed|6.5
Bharatanatyam|mind|5.5
Bhangra|mixed|7
Garba|mixed|6
Sport climbing|strength|7.5
Bouldering|strength|7.5
Mountaineering|endurance|7.5
Trekking|endurance|6.5
Golf|precision|4.3
Archery|precision|4
Shooting|precision|2.5
Billiards and snooker|precision|2.5
Bowling|precision|3.8
Chess boxing|combat|6
Horse riding|mixed|5.5
Polo|mixed|7
Army fitness test|mixed|8.5
Police physical test|mixed|8.5
''';

class SportTemplate {
  final String id, name, line;

  /// Grams of carbs per kg of body weight on easy, normal and hard days.
  final (double, double, double) carbs;
  final double protein;
  final List<String> fuel, water, recover, train;
  const SportTemplate(this.id, this.name, this.line, this.carbs, this.protein, this.fuel, this.water, this.recover, this.train);
}

const sportTemplates = {
  'endurance': SportTemplate('endurance', 'Endurance', 'Long and steady. Carbs decide the day.', (4, 6, 8), 1.5,
      ['Carb load for events over 90 minutes', '30 to 60 g carbs an hour after the first hour'], ['400 to 800 ml an hour', 'Salt if longer than 60 minutes'],
      ['Carbs and protein within 2 hours', 'Easy day after every hard day'], ['80 percent easy, 20 percent hard', '2 strength sessions a week']),
  'power': SportTemplate('power', 'Speed and power', 'Short, explosive, fully rested.', (3.5, 5, 6), 1.8,
      ['Carbs 2 to 3 hours before', 'No carb loading needed'], ['500 ml in the 2 hours before', 'Sip between efforts'],
      ['48 hours between full-speed days', '8 to 9 hours of sleep'], ['Sprint or jump while fresh', 'Heavy lifts twice a week']),
  'strength': SportTemplate('strength', 'Strength', 'Heavy work, long rests.', (3, 4.5, 5.5), 1.9,
      ['Carbs and 20 to 40 g protein before', 'Creatine 3 to 5 g daily'], ['500 to 700 ml an hour'],
      ['48 to 72 hours per muscle', 'Easy week every 6 to 8 weeks'], ['Main lift at 3 to 6 reps', 'Extra sets at 8 to 12 reps']),
  'combat': SportTemplate('combat', 'Combat and contact', 'Hard bursts with body contact.', (4, 5.5, 7), 1.9,
      ['Carbs between bouts: dates, banana', 'Make weight slowly, under 1 percent a week'], ['Weigh in and out of every session', 'Never use sweat suits'],
      ['Neck and shoulder care', 'No sparring with a headache. Get checked'], ['2 strength days', '2 interval days', 'Neck and grip work all year']),
  'team': SportTemplate('team', 'Team field and court', 'Repeated sprints for over an hour.', (4, 6, 7.5), 1.7,
      ['Raise carbs the day before a match', 'Snack at half-time'], ['500 ml before, 150 to 250 ml at each break'],
      ['Light movement the next day', 'Hamstring and groin work weekly'], ['Repeat sprints once a week', '2 full-body lifts']),
  'mixed': SportTemplate('mixed', 'Mixed effort', 'Skill, bursts and long hours.', (3.5, 5, 6.5), 1.7,
      ['Small snacks through a long day', 'Protein at every meal'], ['Shade and salt in summer', '400 to 700 ml an hour'],
      ['Shoulder and hip mobility', 'Track total days in a row'], ['2 strength days', '1 interval day', 'Skill work most days']),
  'racket': SportTemplate('racket', 'Racket', 'Quick feet, repeated swings.', (3.5, 5.5, 7), 1.6,
      ['Banana or idli between matches', 'Carbs at changeovers if over 90 minutes'], ['Drink at every changeover'],
      ['Forearm and shoulder care', 'Calf raises weekly'], ['Lunges and calf work', 'Train both sides of the body']),
  'mind': SportTemplate('mind', 'Movement and control', 'Balance, range and grace.', (3, 4, 5), 1.4,
      ['Light meal 2 hours before', 'Do not under-eat for looks'], ['Sip as needed'],
      ['Strength through full range', 'Watch for low energy signs'], ['2 strength days', 'Daily mobility']),
  'precision': SportTemplate('precision', 'Precision', 'Calm hands, long focus.', (3, 3.5, 4), 1.4,
      ['Steady meals, avoid sugar spikes', 'Go easy on caffeine'], ['Small, regular sips'],
      ['Posture breaks each hour', 'Good sleep for focus'], ['Core and upper back work', '3 easy cardio sessions']),
};

class Sport {
  final String name, template;
  final double met;
  const Sport(this.name, this.template, this.met);
  SportTemplate get plan => sportTemplates[template]!;
}

final sports = _sports.trim().split('\n').map((l) {
  final c = l.split('|');
  return Sport(c[0], c[1], double.parse(c[2]));
}).toList();
final sportByName = {for (final s in sports) s.name: s};

/// A goal event. Stage shares add up to 1.
class GoalEvent {
  final String id, name, kind, line, unit;
  final int minWeeks;
  final double km;
  final List<(String, double, List<String>)> stages;
  final List<String> learn, track;
  const GoalEvent(this.id, this.name, this.kind, this.line, this.minWeeks, this.stages, this.learn, this.track, {this.km = 0, this.unit = 'time'});
}

const _runStages = [
  ('Base', .4, ['3 to 4 easy runs a week', 'One longer run, a little further each week', '2 short strength sessions']),
  ('Build', .3, ['Add one tempo or interval run', 'Keep the long run', 'Practise fuel on the long run']),
  ('Sharpen', .18, ['Some running at race pace', 'Hold distance steady', 'Rehearse kit and breakfast']),
  ('Taper', .12, ['Cut distance by about half', 'Keep a few fast minutes', 'Sleep more']),
];

const events = <GoalEvent>[
  GoalEvent('5k', '5K race', 'Running', 'A great first race.', 6, _runStages, ['pace', 'easyhard', 'vo2', 'race_day'], ['Easy pace', '5K time', 'Weekly km'], km: 5),
  GoalEvent('10k', '10K race', 'Running', 'Speed meets stamina.', 8, _runStages, ['threshold', 'pace', 'runner_strength', 'race_day'], ['Tempo pace', '10K time', 'Weekly km'], km: 10),
  GoalEvent('half', 'Half marathon', 'Running', '21.1 km of patience.', 12, _runStages, ['easyhard', 'threshold', 'race_fuel', 'taper'], ['Long run', 'Threshold pace', 'Weekly km'], km: 21.1),
  GoalEvent('marathon', 'Marathon', 'Running', '42.2 km. Respect it.', 16, _runStages, ['race_fuel', 'taper', 'economy', 'runner_strength'], ['Long run', 'Weekly km', 'Fuel per hour'], km: 42.2),
  GoalEvent('forces', 'Army or police physical', 'Test', '1.6 km run, push-ups, pull-ups and sit-ups.', 8, [
    ('Base', .4, ['3 easy runs', 'Push-ups and pull-ups, 4 easy sets daily', '2 full-body lifts']),
    ('Build', .35, ['400 m repeats, 6 to 8 times', 'Practise each test once a week', 'Add grip work']),
    ('Test ready', .15, ['Full mock test every 10 days', 'Work on your weakest event']),
    ('Fresh', .1, ['Halve the work', 'No new exercises']),
  ], ['vo2', 'overload', 'pace', 'recovery'], ['1.6 km time', 'Max push-ups', 'Max pull-ups'], km: 1.6),
  GoalEvent('powerlifting', 'Powerlifting meet', 'Strength', 'Squat, bench, deadlift. Nine attempts.', 10, [
    ('Volume', .4, ['5 to 8 reps, 4 to 5 sets', 'Fix weak points']),
    ('Strength', .35, ['3 to 5 reps, heavier', 'Practise pauses and commands']),
    ('Peak', .15, ['Singles at 90 percent and up', 'Choose your openers']),
    ('Meet week', .1, ['Very light practice', 'Open with a weight you can triple']),
  ], ['strength', 'overload', 'recovery', 'sleep'], ['Squat', 'Bench press', 'Deadlift'], unit: 'kg'),
  GoalEvent('hybrid', 'Hybrid fitness race', 'Mixed', '8 km of running broken up by strength stations.', 10, [
    ('Base', .4, ['3 easy runs', '3 full-body lifts', 'Learn each station']),
    ('Build', .35, ['Run straight after leg work', 'Sled, lunge and row practice']),
    ('Simulate', .15, ['Half race once a week', 'Practise pacing']),
    ('Taper', .1, ['Halve the volume', 'Keep it sharp']),
  ], ['energy', 'threshold', 'runner_strength', 'race_fuel'], ['1 km pace when tired', 'Lunge distance', 'Race time'], km: 8),
  GoalEvent('kabaddi', 'Kabaddi tournament', 'Team', 'Raids, tackles and a full day of matches.', 8, [
    ('Base', .35, ['Full-body strength, 3 days', 'Easy cardio, 2 days', 'Neck and groin work']),
    ('Build', .35, ['30 second raid intervals', 'Heavy hinges and carries']),
    ('Match ready', .2, ['Back-to-back practice games', 'Practise snacks between matches']),
    ('Fresh', .1, ['Short, fast sessions', 'Sleep and carbs']),
  ], ['energy', 'injury', 'hydration', 'strength'], ['30 m sprint', 'Deadlift', 'Body weight'], unit: 'kg'),
  GoalEvent('cricket', 'Cricket season', 'Team', 'Stay fast and unhurt for months.', 8, [
    ('Base', .4, ['Full-body strength, 3 days', 'Easy runs, 2 days']),
    ('Speed', .3, ['20 m sprints and turns', 'Shoulder care every session']),
    ('Bowling and batting load', .2, ['Add overs slowly each week', 'Power lifts, low reps']),
    ('Season', .1, ['1 to 2 strength days', 'Rest after long days']),
  ], ['warmup', 'injury', 'hydration', 'frequency'], ['20 m sprint', 'Overs bowled', 'Squat'], unit: 'kg'),
  GoalEvent('cyclathon', '100 km cyclathon', 'Cycling', 'A long day in the saddle.', 10, [
    ('Base', .45, ['3 easy rides', 'One long ride, growing weekly']),
    ('Build', .3, ['Climbs or 10 minute hard blocks', 'Practise eating on the bike']),
    ('Sharpen', .15, ['Ride 80 km once', 'Check bike fit and spares']),
    ('Taper', .1, ['Halve the distance', 'Two short, quick rides']),
  ], ['race_fuel', 'zones', 'hydration', 'taper'], ['Long ride', 'Average speed', 'Weekly km'], km: 100),
  GoalEvent('physique', 'Physique or bodybuilding show', 'Strength', 'Months of muscle, weeks of detail.', 16, [
    ('Build', .4, ['10 to 20 sets a muscle, weekly', 'Slight calorie surplus']),
    ('Lean down', .4, ['Lose about 0.5 to 1 percent a week', 'Keep the weights heavy']),
    ('Pose and polish', .12, ['Daily posing', 'Bring up weak points']),
    ('Show week', .08, ['No extreme water or salt cuts', 'Rest and rehearse']),
  ], ['hypertrophy', 'recomp', 'reds', 'protein'], ['Waist', 'Body weight', 'Main lifts'], unit: 'kg'),
  GoalEvent('trek', 'Himalayan trek', 'Outdoor', 'Hours uphill with a pack.', 8, [
    ('Base', .4, ['Walk 45 minutes, 4 days', 'Step-ups and lunges, 2 days']),
    ('Load', .35, ['Stairs with a 5 to 8 kg pack', 'One long hike a week']),
    ('Specific', .15, ['Back-to-back long days', 'Break in your boots']),
    ('Rest', .1, ['Short walks', 'Pack and check medicine']),
  ], ['zones', 'runner_strength', 'hydration', 'injury'], ['Stairs in 30 min', 'Pack weight', 'Longest hike'], km: 20),
];
final eventById = {for (final e in events) e.id: e};
