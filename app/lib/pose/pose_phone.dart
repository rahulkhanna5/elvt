import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../logic/reps.dart';
import 'pose.dart';

/// iPhone and iPad use Apple's own body tracking, written in ios/Runner/PoseCamera.swift.
/// Android uses the same model as the website, in PoseCamera.kt.
PoseSource? camera() => Platform.isIOS || Platform.isAndroid ? _PhonePose() : null;

class _PhonePose implements PoseSource {
  static const _call = MethodChannel('deltoid/camera'), _frames = EventChannel('deltoid/pose');
  StreamSubscription? _sub;

  @override
  Future<String?> start(void Function(PoseFrame, Size) onFrame) async {
    _sub = _frames.receiveBroadcastStream().listen((m) {
      final (f, size) = readFrame(m as Map);
      onFrame(f, size);
    }, onError: (_) {});
    try {
      return await _call.invokeMethod<String>('start');
    } on PlatformException catch (e) {
      return e.message ?? 'The camera did not start.';
    }
  }

  @override
  void stop() {
    _sub?.cancel();
    _call.invokeMethod('stop').ignore();
  }

  @override
  Widget get view => Platform.isIOS ? const UiKitView(viewType: 'deltoid/camera') : const AndroidView(viewType: 'deltoid/camera');
}
