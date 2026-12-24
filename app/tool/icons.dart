// Draws the Delta app icon at every size iOS, Android and the web ask for. Run: flutter test --no-pub tool/icons.dart
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:deltoid/ui/theme.dart';
import 'package:flutter_test/flutter_test.dart';

final _table = [for (var n = 0; n < 256; n++) () { var c = n; for (var k = 0; k < 8; k++) { c = c.isOdd ? 0xEDB88320 ^ (c >> 1) : c >> 1; } return c; }()];

/// A PNG with no transparency, which the App Store insists on.
Uint8List png(Uint8List rgba, int n) {
  final out = BytesBuilder()..add([137, 80, 78, 71, 13, 10, 26, 10]);
  Uint8List u32(int v) => (ByteData(4)..setUint32(0, v)).buffer.asUint8List();
  void chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    var c = 0xFFFFFFFF;
    for (final b in body) {
      c = _table[(c ^ b) & 255] ^ (c >> 8);
    }
    out..add(u32(data.length))..add(body)..add(u32(c ^ 0xFFFFFFFF));
  }

  final rows = BytesBuilder();
  for (var y = 0; y < n; y++) {
    rows.addByte(0);
    for (var x = 0; x < n; x++) {
      final i = (y * n + x) * 4;
      rows.add([rgba[i], rgba[i + 1], rgba[i + 2]]);
    }
  }
  chunk('IHDR', [...u32(n), ...u32(n), 8, 2, 0, 0, 0]);
  chunk('IDAT', ZLibCodec(level: 9).encode(rows.toBytes()));
  chunk('IEND', []);
  return out.toBytes();
}

Future<void> icon(String path, int n, {double scale = 1}) async {
  final r = PictureRecorder(), c = Canvas(r);
  c.scale(n / 512);
  c.drawRect(const Rect.fromLTWH(0, 0, 512, 512), Paint()..color = C.coral);
  c.translate(256, 256);
  c.scale(1.4336 * scale);
  c.translate(-90, -100);
  c.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..lineTo(80, 0)
        ..arcToPoint(const Offset(80, 200), radius: const Radius.circular(100))
        ..lineTo(0, 200)
        ..close()
        ..addPolygon(const [Offset(56, 46), Offset(56, 154), Offset(142, 100)], true),
      Paint()..color = C.wine);
  final image = await r.endRecording().toImage(n, n);
  File(path).writeAsBytesSync(png((await image.toByteData())!.buffer.asUint8List(), n));
}

void main() => testWidgets('icons', (t) => t.runAsync(() async {
      const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
      for (final f in Directory(ios).listSync().whereType<File>().where((f) => f.path.endsWith('.png'))) {
        final m = RegExp(r'-([\d.]+)x[\d.]+@(\d)x').firstMatch(f.path)!;
        await icon(f.path, (double.parse(m[1]!) * int.parse(m[2]!)).round());
      }
      for (final (d, n) in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]) {
        await icon('android/app/src/main/res/mipmap-$d/ic_launcher.png', n);
      }
      await icon('web/favicon.png', 32, scale: 1.25);
      for (final n in [192, 512]) {
        await icon('web/icons/Icon-$n.png', n);
        await icon('web/icons/Icon-maskable-$n.png', n, scale: .82);
      }
    }));
