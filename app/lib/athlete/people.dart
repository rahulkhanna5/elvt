import 'dart:async';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../logic/moderation.dart';
import '../logic/nutrition.dart';
import '../start.dart' show skillsList;
import '../store/store.dart';
import '../ui/kit.dart';

/// Checks words before they are sent. The writer can change them, or send and let a person decide.
Future<bool> kindEnough(BuildContext context, String text) async {
  final why = flagText(text);
  return why == null || await sure(context, 'Send this?', 'It looks like: ${why.toLowerCase()}. If you send it, an admin will see it.', 'Send anyway');
}

void reportSheet(BuildContext context, String about, String text, String where, String ref) {
  final s = context.readStore;
  sheet(context, 'What is wrong?', (c) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('An admin will look. ${s.people[about]?.first ?? 'They'} will not be told it was you.', style: T.body), const SizedBox(height: 6),
        for (final r in reportReasons) Row1(r, onTap: () {
          s.report(about, r, text, where, ref);
          Navigator.pop(c);
          say(context, 'Reported. Thank you.');
        }),
      ]));
}

/// Report or block, from any post, reply, chat or profile.
class SafetyMenu extends StatelessWidget {
  final String about, text, where, ref;
  const SafetyMenu(this.about, this.text, this.where, this.ref, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, name = s.people[about]?.first ?? 'them', blocked = s.mine.blocked.contains(about);
    if (about == s.myId) return const SizedBox.shrink();
    return PopupMenuButton<int>(
      tooltip: 'Report or block', color: C.white, icon: Icon(Icons.more_horiz_rounded, color: C.ink(.7)), shape: RoundedRectangleBorder(borderRadius: dee(24)),
      itemBuilder: (_) => [PopupMenuItem(value: 0, child: Text('Report', style: T.body)), PopupMenuItem(value: 1, child: Text(blocked ? 'Unblock $name' : 'Block $name', style: T.body))],
      onSelected: (v) {
        if (v == 0) return reportSheet(context, about, text, where, ref);
        blocked ? s.mine.blocked.remove(about) : s.mine.blocked.add(about);
        s.changed();
        say(context, blocked ? '$name is unblocked' : '$name is blocked. You will not see each other’s posts or messages.');
      },
    );
  }
}

class People extends StatefulWidget {
  const People({super.key});
  @override
  State<People> createState() => _PeopleState();
}

class _PeopleState extends State<People> {
  int? tab;
  @override
  Widget build(BuildContext context) {
    final s = context.store, me = s.me!, athlete = me.role == 'athlete';
    tab ??= athlete && me.path == 'coach' ? 0 : 1;
    return Screen(
      title: 'People', wide: 900,
      action: athlete ? TextButton.icon(onPressed: () => context.push('/chats'), icon: Badge(isLabelVisible: s.unread > 0, backgroundColor: C.wine, textColor: C.white, label: Text('${s.unread}'), child: const Icon(Icons.chat_bubble_outline_rounded, size: 22)), label: const Text('Chats')) : null,
      children: [
        if (athlete) Padding(padding: const EdgeInsets.only(bottom: 14), child: Tabs(const ['Trainers', 'Community'], tab!, (i) => setState(() => tab = i))),
        if (athlete && tab == 0) const _Trainers() else const Community(),
      ],
    );
  }
}

class _Trainers extends StatefulWidget {
  const _Trainers();
  @override
  State<_Trainers> createState() => _TrainersState();
}

class _TrainersState extends State<_Trainers> {
  String skill = 'Any', how = 'Any';
  @override
  Widget build(BuildContext context) {
    final s = context.store, me = s.me!;
    int fit(Profile p) => (me.goal == 'Lose fat' && p.skills.contains('Fat loss') ? 2 : 0) + (me.goal == 'Build muscle' && (p.skills.contains('Muscle gain') || p.skills.contains('Strength')) ? 2 : 0) + (me.goal == 'Recover' && p.skills.contains('Return from injury') ? 2 : 0) + (me.city.isNotEmpty && me.city == p.city ? 1 : 0);
    final list = s.people.values.where((p) => p.listed && !s.mine.blocked.contains(p.id) && (skill == 'Any' || p.skills.contains(skill)) && (how == 'Any' || (how == 'Online' ? p.online : p.offline))).toList()..sort((a, b) => fit(b).compareTo(fit(a)));
    final offered = {for (final p in s.people.values) if (p.listed) ...p.skills};
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Pick.words(const ['Any', 'Online', 'In person'], how, (v) => setState(() => how = v)), const SizedBox(height: 8),
      SizedBox(height: 48, child: ListView(scrollDirection: Axis.horizontal, children: [Pick.words(['Any', ...skillsList.where(offered.contains)], skill, (v) => setState(() => skill = v))])),
      const SizedBox(height: 10),
      if (list.isEmpty) Empty('No trainer matches both filters yet.', label: 'Show everyone', onTap: () => setState(() => skill = how = 'Any')),
      Cols(min: 340, gap: 12, runGap: 12, [
        for (final p in list)
          Panel(
            onTap: () => context.push('/people/trainer/${p.id}'), round: 56,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Face(p.name, size: 54, onPanel: true), const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: T.h2), Text(p.bio, style: T.body), const SizedBox(height: 8),
                Text('${p.years} years, ${[if (p.online) 'online', if (p.offline) 'in person in ${p.city}'].join(' or ')}', style: T.small),
                Text('₹${p.price} a month', style: T.bold), if (s.linkBetween(p.id, me.id)?.status == 'active') const Padding(padding: EdgeInsets.only(top: 6), child: Tag('Your trainer')),
              ])),
            ]),
          ),
      ]),
    ]);
  }
}

/// Posts and questions, with a daily limit you set yourself.
class Community extends StatefulWidget {
  const Community({super.key});
  @override
  State<Community> createState() => _CommunityState();
}

class _CommunityState extends State<Community> {
  String show = 'All';
  Timer? _tick;
  late final Store s;

  @override
  void initState() {
    super.initState();
    s = context.readStore;
    _tick = Timer.periodic(const Duration(seconds: 5), (_) {
      final j = s.mine, k = dayKey(s.now), before = j.feedSeconds[k] ?? 0;
      j.feedSeconds[k] = before + 5;
      if (j.feedLimit > 0 && before < j.feedLimit * 60 && before + 5 >= j.feedLimit * 60) s.changed();
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    s.save();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = context.store, j = st.mine, used = j.feedSeconds[dayKey(st.now)] ?? 0;
    if (j.feedLimit > 0 && used >= j.feedLimit * 60) {
      return Panel(color: C.sky, round: 80, pad: const EdgeInsets.fromLTRB(24, 28, 44, 28), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('That is your ${j.feedLimit} minutes', style: T.h1), const SizedBox(height: 6), Text('You set this limit. The feed opens again tomorrow.', style: T.body), const SizedBox(height: 18),
        Wrap(spacing: 10, runSpacing: 10, children: [Go('Go and train', () => context.go(st.me!.role == 'admin' ? '/admin' : '/today')), TextButton(onPressed: () {
          j.feedSeconds[dayKey(st.now)] = j.feedLimit * 60 - 300;
          st.changed();
        }, child: const Text('5 more minutes'))]),
      ]));
    }
    final list = st.feed.where((p) => switch (show) { 'Following' => j.follows.contains(p.by), 'Questions' => p.question, _ => true }).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Go('Write a post', () => compose(context), icon: Icons.edit_outlined), const SizedBox(height: 14),
      Row(children: [Expanded(child: Pick.words(const ['All', 'Following', 'Questions'], show, (v) => setState(() => show = v)))]),
      TextButton.icon(onPressed: () => limitSheet(context), icon: const Icon(Icons.timer_outlined, size: 19), label: Text(j.feedLimit == 0 ? 'Set a daily limit' : '${(used / 60).floor()} of ${j.feedLimit} minutes today')),
      if (list.isEmpty) Empty(show == 'Following' ? 'Follow a trainer or athlete to see them here.' : 'Nothing yet. Be the first.'),
      for (final p in list) PostView(p),
    ]);
  }

  void compose(BuildContext context) {
    final text = TextEditingController();
    var question = false;
    sheet(context, 'Write a post', (c) => StatefulBuilder(builder: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Tabs(const ['Share something', 'Ask a question'], question ? 1 : 0, (i) => set(() => question = i == 1)), const SizedBox(height: 14),
          TextField(controller: text, autofocus: true, minLines: 3, maxLines: 6, maxLength: 400, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(hintText: question ? 'What do you want to know?' : 'A win, a lesson, a meal')), const SizedBox(height: 10),
          Go('Post', () async {
            if (text.text.trim().isEmpty || !await kindEnough(c, text.text)) return;
            s.post(text.text.trim(), question);
            if (c.mounted) Navigator.pop(c);
          }, full: true),
        ])));
  }
}

void limitSheet(BuildContext context) => sheet(context, 'Daily limit for the feed', (c) {
      final s = context.readStore;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Learning, training and chats with your trainer never count.', style: T.body), const SizedBox(height: 14),
        Pick(const [(0, 'No limit'), (10, '10 minutes'), (20, '20 minutes'), (30, '30 minutes')], on: (v) => v == s.mine.feedLimit, tap: (v) {
          s.mine.feedLimit = v;
          s.changed();
          Navigator.pop(c);
        }),
      ]);
    });

class PostView extends StatelessWidget {
  final Post p;
  final bool open;
  const PostView(this.p, {super.key, this.open = false});
  @override
  Widget build(BuildContext context) {
    final s = context.store, by = s.people[p.by]!, liked = p.likes.contains(s.myId), follows = s.mine.follows.contains(p.by);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16), decoration: BoxDecoration(border: Border(bottom: BorderSide(color: C.ink(.08)))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Face(by.name, size: 42), const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: InkWell(onTap: by.listed ? () => context.push('/people/trainer/${by.id}') : null, child: Text.rich(TextSpan(text: by.name, style: T.bold, children: [TextSpan(text: '  ${by.listed ? 'Trainer, ' : ''}${whenIn(p.at, s.now)}', style: T.small)])))),
            SafetyMenu(p.by, p.text, 'Post', p.id),
          ]),
          if (p.question) const Padding(padding: EdgeInsets.only(bottom: 6), child: Tag('Question')),
          Text(p.text, style: type(16.5, line: 1.42)),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            TextButton.icon(onPressed: () {
              liked ? p.likes.remove(s.myId) : p.likes.add(s.myId!);
              s.changed();
            }, icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 19, color: liked ? C.coral : C.wine), label: Text('${p.likes.length}', semanticsLabel: '${p.likes.length} likes')),
            if (!open) TextButton.icon(onPressed: () => context.push('/people/post/${p.id}'), icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18), label: Text(p.replies.isEmpty ? 'Reply' : p.replies.length == 1 ? '1 reply' : '${p.replies.length} replies')),
            if (p.by != s.myId) TextButton(onPressed: () {
              follows ? s.mine.follows.remove(p.by) : s.mine.follows.add(p.by);
              s.changed();
            }, child: Text(follows ? 'Following' : 'Follow')),
          ]),
        ])),
      ]),
    );
  }
}

class PostPage extends StatefulWidget {
  final String id;
  const PostPage(this.id, {super.key});
  @override
  State<PostPage> createState() => _PostPageState();
}

class _PostPageState extends State<PostPage> {
  final text = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final s = context.store, p = s.feed.where((p) => p.id == widget.id).firstOrNull;
    if (p == null) return Screen(back: true, title: 'This post is gone', children: [Go('Back to People', () => context.go('/people'))]);
    return Screen(
      back: true, wide: 680,
      foot: Writer(text, 'Write a reply', () async {
        if (!await kindEnough(context, text.text)) return;
        s.reply(p, text.text.trim());
        text.clear();
      }),
      children: [
        PostView(p, open: true),
        for (final r in p.replies.where((r) => s.people.containsKey(r.by) && !s.mine.blocked.contains(r.by)))
          Padding(padding: const EdgeInsets.only(left: 24, top: 16), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Face(s.people[r.by]!.name, size: 34), const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text.rich(TextSpan(text: s.people[r.by]!.name, style: T.bold, children: [TextSpan(text: '  ${s.people[r.by]!.listed ? 'Trainer, ' : ''}${whenIn(r.at, s.now)}', style: T.small)])), Text(r.text, style: T.body)])),
            SafetyMenu(r.by, r.text, 'Reply', r.id),
          ])),
      ],
    );
  }
}

/// One line of writing with a send button.
class Writer extends StatefulWidget {
  final TextEditingController text;
  final String hint;
  final VoidCallback send;
  final List<Widget> lead;
  const Writer(this.text, this.hint, this.send, {super.key, this.lead = const []});
  @override
  State<Writer> createState() => _WriterState();
}

class _WriterState extends State<Writer> {
  void _r() => setState(() {});
  @override
  void initState() {
    super.initState();
    widget.text.addListener(_r);
  }

  @override
  void dispose() {
    widget.text.removeListener(_r);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = widget.text.text.trim().isNotEmpty;
    return Row(children: [
      ...widget.lead,
      Expanded(child: TextField(controller: widget.text, minLines: 1, maxLines: 4, textCapitalization: TextCapitalization.sentences, textInputAction: TextInputAction.send, onSubmitted: (_) => ok ? widget.send() : null, decoration: InputDecoration(hintText: widget.hint))),
      const SizedBox(width: 8),
      IconButton(tooltip: 'Send', onPressed: ok ? widget.send : null, icon: const Icon(Icons.arrow_upward_rounded), style: IconButton.styleFrom(backgroundColor: ok ? C.coral : C.blush, foregroundColor: C.wine, disabledForegroundColor: C.ink(.45), minimumSize: const Size(50, 50), shape: RoundedRectangleBorder(borderRadius: dee(26)))),
    ]);
  }
}

class TrainerPage extends StatelessWidget {
  final String id;
  const TrainerPage(this.id, {super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.store, p = s.people[id];
    if (p == null || !p.isTrainer || !p.listed && id != s.myId) return Screen(back: true, title: 'This trainer is not listed', children: [Go('Find a trainer', () => context.go('/people'))]);
    final link = s.linkBetween(id, s.myId!), mine = s.bookings.where((b) => b.trainer == id && b.client == s.myId && b.status != 'cancelled' && b.at.isAfter(s.now.subtract(const Duration(hours: 2)))).toList()..sort((a, b) => a.at.compareTo(b.at));
    final posts = s.feed.where((x) => x.by == id).take(3), athlete = s.me!.role == 'athlete';
    return Screen(
      back: true, wide: 760, action: SafetyMenu(id, 'Profile', 'Profile', id),
      foot: !athlete ? null : Row(children: [
        Expanded(child: switch (link?.status) { 'active' => Go('Book a session', () => bookSheet(context, id, s.myId!), full: true), 'asked' => const Go('Waiting for a yes', null, full: true), _ => Go('Ask ${p.first} to coach you', () => _ask(context, p), full: true) }),
        const SizedBox(width: 10), Go('Message', () => context.push('/chats/$id'), quiet: true),
      ]),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [Face(p.name, size: 84), const SizedBox(width: 18), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Semantics(header: true, child: Text(p.name, style: T.h1)), Text([p.city, p.sport].where((x) => x.isNotEmpty).join(', '), style: T.small)]))]),
        const SizedBox(height: 18), Text(p.bio, style: type(20, weight: 520, line: 1.35)), const SizedBox(height: 18),
        Wrap(spacing: 34, runSpacing: 14, children: [Stat('₹${p.price}', 'a month'), Stat('${p.years}', 'years coaching'), Stat('${s.real ? p.clients : s.clientsOf(id).length}', 'people now')]),
        const SizedBox(height: 18), Wrap(spacing: 8, runSpacing: 8, children: [for (final k in p.skills) Tag(k)]),
        if (p.proof.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 18), child: Row(children: [const Icon(Icons.verified_outlined), const SizedBox(width: 10), Expanded(child: Text(p.status == 'approved' ? '${p.proof}. Checked by an admin.' : p.proof, style: T.body))])),
        if (mine.isNotEmpty) ...[const H('Your sessions'), for (final b in mine) SessionRow(b)],
        if (link?.status == 'active') TextButton(onPressed: () async {
          if (await sure(context, 'Stop working with ${p.first}?', 'They will no longer see your training and food.', 'Stop')) s.endCoaching(link!);
        }, child: const Text('Stop coaching')),
        if (posts.isNotEmpty) ...[const H('Recent posts'), for (final x in posts) PostView(x)],
        if (athlete && link == null) Padding(padding: const EdgeInsets.only(top: 24), child: Text('If ${p.first} says yes, they can see your workouts, food, check-ins and personal bests. You can stop any time. Money is settled outside the app for now.', style: T.small)),
      ],
    );
  }

  void _ask(BuildContext context, Profile p) {
    final note = TextEditingController();
    var kind = p.online ? 'online' : 'offline';
    sheet(context, 'Ask ${p.first}', (c) => StatefulBuilder(builder: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (p.online && p.offline) Padding(padding: const EdgeInsets.only(bottom: 14), child: Pick([('online', 'Online'), ('offline', 'In person, ${p.city}')], on: (v) => v == kind, tap: (v) => set(() => kind = v))),
          TextField(controller: note, minLines: 2, maxLines: 4, maxLength: 200, decoration: const InputDecoration(labelText: 'What do you want help with?')), const SizedBox(height: 10),
          Go('Send', () async {
            if (!await kindEnough(c, note.text)) return;
            if (!context.mounted || !c.mounted) return;
            context.readStore.askTrainer(p.id, kind, note.text.trim());
            Navigator.pop(c);
            say(context, 'Sent to ${p.first}');
          }, full: true),
        ])));
  }
}

class SessionRow extends StatelessWidget {
  final Booking b;
  final bool bare; // inside a day group: name first, no date
  const SessionRow(this.b, {super.key, this.bare = false});
  @override
  Widget build(BuildContext context) {
    final s = context.store, trainer = b.trainer == s.myId, other = s.people[trainer ? b.client : b.trainer], over = b.at.add(Duration(minutes: b.minutes)).isBefore(s.now);
    final time = timeText(b.at.hour, b.at.minute);
    return Row1(rule: !bare, bare ? other?.name ?? 'Someone who left' : '${when(b.at, s.now)}, $time', line: bare ? time : '${b.kind}, ${b.minutes} min${other == null ? '' : ' with ${other.first}'}${b.status == 'asked' && !trainer ? '. Waiting for a yes' : ''}', lead: Icon(b.kind == 'Video call' ? Icons.videocam_outlined : Icons.place_outlined),
        end: Row(mainAxisSize: MainAxisSize.min, children: [
          if (trainer && b.status == 'asked') TextButton(onPressed: () => s.setBooking(b, 'booked'), child: const Text('Accept')),
          if (b.status == 'booked' && b.link.isNotEmpty && !over) TextButton(onPressed: () async {
            if (!await launchUrl(Uri.parse(b.link), mode: LaunchMode.externalApplication) && context.mounted) say(context, 'That link did not open.');
          }, child: const Text('Join')),
          if (!over) IconButton(tooltip: 'Cancel this session', visualDensity: VisualDensity.compact, icon: const Icon(Icons.close_rounded, size: 20), onPressed: () async {
            if (await sure(context, 'Cancel this session?', '${other?.first ?? 'They'} will see it is cancelled.', 'Cancel session')) s.setBooking(b, 'cancelled');
          }),
        ]));
  }
}

/// Pick a day, then a free hour. Used by both athlete and trainer.
Future<void> bookSheet(BuildContext context, String trainer, String client) => sheet(context, 'Book a session', (c) => _Booker(context.readStore, trainer, client));

class _Booker extends StatefulWidget {
  final Store s;
  final String trainer, client;
  const _Booker(this.s, this.trainer, this.client);
  @override
  State<_Booker> createState() => _BookerState();
}

class _BookerState extends State<_Booker> {
  int day = 1, minutes = 60;
  int? hour;
  bool weekly = false;
  final link = TextEditingController();
  late String kind = widget.s.linkBetween(widget.trainer, widget.client)?.kind == 'offline' ? 'In person' : 'Video call';
  @override
  void initState() {
    super.initState();
    widget.s.findBusy(widget.trainer).then((_) => mounted ? setState(() {}) : null);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, trainer = s.myId == widget.trainer;
    DateTime at(int h) => DateTime(s.now.year, s.now.month, s.now.day + day, h);
    final free = [for (var h = 6; h <= 20; h++) if (at(h).isAfter(s.now) && s.slotFree(widget.trainer, at(h), minutes)) h];
    if (!free.contains(hour)) hour = null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Pick.words(const ['Video call', 'In person'], kind, (v) => setState(() => kind = v)), const SizedBox(height: 14),
      SizedBox(height: 48, child: ListView(scrollDirection: Axis.horizontal, children: [Pick([for (var i = 0; i < 10; i++) (i, when(DateTime(s.now.year, s.now.month, s.now.day + i), s.now))], on: (v) => v == day, tap: (v) => setState(() => day = v))])), const SizedBox(height: 14),
      Pick(const [(30, '30 min'), (60, '60 min')], on: (v) => v == minutes, tap: (v) => setState(() => minutes = v)), const SizedBox(height: 14),
      if (free.isEmpty) Text('No free time that day.', style: T.body) else Pick([for (final h in free) (h, timeText(h, 0))], on: (v) => v == hour, tap: (v) => setState(() => hour = v)),
      if (trainer) ...[
        const SizedBox(height: 14), if (kind == 'Video call') TextField(controller: link, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Meeting link', hintText: 'https://')),
        SwitchListTile(value: weekly, onChanged: (v) => setState(() => weekly = v), title: Text('Repeat weekly for 4 weeks', style: T.body), contentPadding: EdgeInsets.zero),
      ],
      const SizedBox(height: 14),
      Go(trainer ? 'Book it' : 'Ask for this time', hour == null ? null : () {
        final url = link.text.trim();
        if (url.isNotEmpty && !(Uri.tryParse(url)?.isScheme('https') ?? false)) return say(context, 'The meeting link should start with https://');
        for (var w = 0; w < (weekly ? 4 : 1); w++) {
          final t = DateTime(at(hour!).year, at(hour!).month, at(hour!).day + w * 7, hour!);
          if (s.slotFree(widget.trainer, t, minutes)) s.book(widget.trainer, widget.client, t, minutes, kind, link: kind == 'Video call' ? url : '');
        }
        Navigator.pop(context);
      }, full: true),
    ]);
  }
}

class Chats extends StatelessWidget {
  const Chats({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.store, list = s.chatPartners;
    return Screen(title: 'Chats', wide: 760, children: [
      if (list.isEmpty) Empty(s.me!.isTrainer ? 'Messages from your clients show up here.' : 'Message a trainer to start.', label: s.me!.isTrainer ? null : 'Find a trainer', onTap: () => context.go('/people')),
      for (final id in list)
        () {
          final last = s.chat(s.myId!, id).lastOrNull, n = s.unreadFrom(id), p = s.people[id]!;
          return Row1(p.name, line: last == null ? 'Say hello' : last.photo.isNotEmpty && last.text.isEmpty ? 'Photo' : '${last.from == s.myId ? 'You: ' : ''}${last.text}', lead: Face(p.name), end: n > 0 ? Badge(backgroundColor: C.coral, textColor: C.wine, label: Text('$n', style: T.bold), largeSize: 24, padding: const EdgeInsets.symmetric(horizontal: 9)) : last == null ? null : Text(when(last.at, s.now), style: T.small), onTap: () => context.push('/chats/$id'));
        }(),
    ]);
  }
}

class ChatPage extends StatefulWidget {
  final String id;
  const ChatPage(this.id, {super.key});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final text = TextEditingController();

  Future<void> _photo() async {
    final s = context.readStore;
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 720, maxHeight: 720, imageQuality: 60);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (bytes.length > 400000) {
        if (mounted) say(context, 'That photo is too large. Try a smaller one.');
        return;
      }
      if (photoKind(bytes) == null) {
        if (mounted) say(context, 'Only JPEG, PNG and WebP photos can be sent.');
        return;
      }
      s.send(widget.id, text.text.trim(), photo: bytes);
      text.clear();
    } catch (_) {
      if (mounted) say(context, 'The photo could not be opened.');
    }
  }

  /// A one-tap summary, so a nutritionist can review the day without asking.
  void _day() {
    final s = context.readStore, p = s.me!, j = s.mine, t = s.targets(p, s.now), eaten = [for (final a in j.ateOn(s.now)) ?portionOf(a)], w = j.workouts.where((w) => dayKey(w.at) == dayKey(s.now)).lastOrNull, c = j.checkOn(s.now);
    int sum(double Function(Portion) f) => eaten.fold(0.0, (a, x) => a + f(x)).round();
    s.send(widget.id, ['My day so far', '${sum((x) => x.kcal)} of ${t.kcal} kcal, ${sum((x) => x.protein)} of ${t.protein} g protein', if (eaten.isNotEmpty) 'Ate: ${eaten.map((x) => x.food.name.toLowerCase()).join(', ')}', w == null ? 'No session yet' : 'Trained: ${w.title}, ${w.count} sets', if (c != null) 'Slept ${c.sleep} hours, soreness ${c.sore} of 5'].join('\n'));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.store, p = s.people[widget.id];
    if (p == null || p.id == s.myId || !(p.listed || s.links.any((l) => {l.trainer, l.client}.containsAll([p.id, s.myId])) || s.chat(s.myId!, p.id).isNotEmpty)) return Screen(back: true, title: 'No chat here', children: [Go('Open chats', () => context.go('/chats'))]);
    if (s.unreadFrom(p.id) > 0) WidgetsBinding.instance.addPostFrameCallback((_) => s.markSeen(p.id));
    final msgs = s.chat(s.myId!, p.id), athlete = s.me!.role == 'athlete', open = s.canMessage(p.id), blocked = s.mine.blocked.contains(p.id) || s.journalOf(p.id).blocked.contains(s.myId), left = 3 - msgs.where((m) => m.from == s.myId).length, metered = athlete && !s.me!.premium && s.linkBetween(p.id, s.myId!)?.status != 'active';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(children: [
              Padding(padding: const EdgeInsets.fromLTRB(8, 6, 12, 6), child: Row(children: [const Back(), Face(p.name, size: 38), const SizedBox(width: 10), Expanded(child: InkWell(onTap: () => context.push(s.me!.isTrainer ? '/clients/${p.id}' : '/people/trainer/${p.id}'), child: Text(p.name, style: T.h2, overflow: TextOverflow.ellipsis))), SafetyMenu(p.id, 'Chat', 'Chat', p.id)])),
              Expanded(
                child: msgs.isEmpty
                    ? Center(child: Padding(padding: const EdgeInsets.all(30), child: Text('Say what you want help with. Short is fine.', style: T.body, textAlign: TextAlign.center)))
                    : ListView.builder(reverse: true, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10), itemCount: msgs.length, itemBuilder: (_, i) => _bubble(s, msgs[msgs.length - 1 - i])),
              ),
              Container(
                decoration: BoxDecoration(border: Border(top: BorderSide(color: C.ink(.08)))), padding: const EdgeInsets.fromLTRB(12, 10, 14, 12),
                child: blocked
                    ? Text('You cannot message each other.', style: T.body)
                    : !open
                        ? Row(children: [Expanded(child: Text('That was your 3 free messages to ${p.first}. Premium or coaching opens the chat.', style: T.body)), const SizedBox(width: 12), Go('See Premium', () => context.push('/premium'))])
                        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (metered) Padding(padding: const EdgeInsets.only(left: 6, bottom: 8), child: Text(left == 1 ? '1 free message left' : '$left free messages left', style: T.small)),
                            Writer(text, 'Message ${p.first}', () async {
                              if (!await kindEnough(context, text.text)) return;
                              s.send(p.id, text.text.trim());
                              text.clear();
                            }, lead: [
                              IconButton(tooltip: 'Send a photo', onPressed: _photo, icon: const Icon(Icons.photo_camera_outlined)),
                              if (athlete) IconButton(tooltip: 'Share my day: food, training, sleep', onPressed: _day, icon: const Icon(Icons.summarize_outlined)),
                            ]),
                          ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _bubble(Store s, Msg m) {
    final me = m.from == s.myId;
    return Align(
      alignment: me ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onTap: m.state == 'failed' ? () => _again(s, m) : null,
        onLongPress: me ? null : () => reportSheet(context, m.from, m.text, 'Message', m.id),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10), constraints: const BoxConstraints(maxWidth: 420), padding: const EdgeInsets.fromLTRB(15, 10, 18, 9),
          decoration: BoxDecoration(color: me ? C.sky : C.blush, borderRadius: me ? const BorderRadius.horizontal(left: Radius.circular(24), right: Radius.circular(5)) : dee(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (m.photo.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 6), child: ClipRRect(borderRadius: dee(20), child: ChatPhoto(m, key: ValueKey(m.photo)))),
            if (m.text.isNotEmpty) Text(m.text, style: T.body),
            if (m.state.isNotEmpty) Text(m.state == 'going' ? 'Sending' : 'Not sent. Tap to try again', style: m.state == 'going' ? type(12.5, color: C.ink(.72)) : T.bold) else Text('${when(m.at, s.now) == 'Today' ? '' : '${when(m.at, s.now)}, '}${timeText(m.at.hour, m.at.minute)}${me && m.seen ? ', seen' : ''}', style: type(12.5, color: C.ink(.72))),
          ]),
        ),
      ),
    );
  }

  void _again(Store s, Msg m) => sheet(context, 'This was not sent', (c) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row1('Try again', lead: const Icon(Icons.refresh_rounded), onTap: () {
          Navigator.pop(c);
          s.sendAgain(m);
        }),
        Row1('Delete it', lead: const Icon(Icons.close_rounded), onTap: () {
          Navigator.pop(c);
          s.unsend(m);
        }),
      ]));
}

/// A photo in a chat. Real ones come from a private store that only the two people can open.
class ChatPhoto extends StatefulWidget {
  final Msg m;
  const ChatPhoto(this.m, {super.key});
  @override
  State<ChatPhoto> createState() => _ChatPhotoState();
}

class _ChatPhotoState extends State<ChatPhoto> {
  late Future<Uint8List> photo = context.readStore.photoOf(widget.m);
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: photo,
        builder: (_, x) => x.hasData
            ? Image.memory(x.data!, gaplessPlayback: true, semanticLabel: 'Photo')
            : Container(
                width: 240, height: 180, color: C.white, alignment: Alignment.center,
                child: x.hasError ? TextButton(onPressed: () => setState(() => photo = context.readStore.photoOf(widget.m)), child: const Text('Load the photo')) : Text('Loading', style: T.small),
              ),
      );
}
