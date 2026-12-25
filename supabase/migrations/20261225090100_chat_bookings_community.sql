-- Deltoid, part 2 of 3: chat, live sessions and the community.
create extension if not exists btree_gist with schema extensions;

create table public.blocks (
  person uuid not null references public.profiles (id) on delete cascade,
  blocked uuid not null references public.profiles (id) on delete cascade,
  primary key (person, blocked),
  check (person <> blocked)
);
create index blocks_blocked_idx on public.blocks (blocked);

create table public.follows (
  person uuid not null references public.profiles (id) on delete cascade,
  trainer uuid not null references public.profiles (id) on delete cascade,
  primary key (person, trainer)
);
create index follows_trainer_idx on public.follows (trainer);

create table public.messages (
  id bigint generated always as identity primary key,
  sender uuid not null references public.profiles (id) on delete cascade,
  recipient uuid not null references public.profiles (id) on delete cascade,
  text text not null default '' check (char_length(text) <= 4000),
  photo text not null default '' check (char_length(photo) <= 300),
  at timestamptz not null default now(),
  seen_at timestamptz,
  check (sender <> recipient),
  check (text <> '' or photo <> '')
);
create index messages_pair_idx on public.messages (sender, recipient, at desc);
create index messages_inbox_idx on public.messages (recipient, at desc);

create table public.bookings (
  id bigint generated always as identity primary key,
  trainer uuid not null references public.profiles (id) on delete cascade,
  client uuid not null references public.profiles (id) on delete cascade,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  kind text not null check (kind in ('Video call', 'In person')),
  status text not null default 'asked' check (status in ('asked', 'booked', 'done', 'cancelled')),
  link text not null default '' check (link = '' or (link ~ '^https://' and char_length(link) <= 500)),
  check (ends_at > starts_at and ends_at <= starts_at + interval '4 hours'),
  -- The database itself refuses two sessions at once for one trainer.
  constraint bookings_no_double_booking exclude using gist (trainer with =, tstzrange(starts_at, ends_at) with &&) where (status in ('asked', 'booked'))
);
create index bookings_client_idx on public.bookings (client, starts_at);
create index bookings_trainer_idx on public.bookings (trainer, starts_at);

create table public.posts (
  id bigint generated always as identity primary key,
  author uuid not null references public.profiles (id) on delete cascade,
  text text not null check (char_length(btrim(text)) between 1 and 1000),
  question boolean not null default false,
  hidden boolean not null default false,
  at timestamptz not null default now()
);
create index posts_feed_idx on public.posts (at desc) where not hidden;
create index posts_author_idx on public.posts (author, at desc);

create table public.replies (
  id bigint generated always as identity primary key,
  post bigint not null references public.posts (id) on delete cascade,
  author uuid not null references public.profiles (id) on delete cascade,
  text text not null check (char_length(btrim(text)) between 1 and 1000),
  hidden boolean not null default false,
  at timestamptz not null default now()
);
create index replies_post_idx on public.replies (post, at);
create index replies_author_idx on public.replies (author);

create table public.likes (
  post bigint not null references public.posts (id) on delete cascade,
  person uuid not null references public.profiles (id) on delete cascade,
  primary key (post, person)
);
create index likes_person_idx on public.likes (person);

-- ---------------------------------------------------------------- rules

create function private.blocked_between(other uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.blocks b
    where (b.person = (select auth.uid()) and b.blocked = other) or (b.person = other and b.blocked = (select auth.uid()))
  );
$$;

create function private.is_suspended(who uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.accounts a where a.person = who and a.suspended);
$$;

-- Athletes write to listed trainers: three messages free, then Premium or coaching.
-- Trainers write to people who asked for them, are coached by them, or wrote first.
create function private.can_message(other uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select (select private.is_active()) and not private.blocked_between(other) and not private.is_suspended(other) and (
    exists (select 1 from public.links l where l.status = 'active' and ((l.trainer = other and l.client = (select auth.uid())) or (l.trainer = (select auth.uid()) and l.client = other)))
    or (private.is_approved_trainer((select auth.uid())) and (
      exists (select 1 from public.links l where l.trainer = (select auth.uid()) and l.client = other and l.status = 'asked')
      or exists (select 1 from public.messages m where m.sender = other and m.recipient = (select auth.uid()))))
    or (private.is_approved_trainer(other) and (
      exists (select 1 from public.accounts a where a.person = (select auth.uid()) and a.premium_until > now())
      or (select count(*) from public.messages m where m.sender = (select auth.uid()) and m.recipient = other) < 3))
  );
$$;

-- You can see someone's profile only when there is a reason to.
create function private.can_see(who uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select who = (select auth.uid())
    or exists (select 1 from public.links l where (l.trainer = (select auth.uid()) and l.client = who) or (l.client = (select auth.uid()) and l.trainer = who))
    or (not private.blocked_between(who) and (
      private.is_approved_trainer(who)
      or exists (select 1 from public.messages m where (m.sender = who and m.recipient = (select auth.uid())) or (m.sender = (select auth.uid()) and m.recipient = who))
      or exists (select 1 from public.posts p where p.author = who and not p.hidden)
      or exists (select 1 from public.replies r where r.author = who and not r.hidden)));
$$;

create policy "see people you have a reason to see" on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select private.is_admin()) or (select private.can_see(id)));

-- Two sends at the same moment must not slip past the three free messages.
create function private.on_message() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(new.sender::text || new.recipient::text, 0));
  if auth.uid() is not null and not private.can_message(new.recipient) then raise exception 'You cannot message this person' using errcode = '42501'; end if;
  return new;
end $$;
create trigger messages_guard before insert on public.messages for each row execute function private.on_message();

-- Clients ask or cancel. Trainers accept, cancel or finish, and add the meeting link.
create function private.on_booking() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null then return new; end if;
  if tg_op = 'INSERT' then
    if new.status <> (case when me = new.trainer then 'booked' else 'asked' end) then raise exception 'A client asks first, the trainer accepts' using errcode = '42501'; end if;
    if new.starts_at < now() then raise exception 'Pick a time in the future'; end if;
    if me = new.client and new.link <> '' then raise exception 'Only the trainer adds the link' using errcode = '42501'; end if;
  else
    if old.status in ('cancelled', 'done') then raise exception 'That session is closed'; end if;
    if me = old.client and (new.status <> 'cancelled' or new.link <> old.link) then raise exception 'Only the trainer can change this' using errcode = '42501'; end if;
  end if;
  return new;
end $$;
create trigger bookings_guard before insert or update on public.bookings for each row execute function private.on_booking();

alter table public.blocks enable row level security;
alter table public.follows enable row level security;
alter table public.messages enable row level security;
alter table public.bookings enable row level security;
alter table public.posts enable row level security;
alter table public.replies enable row level security;
alter table public.likes enable row level security;

grant select, insert, delete on public.blocks, public.follows, public.likes to authenticated;
grant select, insert (sender, recipient, text, photo), update (seen_at) on public.messages to authenticated;
grant select, insert (trainer, client, starts_at, ends_at, kind, status, link), update (status, link) on public.bookings to authenticated;
grant select, insert (author, text, question), delete on public.posts to authenticated;
grant select, insert (post, author, text), delete on public.replies to authenticated;

create policy "only your own blocks" on public.blocks for all to authenticated using (person = (select auth.uid())) with check (person = (select auth.uid()));
create policy "only your own follows" on public.follows for all to authenticated using (person = (select auth.uid())) with check (person = (select auth.uid()));

-- No admin rule here on purpose. Admins see only what was reported or flagged.
create policy "read your own messages" on public.messages for select to authenticated using ((select auth.uid()) in (sender, recipient));
create policy "send as yourself" on public.messages for insert to authenticated with check (sender = (select auth.uid()) and (select private.is_active()));
create policy "mark your own as seen" on public.messages for update to authenticated using (recipient = (select auth.uid())) with check (recipient = (select auth.uid()));

create policy "see your own sessions" on public.bookings for select to authenticated using ((select auth.uid()) in (trainer, client));
create policy "book with your trainer or client" on public.bookings for insert to authenticated with check (
  (select private.is_active()) and (select auth.uid()) in (trainer, client)
  and exists (select 1 from public.links l where l.trainer = bookings.trainer and l.client = bookings.client and l.status = 'active'));
create policy "change your own sessions" on public.bookings for update to authenticated
  using ((select auth.uid()) in (trainer, client) and (select private.is_active())) with check ((select auth.uid()) in (trainer, client));

create policy "read the feed" on public.posts for select to authenticated using (
  author = (select auth.uid()) or (select private.is_admin())
  or (not hidden and not (select private.is_suspended(author)) and not (select private.blocked_between(author))));
create policy "post as yourself" on public.posts for insert to authenticated with check (author = (select auth.uid()) and (select private.is_active()));
create policy "delete your own post" on public.posts for delete to authenticated using (author = (select auth.uid()));

create policy "read replies" on public.replies for select to authenticated using (
  author = (select auth.uid()) or (select private.is_admin())
  or (not hidden and not (select private.is_suspended(author)) and not (select private.blocked_between(author)) and exists (select 1 from public.posts p where p.id = post)));
create policy "reply as yourself" on public.replies for insert to authenticated with check (
  author = (select auth.uid()) and (select private.is_active()) and exists (select 1 from public.posts p where p.id = post and not p.hidden));
create policy "delete your own reply" on public.replies for delete to authenticated using (author = (select auth.uid()));

create policy "see likes on posts you can read" on public.likes for select to authenticated using (exists (select 1 from public.posts p where p.id = post));
create policy "like as yourself" on public.likes for insert to authenticated with check (
  person = (select auth.uid()) and (select private.is_active()) and exists (select 1 from public.posts p where p.id = post));
create policy "unlike" on public.likes for delete to authenticated using (person = (select auth.uid()));

-- Which hours of a trainer are taken, without saying who booked them.
create function public.busy_times(trainer uuid, from_at timestamptz, to_at timestamptz) returns table (starts_at timestamptz, ends_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select b.starts_at, b.ends_at from public.bookings b
  where private.is_active() and b.trainer = busy_times.trainer and b.status in ('asked', 'booked')
    and b.starts_at < least(to_at, from_at + interval '60 days') and b.ends_at > from_at
    and ((select auth.uid()) = busy_times.trainer or exists (select 1 from public.links l where l.trainer = busy_times.trainer and l.client = (select auth.uid()) and l.status = 'active'));
$$;

-- Postgres lets everyone run a new function unless told otherwise, so close them all, then open the few that are needed.
revoke execute on function private.blocked_between(uuid),
  private.is_suspended(uuid),
  private.can_message(uuid),
  private.can_see(uuid),
  private.on_message(),
  private.on_booking(),
  public.busy_times(uuid, timestamptz, timestamptz)
  from public, anon, authenticated;
grant execute on function private.blocked_between(uuid), private.is_suspended(uuid), private.can_message(uuid), private.can_see(uuid) to authenticated;
grant execute on function public.busy_times(uuid, timestamptz, timestamptz) to authenticated;

-- New messages, coaching requests and session changes reach the other phone at once.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.messages, public.bookings, public.links;
  end if;
end $$;

-- Chat photos: a private store. The path is sender/recipient/file, and only those two can open it.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('chat', 'chat', false, 5242880, array['image/jpeg', 'image/png', 'image/webp', 'image/heic']) on conflict (id) do nothing;
create policy "open photos in your own chats" on storage.objects for select to authenticated
  using (bucket_id = 'chat' and (select auth.uid())::text in ((storage.foldername(name))[1], (storage.foldername(name))[2]));
create policy "send photos you may send" on storage.objects for insert to authenticated
  with check (bucket_id = 'chat' and (storage.foldername(name))[1] = (select auth.uid())::text and (storage.foldername(name))[2] ~ '^[0-9a-f-]{36}$'
    and (select private.can_message(((storage.foldername(name))[2])::uuid)));
create policy "delete photos you sent" on storage.objects for delete to authenticated
  using (bucket_id = 'chat' and (storage.foldername(name))[1] = (select auth.uid())::text);
