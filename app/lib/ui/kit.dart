import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../content/exercises.dart';
import '../content/foods.dart';
import '../content/guides.dart';
import '../content/muscles.dart';
import 'theme.dart';

export 'package:material_ui/material_ui.dart';
export 'package:go_router/go_router.dart';
export 'theme.dart';

bool calm(BuildContext c) => MediaQuery.disableAnimationsOf(c);
bool isWide(BuildContext c) => MediaQuery.sizeOf(c).width >= 900;

/// Every screen. A title, room to breathe, and content no wider than it should be.
class Screen extends StatelessWidget {
  final String? title, line;
  final List<Widget> children;
  final Widget? action, foot, head;
  final double wide;
  final bool back;
  const Screen({super.key, this.title, this.line, required this.children, this.action, this.foot, this.head, this.wide = 720, this.back = false});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width, pad = w < 600 ? 20.0 : 36.0;
    Widget lane(Widget child) => Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: wide + pad * 2), child: Padding(padding: EdgeInsets.symmetric(horizontal: pad), child: child)));
    return Scaffold(
      body: SafeArea(
        bottom: foot == null,
        child: Column(children: [
          Expanded(
            child: ListView(padding: EdgeInsets.only(top: back ? 6 : 22, bottom: 48), children: [
              if (back || (title == null && action != null))
                lane(Row(children: [if (back) Transform.translate(offset: const Offset(-10, 0), child: const Back()), const Spacer(), ?action])),
              ?head,
              if (title != null)
                lane(Padding(
                  padding: EdgeInsets.only(top: back ? 6 : 0, bottom: 18),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Semantics(header: true, child: Text(title!, style: T.h1)), if (line != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(line!, style: T.body.copyWith(color: C.ink(.75))))])),
                    if (!back && action != null) action!,
                  ]),
                )),
              for (final c in children) lane(Align(alignment: Alignment.centerLeft, child: c)),
            ]),
          ),
          if (foot != null) DecoratedBox(decoration: BoxDecoration(color: C.white, border: Border(top: BorderSide(color: C.ink(.08)))), child: SafeArea(top: false, child: lane(Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: foot)))),
        ]),
      ),
    );
  }
}

class Back extends StatelessWidget {
  const Back({super.key});
  @override
  Widget build(BuildContext context) => IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back_rounded, color: C.wine), onPressed: () => context.canPop() ? context.pop() : context.go('/'));
}

/// The main button. One per screen.
class Go extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool full, quiet;
  const Go(this.label, this.onTap, {super.key, this.icon, this.full = false, this.quiet = false});

  @override
  Widget build(BuildContext context) {
    final b = FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
          backgroundColor: quiet ? C.blush : C.coral, foregroundColor: C.wine, disabledBackgroundColor: C.ink(.06), disabledForegroundColor: C.ink(.6), textStyle: type(16, weight: 680, width: 104, line: 1.2), elevation: 0,
          minimumSize: const Size(48, 52), padding: const EdgeInsets.fromLTRB(20, 12, 26, 12), shape: RoundedRectangleBorder(borderRadius: dee(30))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [if (icon != null) ...[Icon(icon, size: 21), const SizedBox(width: 9)], Flexible(child: Text(label, textAlign: TextAlign.left))]),
    );
    return full ? SizedBox(width: double.infinity, child: b) : b;
  }
}

/// A soft D-shaped panel. Not a card for everything: use it for the one thing that matters.
class Panel extends StatelessWidget {
  final Widget child;
  final Color color;
  final VoidCallback? onTap;
  final EdgeInsets pad;
  final double round;
  const Panel({super.key, required this.child, this.color = C.blush, this.onTap, this.pad = const EdgeInsets.fromLTRB(20, 18, 26, 18), this.round = 44});

  @override
  Widget build(BuildContext context) => Material(color: color, borderRadius: dee(round, 6), clipBehavior: Clip.antiAlias, child: InkWell(onTap: onTap, child: Padding(padding: pad, child: SizedBox(width: double.infinity, child: child))));
}

/// One tappable line in a list.
class Row1 extends StatelessWidget {
  final String title;
  final String? line;
  final Widget? lead, end;
  final VoidCallback? onTap;
  final bool rule;
  const Row1(this.title, {super.key, this.line, this.lead, this.end, this.onTap, this.rule = true});

  @override
  Widget build(BuildContext context) => Semantics(
        button: onTap != null,
        child: InkWell(
        onTap: onTap,
        borderRadius: dee(24),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: rule ? BoxDecoration(border: Border(bottom: BorderSide(color: C.ink(.08)))) : null,
          child: Row(children: [
            if (lead != null) Padding(padding: const EdgeInsets.only(right: 14), child: lead!),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: T.h3), if (line != null && line!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(line!, style: T.small))])),
            if (end != null) Padding(padding: const EdgeInsets.only(left: 12), child: end!) else if (onTap != null) Icon(Icons.chevron_right_rounded, color: C.ink(.45)),
          ]),
        ),
      ));
}

class H extends StatelessWidget {
  final String text;
  final double top;
  final Widget? end;
  const H(this.text, {super.key, this.top = 34, this.end});
  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.only(top: top, bottom: 10), child: Row(children: [Expanded(child: Semantics(header: true, child: Text(text, style: T.h2))), ?end]));
}

/// The teaching format: short lines behind a small delta.
class Points extends StatelessWidget {
  final List<String> items;
  final Color mark;
  const Points(this.items, {super.key, this.mark = C.coral});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final i in items)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Padding(padding: const EdgeInsets.only(top: 5.5, right: 12), child: ExcludeSemantics(child: Delta(size: 11, color: mark))), Expanded(child: Text(i, style: T.body))])),
      ]);
}

/// The triangle inside the logo's D.
class Delta extends StatelessWidget {
  final double size;
  final Color color;
  final double turns; // 0 points right, -.25 up, .25 down
  const Delta({super.key, this.size = 12, this.color = C.coral, this.turns = 0});
  @override
  Widget build(BuildContext context) => RotatedBox(quarterTurns: (turns * 4).round() % 4, child: CustomPaint(size: Size(size, size), painter: _DeltaPaint(color)));
}

class _DeltaPaint extends CustomPainter {
  final Color c;
  const _DeltaPaint(this.c);
  @override
  void paint(Canvas canvas, Size s) => canvas.drawPath(Path()..moveTo(s.width * .08, 0)..lineTo(s.width, s.height / 2)..lineTo(s.width * .08, s.height)..close(), Paint()..color = c);
  @override
  bool shouldRepaint(_DeltaPaint o) => o.c != c;
}

/// The D mark, drawn from the approved logo.
class Mark extends StatelessWidget {
  final double size;
  final Color color, hole;
  const Mark({super.key, this.size = 34, this.color = C.coral, this.hole = C.white});
  @override
  Widget build(BuildContext context) => Semantics(label: 'Deltoid', image: true, child: CustomPaint(size: Size(size * .9, size), painter: _MarkPaint(color, hole)));
}

class _MarkPaint extends CustomPainter {
  final Color c, h;
  const _MarkPaint(this.c, this.h);
  @override
  void paint(Canvas canvas, Size s) {
    canvas.scale(s.height / 200);
    canvas.drawPath(
        Path()..fillType = PathFillType.evenOdd..moveTo(0, 0)..lineTo(80, 0)..arcToPoint(const Offset(80, 200), radius: const Radius.circular(100))..lineTo(0, 200)..close()..moveTo(56, 46)..lineTo(56, 154)..lineTo(142, 100)..close(), Paint()..color = c);
  }

  @override
  bool shouldRepaint(_MarkPaint o) => o.c != c;
}

/// A choice from a few. Selected is coral with a tick, so colour is never the only sign.
class Pick<V> extends StatelessWidget {
  final List<(V, String)> options;
  final bool Function(V) on;
  final ValueChanged<V> tap;
  final Color fill; // use white when the choices sit on a panel
  const Pick(this.options, {super.key, required this.on, required this.tap, this.fill = C.blush});
  static Pick<String> words(List<String> o, String now, ValueChanged<String> tap) => Pick([for (final x in o) (x, x)], on: (v) => v == now, tap: tap);

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (v, label) in options)
          Semantics(
            button: true, selected: on(v),
            child: Material(
              color: on(v) ? C.coral : fill, borderRadius: dee(24),
              child: InkWell(
                  onTap: () => tap(v), borderRadius: dee(24),
                  child: Container(constraints: const BoxConstraints(minHeight: 46), padding: const EdgeInsets.fromLTRB(14, 11, 19, 11), child: Row(mainAxisSize: MainAxisSize.min, children: [if (on(v)) const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.check_rounded, size: 18, color: C.wine)), Flexible(child: Text(label, style: on(v) ? T.bold : T.body))]))),
            ),
          ),
      ]);
}

/// Two or three views of the same thing.
class Tabs extends StatelessWidget {
  final List<String> names;
  final int now;
  final ValueChanged<int> tap;
  const Tabs(this.names, this.now, this.tap, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: C.blush, borderRadius: dee(26)), padding: const EdgeInsets.all(4),
        child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, n) in names.indexed)
            Semantics(
                button: true, selected: i == now,
                child: InkWell(
                    onTap: () => tap(i), borderRadius: dee(22),
                    child: AnimatedContainer(
                        duration: Duration(milliseconds: calm(context) ? 0 : 180), constraints: const BoxConstraints(minHeight: 44), padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
                        decoration: BoxDecoration(color: i == now ? C.white : C.none, borderRadius: dee(22)), child: Text(n, style: i == now ? T.bold : T.body, maxLines: 1))),
              ),
        ])),
      );
}

/// A progress bar with the D end.
class Bar extends StatelessWidget {
  final double value;
  final double height;
  final Color color, track;
  const Bar(this.value, {super.key, this.height = 12, this.color = C.coral, this.track = C.blush});
  @override
  Widget build(BuildContext context) => Semantics(
        value: '${(value * 100).round()} percent',
        child: ClipRRect(
          borderRadius: dee(height, 2),
          child: SizedBox(
              height: height,
              width: double.infinity, // or the track is only as wide as the filled part
              child: Stack(children: [
                Positioned.fill(child: ColoredBox(color: track)),
                TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: value.clamp(0, 1)), duration: Duration(milliseconds: calm(context) ? 0 : 700), curve: Curves.easeOutCubic,
                    builder: (_, v, _) => FractionallySizedBox(widthFactor: v, heightFactor: 1, child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: dee(height, 2))))),
              ])),
        ),
      );
}

/// A number that gets physically wider when you beat last time.
class Stretch extends StatelessWidget {
  final String text;
  final double size;
  final bool up;
  const Stretch(this.text, {super.key, this.size = 56, this.up = false});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      tween: Tween(begin: up ? 88 : 100, end: up ? 125 : 100), duration: Duration(milliseconds: calm(context) ? 0 : 620), curve: Curves.easeOutBack,
      builder: (_, w, _) => Text(text, style: type(size, weight: up ? 860 : 740, width: w.clamp(62, 125), line: 1, track: -size * .02), maxLines: 1));
}

class Stat extends StatelessWidget {
  final String value, label;
  final Widget? under;
  final double size;
  const Stat(this.value, this.label, {super.key, this.under, this.size = 28});
  @override
  Widget build(BuildContext context) => MergeSemantics(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: T.num(size))), const SizedBox(height: 5), Text(label, style: T.small), ?under]));
}

/// Equal columns that wrap on small screens.
class Cols extends StatelessWidget {
  final List<Widget> children;
  final double min, gap, runGap;
  const Cols(this.children, {super.key, this.min = 260, this.gap = 14, this.runGap = 14});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final n = max(1, ((c.maxWidth + gap) / (min + gap)).floor()).clamp(1, max(1, children.length));
        final w = (c.maxWidth - gap * (n - 1)) / n;
        return Wrap(spacing: gap, runSpacing: runGap, children: [for (final x in children) SizedBox(width: w - .01, child: x)]);
      });
}

class Face extends StatelessWidget {
  final String name;
  final double size;
  final bool onPanel;
  const Face(this.name, {super.key, this.size = 42, this.onPanel = false});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
      child: Container(width: size, height: size, alignment: const Alignment(-.12, 0), decoration: BoxDecoration(color: onPanel ? C.white : name.codeUnits.fold(0, (a, b) => a + b).isEven ? C.sky : C.blush, borderRadius: dee(size)), child: Text(name.isEmpty ? '?' : name[0].toUpperCase(), style: type(size * .42, weight: 760, width: 112, line: 1))));
}

/// The person's own face, which opens their page. A container, so a screen reader finds a button and not the end of the title.
class Mine extends StatelessWidget {
  final String name;
  const Mine(this.name, {super.key});
  @override
  Widget build(BuildContext context) => Semantics(container: true, button: true, label: 'Your profile', child: InkWell(borderRadius: dee(24), onTap: () => context.push('/me'), child: Face(name, size: 38)));
}

class Tag extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Tag(this.text, {super.key, this.color = C.sky, this.icon});
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.fromLTRB(9, 4, 13, 4), decoration: BoxDecoration(color: color, borderRadius: dee(16, 4)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [if (icon != null) Padding(padding: const EdgeInsets.only(right: 5), child: Icon(icon, size: 15, color: C.wine)), Flexible(child: Text(text, style: type(13, weight: 580, line: 1.25)))]));
}

/// Up, down or level against last time. Shape and words, not just colour.
class Versus extends StatelessWidget {
  final int way; // 1 up, 0 level, -1 down
  final String text;
  const Versus(this.way, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (way == 0) Container(width: 11, height: 3, color: C.ink(.6)) else Delta(size: 11, turns: way > 0 ? -.25 : .25, color: way > 0 ? C.coral : C.ink(.45)),
        const SizedBox(width: 7),
        Flexible(child: Text(text, style: way > 0 ? T.small.copyWith(color: C.wine, fontVariations: const [FontVariation('wght', 640)]) : T.small)),
      ]);
}

/// An empty place that says what to do next.
class Empty extends StatelessWidget {
  final String text;
  final String? label;
  final VoidCallback? onTap;
  const Empty(this.text, {super.key, this.label, this.onTap});
  @override
  Widget build(BuildContext context) => Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(text, style: T.body), if (label != null) Padding(padding: const EdgeInsets.only(top: 14), child: Go(label!, onTap))]));
}

void say(BuildContext c, String text) => ScaffoldMessenger.of(c)..clearSnackBars()..showSnackBar(SnackBar(content: Text(text)));

/// Opens a plain page of the website, such as /privacy. Those live in web/ so anyone can read them without the app.
Future<void> openPage(BuildContext c, String path) async {
  final page = kIsWeb ? Uri.base.resolve(path) : Uri.parse('https://deltoid-app.vercel.app').resolve(path);
  if (!await launchUrl(page, mode: LaunchMode.externalApplication) && c.mounted) say(c, 'That did not open. Visit $page');
}

Future<V?> sheet<V>(BuildContext context, String title, Widget Function(BuildContext) body) => showModalBottomSheet<V>(
    context: context, isScrollControlled: true, showDragHandle: true, constraints: const BoxConstraints(maxWidth: 640),
    builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(22, 0, 22, 26 + MediaQuery.viewInsetsOf(c).bottom),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Semantics(header: true, child: Text(title, style: T.h2)), const SizedBox(height: 14), body(c)]))));

Future<bool> sure(BuildContext context, String title, String text, String yes) async =>
    await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: Text(title), content: Text(text), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), Go(yes, () => Navigator.pop(c, true))])) ?? false;

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
String dateText(DateTime d) => '${d.day} ${_months[d.month - 1]}';
String timeText(int h, int m) => '${h % 12 == 0 ? 12 : h % 12}:${m.toString().padLeft(2, '0')} ${h < 12 ? 'am' : 'pm'}';
String when(DateTime d, DateTime now) {
  final days = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inHours / 24;
  return switch (days.round()) { 0 => 'Today', 1 => 'Tomorrow', -1 => 'Yesterday', > 1 && < 7 => weekdays[d.weekday - 1], < 0 && > -7 => '${-days.round()} days ago', _ => dateText(d) };
}

/// The same inside a sentence: 'joined yesterday', 'joined 18 Dec'.
String whenIn(DateTime d, DateTime now) {
  final w = when(d, now);
  return const ['Today', 'Tomorrow', 'Yesterday'].contains(w) ? w.toLowerCase() : w;
}

/// Links used by lessons, search and saved items: "muscle:biceps", "guide:pace", "move:squat", "lesson:rest", "recipe:poha".
({String title, String line, String path}) lookUp(String key) {
  final [kind, id] = key.split(':');
  return switch (kind) {
    'muscle' => (title: muscleById[id]!.name, line: muscleById[id]!.latin, path: '/learn/muscle/$id'),
    'move' => (title: exerciseById[id]!.name, line: exerciseById[id]!.gear, path: '/learn/move/$id'),
    'guide' => (title: guideById[id]!.title, line: guideById[id]!.group, path: '/learn/guide/$id'),
    'lesson' => (title: lessonById[id]!.question, line: 'One-minute lesson', path: '/learn/lesson/$id'),
    _ => (title: recipes.firstWhere((r) => r.id == id).name, line: 'Recipe', path: '/fuel/recipe/$id'),
  };
}
