import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:path_parsing/path_parsing.dart';

import '../content/muscles.dart';
import 'kit.dart';

class BodyRegion {
  final String id, side; // side: c, l or r
  final Path path;
  BodyRegion(this.id, this.side, this.path);
}

class SvgPath extends PathProxy {
  final Path path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(double a, double b, double c, double d, double e, double f) => path.cubicTo(a, b, c, d, e, f);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}

/// The anatomy drawings, parsed once and shared.
class BodyArt {
  static const boxes = {'mf': Rect.fromLTWH(0, 0, 724, 1448), 'mb': Rect.fromLTWH(724, 0, 724, 1448), 'ff': Rect.fromLTWH(-50, -40, 734, 1538), 'fb': Rect.fromLTWH(756, 0, 774, 1448)};
  static Map<String, List<BodyRegion>>? _all;
  static Future<void>? _loading;
  static bool get ready => _all != null;
  static Future<void> load() => _loading ??= rootBundle.loadString('assets/body/body.json').then((raw) {
        final m = jsonDecode(raw) as Map;
        _all = {for (final v in m.entries) v.key: [for (final r in v.value) _read(r as List)]};
      });

  static BodyRegion _read(List r) {
    final proxy = SvgPath();
    writeSvgPathDataToPath(r[2] as String, proxy);
    var path = proxy.path;
    if (r.length > 3) {
      // One drawn shape can hold two heads. Cut it by share, from the outside in or the top down.
      final b = path.getBounds(), from = (r[4] as num).toDouble(), to = (r[5] as num).toDouble();
      final Rect cut;
      if (r[3] == 'y') {
        cut = Rect.fromLTRB(b.left - 1, b.top + b.height * from - (from == 0 ? 1 : 0), b.right + 1, b.top + b.height * to + (to == 1 ? 1 : 0));
      } else {
        // 'l' shapes have their outer edge on the left of the picture.
        final l = r[1] == 'l';
        final a = l ? b.left + b.width * from : b.right - b.width * to, z = l ? b.left + b.width * to : b.right - b.width * from;
        cut = Rect.fromLTRB(a - 1, b.top - 1, z + 1, b.bottom + 1);
      }
      path = Path.combine(PathOperation.intersect, path, Path()..addRect(cut));
    }
    return BodyRegion(r[0] as String, r[1] as String, path);
  }

  static List<BodyRegion> regions(String view) => _all?[view] ?? const [];
  static bool shows(String view, String id) => regions(view).any((r) => r.id == id);

  /// Which side of the body shows more of these muscles.
  static String side(Iterable<String> ids, bool female) {
    final want = ids.map((i) => coveredBy[i] ?? i).toSet();
    double area(String v) => regions(v).where((r) => want.contains(r.id)).fold(0, (t, r) => t + r.path.getBounds().size.width * r.path.getBounds().size.height);
    final f = female ? 'ff' : 'mf', b = female ? 'fb' : 'mb';
    return area(b) > area(f) ? b : f;
  }

  static Rect? bounds(String view, Set<String> ids) {
    Rect? box(Iterable<BodyRegion> rs) => rs.map((r) => r.path.getBounds()).fold(null, (a, b) => a?.expandToInclude(b) ?? b);
    final hits = regions(view).where((r) => ids.contains(r.id));
    final all = box(hits), one = box(hits.where((r) => r.side == 'l'));
    // Arms and legs are far apart, so move in on one of them.
    return all != null && one != null && all.width > one.width * 2.6 ? one : all;
  }
}

/// The body you can touch. Coral is the main muscle, sky helps.
class BodyMap extends StatefulWidget {
  final String view; // mf, mb, ff, fb
  final Set<String> main, also;

  /// When set, the camera moves in on these.
  final Set<String> zoom;
  final ValueChanged<String>? onTap;
  final double height;
  const BodyMap({super.key, this.view = 'mf', this.main = const {}, this.also = const {}, this.zoom = const {}, this.onTap, this.height = 420});
  @override
  State<BodyMap> createState() => _BodyMapState();
}

class _BodyMapState extends State<BodyMap> with SingleTickerProviderStateMixin {
  late final AnimationController _go = AnimationController(vsync: this, duration: const Duration(milliseconds: 560), value: 1);
  Rect? _from, _to;
  String _hover = '';

  @override
  void initState() {
    super.initState();
    if (BodyArt.ready) {
      _from = _to = _camera();
    } else {
      BodyArt.load().then((_) {
        if (mounted) setState(() => _from = _to = _camera());
      });
    }
  }

  @override
  void didUpdateWidget(BodyMap old) {
    super.didUpdateWidget(old);
    final next = _camera();
    if (next == _to) return;
    final flip = old.view != widget.view;
    _from = flip ? next : _now;
    _to = next;
    if (calm(context) || flip) {
      _go.value = 1;
    } else {
      _go.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _go.dispose();
    super.dispose();
  }

  Rect _camera() {
    final box = BodyArt.boxes[widget.view]!;
    final b = widget.zoom.isEmpty ? null : BodyArt.bounds(widget.view, widget.zoom.map((i) => coveredBy[i] ?? i).toSet());
    if (b == null) return box;
    final side = (b.longestSide * 1.35).clamp(340.0, box.height);
    return Rect.fromCenter(center: b.center, width: side, height: side);
  }

  Rect get _now => Rect.lerp(_from, _to, Curves.easeInOutCubic.transform(_go.value))!;

  (double, Offset) _fit(Rect cam, Size s) {
    final k = (s.width / cam.width) < (s.height / cam.height) ? s.width / cam.width : s.height / cam.height;
    return (k, Offset(s.width / 2, s.height / 2) - cam.center * k);
  }

  String _hit(Offset p, Size s) {
    final (k, o) = _fit(_now, s);
    final at = (p - o) / k;
    for (final r in BodyArt.regions(widget.view).reversed) {
      if (r.id.isNotEmpty && r.path.contains(at)) return r.id;
    }
    // Fingers are bigger than a rear delt: take the nearest muscle within reach.
    var best = '', near = 26 / k;
    for (final r in BodyArt.regions(widget.view)) {
      if (r.id.isEmpty) continue;
      final b = r.path.getBounds();
      final d = Offset((at.dx - at.dx.clamp(b.left, b.right)), (at.dy - at.dy.clamp(b.top, b.bottom))).distance;
      if (d < near) {
        near = d;
        best = r.id;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    Set<String> shown(Set<String> s) => s.map((i) => coveredBy[i] ?? i).toSet();
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        if (_to == null) return const SizedBox.expand();
        return Semantics(
          label: 'Body map, ${widget.view[0] == 'm' ? 'male' : 'female'}, ${widget.view[1] == 'f' ? 'front' : 'back'}${widget.main.isEmpty ? '' : '. Highlighted: ${widget.main.map((h) => headById[h]?.name).join(', ')}'}',
          child: MouseRegion(
            cursor: widget.onTap == null || _hover.isEmpty ? MouseCursor.defer : SystemMouseCursors.click,
            onHover: widget.onTap == null ? null : (e) {
              final h = _hit(e.localPosition, size);
              if (h != _hover) setState(() => _hover = h);
            },
            onExit: (_) => setState(() => _hover = ''),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: widget.onTap == null ? null : (e) {
                final h = _hit(e.localPosition, size);
                if (h.isNotEmpty) {
                  HapticFeedback.selectionClick();
                  widget.onTap!(h);
                }
              },
              child: AnimatedBuilder(
                  animation: _go,
                  builder: (_, _) {
                    final (k, o) = _fit(_now, size);
                    return CustomPaint(size: size, isComplex: true, painter: _BodyPaint(widget.view, shown(widget.main), shown(widget.also), _hover, k, o));
                  }),
            ),
          ),
        );
      }),
    );
  }
}

class _BodyPaint extends CustomPainter {
  final String view, hover;
  final Set<String> main, also;
  final double k;
  final Offset o;
  _BodyPaint(this.view, this.main, this.also, this.hover, this.k, this.o);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.translate(o.dx, o.dy);
    canvas.scale(k);
    final skin = Paint()..color = Color.alphaBlend(C.ink(.07), C.blush);
    final muscle = Paint()..color = Color.alphaBlend(C.ink(.17), C.blush);
    final line = Paint()..style = ui.PaintingStyle.stroke..color = C.white..strokeWidth = 2.4;
    for (final r in BodyArt.regions(view)) {
      final p = r.id.isEmpty ? skin : main.contains(r.id) ? (Paint()..color = C.coral) : also.contains(r.id) ? (Paint()..color = C.sky) : r.id == hover ? (Paint()..color = Color.alphaBlend(C.ink(.3), C.blush)) : muscle;
      canvas.drawPath(r.path, p);
      canvas.drawPath(r.path, line);
    }
  }

  @override
  bool shouldRepaint(_BodyPaint old) => old.view != view || old.k != k || old.o != o || old.hover != hover || old.main.join() != main.join() || old.also.join() != also.join();
}
