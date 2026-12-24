# Deltoid database

The tables, access rules and admin actions for accounts, chat, bookings and the community, ready for Supabase.
**Nothing here has been applied to any Supabase project yet.** The app runs on sample data kept on the device.

## Check it on your own machine

No account needed. It runs the real migrations on a throwaway Postgres in memory and tries to break the rules.

```bash
cd supabase/test && npm install && npm test
```

## Turn it on

1. Make a new Supabase project for Deltoid. Do not reuse another app's project.
2. Link it, look at what will run, then apply it:

```bash
supabase link --project-ref YOUR_PROJECT_REF
```

```bash
supabase db push --dry-run
```

```bash
supabase db push
```

3. In Authentication, switch on email confirmation and leaked-password protection.
4. Sign up in the app, then make yourself the first admin in the SQL editor:

```sql
update public.profiles set role = 'admin'
where id = (select id from auth.users where email = 'you@example.com');
```

5. Run the security advisor in the Supabase dashboard and read what it says.
6. Connect the app: `app/lib/store/store.dart` is the one place that reads and saves. Each action there matches a table or function here.

## Sign-up fields

Send these as user data when someone signs up. The role is worked out on the server and can never be admin.

| Field | Value |
|---|---|
| `name` | Their name |
| `path` | `learn`, `coach` or `trainer` |
| `adult` | `true` once they confirm they are 18 or over |

## Who can see what

| | The person | Their active trainer | Other people | Admin |
|---|---|---|---|---|
| Name, city, bio, sport | Yes | Yes | Only with a reason, such as a post or a listed trainer | Yes |
| Age, weight, health conditions | Yes | Yes | No | No |
| Workouts, runs, food, sleep | Yes | Yes | No | No |
| The trainer's private notes | No | Yes | No | No |
| Chat | Yes | Their own chat only | No | Only a message that was reported or flagged |
| Reports and the admin log | No | No | No | Yes |

- Role, Premium, approval and suspension can only be changed by the server or an admin action.
- Every admin action is written to `admin_log`.
- When coaching ends, the trainer loses access at once.
- Deleting an account removes everything the person recorded or wrote. Photos in the `chat` store need a clean-up job, because deleting a row does not delete the file.

## Not built yet

- Payments. `accounts.premium_until` is where a payment webhook would write.
- Push notifications and phone alarms when the app is closed.
- The app does not call these tables yet.
