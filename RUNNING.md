# SkillMate

A Flutter and Dart student marketplace with PostgreSQL. Work directly with another student, earn time with one person and spend it with someone else, offer free help, or arrange a price privately.

**Start here** · [Screens](docs/screens.md) · [Database and hosting guide](docs/hosting.md) · [Flutter entry point](lib/main.dart) · [Original design](https://www.figma.com/design/E1BksVDKVAWuAckNAB7wqC/skillmate.?node-id=1-161)

## Run the local demonstration

If the server is already running, open [SkillMate](http://127.0.0.1:8787/) in two tabs. Otherwise, run the following command from the project directory. On a fresh clone it also builds the web client.

```sh
./run-demo.sh
```

The first run on a clean Mac needs Flutter with Dart, Node.js with npm, and internet for package downloads. Development used Flutter 3.47.7, Dart 3.13.5 and Node 25.9. The local launcher installs missing dependencies, compiles the web app if needed, and starts PostgreSQL and a Dart API on loopback. No Docker or Supabase account is required for the local path. Run `./run-demo.sh --build` after changing Flutter code. Stop the server with Ctrl+C in its terminal before restarting.

Local data survives restarts under `server/.local/`. Do not share or commit this directory. Local mode deliberately allows switching between six fictional accounts. Use only sample data. The web release uses the same origin for the API, so opening the HTML from disk or using a separate static web server will not connect to the database.

## Two-minute walkthrough

1. Pick **Mohamed** in the first tab and **Elif** in the second. Each tab has an independent session. Updates arrive within about four seconds. On a single screen use **Profile → Switch student**.
2. Open **Requests**. The initial poster-for-video proposal already has Elif's approval. Mohamed can agree, send a counterproposal or withdraw. Open the pinned conversation and send a message.
3. Once both agree, confirm completion on both sides. Post one review per person. The other student's rating updates. A direct exchange does not use credits.
4. As Mohamed, find Elif's poster offer in **Explore**, select **Skill Hours**, describe the task, use **Pick date** and **Pick time** to set a future deadline, and keep the estimate at 60 minutes. Review and send. Elif opens Requests and approves.
5. **Profile → Skill Hours** now shows Mohamed's initial 90 minutes split between 30 available and 60 reserved. Finish on both sides. Elif now has 60 to spend with Zeynep. Alternatively, request cancellation and have the other side consent to return the reservation.
6. Use **Offer** to publish a skill, choose one or more methods, add work samples, then edit or archive it from Profile. Hearts save offers. Archiving hides the offer from saved lists. Restoring it brings back existing bookmarks. Search also matches departments and names. The sliders filter by department and minimum rating.
7. As Mohamed, open **Explore → Matches**. Elif offers poster design and wants video editing. Mohamed offers video editing and wants poster design. Compare the two time estimates, then tap **Propose swap** to open an editable request. Nothing is sent until you confirm on the review screen.

Matches use active Swap offers. Separate wanted skills with commas. Each request is checked against the other offer’s title keywords or a broad category such as Coding. Different wording can miss a match. The count shows matching offers before search and filters. If more than one of your skills fits the same offer, choose the one you want to propose.

If the initial request is already completed, make a new direct request. The test suite creates disposable databases, so running tests never resets your demo.

## Development and checks

```sh
flutter pub get
cd server
dart pub get
npm ci
cd ..
flutter analyze
flutter test
node --test server/tool/local_db.test.mjs
node server/tool/start.mjs --test
flutter build web --release --no-web-resources-cdn
```

The startup tests deliberately fail database initialization and occupy a local port. An address-in-use message is expected. Check that both tests pass. The full backend suite uses its own temporary database and ports. Its final check stops that database to verify the demo's error response.

The optional browser check needs Chrome and Playwright available to Node. It launches a disposable database, uses two independent browser sessions and saves screenshots in `build/`.

```sh
npm install --prefix build/browser --no-save playwright
NODE_PATH="$PWD/build/browser/node_modules" node server/tool/start.mjs --ui-test
```

The web UI is designed for mobile and centered on wide screens. To try a local iOS simulator, keep the server running and run `flutter run -d <simulator-id>`. For Android debug devices connected over USB, use `adb reverse tcp:8787 tcp:8787` before running Flutter. A physical iPhone's loopback address is the phone itself. Use the [hosted setup](docs/hosting.md) for phones on different networks.

## Project map

| Path | Responsibility |
|---|---|
| `lib/store.dart` | Session, typed row aliases, polling, retries and RPC transport |
| `lib/ui/` | Onboarding, discovery, offer management, student profiles, terms, deal actions, reviews, wallet and messages |
| `server/sql/10–40` | Persistent data, wallet invariants, state transitions and authenticated API |
| `server/bin/` | Dart demo gateway and real PostgreSQL integration checks |
| `server/tool/` | Development database launcher, hosted SQL exporter and optional pilot allocation |
| `assets/` | Figma artwork, Poppins and its license |
| `tool/` | Icon packaging and browser checks |

## Submission scope

Paid deals record the terms in Turkish lira. Students arrange money themselves. There is no payment processor, cash-out or push notification service. For reserved Skill Hours, either student can [request a manual review](docs/hosting.md#review-reserved-skill-hours) from the active deal. A database operator must check the queue. No timer moves minutes. Google and email signup require the [hosted setup](docs/hosting.md). The signed-in screens use polling. The app has no automatic production credits. These choices keep the demo reproducible without creating real funds or sending emails.

The app supports reporting, account closure and paged updates. After an account closes, its former deal partners can read the remaining conversation history and submit reports. They cannot send new messages or post new reviews for that account. Before a public launch, assign reviewers, define credit issuance and run a hosted security and privacy review. See [pilot operations](docs/pilot-operations.md).

