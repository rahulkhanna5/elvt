// A small stand-in for Supabase on this computer, for testing the app with several accounts.
// It runs the real migrations in memory and copies the parts of Supabase the app uses. Everything is gone when it stops.
// Run: node server.mjs [port]. Never put it on the internet: /test/sql runs anything.
import { createServer } from 'node:http';
import { createHmac, randomBytes, randomUUID } from 'node:crypto';
import { database } from './setup.mjs';
import { shops } from './shops.mjs';

const db = await database(), secret = randomBytes(32), people = new Map(), refresh = new Map(), files = new Map(), mail = new Map();
let away = false; // pretends the connection is gone
let open = null; // the pretend payment shops, closed until a test opens them
const till = shops(async (q, p) => (await db.query(q, p)).rows, async (req) => who({ headers: { authorization: req.headers.get('authorization') ?? '' } }));

const b64 = (x) => Buffer.from(x).toString('base64url');
const sign = (x) => createHmac('sha256', secret).update(x).digest('base64url');
const token = (id) => {
  const body = `${b64('{"alg":"HS256","typ":"JWT"}')}.${b64(JSON.stringify({ sub: id, role: 'authenticated', aud: 'authenticated', exp: Math.floor(Date.now() / 1000) + 3600 }))}`;
  return `${body}.${sign(body)}`;
};
const who = (req) => {
  const [h, p, s] = (req.headers.authorization ?? '').replace('Bearer ', '').split('.');
  return s && sign(`${h}.${p}`) === s ? JSON.parse(Buffer.from(p, 'base64url')).sub : null;
};
class No extends Error {
  constructor(status, body) { super(body.message ?? body.msg); Object.assign(this, { status, body }); }
}
const q = (s) => '"' + s.replaceAll('"', '""') + '"';

/** Runs as this person, with the rules on. */
const as = (id, f) => db.transaction(async (tx) => {
  await tx.query(`select set_config('request.jwt.claim.sub', $1, true)`, [id ?? '']);
  await tx.exec(`set local role ${id ? 'authenticated' : 'anon'}`);
  return f(tx);
});

const user = (p) => ({ id: p.id, aud: 'authenticated', role: 'authenticated', email: p.email, app_metadata: {}, user_metadata: p.data, created_at: p.at, updated_at: p.at });
const session = (p) => {
  const r = randomUUID();
  refresh.set(r, p.id);
  return { access_token: token(p.id), token_type: 'bearer', expires_in: 3600, expires_at: Math.floor(Date.now() / 1000) + 3600, refresh_token: r, user: user(p) };
};
const auth = {
  async signup({ email, password, data }) {
    if (people.has(email)) throw new No(422, { code: 422, error_code: 'user_already_exists', msg: 'User already registered' });
    if (password.length < 6) throw new No(422, { code: 422, error_code: 'weak_password', msg: 'Password is too short' });
    const { rows: [u] } = await db.query('insert into auth.users (email, raw_user_meta_data) values ($1, $2) returning id', [email, data]);
    const p = { id: u.id, email, password, data, at: new Date().toISOString(), confirmed: !email.endsWith('@confirm.test') };
    people.set(email, p);
    return p.confirmed ? session(p) : user(p);
  },
  async token({ email, password, refresh_token }, url) {
    if (url.searchParams.get('grant_type') === 'refresh_token') {
      const p = [...people.values()].find((p) => p.id === refresh.get(refresh_token));
      if (!p) throw new No(400, { code: 400, error_code: 'refresh_token_not_found', msg: 'Invalid Refresh Token' });
      refresh.delete(refresh_token);
      return session(p);
    }
    const p = people.get(email);
    if (!p || p.password !== password) throw new No(400, { code: 400, error_code: 'invalid_credentials', msg: 'Invalid login credentials' });
    if (!p.confirmed) throw new No(400, { code: 400, error_code: 'email_not_confirmed', msg: 'Email not confirmed' });
    return session(p);
  },
  async logout() {},
  // Answers the same for an unknown email, as Supabase does. The link is kept for /test/mail.
  async recover({ email }) {
    const p = people.get(email);
    if (!p) return {};
    const { access_token, refresh_token } = session(p);
    mail.set(email, `https://app.test/#access_token=${access_token}&expires_in=3600&refresh_token=${refresh_token}&token_type=bearer&type=recovery`);
    return {};
  },
  async user({ password }, url, id) {
    const p = [...people.values()].find((p) => p.id === id);
    if (!p) throw new No(403, { code: 403, error_code: 'bad_jwt', msg: 'invalid JWT' });
    if (password === p.password) throw new No(422, { code: 422, error_code: 'same_password', msg: 'New password should be different from the old password.' });
    if (password) p.password = password;
    return user(p);
  },
};

const where = (url, vals) => [...url.searchParams].filter(([k]) => !['on_conflict', 'columns', 'select'].includes(k)).map(([k, v]) => {
  if (v === 'is.null') return `${q(k)} is null`;
  if (!v.startsWith('eq.')) throw new No(400, { message: `The stand-in does not know the filter ${v}` });
  vals.push(v.slice(3));
  return `${q(k)}::text = $${vals.length}`;
}).join(' and ');

async function rest(req, url, path, body, id) {
  if (path[0] === 'rpc') {
    const { rows: [f] } = await db.query(`select p.proretset, coalesce((select json_object_agg(n, format_type(t, null)) from unnest(p.proargnames[1:p.pronargs], p.proargtypes::oid[]) x(n, t)), '{}') args from pg_proc p where p.proname = $1 and p.pronamespace = 'public'::regnamespace`, [path[1]]);
    if (!f) throw new No(404, { code: 'PGRST202', message: `Could not find the function public.${path[1]}` });
    const names = Object.keys(body ?? {}), call = `public.${q(path[1])}(${names.map((n) => `${q(n)} => (select ${q(n)} from a)`).join(', ')})`;
    const a = names.length ? `with a as (select * from json_to_record($1) as _(${names.map((n) => `${q(n)} ${f.args[n]}`).join(', ')})) ` : '';
    const { rows } = await as(id, (tx) => tx.query(a + (f.proretset ? `select coalesce(json_agg(x), '[]') r from ${call} x` : `select to_json(${call}) r`), names.length ? [JSON.stringify(body)] : []));
    return rows[0].r;
  }
  const t = `public.${q(path[0])}`, prefer = req.headers.prefer ?? '';
  if (req.method === 'POST') {
    const list = Array.isArray(body) ? body : [body], cols = [...new Set(list.flatMap(Object.keys))].map(q).join(', ');
    // Like PostgREST, an upsert writes every column it was given, keys included.
    const upsert = prefer.includes('resolution=') ? ` on conflict (${url.searchParams.get('on_conflict').split(',').map(q).join(', ')}) do ${prefer.includes('ignore-duplicates') ? 'nothing' : `update set ${cols.split(', ').map((c) => `${c} = excluded.${c}`).join(', ')}`}` : '';
    await as(id, (tx) => tx.query(`insert into ${t} (${cols}) select ${cols} from json_populate_recordset(null::${t}, $1)${upsert}`, [JSON.stringify(list)]));
  } else if (req.method === 'PATCH') {
    const cols = Object.keys(body).map(q), vals = [JSON.stringify(body)], w = where(url, vals);
    await as(id, (tx) => tx.query(`update ${t} set ${cols.map((c) => `${c} = _b.${c}`).join(', ')} from (select ${cols.join(', ')} from json_populate_record(null::${t}, $1)) _b where ${w.replaceAll(/^"|(?<= and )"/g, `${t}."`)}`, vals));
  } else if (req.method === 'DELETE') {
    const vals = [], w = where(url, vals);
    await as(id, (tx) => tx.query(`delete from ${t} where ${w}`, vals));
  } else throw new No(405, { message: 'The stand-in reads through load() only' });
}

async function storage(req, path, raw, id) {
  if (path[0] === 'object' && path[1] === 'list') {
    const { prefix } = JSON.parse(raw), at = prefix.replace(/\/$/, '') + '/';
    const { rows } = await as(id, (tx) => tx.query(`select id, name from storage.objects where bucket_id = $1 and starts_with(name, $2)`, [path[2], at]));
    const names = new Map(rows.map((r) => [r.name.slice(at.length).split('/')[0], r.name.slice(at.length).includes('/') ? null : r.id]));
    return [...names].map(([name, id]) => ({ name, id, metadata: null }));
  }
  const bucket = path[1], name = decodeURIComponent(path.slice(2).join('/'));
  if (req.method === 'POST') {
    const form = await new Response(raw, { headers: { 'content-type': req.headers['content-type'] } }).formData();
    const file = [...form.values()].find((v) => typeof v !== 'string'), { rows: [b] } = await db.query('select * from storage.buckets where id = $1', [bucket]);
    if (file.size > b.file_size_limit) throw new No(400, { statusCode: '413', error: 'Payload too large', message: 'The object exceeded the maximum allowed size' });
    if (!b.allowed_mime_types.includes(file.type)) throw new No(400, { statusCode: '415', error: 'invalid_mime_type', message: `mime type ${file.type} is not supported` });
    await as(id, (tx) => tx.query('insert into storage.objects (bucket_id, name) values ($1, $2)', [bucket, name]));
    files.set(name, { type: file.type, bytes: Buffer.from(await file.arrayBuffer()) });
    return { Id: randomUUID(), Key: `${bucket}/${name}` };
  }
  if (req.method === 'DELETE') {
    const { rows } = await as(id, (tx) => tx.query('delete from storage.objects where bucket_id = $1 and name = any($2) returning id, name', [bucket, JSON.parse(raw).prefixes]));
    for (const r of rows) files.delete(r.name);
    return rows.map((r) => ({ ...r, bucket_id: bucket }));
  }
  const { rows } = await as(id, (tx) => tx.query('select 1 from storage.objects where bucket_id = $1 and name = $2', [bucket, name]));
  if (!rows.length) throw new No(400, { statusCode: '404', error: 'not_found', message: 'Object not found' });
  return files.get(name);
}

const cors = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*, authorization', 'access-control-allow-methods': '*' };
const server = createServer(async (req, res) => {
  const send = (status, body) => {
    const file = Buffer.isBuffer(body?.bytes);
    res.writeHead(status, { ...cors, 'content-type': file ? body.type : 'application/json' });
    res.end(file ? body.bytes : body === undefined ? '' : JSON.stringify(body));
  };
  try {
    // The real server refuses this first question from a browser too, when the function is not there.
    if (req.method === 'OPTIONS') return send(req.url.startsWith('/functions/') && !open ? 404 : 204);
    const chunks = [];
    for await (const c of req) chunks.push(c);
    const raw = Buffer.concat(chunks), url = new URL(req.url, 'http://x'), [, area, , ...path] = url.pathname.split('/');
    if (area === 'test') {
      if (url.pathname === '/test/away') return send(200, (away = raw.toString() === 'yes'));
      if (url.pathname === '/test/shop') return send(200, (open = raw.toString() === 'open' ? till : null) && true);
      if (url.pathname === '/test/pay') return send(200, till.pay(raw.toString()));
      if (url.pathname === '/test/mail') return send(200, mail.get(raw.toString()) ?? null);
      return send(200, (await db.query(raw.toString())).rows);
    }
    if (away) return req.socket.destroy();
    const json = () => (raw.length ? JSON.parse(raw) : {});
    if (area === 'auth') return send(200, (await auth[path[0]](json(), url, who(req))) ?? {});
    if (area === 'rest') return send(req.method === 'POST' && path[0] === 'rpc' ? 200 : 204, await rest(req, url, path, json(), who(req)));
    if (area === 'functions') {
      if (!open) return send(404, { code: 'NOT_FOUND', message: 'Requested function was not found' });
      const r = await open.serve(new Request(url, { method: req.method, headers: { authorization: req.headers.authorization ?? '' }, body: raw }));
      return send(r.status, await r.json());
    }
    if (area === 'storage') return send(200, await storage(req, path, raw, who(req)));
    send(404, { message: 'No such page' });
  } catch (e) {
    if (e instanceof No) return send(e.status, e.body);
    if (e.code?.length === 5) return send(e.code === '42501' ? (who(req) ? 403 : 401) : 400, { code: e.code, message: e.message, details: e.detail ?? null, hint: e.hint ?? null });
    console.error(e);
    send(500, { message: 'The stand-in broke', details: String(e) });
  }
});
server.listen(Number(process.argv[2] ?? 0), '127.0.0.1', () => console.log(`http://127.0.0.1:${server.address().port}`));
