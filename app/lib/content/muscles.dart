/// Every muscle group in the Learn library. Kept short on purpose: one idea per bullet.
class Head {
  final String id, name, plain, from, to, bias;
  final List<String> best;

  /// True when the head sits under another muscle, so the map shows what covers it.
  final bool deep;
  const Head(this.id, this.name, this.plain, this.from, this.to, this.bias, this.best, {this.deep = false});
}

class Muscle {
  final String id, name, latin, area, line;
  final List<Head> heads;
  final List<String> jobs, weak, avoid;
  final int setsLow, setsHigh, slowTwitch;
  final String perWeek, recovery;
  const Muscle({
    required this.id,
    required this.name,
    required this.latin,
    required this.area,
    required this.line,
    required this.heads,
    required this.jobs,
    required this.weak,
    required this.avoid,
    required this.setsLow,
    required this.setsHigh,
    required this.slowTwitch,
    required this.perWeek,
    required this.recovery,
  });
}

/// What to expect, in order. The same for every muscle, so it lives once.
const growthTimeline = [
  ('Weeks 1 to 4', 'You get stronger fast. Mostly your nerves learning the lift, not new muscle.'),
  ('Weeks 8 to 12', 'First change you can see, if sleep, food and training are steady.'),
  ('Months 6 to 12', 'Other people notice. Clothes fit differently.'),
  ('Year 2 onward', 'Slower gains. Small, planned progress matters more than new exercises.'),
];

const muscles = <Muscle>[
  Muscle(
    id: 'chest', name: 'Chest', latin: 'Pectoralis major', area: 'Upper body',
    line: 'Pushes, and pulls the arm across your body.',
    heads: [
      Head('chest_upper', 'Upper chest', 'Clavicular head', 'Inner half of the collarbone', 'Upper arm bone, front groove',
          'Set the bench at 15 to 30 degrees and drive the arms up and in.', ['incline_db_press', 'low_cable_fly', 'reverse_grip_press']),
      Head('chest_lower', 'Mid and lower chest', 'Sternocostal head', 'Breastbone and upper rib cartilage', 'Upper arm bone, front groove',
          'Press flat or slightly downhill. Dips lean this way too.', ['bench_press', 'dips', 'cable_fly', 'push_up']),
    ],
    jobs: ['Brings the arm across the body', 'Pushes things away', 'Turns the upper arm inward'],
    weak: ['Upper chest flat? Start two sessions a week with an incline press', 'Only feel your arms? Add a fly before you press', 'Lower the weight for 2 to 3 seconds'],
    avoid: ['Bouncing the bar off your ribs', 'Elbows straight out at 90 degrees', 'Pressing with shoulders shrugged up'],
    setsLow: 10, setsHigh: 20, slowTwitch: 42, perWeek: '2 times', recovery: '48 to 72 hours'),
  Muscle(
    id: 'shoulders', name: 'Shoulders', latin: 'Deltoid', area: 'Upper body',
    line: 'Three heads that lift the arm forward, sideways and back.',
    heads: [
      Head('delt_front', 'Front delt', 'Anterior head', 'Outer third of the collarbone', 'Deltoid tuberosity, side of the upper arm',
          'Any press works it. Most people need no extra front raises.', ['overhead_press', 'db_shoulder_press', 'incline_db_press']),
      Head('delt_side', 'Side delt', 'Lateral head', 'Acromion, the point of the shoulder', 'Deltoid tuberosity, side of the upper arm',
          'Raise the arm out to the side. This head gives width.', ['lateral_raise', 'cable_lateral_raise', 'upright_row']),
      Head('delt_rear', 'Rear delt', 'Posterior head', 'Spine of the shoulder blade', 'Deltoid tuberosity, side of the upper arm',
          'Pull with elbows wide and out, not tucked.', ['face_pull', 'reverse_fly', 'chest_supported_row']),
    ],
    jobs: ['Lifts the arm in every direction', 'Holds the arm in its socket', 'Rear head pulls the arm back'],
    weak: ['Look narrow? Side raises 3 times a week, 12 to 20 reps', 'Rounded shoulders? Match every press with a rear delt set', 'Overhead stuck? Build triceps too'],
    avoid: ['Swinging the weight up', 'Raising with thumbs pointed hard down', 'Three kinds of front raise and no rear work'],
    setsLow: 10, setsHigh: 20, slowTwitch: 57, perWeek: '2 to 3 times', recovery: '48 hours'),
  Muscle(
    id: 'biceps', name: 'Biceps', latin: 'Biceps brachii', area: 'Arms',
    line: 'Two heads. Bends the elbow and turns the palm up.',
    heads: [
      Head('biceps_long', 'Long head', 'Outer head, makes the peak', 'Top of the shoulder socket', 'Radius, just below the elbow',
          'Keep the elbow behind your body so this head starts stretched.', ['incline_curl', 'behind_body_cable_curl', 'hammer_curl']),
      Head('biceps_short', 'Short head', 'Inner head, adds width from the front', 'Coracoid process of the shoulder blade', 'Radius, just below the elbow',
          'Keep the elbow in front of your body.', ['preacher_curl', 'concentration_curl', 'barbell_curl']),
      Head('brachialis', 'Brachialis', 'Under the biceps, pushes it up', 'Lower front of the upper arm bone', 'Ulna, just below the elbow',
          'Curl with a neutral or palms-down grip.', ['hammer_curl', 'reverse_curl'], deep: true),
    ],
    jobs: ['Bends the elbow', 'Turns the palm up', 'Helps lift the arm forward'],
    weak: ['Pick one curl per head, twice a week', 'Start from a full stretch every rep', 'Add a rep before you add weight'],
    avoid: ['Swinging from the hips', 'Stopping halfway down', 'Elbows drifting forward to cheat'],
    setsLow: 8, setsHigh: 16, slowTwitch: 47, perWeek: '2 to 3 times', recovery: '48 hours'),
  Muscle(
    id: 'triceps', name: 'Triceps', latin: 'Triceps brachii', area: 'Arms',
    line: 'Three heads. About two thirds of your upper arm size.',
    heads: [
      Head('triceps_long', 'Long head', 'Inner back of the arm, the biggest', 'Shoulder blade, below the socket', 'Elbow point',
          'Raise the arm overhead. It crosses the shoulder, so this stretches it.', ['overhead_extension', 'skull_crusher']),
      Head('triceps_lat', 'Lateral head', 'Outer horseshoe', 'Back of the upper arm bone, high', 'Elbow point',
          'Arms by your sides, push hard to full lockout.', ['pushdown', 'close_grip_bench', 'dips']),
      Head('triceps_med', 'Medial head', 'Low, near the elbow', 'Back of the upper arm bone, low', 'Elbow point',
          'Works in every pressing move. Full lockout finishes it.', ['pushdown', 'close_grip_bench'], deep: true),
    ],
    jobs: ['Straightens the elbow', 'Finishes every press', 'Long head helps pull the arm back'],
    weak: ['Arms look thin from the side? Add overhead extensions', 'Bench stuck near the top? Close-grip bench', 'One overhead move and one pushdown covers all three heads'],
    avoid: ['Elbows flaring wide', 'Leaning body weight into the pushdown', 'Short reps with heavy weight'],
    setsLow: 8, setsHigh: 16, slowTwitch: 33, perWeek: '2 to 3 times', recovery: '48 hours'),
  Muscle(
    id: 'forearms', name: 'Forearms', latin: 'Wrist flexors and extensors', area: 'Arms',
    line: 'Your grip. Often the first thing to fail on pulls.',
    heads: [
      Head('forearm_flex', 'Flexors', 'Palm side, closes the hand', 'Inner elbow', 'Wrist and fingers',
          'Curl the wrist, or hold something heavy.', ['wrist_curl', 'farmer_carry', 'deadlift']),
      Head('forearm_ext', 'Extensors and brachioradialis', 'Back of the hand side', 'Outer elbow', 'Wrist, hand and thumb side',
          'Palms-down or thumbs-up curls.', ['reverse_curl', 'hammer_curl']),
    ],
    jobs: ['Grips', 'Bends and straightens the wrist', 'Steadies the elbow'],
    weak: ['Hang from a bar at the end of pull day', 'Save straps for your heaviest sets', 'Carry heavy dumbbells for 30 to 40 metres'],
    avoid: ['Using straps for everything', 'Training through elbow pain'],
    setsLow: 4, setsHigh: 12, slowTwitch: 50, perWeek: '2 to 3 times', recovery: '24 to 48 hours'),
  Muscle(
    id: 'lats', name: 'Lats', latin: 'Latissimus dorsi', area: 'Back',
    line: 'The widest muscle you have. Pulls the arm down and back.',
    heads: [
      Head('lats', 'Latissimus dorsi', 'Upper fibres run across, lower fibres run up', 'Mid to low spine, pelvis and lower ribs', 'Upper arm bone, front groove',
          'Pull the elbow towards your hip. Keep it close to your side.', ['pull_up', 'lat_pulldown', 'one_arm_row', 'straight_arm_pulldown']),
    ],
    jobs: ['Pulls the arm down', 'Pulls the arm back', 'Links your arms to your hips'],
    weak: ['Only feel arms? Think elbow to hip, not hand to chest', 'No pull-ups yet? Lower slowly for 5 seconds', 'Let the arm reach fully at the top'],
    avoid: ['Pulling the bar behind the neck', 'Leaning far back to move more weight', 'Half reps'],
    setsLow: 10, setsHigh: 20, slowTwitch: 50, perWeek: '2 times', recovery: '48 to 72 hours'),
  Muscle(
    id: 'upper_back', name: 'Upper back', latin: 'Trapezius and rhomboids', area: 'Back',
    line: 'Moves the shoulder blades. Gives thickness and posture.',
    heads: [
      Head('traps_upper', 'Upper traps', 'Neck to shoulder', 'Base of the skull and neck', 'Outer collarbone',
          'Lift the shoulders with straight arms.', ['shrug', 'farmer_carry', 'deadlift']),
      Head('traps_mid', 'Middle traps', 'Between the blades', 'Upper spine, C7 to T3', 'Top of the shoulder blade',
          'Row with elbows out and squeeze the blades together.', ['chest_supported_row', 'barbell_row', 'face_pull']),
      Head('traps_lower', 'Lower traps', 'Mid-back V shape', 'Spine, T4 to T12', 'Inner shoulder blade ridge',
          'Pull the blades down and back.', ['face_pull', 'pull_up', 'lat_pulldown']),
      Head('rhomboids', 'Rhomboids', 'Under the middle traps', 'Upper spine, C7 to T5', 'Inner edge of the shoulder blade',
          'Any row with a full squeeze.', ['chest_supported_row', 'seated_row'], deep: true),
    ],
    jobs: ['Pulls the shoulder blades back and down', 'Shrugs the shoulders', 'Steadies you in every big lift'],
    weak: ['Row as much as you press', 'Pause 1 second at the squeeze', 'Use a chest support if your lower back tires first'],
    avoid: ['Rolling the shoulders on shrugs', 'Yanking with the lower back'],
    setsLow: 10, setsHigh: 20, slowTwitch: 54, perWeek: '2 times', recovery: '48 to 72 hours'),
  Muscle(
    id: 'cuff', name: 'Rotator cuff', latin: 'Supraspinatus, infraspinatus, teres minor, subscapularis', area: 'Back',
    line: 'Four small muscles that keep the shoulder in its socket.',
    heads: [
      Head('cuff', 'Outer rotators', 'Infraspinatus and teres minor', 'Back of the shoulder blade', 'Top of the upper arm bone',
          'Turn the arm outward with the elbow at your side.', ['external_rotation', 'face_pull']),
      Head('cuff_deep', 'Supraspinatus and subscapularis', 'Starts the raise, turns the arm in', 'Top and front of the shoulder blade', 'Top of the upper arm bone',
          'Light side raises and controlled pressing.', ['internal_rotation', 'lateral_raise'], deep: true),
    ],
    jobs: ['Centres the ball in the socket', 'Turns the arm in and out', 'Protects you when pressing overhead'],
    weak: ['2 light sets before every press day', '15 to 20 reps, never to failure', 'Bowlers and swimmers: do these all season'],
    avoid: ['Going heavy', 'Pushing through sharp pain'],
    setsLow: 4, setsHigh: 8, slowTwitch: 54, perWeek: '2 to 3 times', recovery: '24 to 48 hours'),
  Muscle(
    id: 'lower_back', name: 'Lower back', latin: 'Erector spinae', area: 'Back',
    line: 'Two long columns that keep your spine from folding.',
    heads: [
      Head('erectors', 'Spinal erectors', 'Iliocostalis, longissimus, spinalis', 'Pelvis and lower spine', 'Ribs, upper spine and skull',
          'Hold a flat back while the hips move.', ['deadlift', 'romanian_deadlift', 'back_extension']),
      Head('multifidus', 'Multifidus', 'Small, deep, steadies each vertebra', 'Pelvis and lower vertebrae', 'The vertebrae above',
          'Slow control work.', ['bird_dog', 'plank'], deep: true),
    ],
    jobs: ['Keeps the back straight under load', 'Extends the spine', 'Resists twisting'],
    weak: ['Learn the hip hinge with a stick first', 'Add back extensions, 10 to 15 slow reps', 'Rows and squats already train it, so count them'],
    avoid: ['Rounding under a heavy bar', 'Heavy deadlifts more than twice a week', 'Training through leg tingling. See a doctor'],
    setsLow: 4, setsHigh: 10, slowTwitch: 58, perWeek: '1 to 2 times', recovery: '72 hours'),
  Muscle(
    id: 'abs', name: 'Abs', latin: 'Rectus abdominis and transversus abdominis', area: 'Core',
    line: 'Bends the spine and stops it over-arching.',
    heads: [
      Head('abs', 'Rectus abdominis', 'The six-pack', 'Pubic bone', 'Lower ribs and breastbone',
          'Curl ribs to hips, or hips to ribs.', ['cable_crunch', 'hanging_leg_raise', 'crunch']),
      Head('transversus', 'Transversus abdominis', 'Deep belt around the waist', 'Lower ribs, back and pelvis', 'Midline of the belly',
          'Brace as if about to be poked, then breathe.', ['plank', 'dead_bug'], deep: true),
    ],
    jobs: ['Bends the trunk forward', 'Braces for heavy lifts', 'Transfers force from legs to arms'],
    weak: ['Train abs with weight, like any muscle', 'Visible abs come from low body fat, not more crunches', 'Leg raises: tilt the hips, not just the legs'],
    avoid: ['Pulling on your neck', '100 fast sit-ups', 'Hoping to burn belly fat with ab work'],
    setsLow: 6, setsHigh: 16, slowTwitch: 46, perWeek: '2 to 4 times', recovery: '24 to 48 hours'),
  Muscle(
    id: 'obliques', name: 'Obliques and serratus', latin: 'External and internal oblique, serratus anterior', area: 'Core',
    line: 'Twists the body, and stops it twisting.',
    heads: [
      Head('obliques', 'Obliques', 'Sides of the waist', 'Lower ribs and pelvis', 'Midline and pelvis',
          'Resist rotation, or rotate with control.', ['side_plank', 'cable_woodchop', 'farmer_carry']),
      Head('serratus', 'Serratus anterior', 'Finger shapes on the ribs', 'Upper eight or nine ribs', 'Inner edge of the shoulder blade',
          'Push the floor away at the top of a push-up.', ['push_up', 'overhead_press']),
    ],
    jobs: ['Rotates the trunk', 'Bends you sideways', 'Serratus holds the shoulder blade to the ribs'],
    weak: ['Add one carry and one side plank a week', 'Bat, bowl or throw? Train rotation both ways'],
    avoid: ['Heavy side bends for a smaller waist. They build, not shrink', 'Twisting a loaded, rounded spine'],
    setsLow: 4, setsHigh: 12, slowTwitch: 50, perWeek: '2 to 3 times', recovery: '24 to 48 hours'),
  Muscle(
    id: 'glutes', name: 'Glutes', latin: 'Gluteus maximus, medius, minimus', area: 'Legs',
    line: 'Your strongest muscle. Drives sprints, jumps and deadlifts.',
    heads: [
      Head('glute_max', 'Gluteus maximus', 'The big one, extends the hip', 'Back of the pelvis and sacrum', 'Upper thigh bone and IT band',
          'Go deep under load, then add a hip thrust.', ['hip_thrust', 'squat', 'romanian_deadlift', 'lunge']),
      Head('glute_med', 'Gluteus medius', 'Upper outer hip, keeps you level', 'Outer pelvis', 'Top of the thigh bone',
          'Move or hold the leg out to the side. Any single-leg work.', ['hip_abduction', 'bulgarian_split_squat', 'step_up']),
      Head('glute_min', 'Gluteus minimus', 'Under the medius', 'Outer pelvis, deeper', 'Top of the thigh bone',
          'Same work as the medius.', ['hip_abduction', 'step_up'], deep: true),
    ],
    jobs: ['Extends the hip', 'Keeps the pelvis level when you run', 'Turns the thigh outward'],
    weak: ['Knees cave in? Add hip abduction twice a week', 'Do not feel it? Pause 2 seconds at the top of a thrust', 'Sit all day? Two warm-up sets of bridges first'],
    avoid: ['Arching the lower back at the top', 'Only band work, no heavy lifts'],
    setsLow: 8, setsHigh: 20, slowTwitch: 55, perWeek: '2 to 3 times', recovery: '48 to 72 hours'),
  Muscle(
    id: 'quads', name: 'Quads', latin: 'Quadriceps femoris', area: 'Legs',
    line: 'Four muscles that straighten the knee.',
    heads: [
      Head('quad_rf', 'Rectus femoris', 'Front centre. Also lifts the hip', 'Front of the pelvis', 'Shin bone, through the kneecap',
          'Leg extensions, leaning back. Squats alone grow it less.', ['leg_extension', 'hanging_leg_raise']),
      Head('quad_vl', 'Vastus lateralis', 'Outer sweep, the largest', 'Outer thigh bone', 'Shin bone, through the kneecap',
          'Deep squats and leg press.', ['squat', 'leg_press', 'hack_squat']),
      Head('quad_vm', 'Vastus medialis', 'Teardrop above the knee', 'Inner thigh bone', 'Shin bone, through the kneecap',
          'Deep knee bend and full lockout.', ['front_squat', 'leg_extension', 'bulgarian_split_squat']),
      Head('quad_vi', 'Vastus intermedius', 'Hidden under the rectus femoris', 'Front of the thigh bone', 'Shin bone, through the kneecap',
          'Any squat or leg press grows it.', ['squat', 'leg_press'], deep: true),
    ],
    jobs: ['Straightens the knee', 'Absorbs landing', 'Rectus femoris also lifts the thigh'],
    weak: ['Thighs lag? One squat, one extension, twice a week', 'Let the knees travel forward if they are pain free', 'Raise your heels a little if ankles are stiff'],
    avoid: ['Quarter squats with too much weight', 'Knees falling inward', 'Slamming the leg press shut'],
    setsLow: 10, setsHigh: 20, slowTwitch: 45, perWeek: '2 times', recovery: '48 to 72 hours'),
  Muscle(
    id: 'hamstrings', name: 'Hamstrings', latin: 'Biceps femoris, semitendinosus, semimembranosus', area: 'Legs',
    line: 'Bends the knee, extends the hip, and brakes a sprint.',
    heads: [
      Head('ham_bf', 'Biceps femoris', 'Outer. The one sprinters strain most', 'Sit bone, plus the thigh bone', 'Outer lower leg, head of the fibula',
          'Hip hinges with a long stretch.', ['romanian_deadlift', 'good_morning', 'back_extension']),
      Head('ham_st', 'Semitendinosus', 'Inner, long and cord-like', 'Sit bone', 'Upper inner shin',
          'Knee curls, seated if you can.', ['seated_leg_curl', 'nordic_curl']),
      Head('ham_sm', 'Semimembranosus', 'Inner, deeper and flat', 'Sit bone', 'Back of the upper inner shin',
          'Hinges and curls both work it.', ['romanian_deadlift', 'seated_leg_curl']),
    ],
    jobs: ['Bends the knee', 'Extends the hip', 'Slows the leg down when you sprint'],
    weak: ['Need both a hinge and a curl. One is not enough', 'Seated curls beat lying curls for growth', 'Sprinter or footballer? Nordics once or twice a week'],
    avoid: ['Rounding the back to reach lower', 'Skipping them because you cannot see them'],
    setsLow: 8, setsHigh: 16, slowTwitch: 50, perWeek: '2 times', recovery: '48 to 72 hours'),
  Muscle(
    id: 'adductors', name: 'Inner thigh', latin: 'Adductor magnus, longus, brevis, gracilis', area: 'Legs',
    line: 'Pulls the legs together and helps you out of a deep squat.',
    heads: [
      Head('adductors', 'Adductors', 'Five muscles on the inner thigh', 'Pubic bone and sit bone', 'Inner thigh bone',
          'Deep squats, wide stance, or the adductor machine.', ['hip_adduction', 'sumo_deadlift', 'squat']),
    ],
    jobs: ['Brings the legs together', 'Helps extend the hip', 'Steadies you when you change direction'],
    weak: ['Kabaddi, football or wrestling? Train these twice a week', 'Start light. Groin strains heal slowly'],
    avoid: ['Stretching hard when cold', 'Jumping straight into heavy sumo work'],
    setsLow: 4, setsHigh: 12, slowTwitch: 55, perWeek: '1 to 2 times', recovery: '48 to 72 hours'),
  Muscle(
    id: 'hipflexors', name: 'Hip flexors', latin: 'Iliopsoas and sartorius', area: 'Legs',
    line: 'Lifts the knee. Vital for sprinting and kicking.',
    heads: [
      Head('hipflexors', 'Sartorius', 'Longest muscle in the body', 'Front of the pelvis', 'Upper inner shin',
          'Knee lifts with the thigh turned slightly out.', ['hanging_leg_raise', 'step_up']),
      Head('iliopsoas', 'Iliopsoas', 'Deep, joins spine to thigh', 'Lower spine and inner pelvis', 'Inner top of the thigh bone',
          'Lift the knee above hip height.', ['hanging_leg_raise', 'dead_bug'], deep: true),
    ],
    jobs: ['Lifts the thigh', 'Steadies the lower spine', 'Speeds up each running stride'],
    weak: ['Runner? Banded knee lifts, 2 sets of 12', 'Feels tight? Often weak, so strengthen it too'],
    avoid: ['Only stretching, never strengthening'],
    setsLow: 4, setsHigh: 10, slowTwitch: 50, perWeek: '1 to 2 times', recovery: '48 hours'),
  Muscle(
    id: 'calves', name: 'Calves', latin: 'Gastrocnemius and soleus', area: 'Legs',
    line: 'Your spring for running and jumping.',
    heads: [
      Head('calf_med', 'Inner gastrocnemius', 'Medial head', 'Inner thigh bone, above the knee', 'Heel, by the Achilles tendon',
          'Straight-knee raises.', ['standing_calf_raise']),
      Head('calf_lat', 'Outer gastrocnemius', 'Lateral head', 'Outer thigh bone, above the knee', 'Heel, by the Achilles tendon',
          'Straight-knee raises.', ['standing_calf_raise']),
      Head('soleus', 'Soleus', 'Flat, underneath. The endurance engine', 'Back of the upper shin bones', 'Heel, by the Achilles tendon',
          'Bent-knee raises.', ['seated_calf_raise', 'easy_run']),
    ],
    jobs: ['Points the foot down', 'Pushes off in every step', 'Soleus holds you upright all day'],
    weak: ['Standing raises grow the gastrocnemius far better than seated', 'Pause 2 seconds in the stretch', 'Runner? Train the soleus with heavy bent-knee raises'],
    avoid: ['Bouncing', 'Tiny reps at the top only'],
    setsLow: 8, setsHigh: 16, slowTwitch: 70, perWeek: '2 to 4 times', recovery: '24 to 48 hours'),
  Muscle(
    id: 'shins', name: 'Shins', latin: 'Tibialis anterior and fibularis', area: 'Legs',
    line: 'Lifts the toes and guards the ankle.',
    heads: [
      Head('tibialis', 'Tibialis anterior', 'Front of the shin', 'Outer upper shin bone', 'Inner arch of the foot',
          'Pull the toes up against resistance.', ['tibialis_raise']),
      Head('fibularis', 'Fibularis', 'Outer lower leg', 'Fibula', 'Outer and under side of the foot',
          'Balance work and turning the foot out.', ['single_leg_balance']),
    ],
    jobs: ['Lifts the toes', 'Controls the foot as it lands', 'Stops the ankle rolling'],
    weak: ['Shin pain when running? Build distance slowly and add toe raises', 'Rolled ankle before? Balance 30 seconds a day'],
    avoid: ['Big jumps in weekly running', 'Running through sharp, pinpoint shin pain'],
    setsLow: 3, setsHigh: 8, slowTwitch: 73, perWeek: '2 to 3 times', recovery: '24 to 48 hours'),
  Muscle(
    id: 'neck', name: 'Neck', latin: 'Sternocleidomastoid and neck extensors', area: 'Upper body',
    line: 'Holds up a 5 kg head. Matters in contact sport.',
    heads: [
      Head('neck', 'Neck flexors and extensors', 'Front and back of the neck', 'Breastbone, collarbone and upper spine', 'Skull',
          'Slow, light nods in each direction.', ['neck_flexion', 'shrug']),
    ],
    jobs: ['Moves and steadies the head', 'Helps absorb impact'],
    weak: ['Wrestling, kabaddi or boxing? Train it all year', 'Use your hand as resistance to begin'],
    avoid: ['Wrestler bridges as a beginner', 'Fast or jerky reps'],
    setsLow: 3, setsHigh: 8, slowTwitch: 50, perWeek: '2 times', recovery: '48 hours'),
];

final muscleById = {for (final m in muscles) m.id: m};
final headById = {for (final m in muscles) for (final h in m.heads) h.id: h};
final muscleOfHead = {for (final m in muscles) for (final h in m.heads) h.id: m};

/// Deep heads have no shape of their own, so the map lights up what covers them.
const coveredBy = {
  'brachialis': 'biceps_long', 'rhomboids': 'traps_mid', 'cuff_deep': 'cuff', 'multifidus': 'erectors', 'transversus': 'abs',
  'glute_min': 'glute_med', 'quad_vi': 'quad_rf', 'iliopsoas': 'hipflexors',
};
