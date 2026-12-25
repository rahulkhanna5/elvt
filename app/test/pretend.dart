import 'dart:typed_data';

import 'package:deltoid/store/server.dart';

/// A server with one new account and nothing else, for screen tests.
class Pretend implements Server {
  @override
  String? user;
  String name = '', path = 'learn';
  final saved = <String>[];

  @override
  Future<void> wake() async {}
  @override
  Future<String?> signUp({required String name, required String email, required String password, required String path}) async {
    user = '00000000-0000-4000-8000-000000000001';
    this.name = name;
    this.path = path;
    return null;
  }

  @override
  Future<void> logIn(String email, String password) async => throw const Refused('Email or password is wrong.');
  @override
  Future<void> logOut() async => user = null;
  @override
  Future<void> forgot(String email) async => saved.add('forgot $email');
  @override
  Future<void> openLink(Uri link) async => throw const Refused('That link has run out.');
  @override
  Future<void> newPassword(String password) async {}
  @override
  String? get email => null;

  @override
  Future<Row> load(List<String> parts) async => {
        'people': [
          {'id': user, 'name': name, 'role': path == 'trainer' ? 'trainer' : 'athlete', 'path': path, 'city': '', 'bio': '', 'sport': 'General gym training', 'level': 'Beginner', 'joined_at': '2026-06-01T00:00:00Z', 'managed': false, 'trainer': null, 'account': {'seen_at': '2026-06-01T00:00:00Z', 'suspended': false, 'premium_until': null, 'warning': ''}, 'clients': 0},
        ],
        'details': [
          {'person': user, 'ready': false, 'sex': '', 'age': null, 'cm': null, 'kg': null, 'goal': 'Get fitter', 'diet': 'Vegetarian', 'region': 'North', 'food_mode': 'None', 'gear': 'Full gym', 'focus': '', 'budget': 2, 'days_a_week': 3, 'minutes': 60, 'conditions': []},
        ],
        'plans': [
          {'person': user, 'days': [], 'coach_note': '', 'lean': 0, 'menu': {}, 'set_by': null},
        ],
        for (final t in ['goals', 'bests', 'workouts', 'runs', 'food_log', 'check_ins', 'weights', 'settings', 'follows', 'blocks', 'links', 'client_notes', 'messages', 'bookings', 'posts', 'replies', 'likes']) t: [],
      };

  @override
  Future<dynamic> run(String function, [Row args = const {}]) async => null;
  @override
  Future<Map> pay(Row ask) async => throw const Closed();
  @override
  Future<void> add(String table, Row row) async => saved.add(table);
  @override
  Future<void> put(String table, List<Row> rows, List<String> keys, {bool keep = false}) async => saved.add(table);
  @override
  Future<void> change(String table, Row where, Row values) async => saved.add(table);
  @override
  Future<void> drop(String table, Row where) async => saved.add(table);
  @override
  Future<void> savePhoto(String path, Uint8List bytes, String type) async {}
  @override
  Future<Uint8List> photo(String path) async => Uint8List(0);
  @override
  Future<void> dropPhotos(String folder) async {}
  @override
  void listen(void Function(String table) heard, void Function() gone) {}
  @override
  bool get hearing => true;
  @override
  void hush() {}
}
