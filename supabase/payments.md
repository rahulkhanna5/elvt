# Switching payments on

Everything is built and tested with a pretend shop. **It is off: nobody can be charged until you do the steps below.** Until then the Premium page offers the free preview.

- **Website:** Razorpay takes cards and UPI, ₹299 a month.
- **Android app:** Google Play takes the payment, as its rules require. The app never mentions paying on the website.
- **iPhone app:** nothing to buy yet.

## Before you start

1. **You need a paid Vercel plan.** The free one is for non-commercial use only.
2. **Razorpay checks your business** (PAN, bank account, website). This can take a few days.
3. **Change the words people read**, using the text at the end of this page.
4. Ask an accountant about GST.

## 1. Prepare the database, once

1. Copy all of [migrations/20261225100000_payments.sql](migrations/20261225100000_payments.sql).
2. Supabase, SQL Editor, New query. Paste it and press Run.
3. Supabase, Edge Functions, **Deploy a new function**, **Via Editor**. Name it `pay`.
4. Make two files there, `index.ts` and `pay.ts`, and paste in the two from [functions/pay](functions/pay). Press Deploy.
5. Open the function's settings and turn **Verify JWT** off. It checks who is asking by itself, and Razorpay and Google need to reach it.

Nothing changes for anyone yet. It says "off" until it has keys.

## 2. Website, with Razorpay

Start in Razorpay's **Test mode**. No real money moves there.

1. Razorpay, Subscriptions, Plans: make a plan. Monthly, ₹299. Copy its ID (`plan_…`).
2. Razorpay, Account & Settings, API keys: make a key. Copy the ID and the secret.
3. Razorpay, Webhooks: add `https://ausptzbmtsajeeqrusjy.supabase.co/functions/v1/pay/razorpay`. Make up a long secret. Tick every event that starts with `subscription.`
4. Supabase, Edge Functions, Secrets: add these four. Never put them in the app, in this project or in a chat.

| Name | Value |
|---|---|
| `RAZORPAY_KEY_ID` | The key's ID |
| `RAZORPAY_KEY_SECRET` | The key's secret |
| `RAZORPAY_PLAN_ID` | The plan's ID |
| `RAZORPAY_HOOK_SECRET` | The secret you made up in step 3 |

5. Open the Premium page on the website and pay with one of Razorpay's test cards. Check that Premium turns on, that **Stop renewing** works, and that it still ends on the right day.
6. Do steps 1 to 4 again in Live mode, and replace the four secrets.

## 3. Android app, with Google Play

1. Play Console: finish the payments profile.
2. Monetize with Play, Subscriptions: make one with the ID `premium`, and a monthly plan that renews by itself, ₹299. Activate it.
3. Google Cloud: make a service account and a JSON key for it, and switch on the Google Play Android Developer API.
4. Play Console, Users and permissions: invite that service account. Allow **View financial data** and **Manage orders and subscriptions**.
5. Supabase, Edge Functions, Secrets: add `GOOGLE_SERVICE_ACCOUNT` with the whole JSON file as its value.
6. Google Cloud, Pub/Sub: make a topic, and a push subscription to `https://ausptzbmtsajeeqrusjy.supabase.co/functions/v1/pay/google`. Give `google-play-developer-notifications@system.gserviceaccount.com` the Pub/Sub Publisher role on the topic. In Play Console, Monetization setup, enter the topic's name.
7. Play Console, Settings, License testing: add your own Gmail. Then buy Premium in the test version of the app. Test buyers are not charged.

## To switch it off again

Delete the secrets. New payments stop at once. **People who already pay keep being charged**, so first cancel their subscriptions in Razorpay and Play Console.

## How it stays honest

- The app never decides who has Premium. The `pay` function asks Razorpay or Google and writes the answer to `accounts.premium_until`.
- Messages from Razorpay count only when signed. Messages from either one only make us look again.
- One purchase belongs to one account.
- Deleting an account stops its payments first. If that fails, the account is not deleted and the person is told why.
- Someone asks by email to delete their account: cancel their subscription in Razorpay or Play Console before you delete the user.

## Words to change on the day

**`app/web/terms.html`, Premium:**

```html
<li>Premium costs ₹299 a month, or the price Google Play shows you. It renews every month until you stop it.</li>
<li>Stop any time on the Premium page or in your Google Play account. You keep Premium until the month you paid for ends.</li>
<li>If you were charged by mistake or Premium did not work, write to us within 7 days and we will refund that month. Google Play payments also follow Google’s refund rules.</li>
<li>If the price changes, we will tell you at least 30 days before. You can stop before it starts.</li>
<li>Paying a trainer is separate. That is between you and them.</li>
```

**`app/web/privacy.html`,** in place of “We do not take payments yet…”:

```html
<p>If you buy Premium, Razorpay (website) or Google Play (Android app) takes the payment. They get your card or UPI details. We do not. We save which one you used, the payment’s number, and when it renews or ends.</p>
```

Also add Razorpay to “Companies that help us”.

**`app/web/delete-account.html`:** replace “there is no subscription to cancel” with “deleting your account also stops Premium payments”.

**Google’s forms:** see the lines about payments in [store/answers.md](../store/answers.md).
