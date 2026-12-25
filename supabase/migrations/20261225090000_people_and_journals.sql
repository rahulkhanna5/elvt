-- Deltoid, part 1 of 3: who people are, and what they record.
-- Private helpers live in a schema the web API does not expose.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

-- Nothing is open by default. Every grant below is deliberate.
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke execute on functions from public, anon, authenticated;
alter default privileges in schema private revoke execute on functions from public;

-- ---------------------------------------------------------------- people

-- Only what others may see. An account holder's id equals their auth id.
-- A trainer can also add an in-person client who has no account: user_id is empty and managed_by is the trainer.
create table public.profiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid unique references auth.users (id) on delete cascade,
  managed_by uuid references public.profiles (id) on delete cascade,
  name text not null check (char_length(btrim(name)) between 1 and 80),
  role text not null default 'athlete' check (role in ('athlete', 'trainer', 'admin')),
  path text not null default 'learn' check (path in ('learn', 'coach', 'trainer')),
  city text not null default '' check (char_length(city) <= 80),
  bio text not null default '' check (char_length(bio) <= 600),
  sport text not null default 'General gym training' check (char_length(sport) <= 80),
  level text not null default 'Beginner' check (level in ('Beginner', 'Intermediate', 'Professional')),
  joined_at timestamptz not null default now(),
  constraint profiles_one_owner check (num_nonnulls(user_id, managed_by) = 1),
  constraint profiles_account_id check (user_id is null or user_id = id),
  constraint profiles_managed_are_athletes check (managed_by is null or role = 'athlete'),
  constraint profiles_trainer_path check (path <> 'trainer' or role <> 'athlete')
);
create index profiles_managed_by_idx on public.profiles (managed_by) where managed_by is not null;
create index profiles_role_idx on public.profiles (role);

-- Account standing. The owner can read it, only the server changes it.
create table public.accounts (
  person uuid primary key references public.profiles (id) on delete cascade,
  adult_confirmed boolean not null default false,
  suspended boolean not null default false,
  premium_until timestamptz,
  warning text not null default '',
  seen_at timestamptz not null default now()
);

-- Body and health details. Only the person and their active trainer can read these. Admins cannot.
create table public.person_details (
  person uuid primary key references public.profiles (id) on delete cascade,
  ready boolean not null default false,
  sex text not null default '' check (sex in ('', 'Male', 'Female')),
  age smallint check (age between 18 and 100),
  cm numeric(5, 1) check (cm between 100 and 250),
  kg numeric(5, 1) check (kg between 25 and 350),
  goal text not null default 'Get fitter' check (char_length(goal) <= 80),
  diet text not null default 'Vegetarian' check (char_length(diet) <= 40),
  region text not null default 'North' check (char_length(region) <= 40),
  food_mode text not null default 'None' check (char_length(food_mode) <= 40),
  gear text not null default 'Full gym' check (char_length(gear) <= 40),
  focus text not null default '' check (char_length(focus) <= 40),
  budget smallint not null default 2 check (budget between 1 and 3),
  days_a_week smallint not null default 3 check (days_a_week between 1 and 7),
  minutes smallint not null default 60 check (minutes between 10 and 240),
  conditions text[] not null default '{}' check (cardinality(conditions) <= 20)
);

create table public.trainers (
  person uuid primary key references public.profiles (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'approved', 'declined')),
  skills text[] not null default '{}' check (cardinality(skills) <= 12),
  proof text not null default '' check (char_length(proof) <= 200),
  price_month integer not null default 0 check (price_month between 0 and 500000),
  years smallint not null default 0 check (years between 0 and 70),
  takes_online boolean not null default true,
  takes_offline boolean not null default false,
  applied_at timestamptz not null default now()
);
create index trainers_status_idx on public.trainers (status);

-- Trainer and client. A client has one active trainer at a time.
create table public.links (
  id bigint generated always as identity primary key,
  trainer uuid not null references public.profiles (id) on delete cascade,
  client uuid not null references public.profiles (id) on delete cascade,
  kind text not null check (kind in ('online', 'offline')),
  status text not null default 'asked' check (status in ('asked', 'active', 'ended')),
  note text not null default '' check (char_length(note) <= 400),
  since timestamptz not null default now(),
  check (trainer <> client)
);
create unique index links_open_pair_idx on public.links (trainer, client) where status <> 'ended';
create unique index links_one_active_trainer_idx on public.links (client) where status = 'active';
create index links_trainer_idx on public.links (trainer, status);
create index links_client_idx on public.links (client, status);

-- The trainer's own notes. The client cannot read them.
create table public.client_notes (
  trainer uuid not null references public.profiles (id) on delete cascade,
  client uuid not null references public.profiles (id) on delete cascade,
  text text not null default '' check (char_length(text) <= 4000),
  primary key (trainer, client)
);
create index client_notes_client_idx on public.client_notes (client);

-- ---------------------------------------------------------------- helpers used by the access rules

create function private.is_active() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.accounts a where a.person = (select auth.uid()) and a.adult_confirmed and not a.suspended);
$$;

create function private.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select (select private.is_active()) and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'admin');
$$;

create function private.is_approved_trainer(who uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.trainers t join public.accounts a on a.person = t.person
    where t.person = who and t.status = 'approved' and not a.suspended
  );
$$;

-- Everyone the signed-in trainer coaches right now. The access rules read it once for each query.
create function private.clients() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select l.client from public.links l where l.trainer = (select auth.uid()) and l.status = 'active' and (select private.is_active());
$$;

-- How many people a trainer coaches, shown on their page without saying who.
create function private.coaching_count(who uuid) returns bigint
language sql stable security definer set search_path = '' as $$
  select count(*) from public.links l where l.trainer = who and l.status = 'active';
$$;

-- True while the signed-in trainer actively coaches this person.
create function private.coaches(who uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select (select private.is_active()) and exists (
    select 1 from public.links l where l.trainer = (select auth.uid()) and l.client = who and l.status = 'active'
  );
$$;

-- ---------------------------------------------------------------- what people record

create table public.plans (
  person uuid primary key references public.profiles (id) on delete cascade,
  days jsonb not null default '[]' check (jsonb_typeof(days) = 'array' and pg_column_size(days) < 65536),
  set_by uuid references public.profiles (id) on delete set null, -- filled in by the server
  coach_note text not null default '' check (char_length(coach_note) <= 1000),
  lean numeric(4, 3) not null default 0 check (lean between -0.1 and 0.1), -- nudge on daily calories
  menu jsonb not null default '{}' check (jsonb_typeof(menu) = 'object' and pg_column_size(menu) < 32768), -- today's meals, as shown to the person
  updated_at timestamptz not null default now()
);
create index plans_set_by_idx on public.plans (set_by);

-- The phone makes these ids, so an entry sent twice on a bad connection is still saved once.
create table public.workouts (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references public.profiles (id) on delete cascade,
  at timestamptz not null default now(),
  title text not null check (char_length(title) <= 80),
  sets jsonb not null check (jsonb_typeof(sets) = 'array' and pg_column_size(sets) < 65536),
  felt text not null default '' check (char_length(felt) <= 40)
);
create index workouts_person_at_idx on public.workouts (person, at desc);

create table public.runs (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references public.profiles (id) on delete cascade,
  at timestamptz not null default now(),
  km numeric(6, 2) not null check (km > 0 and km <= 500),
  seconds integer not null check (seconds > 0 and seconds <= 604800),
  kind text not null check (char_length(kind) <= 40)
);
create index runs_person_at_idx on public.runs (person, at desc);

create table public.food_log (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references public.profiles (id) on delete cascade,
  at timestamptz not null default now(),
  food text not null check (char_length(food) <= 60),
  portions numeric(5, 2) not null check (portions > 0 and portions <= 50),
  slot text not null check (char_length(slot) <= 40),
  felt text not null default '' check (char_length(felt) <= 40)
);
create index food_log_person_at_idx on public.food_log (person, at desc);

create table public.check_ins (
  person uuid not null references public.profiles (id) on delete cascade,
  day date not null,
  at timestamptz not null default now(),
  sleep numeric(3, 1) not null check (sleep between 0 and 24),
  sore smallint not null check (sore between 1 and 5),
  energy smallint not null check (energy between 1 and 5),
  steps integer not null default 0 check (steps between 0 and 200000),
  pulse smallint not null default 0 check (pulse between 0 and 250),
  primary key (person, day)
);

-- One weight a day. The latest one is also the weight used for calories.
create table public.weights (
  person uuid not null references public.profiles (id) on delete cascade,
  day date not null,
  at timestamptz not null default now(),
  kg numeric(5, 1) not null check (kg between 25 and 350),
  primary key (person, day)
);

create function private.on_weight() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.weights w where w.person = new.person and w.day > new.day) then
    update public.person_details set kg = new.kg where person = new.person and kg is distinct from new.kg;
  end if;
  return null;
end $$;
create trigger weights_latest after insert or update on public.weights for each row execute function private.on_weight();

-- Remembers who last changed the training days, so nobody can sign a plan as someone else.
create function private.on_plan() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.days is distinct from old.days and auth.uid() is not null then new.set_by := auth.uid(); end if;
  if auth.uid() is not null and auth.uid() <> new.person then new.menu := old.menu; end if; -- today's meals are the person's own
  new.updated_at := now();
  return new;
end $$;
create trigger plans_signed before update on public.plans for each row execute function private.on_plan();

create table public.bests (
  id uuid primary key default gen_random_uuid(),
  person uuid not null references public.profiles (id) on delete cascade,
  name text not null check (char_length(name) <= 80),
  value numeric not null check (value > 0),
  unit text not null check (char_length(unit) <= 12),
  lower_is_better boolean not null default false,
  at timestamptz not null default now()
);
create index bests_person_idx on public.bests (person, name);

create table public.goals (
  person uuid primary key references public.profiles (id) on delete cascade,
  event text not null check (char_length(event) <= 60),
  target text not null default '' check (char_length(target) <= 120),
  starts_on date not null,
  event_on date not null check (event_on >= starts_on),
  done text[] not null default '{}' check (cardinality(done) <= 500)
);

-- Settings nobody else needs: alarm, water, saved pages, tastes, today's menu, feed limit, points.
create table public.settings (
  person uuid primary key references public.profiles (id) on delete cascade,
  data jsonb not null default '{}' check (jsonb_typeof(data) = 'object' and pg_column_size(data) < 262144)
);

-- ---------------------------------------------------------------- signing up

-- Runs when an account is made. The role comes from the sign-up form, and can never be admin.
create function private.on_sign_up() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  wanted text := coalesce(new.raw_user_meta_data ->> 'path', 'learn');
begin
  if wanted not in ('learn', 'coach', 'trainer') then wanted := 'learn'; end if;
  insert into public.profiles (id, user_id, name, role, path)
  values (new.id, new.id, coalesce(nullif(left(btrim(new.raw_user_meta_data ->> 'name'), 80), ''), 'New member'), case when wanted = 'trainer' then 'trainer' else 'athlete' end, wanted);
  insert into public.accounts (person, adult_confirmed) values (new.id, coalesce(new.raw_user_meta_data ->> 'adult', '') = 'true');
  insert into public.person_details (person) values (new.id);
  insert into public.plans (person) values (new.id);
  insert into public.settings (person) values (new.id);
  if wanted = 'trainer' then insert into public.trainers (person) values (new.id); end if;
  return new;
end $$;
create trigger deltoid_sign_up after insert on auth.users for each row execute function private.on_sign_up();

-- An admin checked one certificate. A different one has to be checked again, and so does a declined page once it is edited.
create function private.on_proof_change() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.status = old.status and (new.proof is distinct from old.proof or (old.status = 'declined' and new is distinct from old)) then
    new.status := 'pending';
    new.applied_at := now();
  end if;
  return new;
end $$;
create trigger trainers_proof before update on public.trainers for each row execute function private.on_proof_change();

create function public.confirm_adult() returns void
language sql security definer set search_path = '' as $$
  update public.accounts set adult_confirmed = true where person = (select auth.uid());
$$;

create function public.touch_seen() returns void
language sql security definer set search_path = '' as $$
  update public.accounts set seen_at = now() where person = (select auth.uid());
$$;

-- Deletes the account and, through the cascades, everything the person recorded or wrote.
create function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Not signed in'; end if;
  delete from auth.users where id = auth.uid();
end $$;

-- ---------------------------------------------------------------- coaching

create function public.ask_trainer(trainer uuid, kind text, note text default '') returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_active() then raise exception 'Your account cannot do this'; end if;
  if not private.is_approved_trainer(ask_trainer.trainer) then raise exception 'That trainer is not listed'; end if;
  insert into public.links (trainer, client, kind, note) values (ask_trainer.trainer, auth.uid(), ask_trainer.kind, ask_trainer.note)
  on conflict do nothing;
end $$;

-- The trainer says yes or no. Yes ends any earlier coaching, so a client has one trainer.
create function public.answer_client(link bigint, accept boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  who uuid;
begin
  if not private.is_approved_trainer(auth.uid()) then raise exception 'Your trainer account is not approved'; end if;
  select l.client into who from public.links l where l.id = link and l.trainer = auth.uid() and l.status = 'asked' for update;
  if who is null then raise exception 'That request is no longer open'; end if;
  if accept then update public.links set status = 'ended' where client = who and status = 'active'; end if;
  update public.links set status = case when accept then 'active' else 'ended' end where id = link;
end $$;

-- Either side can end it at any moment.
create function public.end_coaching(link bigint) returns void
language sql security definer set search_path = '' as $$
  update public.links set status = 'ended' where id = link and status <> 'ended' and (select auth.uid()) in (trainer, client);
$$;

-- An in-person client who has no account of their own.
create function public.add_offline_client(name text, goal text default 'Get fitter') returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  made uuid;
begin
  if not private.is_active() or not private.is_approved_trainer(auth.uid()) then raise exception 'Your trainer account is not approved'; end if;
  if (select count(*) from public.profiles p where p.managed_by = auth.uid()) >= 200 then raise exception 'You have reached 200 added clients'; end if;
  insert into public.profiles (managed_by, name, path) values (auth.uid(), add_offline_client.name, 'coach') returning id into made;
  insert into public.person_details (person, goal, ready) values (made, add_offline_client.goal, true);
  insert into public.plans (person, set_by) values (made, auth.uid());
  insert into public.links (trainer, client, kind, status) values (auth.uid(), made, 'offline', 'active');
  return made;
end $$;

create function public.remove_offline_client(who uuid) returns void
language sql security definer set search_path = '' as $$
  delete from public.profiles where id = who and managed_by = (select auth.uid());
$$;

-- ---------------------------------------------------------------- who may do what

alter table public.profiles enable row level security;
alter table public.accounts enable row level security;
alter table public.person_details enable row level security;
alter table public.trainers enable row level security;
alter table public.links enable row level security;
alter table public.client_notes enable row level security;
alter table public.settings enable row level security;

-- Column grants stop anyone giving themselves a role, Premium or an approval.
grant select on public.profiles, public.trainers, public.links, public.accounts to authenticated;
grant update (name, path, city, bio, sport, level) on public.profiles to authenticated;
grant select, update on public.person_details to authenticated;
grant update (skills, proof, price_month, years, takes_online, takes_offline) on public.trainers to authenticated;
grant select, insert, update, delete on public.client_notes to authenticated;
grant select, update on public.settings to authenticated;

create policy "read your own standing, admins read all" on public.accounts for select to authenticated
  using (person = (select auth.uid()) or (select private.is_admin()));

create policy "read your own or your client's details" on public.person_details for select to authenticated
  using (person = (select auth.uid()) or person in (select private.clients()));
create policy "change your own details" on public.person_details for update to authenticated
  using (person = (select auth.uid())) with check (person = (select auth.uid()));

create policy "change your own profile" on public.profiles for update to authenticated
  using (id = (select auth.uid()) and (select private.is_active())) with check (id = (select auth.uid()));

create policy "see listed trainers" on public.trainers for select to authenticated
  using (person = (select auth.uid()) or (status = 'approved' and (select private.is_approved_trainer(person))) or (select private.is_admin()));
create policy "change your own trainer page" on public.trainers for update to authenticated
  using (person = (select auth.uid()) and (select private.is_active())) with check (person = (select auth.uid()));

create policy "see your own coaching" on public.links for select to authenticated
  using ((select auth.uid()) in (trainer, client) or (select private.is_admin()));

create policy "only your own notes, about your clients" on public.client_notes for all to authenticated
  using (trainer = (select auth.uid())) with check (trainer = (select auth.uid()) and (select private.coaches(client)));

create policy "only your own settings" on public.settings for select to authenticated using (person = (select auth.uid()));
create policy "change only your own settings" on public.settings for update to authenticated
  using (person = (select auth.uid())) with check (person = (select auth.uid()));

-- Records: the person has full control. Their active trainer can read them, and add a session done together.
do $$
declare
  t text;
begin
  foreach t in array array['workouts', 'runs', 'food_log', 'check_ins', 'weights', 'bests', 'goals'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    execute format('create policy "read your own or your client''s" on public.%I for select to authenticated using (person = (select auth.uid()) or person in (select private.clients()))', t);
    execute format('create policy "add your own" on public.%I for insert to authenticated with check (person = (select auth.uid()) and (select private.is_active()))', t);
    execute format('create policy "change your own" on public.%I for update to authenticated using (person = (select auth.uid())) with check (person = (select auth.uid()))', t);
    execute format('create policy "delete your own" on public.%I for delete to authenticated using (person = (select auth.uid()))', t);
  end loop;
end $$;
create policy "trainer corrects a weight" on public.weights for update to authenticated
  using ((select private.coaches(person))) with check ((select private.coaches(person)));

-- Everyone has one plan row from the start, so it is only ever changed.
alter table public.plans enable row level security;
grant select, update (days, coach_note, lean, menu) on public.plans to authenticated;
create policy "read your own or your client's plan" on public.plans for select to authenticated
  using (person = (select auth.uid()) or person in (select private.clients()));
create policy "change your own plan" on public.plans for update to authenticated
  using (person = (select auth.uid())) with check (person = (select auth.uid()));
create policy "trainer changes a client's plan" on public.plans for update to authenticated
  using ((select private.coaches(person))) with check ((select private.coaches(person)));
create policy "trainer logs a session" on public.workouts for insert to authenticated with check ((select private.coaches(person)));
create policy "trainer logs a weight" on public.weights for insert to authenticated with check ((select private.coaches(person)));

-- Postgres lets everyone run a new function unless told otherwise, so close them all, then open the few that are needed.
revoke execute on function private.is_active(),
  private.is_admin(),
  private.is_approved_trainer(uuid),
  private.coaches(uuid),
  private.clients(),
  private.coaching_count(uuid),
  private.on_sign_up(),
  private.on_proof_change(),
  private.on_weight(),
  private.on_plan(),
  public.confirm_adult(),
  public.touch_seen(),
  public.delete_my_account(),
  public.ask_trainer(uuid, text, text),
  public.answer_client(bigint, boolean),
  public.end_coaching(bigint),
  public.add_offline_client(text, text),
  public.remove_offline_client(uuid)
  from public, anon, authenticated;
grant execute on function private.is_active(), private.is_admin(), private.is_approved_trainer(uuid), private.coaches(uuid), private.clients(), private.coaching_count(uuid) to authenticated;
grant execute on function public.confirm_adult(), public.touch_seen(), public.delete_my_account(), public.ask_trainer(uuid, text, text), public.answer_client(bigint, boolean), public.end_coaching(bigint), public.add_offline_client(text, text), public.remove_offline_client(uuid) to authenticated;
