import 'package:path_parsing/path_parsing.dart';

import 'body.dart';
import 'kit.dart';

/// The approved Delta wordmark, from brand/deltoid/logos/delta-wordmark.svg.
const _shapes = [
  'M0,0H80a100,100 0 0 1 0,200H0ZM56.0,46.0L56.0,154.0L142.0,100.0Z',
  'M206.0,0.0L332.0,0.0L332.0,46.0L260.0,46.0L260.0,78.0L320.0,78.0L320.0,122.0L260.0,122.0L260.0,154.0L332.0,154.0L332.0,200.0L206.0,200.0ZM356.0,0.0L410.0,0.0L410.0,154.0L474.0,154.0L474.0,200.0L356.0,200.0ZM484.0,0.0L644.0,0.0L644.0,46.0L484.0,46.0ZM537.0,40.0L591.0,40.0L591.0,200.0L537.0,200.0ZM882.0,0.0L936.0,0.0L936.0,200.0L882.0,200.0Z',
  'M654,100a100,100 0 1 0 200,0a100,100 0 1 0 -200,0ZM754.0,38.0L808.0,134.0L700.0,134.0Z',
  'M962,0H1042a100,100 0 0 1 0,200H962ZM1018.0,46.0L1018.0,154.0L1104.0,100.0Z',
];
final _paths = [
  for (final (i, d) in _shapes.indexed)
    () {
      final p = SvgPath();
      writeSvgPathDataToPath(d, p);
      return p.path..fillType = i == 1 ? PathFillType.nonZero : PathFillType.evenOdd;
    }()
];

class Wordmark extends StatelessWidget {
  final double height;
  const Wordmark({super.key, this.height = 22});
  @override
  Widget build(BuildContext context) => Semantics(label: 'Deltoid', image: true, child: CustomPaint(size: Size(height * 1142 / 200, height), painter: _WordPaint()));
}

class _WordPaint extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    canvas.scale(s.height / 200);
    for (final (i, p) in _paths.indexed) {
      canvas.drawPath(p, Paint()..color = i == 0 ? C.coral : C.wine);
    }
  }

  @override
  bool shouldRepaint(_WordPaint o) => false;
}
