# Using a hosted PostgreSQL database with Supabase

The default project runs against local, fictional accounts. No Supabase instance or email provider is provisioned by this repository. Use a separate development project for a hosted trial.

## 1. Install the application schema

From the Flutter project root, generate the SQL file.

```sh
mkdir -p build
./server/tool/cloud.sh > build/hosted.sql
```

Apply the generated file in a fresh Supabase project's SQL editor as the project database owner. Its transaction installs the private `sm` schema and the authenticated `public.skillmate(action, payload)` entry point. The script deliberately excludes `00_demo_identity.sql` and `90_demo.sql`. Those two scripts are for the local runner only. Never apply the whole SQL directory to Supabase. The application expects Supabase's own auth.users and auth.uid().

Keep `sm` out of the Data API's exposed schemas. The public function obtains the caller ID from the session and checks for a confirmed, nonempty email address on every call. Raw tables have row security enabled without client access policies. The function runs with owner rights, so its checks are essential. No privileged key belongs in a build. See [Supabase database function permissions](https://supabase.com/docs/guides/database/functions) and [API access controls](https://supabase.com/docs/guides/api/securing-your-api).

## 2. Configure Google and email signup

Personal addresses, including Gmail, are supported. Remove any university-only signup hook from the development project. University verification is a separate future feature. If you already installed the original schema, apply the updated [API functions and grants](../server/sql/40_api.sql) to the development database before testing.

1. Enable new signups and the email provider in Supabase Auth. **Keep Confirm email enabled** and set the password minimum to eight characters or higher. Disabling confirmation would allow immediate access without an email code. See [Supabase signup](https://supabase.com/docs/reference/dart/auth-signup).
2. In [Email Templates](https://supabase.com/docs/guides/auth/auth-email-templates), edit **Confirm signup**. Use a message such as `<p>Your SkillMate confirmation code is <strong>{{ .Token }}</strong>.</p>`. Configure [custom SMTP](https://supabase.com/docs/guides/auth/auth-smtp) for delivery outside the project team. SMTP is the service that sends the email.
3. Follow [Supabase's Google setup](https://supabase.com/docs/guides/auth/social-sign-in/auth-google). Create a Google OAuth web client, register the Supabase callback URL shown in the Google provider settings as an authorized redirect URI, and enter the client ID and secret only in the provider settings. For a Google project in testing mode, add the intended test accounts.
4. In Supabase Auth URL Configuration, set the web Site URL and allow the exact return URLs for each build. The web app returns to its hosting directory with a trailing slash. Android and iOS return to `app.skillmate.skillmate://login-callback/`. These are the destinations after Supabase receives Google's callback. See [redirect URLs](https://supabase.com/docs/guides/auth/redirect-urls).

For a web trial, use a stable local port distinct from the fictional demo, for example `flutter run -d chrome --web-hostname=127.0.0.1 --web-port=8790` with both flags below. Allow `http://127.0.0.1:8790/` for that trial.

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

The totals should match. Reconcile per-student events as well before real use. A student who disappears can leave a hold pending because there is no automatic timeout or dispute policy. The server does not handle real payments.

## Before inviting students

Validate the hosted sign-in flow, enable backups, establish a deletion and moderation process, cap request rates, and test access with unrelated accounts. Use small, consenting pilot groups. Replace the full snapshot with pagination and move media to private storage if usage grows. Confirm device-specific behavior in Android and iOS builds. Never put a public tunnel in front of the local demo gateway.

