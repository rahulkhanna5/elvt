-- Deltoid, part 3 of 3: reports, automatic flags and the admin portal.

create table public.reports (
  id bigint generated always as identity primary key,
  reporter uuid references public.profiles (id) on delete set null, -- empty means flagged automatically
  about uuid not null references public.profiles (id) on delete cascade,
  reason text not null check (reason in ('Abuse or bullying', 'Threat', 'Sexual harassment', 'Unsafe advice', 'Fake trainer', 'Spam', 'Moving money off the app', 'Something else')),
  place text not null check (place in ('Post', 'Reply', 'Message', 'Profile')),
  ref bigint, -- the post, reply or message
  text text not null default '', -- copied by the server, so it is what was really written
  status text not null default 'open' check (status in ('open', 'cleared', 'warned', 'removed', 'suspended')),
  at timestamptz not null default now()
);
create index reports_open_idx on public.reports (at desc) where status = 'open';
create index reports_about_idx on public.reports (about);
create index reports_reporter_idx on public.reports (reporter);
create unique index reports_once_idx on public.reports (reporter, place, ref) where reporter is not null and ref is not null;

create table public.admin_log (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  admin uuid references public.profiles (id) on delete set null,
  what text not null
);
create index admin_log_admin_idx on public.admin_log (admin);

-- Words that send a text to an admin. They only flag. A person decides.
create table private.flag_words (word text primary key, reason text not null);
insert into private.flag_words (reason, word) select r.reason, w from (values
  ('Abuse or bullying', array['idiot', 'stupid', 'loser', 'worthless', 'shut up', 'pathetic', 'fatso', 'ugly', 'moron', 'hate you', 'bewakoof', 'gadha', 'nalayak']),
  ('Threat', array['kill you', 'hurt you', 'beat you up', 'find you', 'you will regret']),
  ('Unsafe advice', array['steroid', 'dnp', 'clenbuterol', 'trenbolone', 'stop your insulin', 'stop your medicine', 'dont eat for', 'don''t eat for', 'dry fast for']),
  ('Sexual harassment', array['send nudes', 'sexy pic', 'nude']),
  ('Moving money off the app', array['pay me directly', 'gpay me', 'western union'])) r (reason, words), unnest(r.words) w;

create function private.flag_reason(body text) returns text
language sql stable security definer set search_path = '' as $$
  select f.reason from private.flag_words f
  where regexp_replace(lower(body), '[^a-z'']+', ' ', 'g') ~ ('(^| )' || f.word || 's?( |$)')
  order by f.reason limit 1;
$$;

create function private.on_text() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  why text := private.flag_reason(new.text);
begin
  if why is not null then
    insert into public.reports (about, reason, place, ref, text)
    values (case when tg_argv[0] = 'Message' then (to_jsonb(new) ->> 'sender')::uuid else (to_jsonb(new) ->> 'author')::uuid end, why, tg_argv[0], new.id, new.text);
  end if;
  return null;
end $$;
create trigger posts_flag after insert on public.posts for each row execute function private.on_text('Post');
create trigger replies_flag after insert on public.replies for each row execute function private.on_text('Reply');
create trigger messages_flag after insert on public.messages for each row execute function private.on_text('Message');

-- Report something you can see. The server looks up who wrote it and what it says.
create function public.report_item(place text, ref bigint, reason text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  who uuid;
  body text;
begin
  if not private.is_active() then raise exception 'Your account cannot do this'; end if;
  case report_item.place
    when 'Post' then select p.author, p.text into who, body from public.posts p where p.id = report_item.ref;
    when 'Reply' then select r.author, r.text into who, body from public.replies r where r.id = report_item.ref;
    when 'Message' then select m.sender, m.text into who, body from public.messages m where m.id = report_item.ref and m.recipient = auth.uid();
    else raise exception 'Nothing to report';
  end case;
  if who is null or who = auth.uid() then raise exception 'Nothing to report'; end if;
  insert into public.reports (reporter, about, reason, place, ref, text) values (auth.uid(), who, report_item.reason, report_item.place, report_item.ref, body)
  on conflict do nothing;
end $$;

create function public.report_person(who uuid, reason text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_active() or who = auth.uid() or not private.can_see(who) then raise exception 'Nothing to report'; end if;
  if exists (select 1 from public.reports r where r.reporter = auth.uid() and r.about = who and r.place = 'Profile' and r.status = 'open') then return; end if;
  insert into public.reports (reporter, about, reason, place) values (auth.uid(), who, report_person.reason, 'Profile');
end $$;

-- ---------------------------------------------------------------- admin actions, each one checked and written down

create function private.admin_only() returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if not coalesce(private.is_admin(), false) then raise exception 'Admins only' using errcode = '42501'; end if;
end $$;

create function private.log_admin(what text) returns void
language sql security definer set search_path = '' as $$
  insert into public.admin_log (admin, what) values (auth.uid(), what);
$$;

create function public.decide_trainer(who uuid, approve boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.admin_only();
  update public.trainers set status = case when approve then 'approved' else 'declined' end where person = who;
  if not found then raise exception 'That person did not apply'; end if;
  perform private.log_admin(case when approve then 'Approved trainer ' else 'Declined trainer ' end || (select name from public.profiles where id = who));
end $$;

create function public.set_suspended(who uuid, suspend boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.admin_only();
  if who = auth.uid() then raise exception 'You cannot suspend yourself'; end if;
  update public.accounts set suspended = suspend where person = who;
  perform private.log_admin(case when suspend then 'Suspended ' else 'Restored ' end || (select name from public.profiles where id = who));
end $$;

create function public.settle_report(report bigint, action text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  r public.reports;
begin
  perform private.admin_only();
  if action not in ('cleared', 'warned', 'removed', 'suspended') then raise exception 'Unknown action'; end if;
  select * into r from public.reports x where x.id = report and x.status = 'open' for update;
  if r.id is null then raise exception 'That report is already settled'; end if;
  if action = 'removed' then
    if r.place = 'Post' then update public.posts set hidden = true where id = r.ref;
    elsif r.place = 'Reply' then update public.replies set hidden = true where id = r.ref;
    elsif r.place = 'Message' then delete from public.messages where id = r.ref;
    else raise exception 'There is no text to remove'; end if;
  end if;
  if action = 'suspended' then
    if r.about = auth.uid() then raise exception 'You cannot suspend yourself'; end if;
    update public.accounts set suspended = true where person = r.about;
  end if;
  if action in ('warned', 'removed') then
    update public.accounts set warning = case when action = 'removed' then 'We removed your ' else 'A warning about your ' end || lower(r.place) || '. Reason: ' || lower(r.reason) || '.' where person = r.about;
  end if;
  update public.reports set status = action where id = r.id;
  perform private.log_admin(case action when 'cleared' then 'Cleared a report about ' when 'warned' then 'Warned ' when 'removed' then 'Removed a ' || lower(r.place) || ' by ' else 'Suspended ' end
    || (select name from public.profiles where id = r.about) || '. Reason: ' || r.reason);
end $$;

-- The numbers on the admin front page. Counts only, no health data and no messages.
create function public.admin_overview() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform private.admin_only();
  return jsonb_build_object(
    'people', (select count(*) from public.profiles where user_id is not null),
    'trainers', (select count(*) from public.trainers where status = 'approved'),
    'trainers_waiting', (select count(*) from public.trainers where status = 'pending'),
    'coaching_pairs', (select count(*) from public.links where status = 'active'),
    'active_this_week', (select count(*) from public.accounts where seen_at > now() - interval '7 days'),
    'want_a_trainer', (select count(*) from public.profiles where path = 'coach' and user_id is not null),
    'have_a_trainer', (select count(*) from public.profiles p where p.path = 'coach' and p.user_id is not null and exists (select 1 from public.links l where l.client = p.id and l.status = 'active')),
    'here_to_learn', (select count(*) from public.profiles where path = 'learn' and role = 'athlete' and user_id is not null),
    'messages_this_week', (select count(*) from public.messages where at > now() - interval '7 days'),
    'sessions_ahead', (select count(*) from public.bookings where status = 'booked' and starts_at > now()),
    'reports_open', (select count(*) from public.reports where status = 'open'),
    'joined_by_month', (select coalesce(jsonb_object_agg(m, n), '{}') from (select to_char(joined_at, 'YYYY-MM') m, count(*) n from public.profiles where user_id is not null and joined_at > now() - interval '12 months' group by 1) x));
end $$;

-- The person has read the warning on their screen.
create function public.dismiss_warning() returns void
language sql security definer set search_path = '' as $$
  update public.accounts set warning = '' where person = (select auth.uid());
$$;

alter table public.reports enable row level security;
alter table public.admin_log enable row level security;
alter table private.flag_words enable row level security;
grant select on public.reports, public.admin_log to authenticated;
create policy "admins read reports" on public.reports for select to authenticated using ((select private.is_admin()));
create policy "admins read the log" on public.admin_log for select to authenticated using ((select private.is_admin()));

-- Postgres lets everyone run a new function unless told otherwise, so close them all, then open the few that are needed.
revoke execute on function private.flag_reason(text),
  private.on_text(),
  public.report_item(text, bigint, text),
  public.report_person(uuid, text),
  private.admin_only(),
  private.log_admin(text),
  public.decide_trainer(uuid, boolean),
  public.set_suspended(uuid, boolean),
  public.settle_report(bigint, text),
  public.admin_overview(),
  public.dismiss_warning()
  from public, anon, authenticated;
grant execute on function public.report_item(text, bigint, text), public.report_person(uuid, text), public.decide_trainer(uuid, boolean), public.set_suspended(uuid, boolean), public.settle_report(bigint, text), public.admin_overview(), public.dismiss_warning() to authenticated;
