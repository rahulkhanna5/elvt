import 'dart:math';

String clock(num seconds) {
  final s = seconds.round(), h = s ~/ 3600, m = s % 3600 ~/ 60, r = s % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(r)}' : '$m:${two(r)}';
}

/// Accepts 25, 25:30 or 1:45:00. Returns seconds, or null if it makes no sense.
int? parseClock(String text) {
  final p = text.trim().split(':').map(int.tryParse).toList();
  if (p.isEmpty || p.any((v) => v == null || v < 0) || p.length > 3) return null;
  if (p.length == 1) return p[0]! * 60;
  if (p.skip(1).any((v) => v! > 59)) return null;
  return p.length == 2 ? p[0]! * 60 + p[1]! : p[0]! * 3600 + p[1]! * 60 + p[2]!;
}

double paceOf(double km, int seconds) => km <= 0 ? 0 : seconds / km;
double speedOf(double km, int seconds) => seconds <= 0 ? 0 : km / (seconds / 3600);

/// Riegel, 1981. Good from about 3.5 minutes to 4 hours of running.
double predict(double km, int seconds, double targetKm) => seconds * pow(targetKm / km, 1.06).toDouble();

/// Cooper 12 minute test, metres in, ml/kg/min out.
double cooperVo2(double metres) => max(0, (metres - 504.9) / 44.73);

/// Tanaka, 2001.
int maxHeartRate(int age) => (208 - .7 * age).round();

const zoneNames = ['Warm-up', 'Easy', 'Steady', 'Threshold', 'Maximum'];
List<(int, int)> zonesFor(int maxHr) => [for (var i = 5; i < 10; i++) ((maxHr * i / 10).round(), (maxHr * (i + 1) / 10).round())];

String vo2Label(double v, String sex) {
  final f = sex == 'Female' ? 6 : 0;
  if (v < 32 - f) return 'Starting out';
  if (v < 42 - f) return 'Average';
  if (v < 52 - f) return 'Good';
  if (v < 62 - f) return 'Very good';
  return 'Elite';
}
