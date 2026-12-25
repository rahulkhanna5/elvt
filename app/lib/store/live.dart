import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'rows.dart';
import 'server.dart';
import 'store.dart';

/// Keeps the app and the server the same for a signed-in person.
/// Changes show on screen first and are saved a moment later. With no connection they wait on this device.
class Live {
  final Store s;
  final Server server;
  Live(this.s, this.server);

  /// What the server held when we last looked: table, row key, row.
  Rows _had = {};

  /// The exact text the server last sent for each table, to skip work when nothing changed.
  Map<String, String> _sent = {};
  final _photos = <String, Future<Uint8List>>{};
  Timer? _soon, _tick, _heard;
  bool _on = false, _pushing = false, _again = false, _chat = false, offline = false;
  int _version = 0, _ticks = 0;
  DateTime? _looked, _seenAt;

  static const all = ['me', 'talk', 'feed', 'admin'];

  Map<String, dynamic> toJson() => {'had': _had, 'offline': offline};
  void restore(Map m) {
    _had = {for (final t in (m['had'] as Map).entries) t.key: {for (final r in (t.value as Map).entries) r.key: Map<String, dynamic>.from(r.value)}};
  }

  // ---- Coming and going ----
  void start() {
    if (_on) return;
    _on = true;
    server.listen((table) {
      _heard?.cancel();
      _heard = Timer(const Duration(milliseconds: 200), () => pull(table == 'links' ? ['me', 'talk'] : ['talk']));
    }, () => s.loggedOut());
    // Messages arrive by themselves. When that connection is down, ask: often in an open chat, now and then elsewhere.
    _tick = Timer.periodic(const Duration(seconds: 5), (_) {
      final now = ++_ticks % 4 == 0;
      if (now && (offline || waiting)) unawaited(push());
      if ((now || _chat) && (!server.hearing || offline)) unawaited(pull(['talk']));
    });
    look(others: true, chat: false);
    _seen();
  }

  void stop() {
    _on = false;
    _soon?.cancel();
    _tick?.cancel();
    _heard?.cancel();
    server.hush();
    _had = {};
    _sent = {};
    _photos.clear();
    _version++;
    _looked = _seenAt = null;
    offline = false;
  }

  /// The app came back to the front.
  void resume() {
    if (!_on) return;
    unawaited(pull(all));
    _seen();
  }

  void _seen() {
    final now = DateTime.now();
    if (_seenAt != null && now.difference(_seenAt!).inMinutes < 10) return;
    _seenAt = now;
    unawaited(server.run('touch_seen').then((_) {}, onError: (_) {}));
  }

  /// Another page was opened. Pages with other people on them get the latest.
  void look({required bool others, required bool chat}) {
    _chat = chat;
    if (!_on || !others) return;
    if (_looked == null || DateTime.now().difference(_looked!).inSeconds > 15) {
      unawaited(pull(all));
    } else if (chat) {
      unawaited(pull(['talk']));
    }
  }

  // ---- Saving what changed here ----
  Rows _changes(Rows now) {
    // A row that left with its person, because coaching ended, was not deleted by anyone here.
    final me = s.myId, still = {me, if (me != null) for (final l in s.clientsOf(me)) l.client};
    bool mayDrop(String t, Row r) => !fixed.contains(t) && still.contains(r['client'] ?? r['person']);
    // A row the server makes, but that we have not seen yet, must be read before it is written.
    bool mayWrite(String t, String k) => !fixed.contains(t) || (_had[t]?.containsKey(k) ?? false);
    return {
      for (final t in keys.keys)
        t: {
          for (final e in now[t]!.entries) if (mayWrite(t, e.key) && jsonEncode(_had[t]?[e.key]) != jsonEncode(e.value)) e.key: e.value,
          for (final e in (_had[t] ?? const <String, Row>{}).entries) if (!now[t]!.containsKey(e.key) && mayDrop(t, e.value)) e.key: const {},
        },
    };
  }

  Set<String> get _mine => {for (final e in _changes(rowsOf(s)).entries) if (e.value.isNotEmpty) e.key};
  bool get waiting => _on && _had.isNotEmpty && _mine.isNotEmpty;

  void changed() {
    if (!_on) return;
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 700), push);
  }

  Future<void> push() async {
    if (!_on || _had.isEmpty) return; // nothing to compare with yet
    if (_pushing) {
      _again = true;
      return;
    }
    _pushing = true;
    _soon?.cancel();
    final todo = _changes(rowsOf(s))..removeWhere((_, rows) => rows.isEmpty);
    if (todo.isNotEmpty) {
      _version++;
      try {
        await Future.wait([for (final t in todo.entries) _save(t.key, t.value)]);
        _set(false);
      } on Offline {
        _set(true);
      }
      _version++;
      await s.save();
    }
    _pushing = false;
    if (_again) {
      _again = false;
      await push();
    }
  }

  Future<void> _save(String table, Map<String, Row> rows) async {
    final had = _had.putIfAbsent(table, () => {}), key = keys[table]!, fresh = <String, Row>{};
    void done(String k, Row? r) => r == null ? had.remove(k) : had[k] = r;

    Future<void> one(String k, Row? r, Future<void> Function() f) async {
      try {
        await f();
      } on Offline {
        rethrow;
      } on Refused catch (e) {
        s.tell(e.say);
      }
      done(k, r);
    }

    for (final MapEntry(key: k, value: r) in rows.entries) {
      final old = had[k];
      if (r.isEmpty) {
        await one(k, null, () => server.drop(table, {for (final c in key) c: old![c]}));
      } else if (old == null && !fixed.contains(table)) {
        fresh[k] = r;
      } else {
        final diff = {for (final e in r.entries) if (!key.contains(e.key) && jsonEncode(old?[e.key]) != jsonEncode(e.value)) e.key: e.value};
        if (diff.isNotEmpty) await one(k, r, () => server.change(table, {for (final c in key) c: r[c]}, diff));
      }
    }
    if (fresh.isEmpty) return;
    final keep = marks.contains(table);
    try {
      await server.put(table, fresh.values.toList(), key, keep: keep);
      fresh.forEach(done);
    } on Offline {
      rethrow;
    } on Refused {
      // One bad row must not hold back the rest.
      for (final e in fresh.entries) {
        await one(e.key, e.value, () => server.put(table, [e.value], key, keep: keep));
      }
    }
  }

  void _set(bool off) {
    if (offline == off || !_on) return;
    offline = off;
    s.refresh();
  }

  // ---- Reading what changed elsewhere ----
  Future<bool> pull(List<String> parts) async {
    if (!_on) return false;
    if (parts.length == all.length) _looked = DateTime.now();
    await push();
    for (var i = 0; i < 4; i++) {
      final v = _version, me = server.user;
      if (me == null || !_on) return false;
      final Row data;
      try {
        data = await server.load(parts);
      } on Offline {
        _set(true);
        return false;
      } on Refused {
        return false;
      }
      if (!_on) return false;
      if (v != _version || _pushing) {
        await push();
        continue; // something was sent while we waited, so this answer is already old
      }
      _set(false);
      take(data, me, everyone: parts.length == all.length);
      return true;
    }
    return false;
  }

  void take(Row data, String me, {bool everyone = false}) {
    if (everyone) _looked = DateTime.now();
    final mine = _had.isEmpty ? <String>{} : _mine;
    // Nothing new: leave the screen alone.
    final text = {for (final e in data.entries) e.key: jsonEncode(e.value)};
    if (mine.isEmpty && s.myId == me && text.entries.every((e) => _sent[e.key] == e.value)) return;
    _sent = {..._sent, ...text};
    s.myId = me;
    apply(s, data, me, mine: mine, everyone: everyone);
    final now = rowsOf(s);
    // What we just took in is what the server has. Unsaved tables keep their old picture, so they are still sent.
    _had = {for (final t in keys.keys) t: mine.contains(t) ? _had[t] ?? {} : now[t]!};
    s.refresh();
    unawaited(s.save());
  }

  // ---- Things the server decides ----
  /// Shows a change at once, asks the server, then reads the result. If the server says no, the change goes away again.
  Future<bool> act(Future<void> Function(Server) f, List<String> parts, {void Function()? undo, bool quiet = false}) async {
    _version++;
    var ok = true;
    try {
      await push();
      await f(server);
    } on Refused catch (e) {
      ok = false;
      undo?.call();
      if (!quiet) s.tell(e.say);
    }
    if (!_on) return ok;
    _version++;
    _sent.removeWhere((k, _) => true);
    if (!await pull(parts) && !ok) s.refresh();
    return ok;
  }

  Future<Uint8List> photo(String path) => _photos.putIfAbsent(path, () async {
        try {
          return await server.photo(path);
        } catch (_) {
          unawaited(_photos.remove(path));
          rethrow;
        }
      });
  void keepPhoto(String path, Uint8List bytes) => _photos[path] = Future.value(bytes);
}
