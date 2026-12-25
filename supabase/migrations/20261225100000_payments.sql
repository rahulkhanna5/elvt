-- Paid Premium. Rows come only from the `pay` server function, after it has asked Razorpay or Google what was really paid.
-- Nothing in the app needs this until payments are switched on. See "Payments" in supabase/README.md.

create table public.subscriptions (
  id text primary key check (char_length(id) between 1 and 1000), -- Razorpay's subscription id, or Google's purchase token
  person uuid not null references public.profiles (id) on delete cascade,
  via text not null check (via in ('razorpay', 'google')),
  state text not null default '',
  ends timestamptz,
  renews boolean not null default false,
  made_at timestamptz not null default now()
);
create index subscriptions_person_idx on public.subscriptions (person);
alter table public.subscriptions enable row level security; -- and no policy: people learn about their own through the function
revoke all on table public.subscriptions from public, anon, authenticated;
grant select on table public.subscriptions to service_role;

-- Records one subscription as it is now, then works out until when this person has Premium.
create function public.set_paid(p_id text, p_person uuid, p_via text, p_state text, p_ends timestamptz, p_renews boolean) returns timestamptz
language plpgsql security definer set search_path = '' as $$
declare until timestamptz;
begin
  perform 1 from public.accounts a where a.person = p_person for update; -- one at a time for each person
  if not found then raise exception 'No such account'; end if;
  insert into public.subscriptions as s (id, person, via, state, ends, renews) values (p_id, p_person, p_via, p_state, p_ends, p_renews)
  on conflict (id) do update set state = excluded.state, ends = excluded.ends,
    -- Razorpay does not say that a stop is planned, so once stopped it stays stopped. Google lets people change their mind.
    renews = excluded.renews and (s.renews or s.via = 'google')
    where s.person = excluded.person and s.via = excluded.via;
  if not found then raise exception 'This payment belongs to another account'; end if;
  select max(s.ends) into until from public.subscriptions s where s.person = p_person;
  update public.accounts a set premium_until = until where a.person = p_person;
  return until;
end $$;
revoke execute on function public.set_paid(text, uuid, text, text, timestamptz, boolean) from public, anon, authenticated;
grant execute on function public.set_paid(text, uuid, text, text, timestamptz, boolean) to service_role;

-- Nobody is left paying for an account that is gone. The app stops the payments first, and this makes sure it worked.
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Not signed in'; end if;
  if exists (select 1 from public.subscriptions s where s.person = auth.uid() and s.renews and s.state not in ('created', 'SUBSCRIPTION_STATE_PENDING')) then
    raise exception 'Your Premium payments are still running. Stop them on the Premium page first, then delete your account';
  end if;
  delete from auth.users where id = auth.uid();
end $$;
