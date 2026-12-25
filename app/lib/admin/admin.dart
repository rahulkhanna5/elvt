import '../store/store.dart';
import '../ui/kit.dart';
import '../ui/visuals.dart';

/// Who joined, who trains, who is connecting, and what needs a decision.
class Overview extends StatelessWidget {
  const Overview({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, now = s.now, people = s.people.values.where((p) => p.role != 'admin').toList(), athletes = people.where((p) => p.role == 'athlete').toList(), trainers = people.where((p) => p.isTrainer).toList();
    final active = s.links.where((l) => l.status == 'active').length, seeking = athletes.where((p) => p.path == 'coach').toList(), matched = seeking.where((p) => s.links.any((l) => l.client == p.id && l.status == 'active')).length;
    final week = now.subtract(const Duration(days: 7)), waiting = s.links.where((l) => l.status == 'asked').toList()..sort((a, b) => a.since.compareTo(b.since));
    final open = s.reports.where((r) => r.status == 'open').length, pending = trainers.where((p) => p.status == 'pending').length;
    final months = [for (var m = 5; m >= 0; m--) DateTime(now.year, now.month - m)];
    return Screen(title: 'Overview', wide: 1000, children: [
      if (open + pending > 0) Panel(color: C.coral, round: 60, child: Wrap(spacing: 14, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('${open + pending} ${open + pending == 1 ? 'thing needs' : 'things need'} you', style: T.h2),
        if (open > 0) Go('$open ${open == 1 ? 'report' : 'reports'}', () => context.go('/admin/reports'), quiet: true), if (pending > 0) Go('$pending ${pending == 1 ? 'trainer' : 'trainers'} to check', () => context.go('/admin/trainers'), quiet: true),
      ])),
      const SizedBox(height: 26),
      Cols(min: 150, gap: 22, runGap: 26, [
        Stat('${people.length}', 'people joined', size: 44), Stat('${trainers.where((p) => p.listed).length}', 'trainers listed', size: 44), Stat('$active', 'coaching pairs', size: 44),
        Stat('${people.where((p) => p.seen.isAfter(week)).length}', 'active this week', size: 44),
      ]),
      Cols(min: 380, gap: 44, runGap: 0, [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const H('New people each month'), Columns([for (final m in months) (dateText(m).split(' ').last, people.where((p) => p.joined.year == m.year && p.joined.month == m.month).length.toDouble())], mark: 5, label: (v) => '${v.round()}')]),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H('Are they connecting?'),
          Text(seeking.isEmpty ? 'Nobody is looking for a trainer yet.' : '$matched of ${seeking.length} athletes who want a trainer have one.', style: T.body), const SizedBox(height: 10), Bar(seeking.isEmpty ? 0 : matched / seeking.length, height: 16),
          const SizedBox(height: 16),
          Wrap(spacing: 34, runSpacing: 14, children: [Stat('${s.counts['messages_this_week'] ?? s.messages.where((m) => m.at.isAfter(week)).length}', 'messages this week'), Stat('${s.counts['sessions_ahead'] ?? s.bookings.where((b) => b.status == 'booked' && b.at.isAfter(now)).length}', 'sessions ahead'), Stat('${athletes.where((p) => p.path == 'learn').length}', 'here to learn')]),
        ]),
      ]),
      if (waiting.isNotEmpty) ...[const H('Requests with no answer'), for (final l in waiting) Row1('${s.people[l.client]?.name} to ${s.people[l.trainer]?.name}', line: 'Asked ${whenIn(l.since, now)}')],
      const H('What admins did'),
      if (s.audit.isEmpty) Text('Nothing yet.', style: T.body),
      for (final a in s.audit.reversed.take(12)) Row1(a.what, line: '${a.who}, ${whenIn(a.at, now)}'),
    ]);
  }
}

class AdminPeople extends StatefulWidget {
  const AdminPeople({super.key});
  @override
  State<AdminPeople> createState() => _AdminPeopleState();
}

class _AdminPeopleState extends State<AdminPeople> {
  String q = '', kind = 'Everyone';
  @override
  Widget build(BuildContext context) {
    final s = context.store;
    final list = s.people.values.where((p) => p.role != 'admin' && p.name.toLowerCase().contains(q) && switch (kind) { 'Athletes' => p.role == 'athlete' && p.path != 'learn', 'Learners' => p.role == 'athlete' && p.path == 'learn', 'Trainers' => p.isTrainer, 'Suspended' => p.suspended, _ => true }).toList()..sort((a, b) => b.joined.compareTo(a.joined));
    return Screen(title: 'People', wide: 900, children: [
      TextField(onChanged: (v) => setState(() => q = v.toLowerCase()), decoration: const InputDecoration(hintText: 'Search by name', prefixIcon: Icon(Icons.search_rounded))), const SizedBox(height: 12),
      Pick.words(const ['Everyone', 'Athletes', 'Learners', 'Trainers', 'Suspended'], kind, (v) => setState(() => kind = v)), const SizedBox(height: 10),
      if (list.isEmpty) const Empty('Nobody here.'),
      for (final p in list)
        Row1(p.name, line: '${p.isTrainer ? 'Trainer' : p.path == 'learn' ? 'Learner' : 'Athlete'}. Joined ${whenIn(p.joined, s.now)}, last seen ${whenIn(p.seen, s.now)}', lead: Face(p.name),
            end: p.suspended ? const Tag('Suspended') : null, onTap: () => _open(context, p)),
    ]);
  }

  void _open(BuildContext context, Profile p) {
    final s = context.readStore, about = s.reports.where((r) => r.about == p.id).toList(), trainer = s.links.where((l) => l.client == p.id && l.status == 'active').firstOrNull;
    sheet(context, p.name, (c) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.isTrainer ? '${s.clientsOf(p.id).length} clients. ${p.proof}' : trainer == null ? 'No trainer' : 'Trained by ${s.people[trainer.trainer]?.name}', style: T.body), const SizedBox(height: 14),
          if (about.isEmpty) Text('No reports about them.', style: T.body) else for (final r in about) Row1(r.reason, line: '“${r.text}” ${when(r.at, s.now)}, ${r.status}'),
          const SizedBox(height: 18),
          Go(p.suspended ? 'Restore account' : 'Suspend account', () async {
            if (!p.suspended && !await sure(c, 'Suspend ${p.name}?', 'They cannot log in, post or message. You can undo this.', 'Suspend')) return;
            s.suspend(p, !p.suspended);
            if (c.mounted) Navigator.pop(c);
          }, quiet: true),
          const SizedBox(height: 10), Text('Workouts, food and private chats are not shown to admins.', style: T.small),
        ]));
  }
}

class Reports extends StatefulWidget {
  const Reports({super.key});
  @override
  State<Reports> createState() => _ReportsState();
}

class _ReportsState extends State<Reports> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final s = context.store, list = s.reports.where((r) => (r.status == 'open') == (tab == 0)).toList()..sort((a, b) => b.at.compareTo(a.at));
    return Screen(title: 'Reports', line: 'You see only what was reported or flagged. Private chats stay private.', wide: 820, children: [
      Tabs(const ['Open', 'Settled'], tab, (i) => setState(() => tab = i)), const SizedBox(height: 16),
      if (list.isEmpty) Empty(tab == 0 ? 'Nothing open. All calm.' : 'Nothing settled yet.'),
      for (final r in list) Padding(padding: const EdgeInsets.only(bottom: 12), child: _card(context, s, r)),
    ]);
  }

  Widget _card(BuildContext context, Store s, Report r) {
    final p = s.people[r.about], past = s.reports.where((x) => x.about == r.about && x.id != r.id && x.status != 'cleared' && x.status != 'open').length;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(r.reason, style: T.h2)), Text(when(r.at, s.now), style: T.small)]), const SizedBox(height: 8),
        if (r.text.isNotEmpty && r.text != r.where) Text('“${r.text}”', style: type(17, weight: 500, line: 1.4)), const SizedBox(height: 8),
        Text('${r.where} by ${p?.name ?? 'a deleted account'}. ${r.by == 'auto' ? 'Flagged automatically' : 'Reported by ${s.people[r.by]?.name ?? 'someone who left'}'}.${past > 0 ? ' $past earlier ${past == 1 ? 'case' : 'cases'}.' : ''}', style: T.small), const SizedBox(height: 14),
        if (r.status != 'open') Tag(switch (r.status) { 'removed' => 'Text removed', 'warned' => 'Warned', 'suspended' => 'Account suspended', _ => 'No problem found' })
        else Wrap(spacing: 8, runSpacing: 8, children: [
          if (r.where != 'Profile' && r.where != 'Chat') Go('Remove the text', () => s.settle(r, 'removed')),
          if (p != null) TextButton(onPressed: () => s.settle(r, 'warned'), child: const Text('Warn')),
          if (p != null) TextButton(onPressed: () async {
            if (await sure(context, 'Suspend ${p.name}?', 'They cannot log in, post or message. You can undo this in People.', 'Suspend')) s.settle(r, 'suspended');
          }, child: const Text('Suspend')),
          TextButton(onPressed: () => s.settle(r, 'cleared'), child: const Text('No problem')),
        ]),
      ]),
    );
  }
}

class AdminTrainers extends StatelessWidget {
  const AdminTrainers({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, all = s.people.values.where((p) => p.isTrainer && p.ready).toList(), wait = all.where((p) => p.status == 'pending').toList(), done = all.where((p) => p.status != 'pending').toList();
    return Screen(title: 'Trainers', line: 'Nobody is listed until you approve them.', wide: 860, children: [
      if (wait.isEmpty) const Empty('No one is waiting.') else const H('Waiting for you', top: 6),
      for (final p in wait)
        Padding(padding: const EdgeInsets.only(bottom: 12), child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Face(p.name, size: 48, onPanel: true), const SizedBox(width: 14), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(p.name, style: T.h2), Text('${p.city.isEmpty ? '' : '${p.city}. '}Applied ${whenIn(p.joined, s.now)}', style: T.small)]))]), const SizedBox(height: 12),
          Text(p.bio, style: T.body), const SizedBox(height: 10), Text('Says they hold: ${p.proof.isEmpty ? 'nothing given' : p.proof}', style: T.bold), Text('Ask to see it before you approve.', style: T.small), const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final k in p.skills) Tag(k)]), const SizedBox(height: 14),
          Wrap(spacing: 8, children: [Go('Approve', () => s.decide(p, true)), TextButton(onPressed: () => s.decide(p, false), child: const Text('Decline'))]),
        ]))),
      const H('Checked'),
      for (final p in done) Row1(p.name, line: '${p.proof}. ${s.clientsOf(p.id).length} clients', lead: Face(p.name), end: Tag(p.suspended ? 'Suspended' : p.status == 'approved' ? 'Listed' : 'Declined', color: p.listed ? C.coral : C.sky)),
    ]);
  }
}
