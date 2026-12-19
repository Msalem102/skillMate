# Using a hosted PostgreSQL database with Supabase

The default project runs against local, fictional accounts. No Supabase instance or email provider is provisioned by this repository. Use a separate development project for a hosted trial.

For upgrades, backup recovery, posting limits, reports, suspensions and account closure, follow [pilot operations](pilot-operations.md).

## 1. Install the application schema

From the Flutter project root, generate the SQL file.

```sh
mkdir -p build
./server/tool/cloud.sh > build/hosted.sql
```

Apply the generated file in a fresh Supabase project's SQL editor as the project database owner. Its transaction installs the private `sm` schema and the authenticated `public.skillmate(action, payload)` entry point. The script deliberately excludes `00_demo_identity.sql` and `90_demo.sql`. Those two scripts are for the local runner only. Never apply the whole SQL directory to Supabase. The application expects Supabase's own auth.users and auth.uid().

Keep `sm` out of the Data API's exposed schemas. The public function obtains the caller ID from the session and checks for a confirmed, nonempty email address on every call. Raw tables have row security enabled without client access policies. The function runs with owner rights, so its checks are essential. No privileged key belongs in a build. See [Supabase database function permissions](https://supabase.com/docs/guides/database/functions) and [API access controls](https://supabase.com/docs/guides/api/securing-your-api).

## 2. Configure Google and email signup

Personal addresses, including Gmail, are supported. Remove any university-only signup hook from the development project. University verification is a separate future feature. The API now depends on new tables, columns and private functions. For an existing development database, back it up and test the complete generated installer from section 1 on a copy before updating it. Use the matching Flutter build.

1. Enable new signups and the email provider in Supabase Auth. **Keep Confirm email enabled** and set the password minimum to eight characters or higher. Disabling confirmation would allow immediate access without an email code. See [Supabase signup](https://supabase.com/docs/reference/dart/auth-signup).
2. In [Email Templates](https://supabase.com/docs/guides/auth/auth-email-templates), edit **Confirm signup**. Use a message such as `<p>Your SkillMate confirmation code is <strong>{{ .Token }}</strong>.</p>`. Configure [custom SMTP](https://supabase.com/docs/guides/auth/auth-smtp) for delivery outside the project team. SMTP is the service that sends the email.
3. Follow [Supabase's Google setup](https://supabase.com/docs/guides/auth/social-sign-in/auth-google). Create a Google OAuth web client, register the Supabase callback URL shown in the Google provider settings as an authorized redirect URI, and enter the client ID and secret only in the provider settings. For a Google project in testing mode, add the intended test accounts.
4. In Supabase Auth URL Configuration, set the web Site URL and allow the exact return URLs for each build. The web app returns to its hosting directory with a trailing slash. Android and iOS return to `app.skillmate.skillmate://login-callback/`. These are the destinations after Supabase receives Google's callback. See [redirect URLs](https://supabase.com/docs/guides/auth/redirect-urls).

For a web trial, use a stable local port distinct from the fictional demo, for example `flutter run -d chrome --web-hostname=127.0.0.1 --web-port=8790` with both flags below. Allow `http://127.0.0.1:8790/` for that trial.

Each service needs a different address for the same Google login.

| Setting | Value for the local web trial |
|---|---|
| Google web client → Authorized JavaScript origins | `http://127.0.0.1:8790` |
| Google web client → Authorized redirect URIs | `https://<project-ref>.supabase.co/auth/v1/callback` copied from the Supabase Google provider panel |
| Supabase → URL Configuration → Site URL and Redirect URLs | `http://127.0.0.1:8790/` |
| Supabase → URL Configuration → Additional mobile redirect | `app.skillmate.skillmate://login-callback/` |

Keep Google’s nonce check enabled and require an email. Cancel once from the Google consent screen. The app should show the sign-in options again. Then use a verified test account that already has a SkillMate profile. Check the profile and wallet before and after the first Google login and a repeat login.

For email delivery, test a consenting second mailbox outside the sending account. [Resend’s testing domain](https://resend.com/docs/knowledge-base/403-error-resend-dev-domain) can deliver to the owner alone. A working owner test cannot confirm delivery to classmates. Keep SMTP credentials in Supabase and check the provider’s delivery status separately from the app’s code screen.

Verify a new Google account opens **Create your profile**. With a separate test mailbox, create a SkillMate password, try an incorrect code, resend and verify the latest code. Save each profile and sign out. Returning users should reach Home. Check a cancelled Google login, a page reload and a mobile return link. Do not enter your Google password into the SkillMate password field.

## 3. Build against the hosted project

Use the project URL and publishable key from the dashboard. Pass them to each build. Never substitute the secret or service role key.

```sh
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

The same flags apply to `flutter build apk`, `flutter build ios` or `flutter build web`. For a physical device choose a connected target and configure signing as needed. With a project URL present the app uses the Supabase Flutter SDK, hides the demo picker and does not use the local adapter. Rebuild the local web version with `./run-demo.sh --build` before demonstrating it again.

## 4. Test and control credits

A new student starts with zero minutes. Create three profiles, have two students publish offers with Skill Hours enabled, and assign the first pilot allocation to one account using [the operator script](../server/tool/allocate.sql). Edit the null placeholder to the approved profile's UUID before running it in the SQL editor. Each profile can receive at most one allocation. The script is intentionally absent from the mobile API. The operator controls total issuance. There is no automatic treasury or public credit giveaway.

Verify that a 60-minute booking against 90 leaves 30 available and 60 held, that only the two participants can read messages, and that another 60-minute booking fails. Complete on both devices, then spend the earned minutes with the third profile. Confirm all credits remain accounted for with the following read-only query.

```sql
select (select sum(available + held) from sm.wallets) as accounted_minutes,
       (select sum(minutes) from sm.movements where kind = 'allocation') as issued_minutes;
```

The totals should match. Reconcile per-student events as well before real use. The server does not handle real payments.

### Review reserved Skill Hours

Either participant can open an active Skill Hours deal and select **Request a Skill Hours review**. One case covers the deal. Both students see the status and outcome. The private note goes to the operator queue. A request leaves the minutes reserved and both students can still complete or cancel together.

Before running a pilot, assign someone to check the queue and agree on a response window, evidence requirements and a way to hear from both students. There is no automatic timer or email alert. A free-text deadline or a period of silence alone cannot decide who receives the minutes.

1. As the database operator, run [review_holds.sql](../server/tool/review_holds.sql) in the SQL editor. It reads open requests without moving minutes. Check the original terms, hold start, cancellation request and completion votes. Older votes may lack a timestamp. Review both students' accounts and evidence of delivery. If the evidence is incomplete, leave the case open.
2. Copy the case's `deal_id` and exact `reviewed_update` timestamp, including the time zone and fractional seconds. For a justified return to the requester choose `release`. To credit the helper for verified work choose `settle`. Both actions resolve the entire reservation.
3. Replace all five nulls below with quoted values, including the operator's name and a brief factual reason. Run the statement only for the reviewed case. Use the private [decision function](../server/sql/35_hold_reviews.sql) through an authorized database connection. Keep database credentials out of Flutter.

```sql
select sm.resolve_hold(
  null::uuid,         -- deal_id
  null::timestamptz,  -- reviewed_update
  null::text,         -- 'release' or 'settle'
  null::text,         -- operator name
  null::text          -- decision reason
);
```

If the deal changed, reopen the queue and review it again. A student may have confirmed completion or requested cancellation. If the students already resolved it, the case is closed. Never change balances directly.

4. Verify the case using the same deal ID in the read-only query below. Expect one hold and one matching resolution. When the students resolve the deal themselves, the operator fields are empty. Recheck the totals above.

```sql
select h.decision, h.decided_at, h.operator_name, h.operator_role, h.decision_reason,
       m.kind, m.minutes, m.recipient, m.created
from sm.hold_reviews h join sm.movements m on m.deal = h.deal
where h.deal = null::uuid  -- replace with the reviewed deal ID
order by m.id;
```

## Before inviting students

Validate the hosted sign-in flow, rehearse recovery, assign the operator, review the pilot limits and test access with unrelated accounts. Use small, consenting pilot groups. Retire the legacy full response after all clients use paged reads. Consider private media storage as usage grows. Confirm device-specific behavior in Android and iOS builds. Never put a public tunnel in front of the local demo gateway.

