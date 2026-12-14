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
