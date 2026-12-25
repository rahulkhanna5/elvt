// Runs the real migrations on a throwaway Postgres in memory, then tries to break the rules as different people.
// Run: npm install && npm test
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { database } from './setup.mjs';

const db = await database();
const id = {};

/** Runs SQL the way the app would, signed in as this person. */
async function as(who, sql, params = []) {
  return db.transaction(async (tx) => {
    await tx.query(`select set_config('request.jwt.claim.sub', $1, true)`, [who ? id[who] : '']);
    await tx.exec(`set local role ${who ? 'authenticated' : 'anon'}`);
    const r = await tx.query(sql, params);
    return r.rows.length ? r.rows : { changed: r.affectedRows ?? 0, length: 0 };
  });
}
const root = async (sql, params) => (await db.query(sql, params)).rows;
// Only a real refusal counts. A typo in a test ("does not exist") must not pass as one.
const refusals = /^permission denied|violates (row-level security|check constraint|exclusion constraint|unique constraint)|^(You cannot|Your (trainer )?account|That (trainer is not listed|request is no longer open|report is already settled|session is closed)|Admins only|Only the trainer|A client asks first|Pick a time in the future|Nothing to report)/;
const denied = (p, why) => assert.rejects(p, (e) => {
  assert.match(e.message, refusals, why);
  return true;
}, why);
const nothing = async (p, why) => assert.equal((await p).changed ?? 0, 0, why);

async function signUp(name, path, adult = true, extra = {}) {
  const [u] = await root(`insert into auth.users (email, raw_user_meta_data) values ($1, $2) returning id`, [`${name}@example.com`, { name, path, adult, ...extra }]);
  id[name] = u.id;
}
const start = Date.now(); // fixed, or back-to-back sessions overlap by a few milliseconds
const soon = (h) => new Date(start + h * 3600e3).toISOString();

before(async () => {
  await signUp('admin', 'learn');
  await db.query(`update public.profiles set role = 'admin' where id = $1`, [id.admin]);
  await signUp('meera', 'trainer');
  await signUp('rohit', 'trainer');
  await signUp('aarav', 'coach');
  await signUp('neha', 'coach');
  await signUp('zoya', 'learn');
  await signUp('teen', 'learn', false);
});

test('signing up never makes an admin, whatever the form says', async () => {
  await signUp('sneaky', 'admin', true, { role: 'admin' });
  const [p] = await root(`select role, path from public.profiles where id = $1`, [id.sneaky]);
  assert.deepEqual(p, { role: 'athlete', path: 'learn' });
});

test('nobody can promote, approve, un-suspend or upgrade themselves', async () => {
  await denied(as('aarav', `update public.profiles set role = 'admin'`));
  await denied(as('aarav', `update public.accounts set premium_until = now() + interval '1 year'`));
  await denied(as('aarav', `update public.accounts set suspended = false`));
  await denied(as('rohit', `update public.trainers set status = 'approved'`));
  await denied(as('aarav', `insert into public.trainers (person, status) values ('${id.aarav}', 'approved')`));
  await denied(as('aarav', `update public.profiles set path = 'trainer' where id = '${id.aarav}'`));
  await denied(as('aarav', `select public.decide_trainer('${id.rohit}', true)`));
  await denied(as('aarav', `select public.set_suspended('${id.neha}', true)`));
  await denied(as('aarav', `select public.admin_overview()`));
});

test('someone not signed in reads nothing and runs nothing', async () => {
  const tables = await root(`select tablename from pg_tables where schemaname = 'public'`);
  assert.ok(tables.length >= 20);
  for (const { tablename } of tables) await denied(as(null, `select * from public.${tablename}`), tablename);
  const open = await root(`select p.oid::regprocedure::text f from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname in ('public', 'private') and has_function_privilege('anon', p.oid, 'execute')`);
  assert.deepEqual(open, []);
});

test('every table has row rules switched on, and every foreign key has an index', async () => {
  assert.deepEqual(await root(`select relname from pg_class c join pg_namespace n on n.oid = c.relnamespace where n.nspname in ('public', 'private') and relkind = 'r' and not relrowsecurity`), []);
  assert.deepEqual(await root(`select conrelid::regclass::text t, a.attname from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
    where c.contype = 'f' and c.connamespace = 'public'::regnamespace and not exists (select 1 from pg_index i where i.indrelid = c.conrelid and i.indkey[0] = a.attnum)`), []);
});

test('a trainer is hidden until an admin approves, and again after changing the certificate', async () => {
  assert.equal((await as('aarav', `select * from public.trainers`)).length, 0);
  await denied(as('aarav', `select public.ask_trainer('${id.meera}', 'online')`));
  await as('meera', `update public.trainers set proof = 'Strength certificate', price_month = 2500 where person = '${id.meera}'`);
  await as('admin', `select public.decide_trainer('${id.meera}', true)`);
  assert.equal((await as('aarav', `select * from public.trainers`)).length, 1);
  await as('admin', `select public.decide_trainer('${id.rohit}', true)`);
  await as('rohit', `update public.trainers set proof = 'A different one' where person = '${id.rohit}'`);
  assert.equal((await root(`select status from public.trainers where person = $1`, [id.rohit]))[0].status, 'pending');
  await as('admin', `select public.decide_trainer('${id.rohit}', true)`);
});

test('journals are private until coaching starts, and private again when it ends', async () => {
  await as('aarav', `update public.person_details set kg = 71, conditions = '{Diabetes}', age = 27 where person = '${id.aarav}'`);
  await as('aarav', `insert into public.workouts (person, title, sets) values ('${id.aarav}', 'Full body A', '[{"e": "squat", "s": [{"k": 60, "r": 8}]}]')`);
  const seen = async (who) => (await as(who, `select * from public.workouts where person = '${id.aarav}'`)).length + (await as(who, `select * from public.person_details where person = '${id.aarav}'`)).length;
  assert.equal(await seen('meera'), 0);
  await as('aarav', `select public.ask_trainer('${id.meera}', 'offline', 'Hello')`);
  assert.equal(await seen('meera'), 0, 'asking is not enough');
  await denied(as('rohit', `select public.answer_client((select id from public.links limit 1), true)`));
  const [l] = await as('meera', `select id from public.links where status = 'asked'`);
  await denied(as('aarav', `select public.answer_client(${l.id}, true)`), 'a client cannot accept for the trainer');
  await as('meera', `select public.answer_client(${l.id}, true)`);
  assert.equal(await seen('meera'), 2);
  assert.equal(await seen('admin'), 0, 'admins never see health data');
  assert.equal(await seen('neha'), 0);
  assert.equal(await seen('rohit'), 0);

  await as('meera', `update public.plans set days = '[{"title": "Legs"}]', coach_note = 'Slow down', lean = -0.02 where person = '${id.aarav}'`);
  const [plan] = await as('aarav', `select days, set_by, lean from public.plans`);
  assert.equal(plan.days[0].title, 'Legs');
  assert.equal(plan.set_by, id.meera, 'the server signs the plan');
  await denied(as('aarav', `update public.plans set set_by = '${id.rohit}'`), 'nobody signs a plan as someone else');
  await denied(as('aarav', `delete from public.plans`));
  await nothing(as('rohit', `update public.plans set coach_note = 'x' where person = '${id.aarav}'`));
  const weigh = (who, day, kg) => as(who, `insert into public.weights (person, day, kg) values ('${id.aarav}', $1, $2) on conflict (person, day) do update set kg = excluded.kg`, [day, kg]);
  await weigh('aarav', '2026-12-20', 70.5);
  await weigh('meera', '2026-12-20', 70.2);
  await weigh('aarav', '2026-12-01', 75);
  await denied(weigh('neha', '2026-12-21', 40));
  assert.equal(Number((await as('aarav', `select kg from public.person_details`))[0].kg), 70.2, 'the latest day counts, not the last one typed');
  await as('meera', `insert into public.workouts (person, title, sets) values ('${id.aarav}', 'Together', '[]')`);
  await nothing(as('meera', `update public.person_details set kg = 50 where person = '${id.aarav}'`));
  await nothing(as('meera', `delete from public.workouts where person = '${id.aarav}'`));
  await denied(as('rohit', `insert into public.workouts (person, title, sets) values ('${id.aarav}', 'Fake', '[]')`));
  await denied(as('neha', `insert into public.runs (person, km, seconds, kind) values ('${id.aarav}', 5, 1500, 'Easy')`));

  await as('meera', `insert into public.client_notes values ('${id.meera}', '${id.aarav}', 'Watch the left knee')`);
  assert.equal((await as('aarav', `select * from public.client_notes`)).length, 0, 'the client cannot read the trainer’s notes');

  await as('aarav', `select public.end_coaching(${l.id})`);
  assert.equal(await seen('meera'), 0);
  await as('aarav', `select public.ask_trainer('${id.meera}', 'offline')`);
  const [again] = await as('meera', `select id from public.links where status = 'asked'`);
  await as('meera', `select public.answer_client(${again.id}, true)`);
});

test('a client has one trainer: a second yes ends the first', async () => {
  for (const t of ['meera', 'rohit']) {
    await as('neha', `select public.ask_trainer('${id[t]}', 'online')`);
    const [l] = await as(t, `select id from public.links where client = '${id.neha}' and status = 'asked'`);
    await as(t, `select public.answer_client(${l.id}, true)`);
  }
  assert.deepEqual((await root(`select trainer from public.links where client = $1 and status = 'active'`, [id.neha])).map((x) => x.trainer), [id.rohit]);
});

test('an in-person client without an account belongs to that trainer only', async () => {
  const [{ add_offline_client: made }] = await as('meera', `select public.add_offline_client('Ramesh', 'Lose fat')`);
  await as('meera', `insert into public.weights (person, day, kg) values ('${made}', current_date, 82)`);
  assert.equal(Number((await as('meera', `select kg from public.person_details where person = '${made}'`))[0].kg), 82);
  assert.equal((await as('meera', `select name from public.profiles where id = '${made}'`)).length, 1);
  assert.equal((await as('rohit', `select name from public.profiles where id = '${made}'`)).length, 0);
  await denied(as('aarav', `select public.add_offline_client('Nope')`));
  await as('rohit', `select public.remove_offline_client('${made}')`);
  assert.equal((await root(`select 1 from public.profiles where id = $1`, [made])).length, 1, 'another trainer cannot remove them');
  await as('meera', `select public.remove_offline_client('${made}')`);
  assert.equal((await root(`select 1 from public.weights where person = $1`, [made])).length, 0);
});

test('chat: three free messages, private to two people, no pretending to be someone else', async () => {
  const say = (from, to, text) => as(from, `insert into public.messages (sender, recipient, text) values ('${id[from]}', '${id[to]}', $1)`, [text]);
  for (const n of [1, 2, 3]) await say('zoya', 'meera', `Question ${n}`);
  await denied(say('zoya', 'meera', 'Question 4'));
  await say('meera', 'zoya', 'Here is an answer');
  await db.query(`update public.accounts set premium_until = now() + interval '30 days' where person = $1`, [id.zoya]);
  await say('zoya', 'meera', 'Premium now');
  await denied(say('zoya', 'aarav', 'Athletes do not write to athletes'));
  await denied(say('meera', 'sneaky', 'A trainer does not write to strangers'));
  await denied(as('zoya', `insert into public.messages (sender, recipient, text) values ('${id.aarav}', '${id.meera}', 'fake')`));
  assert.equal((await as('zoya', `select * from public.messages`)).length, 5);
  for (const who of ['aarav', 'rohit', 'admin']) assert.equal((await as(who, `select * from public.messages`)).length, 0, who);
  await denied(as('meera', `update public.messages set text = 'changed'`));
  await as('meera', `update public.messages set seen_at = now() where recipient = '${id.meera}'`);
  await as('meera', `insert into public.blocks values ('${id.meera}', '${id.zoya}')`);
  await denied(say('zoya', 'meera', 'After a block'));
  assert.equal((await as('zoya', `select * from public.blocks`)).length, 0, 'they are not told');
  await as('meera', `delete from public.blocks`);
});

test('bookings: clients ask, trainers accept, and one hour is never booked twice', async () => {
  const book = (who, client, at, status, link = '') => as(who, `insert into public.bookings (trainer, client, starts_at, ends_at, kind, status, link) values ('${id.meera}', '${id[client]}', $1, $2, 'Video call', $3, $4) returning id`, [soon(at), soon(at + 1), status, link]);
  await denied(book('aarav', 'aarav', 24, 'booked'), 'a client cannot accept');
  await denied(book('zoya', 'zoya', 24, 'asked'), 'not a client');
  await denied(book('meera', 'aarav', 24, 'booked', 'http://not-secure.example'));
  await denied(book('meera', 'aarav', -5, 'booked'));
  const [b] = await book('aarav', 'aarav', 24, 'asked');
  await denied(book('meera', 'aarav', 24.5, 'booked'), 'overlaps');
  await book('meera', 'aarav', 25, 'booked', 'https://meet.example/abc');
  await denied(as('aarav', `update public.bookings set status = 'booked' where id = ${b.id}`));
  await as('meera', `update public.bookings set status = 'booked', link = 'https://meet.example/xyz' where id = ${b.id}`);
  await denied(as('aarav', `update public.bookings set link = 'https://bad.example' where id = ${b.id}`));
  assert.equal((await as('aarav', `select * from public.busy_times('${id.meera}', now(), now() + interval '7 days')`)).length, 2);
  assert.equal((await as('zoya', `select * from public.busy_times('${id.meera}', now(), now() + interval '7 days')`)).length, 0);
  assert.equal((await as('rohit', `select * from public.bookings`)).length, 0);
  await as('aarav', `update public.bookings set status = 'cancelled' where id = ${b.id}`);
  await denied(as('meera', `update public.bookings set status = 'booked' where id = ${b.id}`));
  await book('meera', 'aarav', 24, 'booked');
});

test('community: flags, reports with the real text, removal, warning and suspension', async () => {
  const post = (who, text) => as(who, `insert into public.posts (author, text) values ('${id[who]}', $1) returning id`, [text]);
  const [good] = await post('aarav', 'First 10K done');
  const [bad] = await post('sneaky', 'Only losers rest');
  await denied(as('aarav', `insert into public.posts (author, text, hidden) values ('${id.aarav}', 'x', true)`));
  await denied(as('aarav', `insert into public.posts (author, text) values ('${id.neha}', 'pretending')`));
  await nothing(as('neha', `delete from public.posts where id = ${good.id}`));
  await as('neha', `insert into public.likes values (${good.id}, '${id.neha}')`);
  await denied(as('neha', `insert into public.likes values (${good.id}, '${id.neha}')`), 'one like each');
  await denied(as('aarav', `insert into public.reports (about, reason, place, text) values ('${id.neha}', 'Spam', 'Post', 'made up words')`));
  await as('neha', `select public.report_item('Post', ${good.id}, 'Spam')`);
  await as('neha', `select public.report_item('Post', ${good.id}, 'Spam')`);
  await denied(as('neha', `select public.report_item('Message', 1, 'Spam')`), 'not a message to them');
  assert.equal((await as('neha', `select * from public.reports`)).length, 0);

  const list = await as('admin', `select * from public.reports where status = 'open' order by id`);
  assert.equal(list.length, 2);
  assert.equal(list[0].reason, 'Abuse or bullying');
  assert.equal(list[0].reporter, null);
  assert.equal(list[1].text, 'First 10K done');
  await denied(as('meera', `select public.settle_report(${list[0].id}, 'removed')`));
  await as('admin', `select public.settle_report(${list[0].id}, 'removed')`);
  await denied(as('admin', `select public.settle_report(${list[0].id}, 'removed')`), 'settled once');
  assert.equal((await as('neha', `select * from public.posts where id = ${bad.id}`)).length, 0);
  assert.match((await as('sneaky', `select warning from public.accounts`))[0].warning, /We removed your post/);
  await as('sneaky', `select public.dismiss_warning()`);

  await as('admin', `select public.set_suspended('${id.sneaky}', true)`);
  await denied(post('sneaky', 'Back again'));
  await denied(as('admin', `select public.set_suspended('${id.admin}', true)`));
  assert.ok((await as('admin', `select * from public.admin_log`)).length >= 5);
  assert.equal((await as('meera', `select * from public.admin_log`)).length, 0);
});

test('the automatic flag matches the app: whole words only', async () => {
  const flag = async (t) => (await root(`select private.flag_reason($1) r`, [t]))[0].r;
  assert.equal(await flag('You IDIOT!!'), 'Abuse or bullying');
  assert.equal(await flag('dry   fast for 3 days'), 'Unsafe advice');
  assert.equal(await flag('Pay me directly on UPI'), 'Moving money off the app');
  for (const ok of ['A closer grip', 'Denuded hills run', 'My knees feel great', 'stupidly']) assert.equal(await flag(ok), null, ok);
});

test('under 18 or unconfirmed: can read their own page, cannot post, chat or ask a trainer', async () => {
  await denied(as('teen', `insert into public.posts (author, text) values ('${id.teen}', 'hi')`));
  await denied(as('teen', `select public.ask_trainer('${id.meera}', 'online')`));
  await denied(as('teen', `insert into public.messages (sender, recipient, text) values ('${id.teen}', '${id.meera}', 'hi')`));
});

test('people are visible only with a reason', async () => {
  const names = async (who) => (await as(who, `select name from public.profiles order by name`)).map?.((x) => x.name) ?? [];
  assert.ok(!(await names('zoya')).includes('teen'));
  assert.ok(!(await names('zoya')).includes('neha'), 'no posts, no link');
  assert.ok((await names('zoya')).includes('aarav'), 'wrote a post');
  assert.ok((await names('zoya')).includes('meera'), 'a listed trainer');
});

test('chat photos open only for the two people in the chat', async () => {
  const path = `${id.aarav}/${id.meera}/lunch.jpg`;
  await as('aarav', `insert into storage.objects (bucket_id, name) values ('chat', '${path}')`);
  assert.equal((await as('meera', `select * from storage.objects`)).length, 1);
  for (const who of ['neha', 'rohit', 'admin', null]) assert.equal((await as(who, `select * from storage.objects`)).length, 0);
  await denied(as('neha', `insert into storage.objects (bucket_id, name) values ('chat', '${path}x')`));
  await denied(as('neha', `insert into storage.objects (bucket_id, name) values ('chat', '${id.neha}/${id.aarav}/x.jpg')`));
});

test('admin numbers add up, and hold counts only', async () => {
  const [{ admin_overview: o }] = await as('admin', `select public.admin_overview()`);
  assert.equal(o.people, 8);
  assert.equal(o.trainers, 2);
  assert.equal(o.coaching_pairs, 2);
  assert.equal(o.have_a_trainer, 2);
});

test('one load brings back what each person may see, and nothing else', async () => {
  const load = async (who) => (await as(who, `select public.load() l`))[0].l;
  const names = (l) => l.people.map((p) => p.name).sort();
  const a = await load('aarav'), m = await load('meera'), n = await load('neha'), boss = await load('admin'), t = await load('teen');
  assert.deepEqual(a.details.map((d) => d.person), [id.aarav]);
  assert.equal(a.workouts.length, 2);
  assert.ok(names(a).includes('meera') && !names(a).includes('neha'));
  assert.ok(a.reports === undefined && a.overview === undefined && a.all_links === undefined);
  assert.deepEqual(a.client_notes, [], 'notes about them stay hidden');
  assert.deepEqual(a.people.find((p) => p.name === 'meera').account, null, 'no account standing of others');
  assert.equal(a.people.find((p) => p.name === 'meera').clients, 1);
  assert.deepEqual(m.details.map((d) => d.person).sort(), [id.aarav, id.meera].sort(), 'a trainer gets their active clients');
  assert.equal(m.client_notes[0].text, 'Watch the left knee');
  assert.ok(m.messages.length > 0 && m.messages.every((x) => [x.sender, x.recipient].includes(id.meera)));
  assert.equal(n.workouts.length, 0);
  assert.ok(boss.reports.length >= 2 && boss.admin_log.length >= 5);
  assert.deepEqual(boss.details.map((d) => d.person), [id.admin], 'no health data for admins');
  assert.equal(boss.messages.length, 0);
  assert.ok(boss.overview.messages_this_week > 0);
  assert.equal(names(boss).length, 8);
  assert.ok(names(t).includes('teen'));
  assert.ok(Object.keys((await as('aarav', `select public.load('{talk}') l`))[0].l).includes('links'));
  await denied(as(null, `select public.load()`));
});

test('deleting an account removes everything about that person', async () => {
  await as('aarav', `select public.report_person('${id.meera}', 'Spam')`);
  await as('meera', `select public.report_person('${id.aarav}', 'Spam')`);
  const [about] = await root(`select id from public.reports where about = $1 and reporter = $2 and status = 'open'`, [id.aarav, id.meera]);
  await as('admin', `select public.settle_report(${about.id}, 'warned')`);
  const [mine] = await root(`select id from public.reports where reporter = $1 and about = $2`, [id.aarav, id.meera]);
  await as('aarav', `select public.delete_my_account()`);
  // The page /delete-account says exactly this stays: reports they made, without their name, and the record of admin decisions.
  assert.deepEqual(await root(`select reporter, about from public.reports where id = $1`, [mine.id]), [{ reporter: null, about: id.meera }]);
  assert.equal((await root(`select 1 from public.reports where id = $1`, [about.id])).length, 0);
  assert.ok((await root(`select 1 from public.admin_log where what ilike 'Warned aarav%'`)).length > 0);
  const cols = await root(`select table_name t, column_name c from information_schema.columns where table_schema = 'public' and data_type = 'uuid'`);
  for (const { t, c } of cols) assert.equal((await root(`select 1 from public.${t} where ${c} = $1`, [id.aarav])).length, 0, `${t}.${c}`);
});
