// Premium payments. Razorpay on the website, Google Play in the Android app.
// Nothing the app or a caller says about money is believed: the answer always comes from Razorpay or Google.

/** What this needs from the database. index.ts talks to Supabase, the tests to a throwaway one. */
export interface Db {
  user(req: Request): Promise<string | null>;
  mine(person: string): Promise<Sub[]>;
  has(id: string): Promise<boolean>;
  setPaid(id: string, person: string, via: string, state: string, ends: string | null, renews: boolean): Promise<string | null>;
}
export type Sub = { id: string; via: 'razorpay' | 'google'; state: string; ends: string | null; renews: boolean };

class Say extends Error {
  status: number;
  constructor(say: string, status = 400) {
    super(say);
    this.status = status;
  }
}

const APP = 'com.deltoid.deltoid', PRODUCT = 'premium', DAY = 86400e3;
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const over = ['cancelled', 'completed', 'expired', 'SUBSCRIPTION_STATE_EXPIRED'];
const cors = { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'authorization, apikey, content-type, x-client-info', 'access-control-allow-methods': 'POST' };
const b64url = (x: string | ArrayBuffer) => btoa(typeof x === 'string' ? x : String.fromCharCode(...new Uint8Array(x))).replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '');

export function payments(env: (name: string) => string | undefined, db: Db, ask: typeof fetch = fetch, now: () => number = Date.now) {
  const key = env('RAZORPAY_KEY_ID'), secret = env('RAZORPAY_KEY_SECRET'), plan = env('RAZORPAY_PLAN_ID'), hook = env('RAZORPAY_HOOK_SECRET');
  const web = Boolean(key && secret && plan && hook), google = Boolean(env('GOOGLE_SERVICE_ACCOUNT'));

  // ---- Razorpay
  async function razorpay(path: string, body?: unknown) {
    if (!web) throw new Say('Payments are not switched on yet.', 404);
    const r = await ask(`https://api.razorpay.com/v1/${path}`, { method: body ? 'POST' : 'GET', headers: { authorization: `Basic ${btoa(`${key}:${secret}`)}`, 'content-type': 'application/json' }, body: body ? JSON.stringify(body) : undefined });
    const answer = await r.json().catch(() => ({}));
    if (!r.ok) {
      console.error('Razorpay', r.status, answer?.error?.description);
      throw new Say('The payment service did not answer. Try again in a minute.', 502);
    }
    return answer;
  }

  /** Reads one subscription at Razorpay and records it. */
  async function readRazorpay(id: string, person?: string, renews = true) {
    if (!/^sub_\w+$/.test(id)) throw new Say('That payment was not found.', 404);
    const s = await razorpay(`subscriptions/${id}`), owner = s.notes?.person;
    if (!uuid.test(owner ?? '') || s.plan_id !== plan || (person && owner !== person)) throw new Say('That payment belongs to another account.', 403);
    // When a payment fails, Razorpay already gives the dates of the new, unpaid month. What was paid for ended when that one began.
    const failed = ['pending', 'halted'].includes(s.status), last = failed ? s.current_start : s.current_end;
    let ends: number | null = last && s.paid_count > 0 && !['created', 'authenticated'].includes(s.status) ? last * 1000 : null;
    if (ends && ['active', 'pending'].includes(s.status)) ends += DAY; // time for the next payment to go through
    if (ends && s.status === 'cancelled' && s.ended_at) ends = Math.min(ends, s.ended_at * 1000);
    return db.setPaid(id, owner, 'razorpay', s.status, ends && new Date(ends).toISOString(), renews && !over.includes(s.status));
  }

  async function signedByRazorpay(text: string, sign: string) {
    if (!hook || !/^[0-9a-f]{64}$/.test(sign)) return false;
    const k = await crypto.subtle.importKey('raw', new TextEncoder().encode(hook), { name: 'HMAC', hash: 'SHA-256' }, false, ['verify']);
    return crypto.subtle.verify('HMAC', k, Uint8Array.from(sign.match(/../g)!, (h) => parseInt(h, 16)), new TextEncoder().encode(text));
  }

  // ---- Google Play
  let pass: { token: string; until: number } | undefined;
  async function googlePass() {
    if (pass && pass.until > now()) return pass.token;
    const me = JSON.parse(env('GOOGLE_SERVICE_ACCOUNT')!), at = Math.floor(now() / 1000);
    const der = Uint8Array.from(atob(me.private_key.replace(/-----[^-]+-----|\s/g, '')), (c) => c.charCodeAt(0));
    const k = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
    const claim = `${b64url('{"alg":"RS256","typ":"JWT"}')}.${b64url(JSON.stringify({ iss: me.client_email, scope: 'https://www.googleapis.com/auth/androidpublisher', aud: 'https://oauth2.googleapis.com/token', iat: at, exp: at + 3600 }))}`;
    const assertion = `${claim}.${b64url(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', k, new TextEncoder().encode(claim)))}`;
    const r = await ask('https://oauth2.googleapis.com/token', { method: 'POST', body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }) });
    if (!r.ok) throw new Say('Google did not answer. Try again in a minute.', 502);
    const t = await r.json();
    pass = { token: t.access_token, until: now() + (t.expires_in - 60) * 1000 };
    return pass.token;
  }
  async function play(path: string, method = 'GET') {
    if (!google) throw new Say('Payments are not switched on yet.', 404);
    const r = await ask(`https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${APP}/purchases/${path}`, { method, headers: { authorization: `Bearer ${await googlePass()}` } });
    if (r.status === 410 && method === 'GET') return null;
    if (r.status === 400 || r.status === 404 || r.status === 410) throw new Say('Google does not know that purchase.', 404);
    if (!r.ok) {
      console.error('Google', r.status, await r.text());
      throw new Say('Google did not answer. Try again in a minute.', 502);
    }
    return method === 'GET' ? r.json() : null;
  }

  /** Reads one purchase at Google and records it. */
  async function readGoogle(token: string, person?: string) {
    const s = await play(`subscriptionsv2/tokens/${encodeURIComponent(token)}`);
    if (!s) { // long over, so Google has forgotten it
      if (person && await db.has(token)) return db.setPaid(token, person, 'google', 'SUBSCRIPTION_STATE_EXPIRED', null, false);
      throw new Say('Google does not know that purchase.', 404);
    }
    const owner = s.externalAccountIdentifiers?.obfuscatedExternalAccountId;
    const item = (s.lineItems ?? []).find((x: { productId: string }) => x.productId === PRODUCT);
    if (!item || !uuid.test(owner ?? '') || (person && owner !== person)) throw new Say('That purchase belongs to another account.', 403);
    const paid = ['ACTIVE', 'IN_GRACE_PERIOD', 'CANCELED'].includes(s.subscriptionState.replace('SUBSCRIPTION_STATE_', '')), ends = Date.parse(item.expiryTime);
    const until = Number.isNaN(ends) || s.subscriptionState.endsWith('PENDING') ? null : new Date(paid ? ends : Math.min(ends, now())).toISOString();
    return db.setPaid(token, owner, 'google', s.subscriptionState, until, item.autoRenewingPlan?.autoRenewEnabled === true);
  }

  // ---- What the app can ask for
  const live = (subs: Sub[]) => subs.filter((s) => s.ends && Date.parse(s.ends) > now()).sort((a, b) => Date.parse(b.ends!) - Date.parse(a.ends!));
  const asks: Record<string, (person: string, body: Record<string, unknown>) => Promise<unknown>> = {
    async state(person) {
      const s = web || google ? live(await db.mine(person))[0] : undefined;
      return { web, google, mine: s ? { via: s.via, ends: s.ends, renews: s.renews } : null };
    },
    async start(person) {
      if (!web) throw new Say('Payments are not switched on yet.', 404);
      if (live(await db.mine(person)).some((s) => s.renews)) throw new Say('You already have Premium.', 409);
      const s = await razorpay('subscriptions', { plan_id: plan, total_count: 60, quantity: 1, customer_notify: true, expire_by: Math.floor(now() / 1000) + 3600, notes: { person } });
      await db.setPaid(s.id, person, 'razorpay', 'created', null, true);
      return { key, id: s.id };
    },
    check: async (person, { id }) => ({ until: await readRazorpay(String(id), person) }),
    google: async (person, { token }) => ({ until: await readGoogle(String(token), person) }),
    /** Stops the next payment. With `now`, for someone who is deleting their account, it ends at once. */
    async stop(person, { now: atOnce }) {
      for (const s of await db.mine(person)) {
        if (over.includes(s.state) || (!s.renews && !atOnce)) continue;
        if (s.via === 'razorpay') {
          const { status, paid_count } = await razorpay(`subscriptions/${s.id}`);
          // Razorpay refuses a second stop, and it can only wait for the end of a month that has been paid.
          const stop = () => razorpay(`subscriptions/${s.id}/cancel`, { cancel_at_cycle_end: !atOnce && status === 'active' && paid_count > 0 });
          if (status === 'created') await stop().catch(() => {}); // a payment page left open, which closes by itself within the hour
          else if (!over.includes(status)) await stop();
          await readRazorpay(s.id, person, false);
        } else {
          // Looked at first, because Google refuses to stop what has already stopped.
          await readGoogle(s.id, person);
          if (!(await db.mine(person)).find((x) => x.id === s.id)?.renews) continue;
          await play(`subscriptions/${PRODUCT}/tokens/${encodeURIComponent(s.id)}:cancel`, 'POST');
          await readGoogle(s.id, person);
        }
      }
      return {};
    },
  };

  return async (req: Request): Promise<Response> => {
    const send = (body: unknown, status = 200) => Response.json(body, { status, headers: cors });
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    if (req.method !== 'POST') return send({ error: 'Use POST.' }, 405);
    const path = new URL(req.url).pathname, text = await req.text();
    try {
      if (path.endsWith('/pay/razorpay')) {
        // Razorpay tells us a payment went through, failed or stopped. We only take the id from it.
        if (!await signedByRazorpay(text, req.headers.get('x-razorpay-signature') ?? '')) return send({ error: 'Not signed by Razorpay.' }, 401);
        const e = JSON.parse(text), id = e.payload?.subscription?.entity?.id;
        if (String(e.event).startsWith('subscription.') && id && await db.has(id)) await readRazorpay(id);
        return send({});
      }
      if (path.endsWith('/pay/google')) {
        // Anyone can call this, and all it does is look again at a purchase we already know.
        const e = JSON.parse(atob(JSON.parse(text).message?.data ?? 'e30=')), token = e.subscriptionNotification?.purchaseToken;
        if (typeof token === 'string' && await db.has(token)) await readGoogle(token);
        return send({});
      }
      const person = await db.user(req);
      if (!person) throw new Say('Log in first.', 401);
      const body = JSON.parse(text || '{}'), act = Object.hasOwn(asks, body.do) ? asks[body.do] : undefined;
      if (!act) throw new Say('Unknown request.');
      return send(await act(person, body));
    } catch (e) {
      if (e instanceof Say) return send({ error: e.message }, e.status);
      console.error(e);
      return send({ error: 'That did not work. Try again in a minute.' }, 500);
    }
  };
}
