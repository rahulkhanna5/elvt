import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

// A browser alarm needs two things it does not get by itself.
// A lit screen: given while the page is showing, and taken back whenever it is hidden.
// Leave to make sound: Safari gives it to one sound at a time, only during a tap. So a tap starts the alarm sound muted and stops it again.

const _dark = 'This browser will not keep the screen on, so the alarm may not ring. Set your screen to never lock tonight, or use another alarm.';
const _silent = 'Tap here once. Until you do, this browser keeps the alarm silent.';

final web.HTMLAudioElement _bell = web.HTMLAudioElement()
  ..loop = true
  ..preload = 'auto'
  ..src = ui_web.assetManager.getAssetUrl('assets/sound/alarm.wav');
bool Function() _wanted = () => false;
void Function(String) _say = (_) {};
web.WakeLockSentinel? _light;
bool _on = false, _asking = false, _refused = false, _free = false, _ringing = false;

void ready(bool Function() wanted, void Function(String) tell) {
  _wanted = wanted;
  _say = tell;
  final tap = ((web.Event _) => _tap()).toJS;
  for (final e in ['pointerup', 'touchend', 'click', 'keydown']) {
    web.document.addEventListener(e, tap, true.toJS);
  }
  web.document.addEventListener('visibilitychange', ((web.Event _) => _ask()).toJS);
}

void awake(bool on) {
  _on = on;
  if (on) {
    _ask();
  } else {
    _light?.release();
    _light = null;
    _refused = false;
  }
  _tell();
}

void ring() {
  _ringing = true;
  _play();
}

void hush() {
  _ringing = false;
  _bell.pause();
}

void _tap() {
  if (!_wanted()) return;
  if (_ringing) {
    if (_bell.paused) _play();
  } else if (!_free) {
    _free = true;
    _bell.muted = true;
    _bell.play().toDart.then((_) {
      if (!_ringing) _bell.pause();
    }, onError: (_) {
      _free = false;
    }).whenComplete(() {
      _bell.muted = false;
      _tell();
    });
  }
  _ask();
}

void _play() {
  _bell
    ..muted = false
    ..currentTime = 0;
  _bell.play().toDart.then((_) => _free = true, onError: (_) => _free = false).whenComplete(_tell);
}

Future<void> _ask() async {
  if (!_on || _light != null || _asking || web.document.visibilityState != 'visible') return;
  _asking = true;
  try {
    if (!(web.window.navigator as JSObject).has('wakeLock')) throw StateError('too old');
    final light = await web.window.navigator.wakeLock.request('screen').toDart;
    if (_on) {
      _light = light;
      light.onrelease = ((web.Event _) {
        if (_light != light) return;
        _light = null;
        // Hidden pages always lose it and ask again when shown. Losing it while showing means the device said no.
        _refused = web.document.visibilityState == 'visible';
        _tell();
      }).toJS;
    } else {
      light.release();
    }
    _refused = false;
  } catch (_) {
    _refused = _on && web.document.visibilityState == 'visible';
  }
  _asking = false;
  _tell();
}

/// Never during a build, which is when pages turn this on.
void _tell() => scheduleMicrotask(() => _say(!_on ? '' : !_free ? _silent : _refused ? _dark : ''));
