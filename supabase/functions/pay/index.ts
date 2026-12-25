// Runs pay.ts on Supabase. It checks who is asking by itself, so deploy it with JWT verification off:
// Razorpay and Google call it too, and they have no login.
import { payments, type Sub } from './pay.ts';

declare const Deno: { env: { get(name: string): string | undefined }; serve(f: (r: Request) => Promise<Response>): void };

const env = (name: string) => Deno.env.get(name), url = env('SUPABASE_URL');
const secret = JSON.parse(env('SUPABASE_SECRET_KEYS') ?? '{}').default ?? env('SUPABASE_SERVICE_ROLE_KEY');
const keys: Record<string, string> = secret.startsWith('sb_') ? { apikey: secret } : { apikey: secret, authorization: `Bearer ${secret}` };

async function rest(path: string, body?: unknown) {
  const r = await fetch(`${url}/rest/v1/${path}`, { method: body ? 'POST' : 'GET', headers: { ...keys, 'content-type': 'application/json' }, body: body ? JSON.stringify(body) : undefined });
  if (!r.ok) throw new Error(`Database ${r.status}: ${await r.text()}`);
  return r.json();
}

Deno.serve(payments(env, {
  async user(req) {
    const r = await fetch(`${url}/auth/v1/user`, { headers: { apikey: secret, authorization: req.headers.get('authorization') ?? '' } });
    return r.ok ? (await r.json()).id : null;
  },
  mine: (person): Promise<Sub[]> => rest(`subscriptions?select=id,via,state,ends,renews&person=eq.${person}`),
  has: async (id) => (await rest(`subscriptions?select=id&id=eq.${encodeURIComponent(id)}`)).length > 0,
  setPaid: (p_id, p_person, p_via, p_state, p_ends, p_renews) => rest('rpc/set_paid', { p_id, p_person, p_via, p_state, p_ends, p_renews }),
}));
