// Pretend Razorpay and Google Play, for testing payments with no money and no accounts.
import { createHmac, generateKeyPairSync, randomUUID } from 'node:crypto';
import { payments } from '../functions/pay/pay.ts';

const { privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048, privateKeyEncoding: { type: 'pkcs8', format: 'pem' }, publicKeyEncoding: { type: 'spki', format: 'pem' } });
export const keys = { RAZORPAY_KEY_ID: 'rzp_test_pretend', RAZORPAY_KEY_SECRET: 'pretend', RAZORPAY_PLAN_ID: 'plan_month', RAZORPAY_HOOK_SECRET: 'pretend hook', GOOGLE_SERVICE_ACCOUNT: JSON.stringify({ client_email: 'pretend@example.test', private_key: privateKey }) };
export const sign = (text) => createHmac('sha256', keys.RAZORPAY_HOOK_SECRET).update(text).digest('hex');
const DAY = 86400;

/** `sql(text, params)` runs as the server. `user(req)` says who is asking. */
export function shops(sql, user, env = keys) {
  const subs = new Map(), buys = new Map(), calls = [], secs = () => Math.floor(Date.now() / 1000);
  const db = {
    user,
    mine: (p) => sql('select id, via, state, ends, renews from public.subscriptions where person = $1', [p]).then((r) => r.map((s) => ({ ...s, ends: s.ends && new Date(s.ends).toISOString() }))),
    has: async (id) => (await sql('select 1 from public.subscriptions where id = $1', [id])).length > 0,
    setPaid: async (...a) => (await sql('select public.set_paid($1, $2, $3, $4, $5, $6) until', a))[0].until,
  };
  const no = (status) => Response.json({ error: { description: 'pretend refusal' } }, { status });
  async function ask(url, init = {}) {
    const { host, pathname: p } = new URL(url);
    calls.push(`${init.method ?? 'GET'} ${p}`);
    if (host === 'api.razorpay.com') {
      if (init.headers.authorization !== `Basic ${btoa(`${keys.RAZORPAY_KEY_ID}:${keys.RAZORPAY_KEY_SECRET}`)}`) return no(401);
      const [, , , id, act] = p.split('/');
      if (!id) {
        const s = { ...JSON.parse(init.body), id: `sub_${randomUUID().replaceAll('-', '').slice(0, 14)}`, status: 'created', paid_count: 0, current_start: null, current_end: null, ended_at: null };
        subs.set(s.id, s);
        return Response.json(s);
      }
      const s = subs.get(id);
      if (!s) return no(400);
      if (act === 'cancel') {
        // As Razorpay's own pages say: never twice, and "at the end of the month" only while a month is running.
        const later = JSON.parse(init.body).cancel_at_cycle_end;
        if (typeof later !== 'boolean' || ['cancelled', 'completed', 'expired'].includes(s.status) || (later && s.status !== 'active')) return no(400);
        later ? (s.stopping = true) : Object.assign(s, { status: 'cancelled', ended_at: secs() });
      }
      return Response.json(s);
    }
    if (host === 'oauth2.googleapis.com') return Response.json({ access_token: 'pass', expires_in: 3600 });
    if (init.headers.authorization !== 'Bearer pass') return no(401);
    const token = decodeURIComponent(p.split('/tokens/')[1]).replace(/:cancel$/, ''), b = buys.get(token);
    if (!b || b.gone) return no(410);
    if (p.endsWith(':cancel') && !b.renews) return no(400);
    if (p.endsWith(':cancel')) return Object.assign(b, { state: 'CANCELED', renews: false }), new Response('');
    return Response.json({ subscriptionState: `SUBSCRIPTION_STATE_${b.state}`, externalAccountIdentifiers: { obfuscatedExternalAccountId: b.person }, lineItems: [{ productId: b.product ?? 'premium', expiryTime: new Date(b.ends * 1000).toISOString(), autoRenewingPlan: { autoRenewEnabled: b.renews } }] });
  }
  return {
    subs, buys, calls, serve: payments((k) => env[k], db, ask),
    /** What happens when someone pays on Razorpay's page. */
    pay: (id) => Object.assign(subs.get(id), { status: 'active', paid_count: 1, current_start: secs(), current_end: secs() + 30 * DAY }),
    /** The next payment is due and fails. Razorpay has already moved on to the new month's dates by then. */
    fail: (id, status = 'pending', daysAgo = 2) => Object.assign(subs.get(id), { status, current_start: secs() - daysAgo * DAY, current_end: secs() + (30 - daysAgo) * DAY }),
    buy: (token, person, more = {}) => buys.set(token, { person, state: 'ACTIVE', renews: true, ends: secs() + 30 * DAY, ...more }),
  };
}
