// Tries to get Premium with and without paying.
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { database } from './setup.mjs';
import { shops, sign } from './shops.mjs';

const db = await database(), id = {}, days = (t) => (new Date(t) - Date.now()) / 86400e3;
const sql = async (q, p) => (await db.query(q, p)).rows;
const user = async (req) => id[req.headers.get('authorization')] ?? null;
const shop = shops(sql, user), off = shops(sql, user, {});
const post = async (s, path, body, headers = {}) => {
  const r = await s.serve(new Request(`http://x/functions/v1/pay${path}`, { method: 'POST', body: typeof body === 'string' ? body : JSON.stringify(body), headers }));
  return { status: r.status, ...(await r.json()) };
};
const as = (who, body, s = shop) => post(s, '', body, who ? { authorization: who } : {});
const hook = (event, sub, by = sign) => {
  const text = JSON.stringify({ event, payload: { subscription: { entity: { id: sub } } } });
  return post(shop, '/razorpay', text, { 'x-razorpay-signature': by(text) });
};
const until = async (who) => (await sql('select premium_until u from public.accounts where person = $1', [id[who]]))[0].u;

before(async () => {
  for (const n of ['asha', 'bela', 'chand', 'dev', 'esha', 'farid']) [{ id: id[n] }] = await sql(`insert into auth.users (email, raw_user_meta_data) values ($1, $2) returning id`, [`${n}@example.test`, { name: n, path: 'coach', adult: true }]);
});

test('switched off, nothing can be bought and nothing breaks', async () => {
  assert.deepEqual(await as('asha', { do: 'state' }, off), { status: 200, web: false, google: false, mine: null });
  assert.equal((await as('asha', { do: 'start' }, off)).status, 404);
  assert.equal((await as('asha', { do: 'google', token: 'x' }, off)).status, 404);
  assert.equal((await as('asha', { do: 'stop', now: true }, off)).status, 200);
  assert.equal((await post(off, '/razorpay', '{}', { 'x-razorpay-signature': sign('{}') })).status, 401);
  assert.deepEqual(off.calls, []);
});

test('paying on the website', async () => {
  assert.equal((await as(null, { do: 'start' })).status, 401);
  const { key, id: sub } = await as('asha', { do: 'start' });
  assert.equal(key, 'rzp_test_pretend');
  assert.equal((await as('asha', { do: 'check', id: sub })).until, null, 'opening the payment page is not paying');
  assert.equal(await until('asha'), null);
  shop.pay(sub);
  assert.equal((await as('bela', { do: 'check', id: sub })).status, 403, 'someone else cannot claim it');
  assert.equal(await until('bela'), null);
  assert.ok(days((await as('asha', { do: 'check', id: sub })).until) > 29);
  assert.ok(days(await until('asha')) > 29);
  assert.equal((await as('asha', { do: 'start' })).status, 409, 'no paying twice');
  assert.equal((await as('asha', { do: 'state' })).mine.renews, true);

  await as('asha', { do: 'stop' });
  await hook('subscription.charged', sub); // a late message must not switch renewing back on
  const { mine } = await as('asha', { do: 'state' });
  assert.equal(mine.renews, false);
  assert.ok(days(mine.ends) > 29, 'the paid month stays');
});

test('messages from Razorpay count only when signed, and only as a reason to look', async () => {
  const { id: sub } = await as('bela', { do: 'start' });
  assert.equal((await hook('subscription.activated', sub, () => 'a'.repeat(64))).status, 401);
  assert.equal((await hook('subscription.activated', sub, () => '')).status, 401);
  await hook('subscription.activated', sub);
  assert.equal(await until('bela'), null, 'Razorpay itself says it is not paid');
  shop.pay(sub);
  await hook('subscription.activated', sub);
  assert.ok(days(await until('bela')) > 29);
  Object.assign(shop.subs.get(sub), { status: 'cancelled', ended_at: Math.floor(Date.now() / 1000) - 5 });
  await hook('subscription.cancelled', sub);
  assert.ok(days(await until('bela')) < 0, 'a refund at once ends it at once');
  assert.equal((await hook('subscription.charged', 'sub_unknown')).status, 200);
});

test('paying in the Android app', async () => {
  assert.equal((await as('chand', { do: 'google', token: 'made-up' })).status, 404);
  shop.buy('t1', id.chand);
  assert.equal((await as('dev', { do: 'google', token: 't1' })).status, 403, 'one purchase, one account');
  assert.ok(days((await as('chand', { do: 'google', token: 't1' })).until) > 29);
  shop.buy('t2', id.dev, { product: 'something_cheap' });
  assert.equal((await as('dev', { do: 'google', token: 't2' })).status, 403);
  shop.buy('t3', id.dev, { state: 'PENDING' });
  assert.equal((await as('dev', { do: 'google', token: 't3' })).until, null);
  const note = (t) => post(shop, '/google', { message: { data: btoa(JSON.stringify({ subscriptionNotification: { purchaseToken: t } })) } });
  Object.assign(shop.buys.get('t1'), { state: 'ON_HOLD', renews: true });
  await note('t1');
  assert.ok(days(await until('chand')) <= 0, 'a failed payment ends it');
  Object.assign(shop.buys.get('t1'), { state: 'ACTIVE' });
  await note('t1');
  assert.ok(days(await until('chand')) > 29, 'and paying again brings it back');
  const n = shop.calls.length;
  await note('never seen');
  assert.equal(shop.calls.length, n, 'strangers cannot make us ask Google');
});

test('deleting an account stops the payments first', async () => {
  await as('chand', { do: 'stop', now: true });
  assert.equal(shop.buys.get('t1').renews, false);
  const { id: sub } = await as('dev', { do: 'start' });
  shop.pay(sub);
  await as('dev', { do: 'check', id: sub });
  const leave = () => db.transaction(async (tx) => {
    await tx.query(`select set_config('request.jwt.claim.sub', $1, true)`, [id.dev]);
    await tx.exec('set local role authenticated');
    await tx.query('select public.delete_my_account()');
  });
  await assert.rejects(leave(), /payments are still running/);
  await as('dev', { do: 'stop', now: true });
  assert.equal(shop.subs.get(sub).status, 'cancelled');
  await leave();
  assert.deepEqual(await sql('select 1 from public.subscriptions where person = $1', [id.dev]), []);
  assert.equal((await hook('subscription.charged', sub)).status, 200);
});

test('a failed renewal does not give a free month', async () => {
  const { id: sub } = await as('esha', { do: 'start' });
  shop.pay(sub);
  await hook('subscription.charged', sub);
  assert.ok(days(await until('esha')) > 29);
  shop.fail(sub, 'pending', 0);
  await hook('subscription.pending', sub);
  assert.ok(days(await until('esha')) > 0 && days(await until('esha')) <= 1, 'one day for the payment to go through');
  shop.fail(sub, 'pending', 2);
  await hook('subscription.pending', sub);
  assert.ok(days(await until('esha')) < 0);
  shop.fail(sub, 'halted', 0);
  await hook('subscription.halted', sub);
  assert.ok(days(await until('esha')) <= 0);
  assert.equal((await as('esha', { do: 'stop' })).status, 200, 'and it can still be stopped');
  assert.equal(shop.subs.get(sub).status, 'cancelled');
});

test('approved but not charged yet is not paid', async () => {
  const { id: sub } = await as('farid', { do: 'start' });
  for (const status of ['authenticated', 'active']) {
    Object.assign(shop.subs.get(sub), { status, current_end: Math.floor(Date.now() / 1000) + 30 * 86400 });
    assert.equal((await as('farid', { do: 'check', id: sub })).until, null, status);
  }
  shop.subs.get(sub).status = 'authenticated';
  assert.equal((await as('farid', { do: 'stop' })).status, 200);
  assert.equal(shop.subs.get(sub).status, 'cancelled');
});

test('stopping works when the shop ended it and we never heard', async () => {
  const { id: sub } = await as('farid', { do: 'start' });
  shop.pay(sub);
  await as('farid', { do: 'check', id: sub });
  Object.assign(shop.subs.get(sub), { status: 'cancelled', ended_at: Math.floor(Date.now() / 1000) - 5 });
  assert.equal((await as('farid', { do: 'stop', now: true })).status, 200);
  shop.buy('t8', id.farid);
  shop.buy('t9', id.farid);
  await as('farid', { do: 'google', token: 't8' });
  await as('farid', { do: 'google', token: 't9' });
  Object.assign(shop.buys.get('t8'), { state: 'CANCELED', renews: false });
  shop.buys.get('t9').gone = true; // Google forgets a purchase two months after it ends
  assert.equal((await as('farid', { do: 'stop', now: true })).status, 200);
  assert.deepEqual(await sql('select id from public.subscriptions where person = $1 and renews', [id.farid]), []);
});

test('leaving with a payment page still open closes that page too', async () => {
  const { id: sub } = await as('farid', { do: 'start' });
  await as('farid', { do: 'stop', now: true });
  assert.equal(shop.subs.get(sub).status, 'cancelled');
});

test('people cannot touch the payment records', async () => {
  for (const q of ['select * from public.subscriptions', `insert into public.subscriptions (id, person, via) values ('x', '${id.asha}', 'google')`, `select public.set_paid('x', '${id.asha}', 'google', 'ACTIVE', now() + interval '9 years', true)`]) {
    for (const role of ['anon', 'authenticated']) {
      await assert.rejects(db.transaction(async (tx) => {
        await tx.query(`select set_config('request.jwt.claim.sub', $1, true)`, [id.asha]);
        await tx.exec(`set local role ${role}`);
        await tx.query(q);
      }), /permission denied/);
    }
  }
  await assert.rejects(sql(`select public.set_paid('t1', $1, 'google', 'ACTIVE', now(), true)`, [id.asha]), /another account/);
});

test('odd requests are refused politely', async () => {
  assert.equal((await as('asha', { do: 'constructor' })).status, 400);
  assert.equal((await as('asha', { do: 'check', id: '../plans' })).status, 404);
  assert.equal((await post(shop, '/google', '{}')).status, 200);
  assert.equal((await post(shop, '', 'not json', { authorization: 'asha' })).status, 500);
  assert.equal((await shop.serve(new Request('http://x/pay'))).status, 405);
});
