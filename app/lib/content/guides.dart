/// Science guides and the 20 short lessons.
class Guide {
  final String id, title, group, line;

  /// Optional drawing shown at the top. See ui/visuals.dart.
  final String visual;
  final List<(String, List<String>)> parts;
  final List<String> sources, next;
  const Guide(this.id, this.title, this.group, this.line, this.parts, {this.visual = '', this.sources = const [], this.next = const []});
}

class Lesson {
  final String id, question, myth, truth, action;
  final List<String> points, when;
  const Lesson(this.id, this.question, this.myth, this.truth, this.points, this.action, this.when);
}

const guideGroups = ['Build muscle', 'Endurance', "Women's training", 'Food and fuel', 'Recovery and health'];

const _vol = 'Schoenfeld, Ogborn, Krieger. Weekly set volume and muscle mass. J Sports Sci, 2017';
const _prot = 'Morton et al. Protein supplementation and resistance training. Br J Sports Med, 2018';
const _fib = 'Johnson et al. Fibre types in 36 human muscles. J Neurol Sci, 1973';
const _acsm = 'Thomas, Erdman, Burke. Nutrition and athletic performance, joint position statement. 2016';
const _seiler = 'Seiler. Training intensity distribution in endurance athletes. IJSPP, 2010';
const _nin = 'ICMR-NIN. Nutrient requirements for Indians, 2020';

const guides = <Guide>[
  Guide('hypertrophy', 'How muscle grows', 'Build muscle', 'Train hard, eat enough, sleep, repeat.', [
    ('What makes it grow', ['Tension: hard sets close to failure', 'Enough of them: 10 to 20 sets a muscle, each week', 'Enough protein and sleep to rebuild']),
    ('Reps', ['5 to 30 reps all build muscle if the set is hard', '6 to 15 is the easiest range to recover from', 'Stop with 1 to 3 reps left in the tank']),
    ('Exercise choice', ['One move that stretches the muscle under load', 'One move you can feel clearly', 'Keep both for at least 8 weeks']),
    ('How long', ['Strength: 2 to 4 weeks', 'Visible size: 8 to 12 weeks', 'Clear change: 6 to 12 months']),
  ], visual: 'timeline', sources: [_vol, _prot], next: ['fibres', 'overload', 'protein']),
  Guide('fibres', 'Muscle fibres', 'Build muscle', 'Slow fibres last. Fast fibres hit hard.', [
    ('Type 1, slow', ['Low force, long lasting', 'Used in walking, easy runs and posture', 'More in the soleus and shins']),
    ('Type 2, fast', ['High force, tires quickly', 'Used in heavy lifts, sprints and jumps', 'Grows larger with lifting. More in the triceps']),
    ('Can you change them?', ['Fibres become better at what you practise', 'You cannot choose your starting mix', 'Everyone has both, so train both']),
    ('In practice', ['Mix heavy sets of 5 to 8 with lighter sets of 12 to 20', 'Lift the weight fast, lower it slowly', 'Do sprints and jumps while fresh']),
  ], visual: 'fibres', sources: [_fib], next: ['hypertrophy', 'energy']),
  Guide('overload', 'Progressive overload', 'Build muscle', 'Do a little more than last time.', [
    ('Four ways to add', ['One more rep', 'A little more weight, 1 to 2.5 kg', 'One more set', 'Cleaner form with the same weight']),
    ('A simple rule', ['Pick a range, such as 8 to 12', 'Hit 12 on every set? Add weight', 'Drop back to 8 and build again']),
    ('When you stall', ['Check sleep and food first', 'Missed twice? Drop the weight by 10 percent', 'Take an easy week every 6 to 8 weeks']),
  ], visual: 'overload', sources: ['ACSM. Progression models in resistance training. Med Sci Sports Exerc, 2009'], next: ['frequency', 'recovery']),
  Guide('frequency', 'How often to train', 'Build muscle', 'Hit each muscle twice a week.', [
    ('By level', ['Beginner: 3 full-body days', 'Intermediate: 4 days, upper and lower', 'Professional: 5 to 6 days, planned around sport']),
    ('Per muscle', ['Twice a week is a strong target', 'Small muscles can take 3 or more', 'Heavy deadlifts: once, sometimes twice']),
    ('Too much?', ['Strength falls for 2 weeks', 'Sleep and mood get worse', 'Joints ache before you warm up']),
  ], sources: ['Schoenfeld, Ogborn, Krieger. Training frequency and hypertrophy. Sports Med, 2016', _vol], next: ['recovery', 'overload']),
  Guide('strength', 'Getting stronger', 'Build muscle', 'Strength is a skill. Practise it heavy.', [
    ('Train for it', ['Main lift: 3 to 6 reps, 3 to 5 sets', 'Rest 3 to 5 minutes', 'Leave 1 to 3 reps in reserve most days']),
    ('One-rep max', ['The most you can lift once', 'You can estimate it from a set of 3 to 8', 'Test for real only when rested, with a spotter']),
    ('What drives it', ['Bigger muscles', 'Better nerve drive', 'Cleaner technique']),
  ], sources: ['ACSM. Progression models in resistance training. 2009', 'Epley. Poundage chart, 1985'], next: ['overload', 'fibres']),
  Guide('recomp', 'Recomposition', 'Build muscle', 'Lose fat and gain muscle at the same time.', [
    ('Who it works for', ['New lifters', 'People returning after a break', 'People with more fat to lose']),
    ('How', ['Eat about 10 to 20 percent below maintenance', 'Protein at 1.6 to 2.2 g per kg', 'Lift 3 to 4 times a week, keep the weights heavy']),
    ('How to track', ['Waist goes down, lifts go up', 'Scale may barely move', 'Same photo, same light, every 4 weeks']),
    ('Time', ['Judge it after 8 to 12 weeks', 'Lean and experienced? Pick one goal at a time']),
  ], sources: ['Barakat et al. Body recomposition. Strength Cond J, 2020', _prot], next: ['protein', 'calories']),
  Guide('sexes', "Men's and women's bodies", "Women's training", 'More alike in training than you think.', [
    ('What differs', ['Men have about 15 times more testosterone after puberty', 'Men carry more muscle, mostly in the upper body', 'Women need more body fat to stay healthy: about 12 percent at minimum, against 3 percent']),
    ('What does not', ['Both grow at a similar rate for their size', 'Both need the same main lifts', 'Muscle itself is just as strong, kilo for kilo']),
    ('Tends to help women', ['Slightly more reps at the same effort', 'Shorter rests are often fine', 'Extra upper-body sets, since the start is lower']),
  ], visual: 'sexes', sources: ['Handelsman, Hirschberg, Bermon. Testosterone and sex differences. Endocr Rev, 2018', 'Roberts, Nuckols, Krieger. Sex differences in resistance training. J Strength Cond Res, 2020'], next: ['women_train', 'cycle']),
  Guide('women_train', 'How women should train', "Women's training", 'Lift heavy. You will not get bulky by accident.', [
    ('Each week', ['Lift 2 to 4 days', 'Each muscle twice', '150 minutes of easy movement, or 75 hard']),
    ('Focus on', ['Squat, hinge, push, pull, carry', 'Glutes and hamstrings to guard the knees', 'Landing softly with knees over toes']),
    ('Bones', ['Lifting and jumping build bone', 'Your 20s set your peak', 'It matters even more after menopause']),
    ('Pelvic floor', ['Breathe out as you lift', 'Leaking is common, but treatable', 'See a pelvic floor physio, do not just put up with it']),
  ], sources: ['WHO. Guidelines on physical activity, 2020'], next: ['cycle', 'women_food', 'pregnancy']),
  Guide('cycle', 'Training and your period', "Women's training", 'Track it, then trust your own pattern.', [
    ('What research says', ['Average effect on performance is very small', 'It varies a lot from person to person', 'You do not need a special plan for each phase']),
    ('What to do', ['Note energy, sleep and cramps for 3 months', 'Feel strong? Push', 'Bad day? Keep the session, cut the sets']),
    ('See a doctor if', ['Periods stop for 3 months', 'Bleeding is very heavy', 'You get stress fractures']),
  ], sources: ['McNulty et al. Menstrual cycle phase and exercise performance. Sports Med, 2020'], next: ['reds', 'women_food']),
  Guide('women_food', 'Iron, calcium and energy', "Women's training", 'Iron is the big one in India.', [
    ('Iron', ['Women: about 29 mg a day. Men: about 19 mg', 'Good sources: ragi, rajma, garden cress seeds, leafy greens, meat', 'Add lemon or amla. Keep tea an hour away']),
    ('Calcium', ['About 1,000 mg a day', 'Ragi, milk, curd, paneer, sesame', 'Vitamin D helps you absorb it']),
    ('Tired all the time?', ['Ask for a haemoglobin and ferritin test', 'Take iron tablets only if a doctor advises it']),
  ], sources: [_nin], next: ['reds', 'protein']),
  Guide('reds', 'Eating too little', "Women's training", 'Low energy hurts performance in women and men.', [
    ('Warning signs', ['Missed or irregular periods', 'Low sex drive', 'Often ill or injured', 'Always cold, tired or low']),
    ('Why it happens', ['Training goes up, food does not', 'Long fasts plus hard sessions', 'Chasing a lower weight']),
    ('What to do', ['Add 300 to 600 kcal a day', 'Eat around training', 'See a sports doctor or dietitian']),
  ], sources: ['IOC consensus on Relative Energy Deficiency in Sport. Br J Sports Med, 2023'], next: ['calories', 'women_food']),
  Guide('pregnancy', 'Pregnancy and after birth', "Women's training", 'Movement helps. Get cleared first.', [
    ('During', ['Ask your doctor before you start or continue', 'Aim for about 150 easy to moderate minutes a week', 'Avoid contact sport and fall risks']),
    ('Stop and call a doctor', ['Bleeding or fluid', 'Dizziness or chest pain', 'Regular painful contractions']),
    ('After birth', ['Walk and breathe first', 'Rebuild the pelvic floor and core', 'Running usually waits about 12 weeks']),
  ], sources: ['ACOG Committee Opinion 804, 2020', 'Goom, Donnelly, Brockwell. Returning to running postnatal, 2019'], next: ['women_train']),
  Guide('pace', 'Pace, speed and distance', 'Endurance', 'Pace is minutes per kilometre. Speed is the reverse.', [
    ('Know the terms', ['Pace: time to cover 1 km, such as 6:00', 'Speed: km covered in an hour, such as 10 km/h', 'To convert: 60 divided by one gives the other']),
    ('Useful paces', ['Easy: you can speak in sentences', 'Tempo: a few words at a time', 'Interval: one word, if that']),
    ('Building distance', ['Add a little each week, not a lot', 'Every fourth week, cut back', 'One long run a week, about a third of your total']),
  ], visual: 'pace', next: ['zones', 'vo2', 'easyhard']),
  Guide('vo2', 'VO2 max', 'Endurance', 'The size of your engine.', [
    ('What it is', ['The most oxygen you can use in a minute', 'Measured in ml per kg of body weight', 'Limited mostly by how much blood your heart pumps']),
    ('Rough numbers', ['Untrained adult: 30 to 45', 'Fit club runner: 50 to 60', 'World-class: 70 to 85']),
    ('Raise it', ['Mostly easy running', 'Once a week: 4 to 5 efforts of 3 to 5 minutes, hard', 'Expect about 10 to 20 percent in a few months']),
    ('Test it', ['Run as far as you can in 12 minutes', 'Enter the distance in Tools', 'Skip this test if you have a heart condition']),
  ], sources: ['Cooper. A means of assessing maximal oxygen intake. JAMA, 1968', 'Bassett, Howley. Limiting factors for VO2 max. Med Sci Sports Exerc, 2000'], next: ['threshold', 'zones']),
  Guide('zones', 'Heart rate zones', 'Endurance', 'Five gears. Most people live in the wrong one.', [
    ('The five', ['1: warm-up and recovery', '2: easy, builds your base', '3: steady, feels useful but tires you', '4: threshold, hard and controlled', '5: maximum, a few minutes only']),
    ('Find yours', ['Max heart rate is about 208 minus 0.7 times your age', 'This can be off by 10 beats', 'The talk test is just as good']),
    ('Heat', ['Heart rate climbs in Indian summers', 'Slow down, keep the zone', 'Run before 7 am']),
  ], visual: 'zones', sources: ['Tanaka, Monahan, Seals. Age-predicted maximal heart rate. JACC, 2001'], next: ['easyhard', 'vo2']),
  Guide('easyhard', 'The 80/20 rule', 'Endurance', 'Go easy often, so you can go hard sometimes.', [
    ('The split', ['About 80 percent of sessions easy', 'About 20 percent hard', 'Very little in between']),
    ('A week that works', ['3 easy runs', '1 interval or tempo run', '1 long, slow run', '1 to 2 strength sessions']),
    ('Common mistake', ['Easy runs too fast', 'Hard runs too slow', 'Tired all week, no faster']),
  ], sources: [_seiler], next: ['threshold', 'runner_strength']),
  Guide('threshold', 'Lactate threshold', 'Endurance', 'The pace you could hold for about an hour.', [
    ('What it is', ['Above it, fatigue builds quickly', 'Below it, you can go on', 'It predicts race times better than VO2 max']),
    ('Train it', ['20 minutes steady at threshold', 'Or 3 to 5 blocks of 8 minutes, 2 minutes easy between', 'Once a week is enough']),
    ('How it feels', ['Comfortably hard', 'You can say 3 or 4 words', 'You finish wanting to stop, not needing to']),
  ], sources: ['Joyner, Coyle. Endurance exercise performance. J Physiol, 2008'], next: ['economy', 'easyhard']),
  Guide('economy', 'Running form and economy', 'Endurance', 'Use less energy at the same pace.', [
    ('Form cues', ['Land with the foot under your hips', 'Quick, light steps', 'Relaxed hands and shoulders']),
    ('Cadence', ['Many runners sit at 160 to 180 steps a minute', 'Overstriding? Raise yours by 5 percent', 'Do not chase 180 for its own sake']),
    ('What improves it', ['Years of easy running', 'Heavy strength work', 'Short hill sprints']),
  ], sources: ['Heiderscheit et al. Step rate and joint mechanics in running. Med Sci Sports Exerc, 2011'], next: ['runner_strength', 'pace']),
  Guide('runner_strength', 'Strength for runners', 'Endurance', 'Two short sessions make you faster and tougher.', [
    ('Do these', ['Split squat, 3 sets of 6 to 8', 'Romanian deadlift, 3 sets of 6 to 8', 'Calf raises, straight and bent knee, 3 sets of 8 to 12', 'Side plank, 2 sets each side']),
    ('When', ['Same day as a hard run, later on', 'Not the day before a long run', 'Halve it in race week']),
    ('Will I get heavy?', ['Not from two sessions a week', 'You gain strength with very little size']),
  ], sources: ['Blagrove, Howatson, Hayes. Strength training and distance running. Sports Med, 2018'], next: ['taper', 'economy']),
  Guide('taper', 'Tapering', 'Endurance', 'Do less before the big day. It works.', [
    ('How long', ['5K or 10K: about 1 week', 'Half marathon: 10 to 14 days', 'Marathon: 2 to 3 weeks']),
    ('How', ['Cut distance by 40 to 60 percent', 'Keep some fast running', 'Keep the same number of days']),
    ('Normal worries', ['Heavy legs', 'Small aches', 'Feeling unfit. It passes on race day']),
  ], visual: 'taper', sources: ['Bosquet et al. Effects of tapering on performance. Med Sci Sports Exerc, 2007'], next: ['race_fuel', 'race_day']),
  Guide('race_fuel', 'Fuel for long events', 'Endurance', 'Practise it in training, never first on race day.', [
    ('Carb loading', ['Only for events over 90 minutes', '10 to 12 g of carbs per kg, for 36 to 48 hours', 'Rice, idli, poha, banana. Go low on fibre']),
    ('During', ['Under 1 hour: water is enough', '1 to 2.5 hours: 30 to 60 g carbs an hour', 'Longer: up to 90 g an hour, if trained']),
    ('Drink', ['Drink to thirst, a little more in heat', 'Add salt if you sweat for over an hour', 'Too much plain water is dangerous too']),
  ], sources: [_acsm], next: ['race_day', 'hydration']),
  Guide('race_day', 'Race day plan', 'Endurance', 'Nothing new today.', [
    ('Before', ['Eat 2 to 3 hours ahead: 1 to 3 g carbs per kg', 'Same shoes, same breakfast as training', 'Warm up 10 minutes for short races']),
    ('During', ['Start slower than feels right', 'Hold even pace in the middle', 'Race the last quarter']),
    ('After', ['Walk 10 minutes', 'Carbs, protein and fluid within the hour', 'Easy days until the legs feel normal']),
  ], sources: [_acsm], next: ['pace', 'recovery']),
  Guide('energy', 'Your three energy systems', 'Endurance', 'Sprint, surge or cruise.', [
    ('0 to 10 seconds', ['Stored phosphate', 'Heavy lift, raid, sprint', 'Needs 3 to 5 minutes to refill']),
    ('10 seconds to 2 minutes', ['Fast burn of stored carbs', '400 m run, wrestling exchange', 'This is where legs burn']),
    ('Over 2 minutes', ['Oxygen, using carbs and fat', 'Running, cycling, a full match', 'Trains well with easy volume']),
  ], visual: 'energy', sources: ['Gastin. Energy system interaction during maximal exercise. Sports Med, 2001'], next: ['fibres', 'vo2']),
  Guide('calories', 'Calories, simply', 'Food and fuel', 'Weight follows energy, over weeks.', [
    ('Your numbers', ['Resting burn is most of it', 'Then daily movement', 'Then training']),
    ('Set your goal', ['Lose fat: 10 to 20 percent below', 'Gain muscle: 5 to 10 percent above', 'Perform: match what you burn']),
    ('Check it', ['Weigh 3 mornings a week, use the average', 'Adjust by 150 to 200 kcal after 2 weeks', 'Never fight the scale daily']),
  ], sources: ['Mifflin et al. Resting energy expenditure equation. Am J Clin Nutr, 1990'], next: ['protein', 'recomp']),
  Guide('protein', 'Protein on Indian food', 'Food and fuel', 'Most Indian plates are short on it.', [
    ('How much', ['Lifters: 1.6 to 2.2 g per kg a day', 'Endurance: 1.2 to 1.6 g per kg', 'Split over 3 to 5 meals, 20 to 40 g each']),
    ('Vegetarian picks', ['Paneer, curd, milk, soya chunks, tofu', 'Dal with rice or roti makes a full set of amino acids', 'Soya chunks give about 52 g per 100 g dry']),
    ('Easy wins', ['Double the dal, half the rice', 'Add curd to every meal', 'Roast chana instead of biscuits']),
  ], sources: [_prot, 'Indian Food Composition Tables, 2017'], next: ['calories', 'carbs']),
  Guide('carbs', 'Carbs around training', 'Food and fuel', 'Put them where the hard work is.', [
    ('Before', ['2 to 3 hours: a full meal', '30 to 60 minutes: banana or dates', 'Keep fat and fibre low']),
    ('After', ['Hard session again within 24 hours? Eat 1 g per kg soon', 'Otherwise, your next meal is fine']),
    ('Per day', ['Light day: 3 to 5 g per kg', 'Hard hour: 5 to 7 g per kg', 'Several hours: 6 to 10 g per kg']),
  ], sources: [_acsm], next: ['race_fuel', 'protein']),
  Guide('hydration', 'Water and salt', 'Food and fuel', 'Check the colour, not a rule.', [
    ('Every day', ['Pale yellow is right', 'About 30 to 35 ml per kg is a fair start', 'More in heat and humidity']),
    ('Around training', ['5 to 10 ml per kg in the 2 to 4 hours before', 'Weigh before and after: 1 kg lost is about 1 litre', 'Replace 1.25 to 1.5 times that']),
    ('Indian options', ['Nimbu pani with salt and sugar', 'Chaas with a pinch of salt', 'Coconut water. Good potassium, low sodium']),
  ], sources: [_acsm], next: ['race_fuel']),
  Guide('supplements', 'Supplements that work', 'Food and fuel', 'A short list. Food first.', [
    ('Good evidence', ['Creatine: 3 to 5 g daily', 'Caffeine: 3 mg per kg, an hour before', 'Whey: handy, not magic']),
    ('Only if you are low', ['Vitamin D, B12, iron. Test first', 'Vegetarians: check B12 yearly']),
    ('Skip', ['Fat burners', 'BCAAs, if you eat enough protein', 'Anything promising results in days']),
    ('Compete?', ['Use batch-tested products only', 'Check the banned list. You are responsible']),
  ], sources: ['Kreider et al. ISSN position stand: creatine. 2017', 'Guest et al. ISSN position stand: caffeine. 2021'], next: ['protein']),
  Guide('fasting', 'Training while fasting', 'Food and fuel', 'Respect the fast. Move the hard work.', [
    ('Ramadan', ['Hard session: 1 to 2 hours after iftar', 'Easy session: just before iftar', 'Suhoor: slow carbs, protein, plenty of water']),
    ('Navratri', ['Kuttu, singhara, sama rice and potato for carbs', 'Paneer, curd, milk and peanuts for protein', 'Watch the fried food']),
    ('Stop the session if', ['You feel dizzy or confused', 'You have diabetes and sugar runs low', 'Diabetic? Plan any fast with your doctor']),
  ], next: ['hydration', 'carbs']),
  Guide('recovery', 'Recovery', 'Recovery and health', 'You grow between sessions, not during them.', [
    ('Order of importance', ['Sleep', 'Food', 'Easy days', 'Everything else']),
    ('How long muscles need', ['Small muscles: 24 to 48 hours', 'Large muscles: 48 to 72 hours', 'Lower back after heavy pulls: about 72 hours']),
    ('Soreness', ['Peaks at 1 to 3 days', 'Not a sign of a good workout', 'Light movement helps most']),
  ], visual: 'recovery', next: ['sleep', 'frequency']),
  Guide('sleep', 'Sleep', 'Recovery and health', 'The best legal performance enhancer.', [
    ('Aim for', ['7 to 9 hours. Hard training: the higher end', 'Same wake time daily', 'A 20 to 30 minute nap before 3 pm']),
    ('Fix it', ['Cool, dark room', 'No caffeine for 8 hours before bed', 'Screens away for the last 30 minutes']),
    ('Short night?', ['Train, but cut the sets by a third', 'Skip max lifts']),
  ], sources: ['Walsh et al. Sleep and the athlete, expert consensus. Br J Sports Med, 2021'], next: ['recovery']),
  Guide('warmup', 'Warm-up and mobility', 'Recovery and health', 'Ten minutes, always.', [
    ('Do this', ['5 minutes easy cardio', 'Move the joints you will use', '2 to 4 lighter sets of your first lift']),
    ('Stretching', ['Moving stretches before', 'Held stretches after, 30 to 60 seconds', 'Lifting through full range builds flexibility too']),
    ('Sport day', ['Add 3 to 4 build-up sprints', 'Practise your first move at speed']),
  ], sources: ['Behm et al. Acute effects of muscle stretching. Appl Physiol Nutr Metab, 2016'], next: ['injury']),
  Guide('injury', 'Pain and injury', 'Recovery and health', 'Hurt is information. Listen early.', [
    ('Usually fine', ['Dull, both sides, fades as you warm up']),
    ('Back off', ['Sharp, one spot, or worse each set', 'Still there the next morning', 'Swap the exercise, keep training the rest']),
    ('See a doctor now', ['Numbness or tingling', 'You cannot put weight on it', 'Chest pain, fainting or breathlessness at rest']),
    ('Coming back', ['Restart at about half', 'Pain up to 3 out of 10 is acceptable', 'Add one thing at a time']),
  ], next: ['warmup', 'recovery']),
  Guide('conditions', 'Training with a condition', 'Recovery and health', 'Exercise helps most of these. Clear it with your doctor.', [
    ('Diabetes', ['Walk 10 minutes after meals', 'Check sugar before and after', 'Carry glucose']),
    ('High blood pressure', ['Easy cardio most days', 'Do not hold your breath when lifting', 'Keep salt low']),
    ('Obesity', ['Start with walking and machines', 'Lift to protect muscle', 'Go for consistency, not sweat']),
    ('Low iron, B12 or D', ['Test, treat, then train harder', 'Expect better energy in weeks, not days']),
  ], sources: ['WHO. Guidelines on physical activity, 2020'], next: ['injury', 'calories']),
];

final guideById = {for (final g in guides) g.id: g};

const lessons = <Lesson>[
  Lesson('form', 'Does form matter if I am strong?', 'Good form is for beginners.', 'Good form puts load on muscle, not joints.', ['Repeatable reps are measurable reps', 'Small flaws grow with weight'], 'Film one set today.', ['log']),
  Lesson('legday', 'Can I skip leg day?', 'Running covers my legs.', 'Running does not build leg strength.', ['Legs hold your biggest muscles', 'Strong legs protect the knees'], 'Squat or hinge once this week.', ['log', 'plan']),
  Lesson('rest', 'Will I lose gains on rest days?', 'Every day off sets me back.', 'Muscle is built on rest days.', ['Real loss takes about 2 to 3 weeks off', 'Strength returns quickly'], 'Walk 20 minutes instead.', ['rest']),
  Lesson('fuel', 'Should I train on an empty stomach?', 'It burns more fat.', 'Total food over the day decides fat loss.', ['Hard sessions go better with carbs', 'Easy sessions are fine either way'], 'Try a banana 30 minutes before.', ['log', 'food']),
  Lesson('ego', 'How heavy is too heavy?', 'More plates, more muscle.', 'If the last reps change shape, it is too heavy.', ['The muscle feels tension, not numbers', 'Most gym injuries start here'], 'Drop 10 percent, own every rep.', ['log', 'hard']),
  Lesson('warm', 'Can I skip the warm-up?', 'It wastes energy.', 'You lift more after a short one.', ['Warm muscle contracts faster', 'Practice sets sharpen technique'], 'Do 2 lighter sets first.', ['log']),
  Lesson('track', 'Do I need to write it down?', 'I remember my weights.', 'You will remember the best day, not the last one.', ['You cannot beat a number you forgot'], 'Log every set for 2 weeks.', ['log', 'start']),
  Lesson('pacing', 'How fast should I add weight?', 'Every session.', 'Reps first, then weight.', ['Upper body: 1 to 2.5 kg jumps', 'Lower body: 2.5 to 5 kg jumps'], 'Hit the top of your rep range first.', ['log']),
  Lesson('mobility', 'Do I need mobility work?', 'I am just stiff by nature.', 'Range improves in weeks.', ['5 minutes daily beats 1 hour weekly', 'Lift through full range'], 'Hold a deep squat for 60 seconds.', ['rest']),
  Lesson('core', 'Do crunches flatten my belly?', 'Yes, spot reduction works.', 'You cannot choose where fat leaves.', ['Core work builds strength', 'Food changes your waist'], 'Swap 50 crunches for a 30 second plank.', ['rest', 'food']),
  Lesson('weak', 'How do I fix a weak point?', 'Train it every day.', 'Train it first, and twice a week.', ['Add 3 to 4 sets, not 10', 'Give it 8 weeks'], 'Open your weakest muscle in Learn.', ['plan']),
  Lesson('technique', 'Technique or numbers?', 'Numbers prove progress.', 'Same technique, higher number. That is progress.', ['A shallower squat is a different lift'], 'Pick a depth and keep it.', ['log', 'hard']),
  Lesson('stretch', 'Does stretching stop soreness?', 'Stretch and you will not ache.', 'It barely changes soreness.', ['It does improve flexibility', 'Do it when warm'], 'Stretch after, 30 seconds each.', ['rest']),
  Lesson('over', 'Am I overtraining?', 'I am just tired.', 'Two weeks of falling numbers is a sign.', ['Poor sleep, low mood, sore joints', 'Usually under-eating too'], 'Take 5 easy days, then retest.', ['hard', 'rest']),
  Lesson('water', 'Is thirst a good guide?', 'If I am thirsty, it is too late.', 'Thirst works well for most sessions.', ['In heat, plan ahead', 'Clear urine all day means too much'], 'Drink 500 ml before you train.', ['food', 'log']),
  Lesson('copy', "Should I copy a pro's plan?", 'It works for them.', 'It works for their years, sleep and body.', ['They built up over a decade', 'Yours should fit your week'], 'Follow a plan at your level.', ['start', 'plan']),
  Lesson('focus', 'Can I train while scrolling?', 'Rest time is phone time.', 'Focus adds reps.', ['Long scrolls stretch rests', 'Think about the muscle working'], 'Phone face down between sets.', ['log']),
  Lesson('sleep', 'Is 5 hours enough?', 'I am used to it.', 'You adapt to feeling tired, not to the loss.', ['Strength and mood drop', 'Hunger rises'], 'Go to bed 30 minutes earlier tonight.', ['rest']),
  Lesson('consistent', 'Did missing a week ruin it?', 'I have to start over.', 'One week changes almost nothing.', ['Years count, weeks do not'], 'Do a short session today.', ['start', 'rest']),
  Lesson('bulky', 'Will lifting make women bulky?', 'Heavy weights add bulk.', 'It takes years of deliberate eating and training.', ['Women have far less testosterone', 'Most see shape, not size'], 'Lift a weight that is hard by rep 10.', ['start', 'plan']),
];
final lessonById = {for (final l in lessons) l.id: l};
