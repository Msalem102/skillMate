# Building SkillMate

The initial prototype was AI-assisted. The first-person development notes below describe work done by the assistant using Mohamed Salem’s project brief, design and feedback. The [local setup guide](RUNNING.md) covers running and testing the prototype.

## 01 • The first runnable slice

The deadline is two weeks away. I want to be able to show a real exchange between two students even if campus email is unavailable on presentation day. The first milestone is an agreement that survives restarting the app, with both direct swaps and credits that can move between students. The visible design comes from the SkillMate Figma file. The credit wallet comes from the project brief, pages 18–19, and Mohamed confirmed both methods are required.

I generated Flutter targets for Android, iOS and web. Flutter and Dart are project requirements. Web gives us a quick way to run independent student sessions on this Mac while keeping one UI. The installed Flutter SDK needed permission to update its own cache during project creation. The Flutter template then generated all three targets. I found no Android SDK in the usual directory or configured iOS simulator, so a successful web test cannot count as a phone test.

## 02 • Choose the persistence boundary

I chose PostgreSQL because two different requests can compete for one balance. I can lock the shared account, enforce a nonnegative balance and write the agreement and journal entry in a single transaction. Firestore could do that in a transaction too, but coordinating its document rules and a trusted function adds work. Django would be appealing for dispute administration, but would add an API deployment. The tradeoff with SQL functions is more care around permissions and more code to test in the database.

There is no configured Supabase project in this workspace. Docker is installed but its daemon is offline. I decided to run local PostgreSQL for testing. The production path will use Supabase Auth and RPC. The local-only adapter will supply authenticated demo identities and call the same SQL. This keeps the demo independent of email delivery and avoids two separate implementations of the wallet.

## 03 • Make actions atomic

I split the schema, wallet, deal lifecycle and public interface into numbered migrations. The client sends the revision it actually read. A counterproposal stores a new snapshot and discards the earlier votes. Only the final approval reserves time. The final completion moves it to the helper. Direct swaps, paid arrangements and free help skip the ledger. The server gets the actor from the session and the helper from the offer. Access to raw tables is closed. The authenticated entry point uses an explicit search path and participant checks.

A first database start failed with an opaque exit code. Running initdb directly exposed a blocked shared-memory call. With local execution permission the server started on loopback, and an authenticated read returned 90 available and 0 held. The dev launcher uses a separate disposable cluster for each test run. Its demo identity script must never run on a hosted project.

I chose to store up to four small compressed portfolio samples separately in PostgreSQL for this submission. This keeps local and hosted access identical and avoids downloading images with every refresh. Larger uploads should move to private object storage before a campus launch.

## 04 • Compete for the same minutes

I ran the real database test with independent pooled PostgreSQL connections. Two different deals attempted to reserve 60 minutes each from a 90-minute account. Exactly one succeeded. The winning deal showed 30 available and 60 held. Concurrent duplicate completion requests with the same operation key paid once. The helper spent the earnings with a third student. Cancellation, zero-impact direct swaps, paid and free deals, stale approvals, duplicate reviews, an unrelated account and direct table access also passed their checks. The test expects specific rejections and fails if an unrelated database error occurs.

## 05 • Translate the prototype

I downloaded the original SkillMate mark, illustrations and icons and bundled Poppins with the app. Flutter controls replace the prototype's click targets. One student detail component can render every helper. The previous design had personal recommendations and ratings. I removed unverified social proof and show a new profile until it has an actual review. The brief asks for email codes, so I used one sign-in and registration path in place of password and social buttons. The default local build labels the six demo students explicitly.

The state controller polls every four seconds while signed in. This was a deliberate scope decision. Both deployments can use exactly the same RPC, including the private data rules. The tradeoff is a short delay between phones and a full snapshot per refresh. The next scalability improvement is paginated data and narrow realtime updates. I kept text chat attached to the request ID and display the current terms at the top so renegotiation cannot leave a stale pinned message.

## 06 • First visual tests

The first run caught a matcher typo in the test itself. Once fixed, Flutter reported a 61-pixel overflow in a teaching example on the second welcome page. I wrapped the message bubble in Flexible and reran the test. It passed. The analyzer also flagged a stale import and unbraced conditions, which I removed or corrected. I inspected the running web release at 390 × 844 and confirmed the students see opposite sides of the same agreement in separate browser contexts.

## 07 • Test the whole path with two people

I launched two independent Chrome contexts and a disposable PostgreSQL cluster. Mohamed approved Elif's pending direct exchange. Both students confirmed completion on their own screen. The balance remained at 90 minutes. Elif submitted a five-star review. Mohamed sent a chat message and I checked the text in Elif's database response. At 320 pixels wide the category row scrolls and long titles wrap rather than forcing the whole screen sideways.

Testing a new Skill Hours request immediately afterwards exposed an important distinction. The database had the new offer and the agreement page had its current status, but the other student's Requests tab was still displaying the old direct swap. Flutter reused constant children inside the persistent tab stack even when the parent received a fresh snapshot. I changed the two inbox tabs to rebuild with the store while keeping their scroll state. I added a regression test that replaces the data while the tab is open and checks both inboxes.

## 08 • Verify the failure path

I deliberately made the history table reject the next reservation in the disposable test cluster. The transaction reached the debit, hit the injected constraint and failed. The original one-vote agreement remained pending, the full balance was available, and no minutes were held. Total available plus reserved across all six accounts was still 90. This is why splitting balance updates and ledger entries across HTTP calls would be unsafe.

A new message-only request now includes its question in the chat. I checked that reuse of an operation key with a different message fails, a closed conversation rejects new messages, bookmarked offers persist, and a non-owner cannot archive an offer. All 24 database assertions passed.

## 09 • Package the client

I used the original Figma symbol for the Android, iOS and web launcher icons. The first Swift packaging attempt used an AppKit graphics context which was unavailable for an RGB-only bitmap. I switched to a Core Graphics context with an opaque white surface, checked the icon visually and verified it had no alpha channel. The packaging tool runs only during asset preparation. All application screens and the local API are Dart.

I separated the hosted SQL exporter from the test launcher to keep mock auth and demo allocations out of a Supabase installation. A real profile starts at zero. The separate administrator script can issue one initial grant to an approved pilot account. There is no credit-issuance command in the client.

## 10 • Release checks and remaining limits

The inbox regression is fixed. I repeated the two-session test using the rebuilt web release. After completing and reviewing the swap, Mohamed created a separate credit request. Elif was still viewing the completed exchange when Mohamed sent the new request. Her Requests tab then showed the new Skill Hours proposal and the completed swap separately. Approving it reserved 60 minutes and left 30 available. I captured the screens from the running app in [the walkthrough](docs/screens.md).

| Check | Result |
|---|---|
| Flutter static analysis | No issues found |
| Flutter tests | Three passed, covering display units, onboarding and the inbox regression |
| PostgreSQL integration | 24 assertions passed in a disposable PostgreSQL 17 cluster |
| Web release | Built and served with a local Dart API. Checked in Chrome at 390 and 320 pixels wide |
| Two browser sessions | Direct swap, two completion votes, review, message, credit request and reservation passed |
| iOS ARM64 | Flutter release framework compiled. The file check identified a Mach-O ARM64 library |
| iOS device package | Blocked by missing Xcode iOS 26.5 platform. No signed app, physical iPhone or simulator test |
| Android | Project generated. No Android SDK was available to build or test an APK |
| Supabase | Hosted SQL exporter and Flutter email-code path prepared. No cloud project, SMTP provider, real mailbox or public deployment tested |

Xcode was installed, but the selected developer tools were the standalone command-line tools. I pointed only the build command at Xcode. After downloading the Flutter engine components, the first device build reported no build settings. Verbose logs showed that Xcode could not select a device destination because the iOS 26.5 platform was absent. I used Flutter's release assembly target with the bundled iPhoneOS SDK to compile the Dart code independently. That proves the framework compiles. It does not validate native plugin linking, signing or on-device behavior.

The web build also warned about Cupertino icons. I included the Cupertino icon font explicitly in the final build to cover platform-specific controls. The final source package excludes the local database, generated credentials, local SDK paths and build caches. No remote repository was changed.

## 14 December 2026 · Local demo verification

The assistant ran `./run-demo.sh` with the existing web build and verified the welcome screen at `http://127.0.0.1:8787/`. A read-only `state` request to the local Dart server for demo student 1 returned six profiles and Mohamed Salem’s wallet. No app code changed. This check did not exercise hosted Supabase authentication.

## 14 December 2026 · Personal signup and Google sign-in

Mohamed chose Google signup and an email/password alternative with a confirmation code before profile setup. The assistant implemented both hosted paths, allowing Gmail and other personal email addresses. The Flutter app listens for a Supabase session, handles an existing session on startup and loads the same profile check for both paths. Android and iOS register the Google return link. The Google icon comes from [Google's sign-in assets](https://developers.google.com/identity/branding-guidelines).

The assistant changed PostgreSQL to require a confirmed, nonempty email, removed the unconditional YTÜ profile claim and kept the local fictional picker separate. Optional university verification is still pending. The existing profile form still requires a department and year.

The first simulated signups reached a failed data load because the HTTP test response omitted its request. Attaching the request and initializing the test client outside Flutter's simulated clock fixed the test setup. The assistant verified six Flutter tests, including Google callback simulation, incorrect and resent email codes and returning password login. All 29 PostgreSQL checks passed on a disposable local database, including profile creation and rejection of unconfirmed users. Flutter analysis was clean. A separate web release compiled with placeholder settings. The iOS property list and Android manifest parsed successfully. The assistant rendered three screens with fictional data under build/.

No cloud changes, real sign-in, email delivery, device testing or GitHub publishing took place. Follow [the hosted setup](docs/hosting.md) for a live trial. Email confirmation must remain enabled.

## 14 December 2026 · Hosted development database

Mohamed signed in to Supabase and requested a live Gmail signup test. The assistant created the free SkillMate organization and SkillMate Dev project in Europe. Supabase generated the database password. The assistant did not retain a copy. The assistant applied the hosted schema without fixtures, explicitly revoked anonymous execution of public.skillmate and checked all 11 private tables have row-level security. The installed function permits authenticated callers and denies anonymous callers. The baseline returned zero accounts, confirmed emails, profiles and wallets.

The assistant set the project's minimum password length to eight and Site URL to http://127.0.0.1:8790/. The ignored .env.supabase-dev.json contains only the URL and publishable key. On this Mac, run `flutter build web --release --no-pub --no-web-resources-cdn --output=build/skillmate-dev --dart-define-from-file=.env.supabase-dev.json` in skillmate/ after source changes. Serve the build using `python3 -m http.server 8790 --bind 127.0.0.1 --directory build/skillmate-dev`. The existing demo on 8787 remains independent.

The assistant opened the hosted signup form and verified the public Auth settings returned HTTP 200, signup allowed and confirmation required. Google OAuth remains disabled. The project team account uses a university address. Default email delivery is restricted to project members and the dashboard requires custom SMTP to edit the confirmation template. At this checkpoint no Gmail signup or email delivery had been performed.

## 15 December 2026 · Email verification through Resend

### Decision and responsibilities

Mohamed chose personal email registration with a SkillMate password and an emailed confirmation code. He signed in to Resend using the personal mailbox chosen for this test. The assistant configured email delivery in the development project. These are hosted settings. Cloning the Flutter repository alone does not reproduce them.

The Supabase team account uses a university address. Its [default email service](https://supabase.com/docs/guides/auth/auth-smtp) restricts delivery to project team members. The dashboard also required a custom sender to edit the signup template. Adding a student as a project administrator just to receive a code would give them access unrelated to signup.

### Division of work

- [Flutter](lib/ui/welcome.dart) collects the email and SkillMate password. It calls Supabase Auth to register, then submits the code the user enters.
- Supabase Auth manages the account and checks the code. Resend delivers the message over SMTP, the protocol used to send email. The assistant created a sending-only Resend key and configured it in Supabase Auth. The key stays out of Flutter, source control and this journal. The dashboard retained the configured host and port after a reload.
- [PostgreSQL](server/sql/40_api.sql) checks the signed-in account and its confirmation time before allowing access. A verified account without a profile receives just its ID. Saving the form creates the profile and a zero-balance wallet linked to that ID. Email confirmation alone does not establish university enrollment.

### Scope of the trial

[Resend's test sender](https://resend.com/docs/knowledge-base/403-error-resend-dev-domain) limits delivery to the Resend account owner's address. A verified sending domain is needed before inviting other students. The sending-only key covers all domains because no narrower domain was available. Review its scope before adding production domains. This trial exercises email and password signup. Google sign-in requires separate configuration.

Before the live trial, the project contained zero accounts, confirmed addresses, profiles and wallets. The [hosting guide](docs/hosting.md) describes the project prerequisites.

### How the confirmation code reaches Flutter

The original **Confirm sign up** template used `{{ .ConfirmationURL }}`, so it would have sent a link. SkillMate asks the user to type a code. The assistant changed the template to display `{{ .Token }}` and set the subject to “Your SkillMate confirmation code”. The template still showed the code placeholder after reload. The administrator does not supply an actual code. Supabase generates one for the request and checks it when Flutter calls `verifyOTP`.

### How to demonstrate the database changes

Run this read-only query in the development project's SQL editor at each step. The left joins keep a newly registered account visible while it has no profile or wallet. Counting the confirmation timestamp excludes accounts where that field is still empty. The query returns counts so a classroom demonstration can avoid displaying personal addresses or credentials.

```sql
select count(u.id) as accounts,
       count(u.email_confirmed_at) as confirmed_emails,
       count(p.id) as profiles,
       count(w.owner) as wallets
from auth.users u
left join sm.profiles p on p.id = u.id
left join sm.wallets w on w.owner = u.id;
```

| Stage in an otherwise empty development project | Accounts | Confirmed emails | Profiles | Wallets | Evidence |
|---|---:|---:|---:|---:|---|
| Before signup | 0 | 0 | 0 | 0 | Observed in Supabase on 15 December |
| After submitting a new account | 1 | 0 | 0 | 0 | Observed in Supabase on 15 December |
| After entering the correct code, before saving | 1 | 1 | 0 | 0 | Expected from the code, not measured separately |
| After saving the profile | 1 | 1 | 1 | 1 | Observed in Supabase on 15 December |

Mohamed confirmed that the signup code arrived in his personal Gmail inbox. Before he entered it, the assistant reran the query in SkillMate Dev. The account count increased from zero to one, while the count of nonempty email confirmation timestamps stayed at zero. This shows that Supabase stored the account before verifying mailbox ownership. No profile or wallet existed at that point. This delivery test covers the Resend account owner's mailbox only.

At the next read-only check, all four counts were one. The confirmation timestamp belongs to the existing account. The two joins show that the profile ID and the wallet owner both match that account ID. These are three linked rows and one confirmation field. The assistant did not observe the interval between confirmation and profile saving. The query measures the presence of a wallet, not its balance.

## 16 December 2026 · Protect approvals when an offer is renamed

Mohamed chose [issue #1](https://github.com/Msalem102/skillMate/issues/1) for the first backend fix. Codex implemented and tested the change locally. The [Flutter form](lib/ui/forms.dart#L336) already sends the title shown during review. PostgreSQL used to copy the latest offer title and record the requester's approval without comparing the titles.

In [sm.deal_action](server/sql/30_deals.sql#L5), PostgreSQL locks the offer so another edit cannot change it during the check. If a new approval has a different or missing title, PostgreSQL stops before creating a deal and returns “Offer title changed. Refresh and review the offer before approving.” The saved title still comes from the database. A question carries no approval, and a revision keeps the existing deal's title. This check covers title changes only.

Codex ran `node server/tool/start.mjs --test` from `skillmate/` using fictional accounts in disposable PostgreSQL. Before the SQL change, the [new test](server/bin/check.dart#L65) failed with `Expected rejection` because the server accepted the old “Logo design” approval after the owner renamed the offer “Video editing”. The launcher returned exit code 0 even on that failure, so Codex checked the test output directly.

After the fix, all 36 checks passed. Rejections left deal IDs, approvals, all wallet balances and the movement count unchanged. A fresh “Video editing” request had one approval, 90 available minutes and 0 reserved. The helper's approval activated the deal with 30 available and 60 reserved. Questions and existing revisions also passed after renames. Codex ran `dart analyze` in `server/` and it reported no issues. No deployment, commit, push or GitHub issue change was made.

## 16 December 2026 · Offer updates on pending requests

Mohamed chose to keep a submitted request valid and notify both students if the owner edits the public offer while the request is pending. This covers a different moment from issue #1. Once a request exists, the students can still agree to its saved terms.

Codex implemented [separate unread notices](server/sql/10_data.sql#L72) for the requester and owner. [Saving an offer](server/sql/40_api.sql#L39) checks for changes to the listing or work samples. An identical save sends nothing. Each student gets the latest update for each affected pending request. A new edit replaces an older unread notice with a new ID, so marking the old one as read cannot hide the new one. Existing notices remain available after agreement. Later edits do not generate notices for active or closed deals.

Flutter shows an unread dot on the bell and Requests tab when the app refreshes. The [notice](lib/ui/deals.dart#L23) appears on the request card and deal page. Each student can select **Mark as read** on the deal page. These notices appear inside SkillMate. No email or phone push service is involved.

Codex ran the [PostgreSQL checks](server/bin/check.dart#L350) in a disposable database. Changing “Logo design” at 60 minutes to “Video editing” at 90 minutes left the pending request, original approval and wallet intact. The helper could still accept “Logo design” for 60 minutes. All 43 checks passed, including independent dismissal, a delayed read, unchanged saves and sample edits.

All eight Flutter tests passed, including [both students' screens](test/offer_notice_test.dart) with simulated server responses. Codex inspected the rendered screens at 360 pixels wide, corrected an overlapping unread dot and verified the spacing. Flutter and server Dart analysis reported no issues. The local web build succeeded. No hosted deployment, GitHub changes or changes to the persistent demo database were made.

## 16 December 2026 · Match replies to the correct cancellation

Mohamed requested the second fix in the backend queue, [issue #2](https://github.com/Msalem102/skillMate/issues/2). Codex reproduced the bug in disposable PostgreSQL. A student withdrew a cancellation and requested another on the same deal. The [test](server/bin/check.dart#L438) failed with `Expected rejection: Cancellation request changed` because the first acceptance arrived late and the server accepted it against the second request. The terms version had stayed the same. The retry key could only recognize a command the server had already received.

Codex added a [unique ID for each open cancellation](server/sql/10_data.sql#L40). [Flutter](lib/ui/deals.dart#L380) captures it before opening the confirmation dialog. [PostgreSQL](server/sql/30_deals.sql#L58) checks it while the deal is locked, before allowing acceptance, rejection or withdrawal. Only the other student can accept. Resolving a request clears its ID. Older clients must reload the updated app to send the ID.

Codex ran `node server/tool/start.mjs --test` from `skillmate/` and verified all 51 checks passed. Late replies and missing IDs preserved the active deal, second request and 60 reserved minutes. Two simultaneous deliveries of the correct acceptance produced one 60-minute return. All 11 Flutter tests passed, including [three cancellation actions](test/cancellation_test.dart) with simulated server responses. Server Dart analysis, Flutter analysis and the local web build succeeded.

In a separate disposable database, Codex created an open cancellation using the previously staged SQL and applied the updated installer twice. The request received one stable ID, kept the hold and rejected a reply missing the ID. The matching acceptance restored the original 90 available minutes. The persistent demo database, hosted project and GitHub were unchanged.

## 16 December 2026 · Protect archived offers and newer edits

Mohamed requested the third fix in the backend queue, [issue #3](https://github.com/Msalem102/skillMate/issues/3). Codex added a [regression test](server/bin/check.dart#L497) that failed with `Expected rejection: archived` before the fix. The owner archived “Logo design” in one session, then an old editor saved a different title and an empty gallery. The original save could republish the listing and remove its work sample.

Codex added an [offer version](server/sql/10_data.sql#L26) starting at 1. The [Flutter editor](lib/ui/forms.dart#L154) sends the version it opened, even after a background refresh. [PostgreSQL](server/sql/40_api.sql#L39) locks the current offer and checks the owner, visibility and version before allowing a change. Editing fields or samples, archiving and restoring each advance the version. Saving identical content leaves it unchanged. Older app builds need to reload the updated client to edit or archive.

The owner can deliberately republish from [Profile](lib/ui/profile.dart#L41) by choosing **Archived skills → Restore → Publish again**. This restores the saved listing and gallery together. A stale editor must reopen the offer. SkillMate does not merge competing drafts.

Codex ran `node server/tool/start.mjs --test` from `skillmate/` and verified 67 passing checks in disposable PostgreSQL. A delayed edit left the archived offer hidden and its sample intact. Two simultaneous edits produced one successful save, with both the title and sample from that save. A separate local upgrade test started from the staged schema, preserved an archived offer and its gallery, rejected unversioned edits and retained revision 3 after reinstalling.

All 14 Flutter tests passed, including the [editor and restore checks](test/offer_version_test.dart) with simulated server responses. Codex inspected the Profile and confirmation previews. Server Dart analysis, Flutter analysis and the local web build succeeded. The earlier staging area, persistent demo database, hosted project and GitHub were unchanged.

## 17 December 2026 · Resolving stuck Skill Hours

Mohamed requested the fourth item in the backend queue. When one student stopped responding, the other could neither complete the exchange nor cancel it alone. The requester could have 60 minutes reserved indefinitely, even if no work was delivered. An automatic refund could also leave a helper unpaid for finished work. The first local test of the missing review action returned “This action is no longer available.”

Codex implemented a [manual review request](lib/ui/deals.dart#L496) for either participant on an active Skill Hours deal. The request itself moves no minutes. Both participants see the status and outcome. The private [operator queue](server/tool/review_holds.sql) includes the student's note, the agreed terms, when the reservation began, and who confirmed completion and when. The upgrade preserves older votes without inventing dates.

The [operator decision](server/sql/35_hold_reviews.sql) checks the deal for changes since the operator read it. It uses the same deal lock and [wallet function](server/sql/20_wallet.sql) as ordinary completion and cancellation. The operator can return the full reservation to the requester or credit the helper. The database records the operator, database role, decision, reason and time. The decision and wallet change succeed or fail together. If both students resolve the deal first, the case closes with their outcome.

Codex ran [84 PostgreSQL checks](server/bin/check.dart#L614) using fictional accounts. A simultaneous reply and operator decision moved 60 minutes once. A new vote blocked a decision based on old information. A forced failure preserved the open case and reservation. A separate test applied the installer twice to an older database with one completion vote. The vote survived and the second student could complete the deal normally. All 16 Flutter tests passed, including [the two student views](test/hold_review_test.dart) with simulated responses. Flutter analysis, server Dart analysis and the local web build succeeded.

This is a local implementation. Before a pilot, assign an operator to [check the queue](docs/hosting.md#review-reserved-skill-hours) and agree on a response window and evidence requirements. There is no automated refund or operator alert.
