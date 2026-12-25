# Deltoid database

The tables, access rules and admin actions behind accounts, chat, bookings and the community.

The app talks to the Supabase project **Deltoid** (`ausptzbmtsajeeqrusjy`, Mumbai, free plan). Its address and publishable key are in `app/lib/store/server.dart`. That key is meant to be public: the rules here decide what it can do. Never put the secret or `service_role` key in the app or in this repository.

**Status on 25 December 2026: the first four files in `migrations` are applied.** They were pasted into the SQL editor and match the tested version. The fifth, `20261225100000_payments.sql`, is **not** applied. It is part of [switching payments on](payments.md).

## Check it on your own machine

No account needed. It runs the real migrations on a throwaway Postgres in memory and tries to break the rules.

```bash
cd supabase/test && npm install && npm test
```

`server.mjs` in the same folder is a stand-in for Supabase, so you can use the whole app with several accounts and touch nothing real:

```bash
node supabase/test/server.mjs 8788
```

```bash
cd app && flutter run -d chrome --dart-define=SUPABASE_URL=http://localhost:8788
```

## Change the tables later

Add a new file to `migrations` and never edit an old one. Because the first four were pasted in, the Supabase command line does not know about them yet. Tell it once, after `link` and before the first `push`:

```bash
supabase migration repair --status applied 20261225090000 20261225090100 20261225090200 20261225090300
```

Then, for each change:

```bash
supabase link --project-ref ausptzbmtsajeeqrusjy
```

```bash
supabase db push --dry-run
```

```bash
supabase db push
```

Then read what the security advisor in the dashboard says.

## Make yourself the admin

Sign up in the app first. Then, in the SQL editor:

```sql
update public.profiles set role = 'admin'
where id = (select id from auth.users where email = 'you@example.com');
```

## Before launch

- **Confirm emails.** Authentication, Sign In / Providers, then Confirm email under User Signups at the top. It is on. Keep it on, or people can sign up with an address that is not theirs.
- **Address in emails.** Authentication, URL Configuration, Site URL: `https://deltoid-app.vercel.app`. Links in emails open there, for sign-up and "forgot password".
- **Email service.** Supabase's own email only reaches your team and sends a few an hour. To reach real people with a Gmail made for Deltoid:
  1. In that Gmail account, turn on 2-Step Verification. Then make an app password at `https://myaccount.google.com/apppasswords`. It is 16 letters.
  2. Supabase, Authentication, Emails, SMTP Settings: turn on custom SMTP.
  3. Sender email and Username: the Gmail address. Sender name: Deltoid. Host: `smtp.gmail.com`. Port: `465`. Password: the 16 letters. Save.
  4. In the app, press "Forgot password" with your own email and check that it arrives.
  5. Authentication, Rate Limits: raise emails per hour when more people join. Gmail itself allows about 500 a day.
- **Leaked passwords.** Turn on leaked-password protection in the same place, if your plan has it.
- **Sleeping project.** A free project pauses after about a week without use. Resume it in the dashboard.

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
- Deleting an account removes everything the person recorded or wrote. The app deletes the photos they sent first. Photos sent to them stay with the sender.

## Someone asks by email to delete their account

The website promises this within 30 days, for people who cannot log in.

1. Check that the email came from the address they signed up with.
2. Authentication, Users: find that address and copy the User UID.
3. Storage, `chat`: delete the folder with that UID as its name, if there is one. These are the photos they sent.
4. Authentication, Users: delete the user. Everything else they saved goes with it.
5. Reply that it is done.

What stays is listed on `/delete-account`. If you change what the app saves, shows or deletes, change `app/web/privacy.html` and `app/web/delete-account.html` too.

## Not built yet

- Push notifications for new messages and trainer requests.
- Buying Premium on an iPhone.
