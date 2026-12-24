import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import '../logic/reps.dart';
import 'pose.dart';

extension type _Pose(JSObject _) implements JSObject {
  external JSPromise<JSString?> start(web.HTMLVideoElement video, JSFunction onFrame);
  external void stop();
}

@JS('deltoidPose')
external _Pose? get _pose;

PoseSource? camera() => _WebPose();

class _WebPose implements PoseSource {
  static int _n = 0;
  final String _id = 'deltoid-camera-${_n++}';
  final web.HTMLVideoElement _video = web.HTMLVideoElement()
    ..autoplay = true
    ..muted = true
    ..playsInline = true;

  _WebPose() {
    _video.style
      ..width = '100%'
      ..height = '100%'
      ..objectFit = 'cover'
      ..transform = 'scaleX(-1)';
    ui_web.platformViewRegistry.registerViewFactory(_id, (int _) => _video);
  }

  @override
  Future<String?> start(void Function(PoseFrame, Size) onFrame) async {
    final p = _pose;
    if (p == null) return 'The camera counter did not load. Check your connection and try again.';
    final wrong = await p.start(_video, ((JSString s) {
      final (f, size) = readFrame(jsonDecode(s.toDart));
      onFrame(f, size);
    }).toJS).toDart;
    return wrong?.toDart;
  }

  @override
  void stop() => _pose?.stop();

  @override
  Widget get view => HtmlElementView(viewType: _id);
}
