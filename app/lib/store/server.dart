import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase/supabase.dart' hide Session;

typedef Row = Map<String, dynamic>;

/// The server said no, with a reason a person can read.
class Refused implements Exception {
  final String say;
  const Refused(this.say);
  @override
  String toString() => say;
}

/// No answer from the server. Worth trying again later.
class Offline extends Refused {
  const Offline() : super('No connection. Check your internet and try again.');
}

/// The part that takes payments is not set up.
class Closed extends Refused {
  const Closed() : super('Payments are not switched on yet.');
}

/// Everything the app asks of a server. Tests use a pretend one.
abstract class Server {
  /// The id of the signed-in person.
  String? get user;

  /// Finds a saved login. No network needed.
  Future<void> wake();

  /// Null when signed in, or what to do next.
  Future<String?> signUp({required String name, required String email, required String password, required String path});
  Future<void> logIn(String email, String password);
  Future<void> logOut();

  /// Emails a link for choosing a new password. It says nothing about whether the account exists.
  Future<void> forgot(String email);

  /// Logs in with the link from that email.
  Future<void> openLink(Uri link);
  Future<void> newPassword(String password);
  String? get email;

  Future<Row> load(List<String> parts);
  Future<dynamic> run(String function, [Row args = const {}]);
  /// Asks the payment function on the server, in supabase/functions/pay.
  Future<Map> pay(Row ask);
  Future<void> add(String table, Row row);

  /// Adds rows, or updates them when they exist. With [keep], rows that exist are left alone.
  Future<void> put(String table, List<Row> rows, List<String> keys, {bool keep = false});
  Future<void> change(String table, Row where, Row values);
  Future<void> drop(String table, Row where);

  Future<void> savePhoto(String path, Uint8List bytes, String type);
  Future<Uint8List> photo(String path);
  Future<void> dropPhotos(String folder);

  /// Calls [heard] with a table name when something changes for this person, and [gone] when the login ends.
  void listen(void Function(String table) heard, void Function() gone);
  bool get hearing;
  void hush();
}

/// The Deltoid project. This key is made to be public: the access rules in the database decide what it can do.
class Supabase implements Server {
  static const _url = String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://ausptzbmtsajeeqrusjy.supabase.co');
  static const _key = String.fromEnvironment('SUPABASE_KEY', defaultValue: 'sb_publishable_vg_mx5xVN16GY2-awuie-Q_BXT9EIRy');
  static const _saved = 'deltoid.session', _wait = Duration(seconds: 20);

  final SupabaseClient _c;
  StreamSubscription<AuthState>? _auth;
  RealtimeChannel? _channel;
  void Function()? _gone;
  bool _hearing = false;

  Supabase({String url = _url, String key = _key}) : _c = SupabaseClient(url, key, authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit)) {
    _auth = _c.auth.onAuthStateChange.listen((e) async {
      final box = await SharedPreferences.getInstance(), now = _c.auth.currentSession;
      if (now != null) await box.setString(_saved, jsonEncode(now.toJson()));
      if (e.event != AuthChangeEvent.signedOut) return;
      await box.remove(_saved);
      _gone?.call();
    }, onError: (_) {});
  }

  void close() {
    hush();
    _auth?.cancel();
    _c.dispose();
  }

  @override
  String? get user => _c.auth.currentUser?.id;
  @override
  String? get email => _c.auth.currentUser?.email;
  @override
  bool get hearing => _hearing;

  @override
  Future<void> wake() async {
    final saved = (await SharedPreferences.getInstance()).getString(_saved);
    if (saved == null) return;
    try {
      await _c.auth.setInitialSession(saved);
    } catch (_) {
      // A login that cannot be read means logging in again.
    }
  }

  @override
  Future<String?> signUp({required String name, required String email, required String password, required String path}) => _ask(() async {
        final r = await _c.auth.signUp(email: email, password: password, data: {'name': name, 'path': path, 'adult': true});
        return r.session == null ? 'Open the link we sent to $email, then log in. No email? Check spam. You may already have an account.' : null;
      });

  @override
  Future<void> logIn(String email, String password) => _ask(() => _c.auth.signInWithPassword(email: email, password: password));

  @override
  Future<void> logOut() async {
    hush();
    try {
      await _c.auth.signOut().timeout(const Duration(seconds: 5));
    } catch (_) {
      // Offline. The login is already gone from this device.
    }
  }

  // The link opens the website address set in Supabase, so there is no other address to allow there.
  @override
  Future<void> forgot(String email) => _ask(() => _c.auth.resetPasswordForEmail(email));
  @override
  Future<void> openLink(Uri link) => _ask(() => _c.auth.getSessionFromUrl(link));
  @override
  Future<void> newPassword(String password) => _ask(() => _c.auth.updateUser(UserAttributes(password: password)));

  @override
  Future<Row> load(List<String> parts) => _ask(() async => Map<String, dynamic>.from(await _c.rpc('load', params: {'parts': parts}) as Map));
  @override
  Future<dynamic> run(String function, [Row args = const {}]) => _ask(() async => await _c.rpc(function, params: args));
  @override
  Future<Map> pay(Row ask) => _ask(() async => (await _c.functions.invoke('pay', body: ask)).data as Map);
  @override
  Future<void> add(String table, Row row) => _ask(() => _c.from(table).insert(row));
  @override
  Future<void> put(String table, List<Row> rows, List<String> keys, {bool keep = false}) => _ask(() => _c.from(table).upsert(rows, onConflict: keys.join(','), ignoreDuplicates: keep));
  @override
  Future<void> change(String table, Row where, Row values) => _ask(() => _where(_c.from(table).update(values), where));
  @override
  Future<void> drop(String table, Row where) => _ask(() => _where(_c.from(table).delete(), where));

  PostgrestFilterBuilder<dynamic> _where(PostgrestFilterBuilder<dynamic> q, Row where) => where.entries.fold(q, (q, e) => e.value == null ? q.isFilter(e.key, null) : q.eq(e.key, e.value as Object));

  @override
  Future<void> savePhoto(String path, Uint8List bytes, String type) => _ask(() => _c.storage.from('chat').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: type)));
  @override
  Future<Uint8List> photo(String path) => _ask(() => _c.storage.from('chat').download(path));
  @override
  Future<void> dropPhotos(String folder) => _ask(() async {
        final box = _c.storage.from('chat');
        for (final f in await box.list(path: folder)) {
          final files = await box.list(path: '$folder/${f.name}', searchOptions: const SearchOptions(limit: 1000));
          if (files.isNotEmpty) await box.remove([for (final x in files) '$folder/${f.name}/${x.name}']);
        }
      });

  @override
  void listen(void Function(String table) heard, void Function() gone) {
    hush();
    _gone = gone;
    final token = _c.auth.currentSession?.accessToken;
    if (token != null) _c.realtime.setAuth(token);
    var channel = _c.channel('mine');
    for (final t in ['messages', 'bookings', 'links']) {
      channel = channel.onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: t, callback: (_) => heard(t));
    }
    _channel = channel.subscribe((status, _) => _hearing = status == RealtimeSubscribeStatus.subscribed);
  }

  @override
  void hush() {
    final c = _channel;
    _channel = null;
    _gone = null;
    _hearing = false;
    if (c != null) unawaited(_c.removeChannel(c).then((_) {}, onError: (_) {}));
  }

  /// Runs a request and turns every failure into plain words.
  Future<T> _ask<T>(FutureOr<T> Function() f) async {
    try {
      return await Future.sync(f).timeout(_wait);
    } on Refused {
      rethrow;
    } on AuthRetryableFetchException {
      throw const Offline();
    } on AuthException catch (e) {
      throw Refused(switch (e.code) {
        'invalid_credentials' => 'Email or password is wrong.',
        'email_not_confirmed' => 'Open the link in the email we sent you first, then log in. No email? Create the account again to get a new one.',
        'same_password' => 'That is your old password. Choose a new one.',
        'otp_expired' || 'session_not_found' || 'bad_jwt' => 'That link has run out or was used already. Ask for a new one.',
        'user_already_exists' || 'email_exists' => 'That email already has an account. Log in instead.',
        'weak_password' => 'That password is too easy to guess. Try a longer one.',
        'email_address_invalid' || 'email_address_not_authorized' => 'We cannot send email to that address. Try another one.',
        'over_email_send_rate_limit' || 'over_request_rate_limit' => 'Too many tries. Wait a few minutes.',
        'user_banned' => 'This account is suspended. Write to support to appeal.',
        'signup_disabled' => 'New accounts are closed for now.',
        _ => 'That did not work. Try again in a minute.',
      });
    } on PostgrestException catch (e) {
      throw switch (e.code) {
        // Written by our own database functions, for people to read.
        'P0001' => Refused(e.message),
        '42501' when !RegExp('permission denied|row-level security').hasMatch(e.message) => Refused(e.message),
        '42501' => const Refused('Your account cannot do that.'),
        '23P01' => const Refused('That time was just taken. Pick another one.'),
        '23514' || '22001' || '22003' => const Refused('Something there is too long or out of range.'),
        'PGRST202' => const Refused('Accounts are not switched on yet. Try a sample account for now.'),
        'PGRST301' || 'PGRST303' || '502' || '503' || '504' || '57014' => const Offline(),
        _ => const Refused('That did not work. Try again in a minute.'),
      };
    } on FunctionException catch (e) {
      final d = e.details;
      if (e.status == 404 && (d is! Map || d['error'] is! String || '${d['error']}'.startsWith('Payments'))) throw const Closed();
      throw d is Map && d['error'] is String ? Refused(d['error']) : const Refused('That did not work. Try again in a minute.');
    } on StorageException catch (e) {
      throw Refused(e.statusCode == '413' ? 'That photo is too large. Try a smaller one.' : 'The photo did not go through.');
    } catch (_) {
      throw const Offline();
    }
  }
}
