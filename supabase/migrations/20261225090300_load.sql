-- Deltoid, part 4: everything one screenful of the app needs, in one trip.
-- It runs as the person asking, so the access rules above decide what comes back. It adds no access of its own.

create function public.load(parts text[] default array['me', 'talk', 'feed', 'admin']) returns jsonb
language plpgsql stable security invoker set search_path = '' as $$
declare
  me uuid := auth.uid();
  who uuid[]; -- the person asking, and everyone they coach
  ids uuid[]; -- whose names are needed
  shown bigint[];
  out jsonb := '{}';
begin
  if me is null then raise exception 'Not signed in' using errcode = '42501'; end if;
  who := array(select me union select l.client from public.links l where l.trainer = me and l.status = 'active');
  ids := who;

  if 'me' = any (parts) then
    out := out || jsonb_build_object(
      'details', (select coalesce(jsonb_agg(x), '[]') from public.person_details x where x.person = any (who)),
      'plans', (select coalesce(jsonb_agg(x), '[]') from public.plans x where x.person = any (who)),
      'goals', (select coalesce(jsonb_agg(x), '[]') from public.goals x where x.person = any (who)),
      'bests', (select coalesce(jsonb_agg(x order by x.at), '[]') from public.bests x where x.person = any (who)),
      'workouts', (select coalesce(jsonb_agg(x order by x.at), '[]') from (select * from public.workouts w where w.person = any (who) and w.at > now() - interval '400 days' order by w.at desc limit 4000) x),
      'runs', (select coalesce(jsonb_agg(x order by x.at), '[]') from (select * from public.runs r where r.person = any (who) order by r.at desc limit 2000) x),
      'food_log', (select coalesce(jsonb_agg(x order by x.at), '[]') from (select * from public.food_log f where f.person = any (who) and f.at > now() - interval '45 days' order by f.at desc limit 6000) x),
      'check_ins', (select coalesce(jsonb_agg(x order by x.day), '[]') from (select * from public.check_ins c where c.person = any (who) and c.day > current_date - 200) x),
      'weights', (select coalesce(jsonb_agg(x order by x.day), '[]') from (select * from public.weights w where w.person = any (who) and w.day > current_date - 800) x),
      'settings', (select coalesce(jsonb_agg(x), '[]') from public.settings x where x.person = me),
      'follows', (select coalesce(jsonb_agg(x), '[]') from public.follows x where x.person = me),
      'blocks', (select coalesce(jsonb_agg(x), '[]') from public.blocks x where x.person = me));
  end if;

  if 'talk' = any (parts) then
    out := out || jsonb_build_object(
      'client_notes', (select coalesce(jsonb_agg(x), '[]') from public.client_notes x where x.trainer = me),
      'links', (select coalesce(jsonb_agg(x order by x.since), '[]') from public.links x where (x.trainer = me or x.client = me) and x.status <> 'ended'),
      'messages', (select coalesce(jsonb_agg(x order by x.id), '[]') from (select * from public.messages m where m.sender = me or m.recipient = me order by m.id desc limit 600) x),
      'bookings', (select coalesce(jsonb_agg(x order by x.starts_at), '[]') from public.bookings x where (x.trainer = me or x.client = me) and x.ends_at > now() - interval '30 days'));
    ids := ids
      || array(select l.trainer from public.links l where l.client = me and l.status <> 'ended')
      || array(select l.client from public.links l where l.trainer = me and l.status <> 'ended')
      || array(select distinct case when m.sender = me then m.recipient else m.sender end from public.messages m where m.sender = me or m.recipient = me)
      || array(select t.person from public.trainers t where t.status = 'approved' order by t.applied_at limit 300);
  end if;

  if 'feed' = any (parts) then
    shown := array(select p.id from public.posts p where not p.hidden order by p.at desc limit 60);
    out := out || jsonb_build_object(
      'posts', (select coalesce(jsonb_agg(x order by x.id), '[]') from public.posts x where x.id = any (shown)),
      'replies', (select coalesce(jsonb_agg(x order by x.id), '[]') from public.replies x where x.post = any (shown) and not x.hidden),
      'likes', (select coalesce(jsonb_agg(x), '[]') from public.likes x where x.post = any (shown)));
    ids := ids
      || array(select p.author from public.posts p where p.id = any (shown))
      || array(select r.author from public.replies r where r.post = any (shown));
  end if;

  if 'admin' = any (parts) and private.is_admin() then
    out := out || jsonb_build_object(
      'reports', (select coalesce(jsonb_agg(x order by x.id), '[]') from (select * from public.reports r order by (r.status = 'open') desc, r.id desc limit 500) x),
      'admin_log', (select coalesce(jsonb_agg(x order by x.id), '[]') from (select * from public.admin_log a order by a.id desc limit 100) x),
      'all_links', (select coalesce(jsonb_agg(x), '[]') from public.links x where x.status <> 'ended'),
      'overview', public.admin_overview());
    ids := ids || array(select p.id from public.profiles p where p.user_id is not null order by p.joined_at desc limit 3000);
  end if;

  return out || jsonb_build_object('people', (
    select coalesce(jsonb_agg(jsonb_build_object(
      'id', p.id, 'name', p.name, 'role', p.role, 'path', p.path, 'city', p.city, 'bio', p.bio, 'sport', p.sport, 'level', p.level, 'joined_at', p.joined_at, 'managed', p.user_id is null,
      'trainer', to_jsonb(t), 'account', to_jsonb(a), 'clients', case when t.person is not null then private.coaching_count(p.id) else 0 end)), '[]')
    from public.profiles p left join public.trainers t on t.person = p.id left join public.accounts a on a.person = p.id
    where p.id = any (ids)));
end $$;

revoke execute on function public.load(text[]) from public, anon, authenticated;
grant execute on function public.load(text[]) to authenticated;
