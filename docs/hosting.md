# Using a hosted PostgreSQL database with Supabase

The default project runs against local, fictional accounts. No Supabase instance or email provider is provisioned by this repository. Use a separate development project for a hosted trial.

## 1. Install the application schema

From the Flutter project root, generate the SQL file.

```sh
mkdir -p build
./server/tool/cloud.sh > build/hosted.sql
```

Apply the generated file in a fresh Supabase project's SQL editor as the project database owner. Its transaction installs the private `sm` schema and the authenticated `public.skillmate(action, payload)` entry point. The script deliberately excludes `00_demo_identity.sql` and `90_demo.sql`. Those two scripts are for the local runner only. Never apply the whole SQL directory to Supabase. The application expects Supabase's own auth.users and auth.uid().

Keep `sm` out of the Data API's exposed schemas. The public function obtains the caller ID from the session and checks the confirmed YTÜ mailbox on every call. Raw tables have row security enabled without client access policies. The function runs with owner rights, so its checks are essential. No privileged key belongs in a build. See [Supabase database function permissions](https://supabase.com/docs/guides/database/functions) and [API access controls](https://supabase.com/docs/guides/api/securing-your-api).

## 2. Set up university email

Enable email authentication with confirmation required. Configure the passwordless email template to deliver the one-time code with `{{ .Token }}`. Check a new registration and a returning sign-in. Set a custom SMTP provider for ordinary student addresses, then verify delivery and resend limits. See [email OTP](https://supabase.com/docs/guides/auth/auth-email-passwordless) and [SMTP restrictions](https://supabase.com/docs/guides/auth/auth-smtp).

The client and RPC check the [student email domain](https://bilgi.yildiz.edu.tr/). Verified email demonstrates mailbox control only. For a pilot, also configure a [Before User Created hook](https://supabase.com/docs/guides/auth/auth-hooks/before-user-created-hook) to reject non-campus addresses before signup. Without that hook an outsider could create an Auth record, but the database function still denies application access. Test an unconfirmed mailbox and a changed email.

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

