# Answers for Google's forms

These match what the app does on 25 December 2026. Play Console, **Policy and programs, App content**, unless it says otherwise. You send them in your own name, so read each one first. If the app changes, change these too.

## Quick ones

| Form | Answer |
|---|---|
| Privacy policy | `https://deltoid-app.vercel.app/privacy` |
| Ads | No, the app has no ads |
| Target age | 18 and over only |
| News app | No |
| Government app | No |
| Financial features | None |
| Contains health features | Yes. See Health apps below |

## App access

Choose **All or some functionality is restricted**. Google's testers need a way in:

1. Make an account in Deltoid just for them, with an email you own.
2. Give Google that email and password in this form.
3. Add this note:

```
Learn works without an account. Two sample accounts on the login page, Aarav (athlete) and Meera (trainer), show every athlete and trainer page with made-up data. The login above is a normal athlete account.
```

## Data safety

**First questions**

| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | Yes |
| Is all of it encrypted in transit? | Yes |
| How do people make accounts? | Username and password |
| Delete account link | `https://deltoid-app.vercel.app/delete-account` |
| Can people ask for some data to be deleted without deleting the account? | Yes, on the same page |

**What is collected.** Choose Collected for each, and never Shared. Nothing is processed "ephemerally".

| Type | What it is in Deltoid | Must they give it? | Why |
|---|---|---|---|
| Name | Their name | Required | App functionality, account management |
| Email address | To log in | Required | App functionality, account management |
| User IDs | Their account number | Required | App functionality, account management |
| Other personal info | Age, sex, and a city if they add one | Optional | App functionality, personalization |
| Health info | Sleep, pulse, soreness, health conditions | Optional | App functionality, personalization |
| Fitness info | Workouts, runs, steps, weight, food | Optional | App functionality, personalization |
| Other in-app messages | Chat | Optional | App functionality; fraud prevention, security and compliance |
| Photos | Only ones they send in chat | Optional | App functionality |
| Other user-generated content | Posts, replies, bios | Optional | App functionality; fraud prevention, security and compliance |
| Other actions | Likes, follows, saved pages, points | Optional | App functionality |

**Why "not shared".** Google does not count companies that work for you (Supabase), or things a person chooses to send to someone (a trainer, a chat).

**Leave these out.** Location, contacts, files, crash logs, device IDs, advertising. Camera pictures never leave the phone, so they are not collected.

**When payments are switched on,** add **Purchase history**: Collected, Optional, App functionality.

## Health apps

| Question | Answer |
|---|---|
| Health and fitness | Activity and Fitness, Nutrition and Weight Management, Sleep Management |
| Medical | None |
| Human subjects research | None |

## Health Connect

Google asks why each kind of data is needed. All are read only.

| Data | Reason to give |
|---|---|
| Sleep | Fills in hours slept on the daily check-in, which decides how hard today's training should be |
| Steps | Fills in yesterday's steps on the daily check-in |
| Resting heart rate | Fills in resting pulse on the daily check-in, which decides how hard today's training should be |
| Exercise | Offers recent runs and walks so the person can log one without typing |
| Distance | The distance of those runs and walks, used for pace, race times and personal bests |

If it asks how data is used: only to show it to the person and save what they choose to their own log. Not for ads, never sold. A trainer sees saved logs only while the person has chosen to be coached by them.

## Alarms and full screen

- **Full screen intent.** Say **Yes, it is used**. For the reason choose alarm clock, if it is offered. If Google asks whether to switch it on by itself, say **No**: the alarm is one part of Deltoid, and the app asks the person.
- **Exact alarms.** Deltoid uses `SCHEDULE_EXACT_ALARM`, which the person allows. It does not use `USE_EXACT_ALARM`, which only alarm and calendar apps may have.

```
Deltoid has a wake-up alarm the person sets for an exact time. It must ring on time when the app is closed, and it opens on the lock screen so the person can do the squats or push-ups that stop it.
```

## Content rating

Category: **All other app types**. Then:

| Question | Answer |
|---|---|
| Violence, fear, sex, bad language, drugs, gambling | No |
| Can people talk to each other or share content? | Yes |
| Can they block people and report content? | Yes, both |
| Is chat moderated? | Yes: an automatic check and reports to an admin |
| Does it share where someone is? | No |
| Can they buy digital things? | No for now. Yes once payments are switched on |

## Posts and chat

Google asks apps with posts and chat for rules people accept, a way to report and block, and someone who acts on reports. Deltoid has all of these. **You are that someone**: open the admin portal every day once real people join.
