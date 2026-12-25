import 'admin/admin.dart';
import 'athlete/count.dart';
import 'athlete/food.dart';
import 'athlete/me.dart';
import 'athlete/people.dart';
import 'athlete/today.dart';
import 'athlete/train.dart';
import 'learn/learn.dart';
import 'learn/library.dart';
import 'learn/tools.dart';
import 'start.dart';
import 'store/store.dart';
import 'trainer/trainer.dart';
import 'ui/kit.dart';
import 'ui/wordmark.dart';

class DeltoidApp extends StatefulWidget {
  final Store store;
  final String? at;
  const DeltoidApp(this.store, {super.key, this.at});
  @override
  State<DeltoidApp> createState() => _DeltoidAppState();
}

class _DeltoidAppState extends State<DeltoidApp> {
  late final router = buildRouter(widget.store, widget.at);
  final _words = GlobalKey<ScaffoldMessengerState>();
  late final AppLifecycleListener _life;
  String _at = '';

  @override
  void initState() {
    super.initState();
    final s = widget.store;
    s.tell = (text) => _words.currentState?..clearSnackBars()..showSnackBar(SnackBar(content: Text(text)));
    _life = AppLifecycleListener(onResume: s.resume, onHide: s.pause);
    router.routerDelegate.addListener(_moved);
  }

  /// Pages that show other people fetch the latest when they open.
  void _moved() {
    final pages = router.routerDelegate.currentConfiguration;
    if (pages.isEmpty) return;
    final path = pages.last.matchedLocation; // the page on top, also when it was opened over a tab
    if (path == _at) return;
    _at = path;
    widget.store.look(others: _in(path, ['/people', '/chats', '/clients', '/schedule', '/admin', '/today']), chat: _in(path, ['/chats']));
  }

  @override
  void dispose() {
    _life.dispose();
    router.routerDelegate.removeListener(_moved);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scope(
        store: widget.store,
        child: MaterialApp.router(title: 'Deltoid', debugShowCheckedModeBanner: false, theme: buildTheme(), scaffoldMessengerKey: _words, routerConfig: router, builder: (c, child) => AlarmWatch(router: router, child: child!)),
      );
}

String homeOf(Profile p) => switch (p.role) { 'admin' => '/admin', 'trainer' => '/clients', _ => p.path == 'learn' ? '/learn' : '/today' };

bool _in(String path, List<String> p) => p.any((x) => path == x || path.startsWith('$x/'));

/// Pages that need no account.
bool open(String path) => path == '/' || _in(path, ['/login', '/join', '/forgot', '/new-password', '/learn', '/tools', '/rules', '/fuel/recipe']);

/// Who may open what. The database repeats these rules for real accounts.
String? guard(Store s, String path) {
  final me = s.me;
  bool at(List<String> p) => _in(path, p);
  if (s.resetting) return path == '/new-password' ? null : '/new-password';
  if (path == '/new-password') return me == null || me.sample ? '/login' : homeOf(me);
  if (me == null) return open(path) ? null : '/join';
  if (me.suspended) return path == '/stopped' ? null : '/stopped';
  if (!me.ready) return path == '/setup' ? null : '/setup';
  if (me.sample && at(['/login', '/join', '/forgot'])) return null; // trying a sample never blocks a real account
  if (path == '/' || at(['/login', '/join', '/forgot', '/setup', '/stopped'])) return homeOf(me);
  if (at(['/admin']) && me.role != 'admin') return homeOf(me);
  if (at(['/clients', '/schedule']) && me.role != 'trainer') return homeOf(me);
  if (me.role == 'admin' && !at(['/admin', '/learn', '/me', '/rules', '/tools', '/people'])) return '/admin';
  return null;
}

GoRouter buildRouter(Store store, [String? at]) {
  Widget mine(String path, Widget child) => open(path) ? child : _Mine(child);
  GoRoute page(String path, Widget Function(GoRouterState) build) => GoRoute(path: path, builder: (_, s) => mine(path, build(s)));
  GoRoute tab(String path, Widget child) => GoRoute(path: path, pageBuilder: (_, s) => NoTransitionPage(key: s.pageKey, child: mine(path, child)));
  String id(GoRouterState s) => s.pathParameters['id']!;
  return GoRouter(
    initialLocation: at ?? '/',
    refreshListenable: store,
    redirect: (_, s) => guard(store, s.uri.path),
    errorBuilder: (_, _) => const Lost(),
    routes: [
      page('/', (_) => const Welcome()),
      page('/login', (_) => const Login()),
      page('/join', (s) => Join(path: s.uri.queryParameters['as'])),
      page('/forgot', (_) => const Forgot()),
      page('/new-password', (_) => const NewPassword()),
      page('/setup', (_) => const Setup()),
      page('/stopped', (_) => const Stopped()),
      page('/ring', (_) => const Ring()),
      page('/count', (s) => CountPage(move: s.uri.queryParameters['move'])),
      page('/train/day/:id', (s) => LogDay(int.tryParse(id(s)) ?? 0)),
      ShellRoute(
        builder: (_, s, child) => Shell(path: s.uri.path, child: child),
        routes: [
          tab('/learn', const Learn()),
          page('/learn/search', (_) => const SearchPage()),
          page('/learn/moves', (s) => MovesPage(head: s.uri.queryParameters['head'])),
          page('/learn/lessons', (_) => const Lessons()),
          page('/learn/sports', (_) => const SportsPage()),
          page('/learn/muscle/:id', (s) => MusclePage(id(s), head: s.uri.queryParameters['head'])),
          page('/learn/move/:id', (s) => MovePage(id(s))),
          page('/learn/guide/:id', (s) => GuidePage(id(s))),
          page('/learn/lesson/:id', (s) => Lessons(first: id(s))),
          page('/learn/sport/:id', (s) => SportPage(id(s))),
          tab('/tools', const Tools()),
          tab('/today', const Today()),
          page('/checkin', (_) => const CheckInPage()),
          page('/alarm', (_) => const AlarmPage()),
          tab('/train', const Train()),
          page('/train/run', (_) => const RunPage()),
          page('/train/bests', (_) => const BestsPage()),
          page('/train/events', (_) => const EventsPage()),
          page('/train/event/:id', (s) => EventPage(id(s))),
          page('/train/journey', (_) => const JourneyPage()),
          tab('/fuel', const Fuel()),
          page('/fuel/foods', (_) => const FoodsPage()),
          page('/fuel/recipe/:id', (s) => RecipePage(id(s))),
          page('/fuel/week', (_) => const WeekPage()),
          tab('/people', const People()),
          page('/people/trainer/:id', (s) => TrainerPage(id(s))),
          page('/people/post/:id', (s) => PostPage(id(s))),
          tab('/chats', const Chats()),
          page('/chats/:id', (s) => ChatPage(id(s))),
          tab('/me', const Me()),
          page('/me/edit', (_) => const EditMe()),
          page('/premium', (_) => const Premium()),
          page('/rules', (_) => const Rules()),
          tab('/clients', const Clients()),
          page('/clients/:id', (s) => ClientPage(id(s))),
          tab('/schedule', const Schedule()),
          tab('/admin', const Overview()),
          tab('/admin/people', const AdminPeople()),
          tab('/admin/reports', const Reports()),
          tab('/admin/trainers', const AdminTrainers()),
        ],
      ),
    ],
  );
}

/// A page about the signed-in person. It goes blank at log out, while it is still sliding away.
class _Mine extends StatelessWidget {
  final Widget child;
  const _Mine(this.child);
  @override
  Widget build(BuildContext context) => context.store.me == null ? const ColoredBox(color: C.white) : child;
}

typedef _Item = (String path, String name, IconData icon, List<String> also);

List<_Item> _items(Store s) {
  final me = s.me;
  if (me == null) return const [('/learn', 'Learn', Icons.accessibility_new_rounded, []), ('/tools', 'Tools', Icons.straighten_rounded, []), ('/join', 'Join', Icons.person_add_alt_rounded, [])];
  return switch (me.role) {
    'admin' => const [('/admin', 'Overview', Icons.insights_rounded, []), ('/admin/people', 'People', Icons.group_outlined, []), ('/admin/reports', 'Reports', Icons.flag_outlined, []), ('/admin/trainers', 'Trainers', Icons.verified_outlined, []), ('/me', 'You', Icons.person_outline_rounded, [])],
    'trainer' => const [('/clients', 'Clients', Icons.group_outlined, []), ('/schedule', 'Schedule', Icons.calendar_today_rounded, []), ('/chats', 'Chats', Icons.chat_bubble_outline_rounded, []), ('/learn', 'Learn', Icons.accessibility_new_rounded, ['/tools']), ('/today', 'Me', Icons.fitness_center_rounded, ['/train', '/fuel', '/me', '/people', '/checkin', '/alarm'])],
    _ => me.path == 'learn'
        ? const [('/learn', 'Learn', Icons.accessibility_new_rounded, []), ('/tools', 'Tools', Icons.straighten_rounded, []), ('/people', 'People', Icons.group_outlined, ['/chats']), ('/me', 'You', Icons.person_outline_rounded, ['/premium'])]
        : const [('/today', 'Today', Icons.wb_sunny_outlined, ['/checkin', '/alarm', '/me']), ('/learn', 'Learn', Icons.accessibility_new_rounded, ['/tools']), ('/train', 'Train', Icons.fitness_center_rounded, []), ('/fuel', 'Food', Icons.restaurant_rounded, []), ('/people', 'People', Icons.group_outlined, ['/chats'])],
  };
}

/// Bottom tabs on a phone, a side rail on anything wider.
class Shell extends StatelessWidget {
  final String path;
  final Widget child;
  const Shell({super.key, required this.path, required this.child});

  @override
  Widget build(BuildContext context) {
    final s = context.store, items = _items(s), warn = s.signedIn ? s.mine.warning : '';
    final page = warn.isEmpty && !s.offline ? child : Column(children: [
      if (s.offline) ColoredBox(color: C.blush, child: SafeArea(bottom: false, child: SizedBox(width: double.infinity, child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 8), child: Text('No connection. What you log is kept here and saved later.', style: T.small))))),
      if (warn.isNotEmpty) ColoredBox(color: C.sky, child: SafeArea(bottom: false, child: Padding(padding: const EdgeInsets.fromLTRB(20, 10, 10, 10), child: Row(children: [
        Expanded(child: Text(warn, style: T.bold)), TextButton(onPressed: () => context.push('/rules'), child: const Text('Rules')),
        TextButton(onPressed: s.readWarning, child: const Text('Got it')),
      ])))),
      Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
    ]);
    int score(_Item i) => [i.$1, ...i.$4].where((p) => path == p || path.startsWith('$p/')).fold(0, (a, p) => p.length > a ? p.length : a);
    final now = items.indexed.fold((-1, 0), (a, i) => score(i.$2) > a.$2 ? (i.$1, score(i.$2)) : a).$1;
    int badge(_Item i) => switch (i.$1) { '/chats' => s.unread, '/people' => s.me?.role == 'athlete' ? s.unread : 0, '/clients' => s.clientsOf(s.myId!, 'asked').length, '/admin/reports' => s.reports.where((r) => r.status == 'open').length, '/admin/trainers' => s.people.values.where((p) => p.status == 'pending').length, _ => 0 };

    Widget icon(_Item i, bool on) {
      final n = badge(i);
      return Badge(isLabelVisible: n > 0, backgroundColor: C.wine, textColor: C.white, label: Text('$n'), child: Icon(i.$3, size: 23, color: C.wine));
    }

    if (isWide(context)) {
      return Scaffold(
        body: Row(children: [
          Container(
            width: 216, color: C.blush,
            child: SafeArea(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.fromLTRB(24, 28, 20, 30), child: Wordmark(height: 19)),
                for (final (n, i) in items.indexed)
                  Semantics(
                    button: true, selected: n == now,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 18, bottom: 4),
                      child: Material(color: n == now ? C.coral : C.none, borderRadius: dee(26, 0), child: InkWell(borderRadius: dee(26, 0), onTap: () => context.go(i.$1), child: Container(height: 50, padding: const EdgeInsets.only(left: 24), child: Row(children: [icon(i, n == now), const SizedBox(width: 14), Text(i.$2, style: n == now ? T.bold : T.body)])))),
                    ),
                  ),
                const Spacer(),
                if (s.me != null) Padding(padding: const EdgeInsets.fromLTRB(12, 0, 18, 18), child: InkWell(borderRadius: dee(26), onTap: () => context.go('/me'), child: Padding(padding: const EdgeInsets.all(10), child: Row(children: [Face(s.me!.name, size: 36, onPanel: true), const SizedBox(width: 10), Expanded(child: Text(s.me!.name, style: T.bold, overflow: TextOverflow.ellipsis))])))),
              ]),
            ),
          ),
          Expanded(child: page),
        ]),
      );
    }
    return Scaffold(
      body: page,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(color: C.white, border: Border(top: BorderSide(color: C.ink(.08)))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 66,
            child: Row(children: [
              for (final (n, i) in items.indexed)
                Expanded(
                  child: Semantics(
                    button: true, selected: n == now, label: i.$2, excludeSemantics: true,
                    child: InkWell(
                      onTap: () => context.go(i.$1),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        AnimatedContainer(duration: Duration(milliseconds: calm(context) ? 0 : 200), curve: Curves.easeOut, width: 54, height: 32, alignment: Alignment.center, decoration: BoxDecoration(color: n == now ? C.coral : C.coral.withValues(alpha: 0), borderRadius: dee(18, 4)), child: icon(i, n == now)),
                        const SizedBox(height: 4),
                        Text(i.$2, style: type(12.5, weight: n == now ? 700 : 480, line: 1.1), maxLines: 1),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class Lost extends StatelessWidget {
  const Lost({super.key});
  @override
  Widget build(BuildContext context) => Screen(title: 'That page is not here', line: 'The link may be old.', children: [Go('Go to the start', () => context.go('/'))]);
}
