# SkillMate pilot operations

These procedures apply to the numbered database upgrades and the matching Flutter app. Only the assigned database operator should run the SQL below. Students use the app. Never share the database operator's credentials.

## Installation and recovery

1. Before updating an existing environment, take a protected database backup and confirm the recovery owner can restore it in isolation. Include Auth identities or matching references, the private `sm` schema, routines, grants, data and sequence positions. Record the backup time, source revision and target database. Do not put exports or credentials in Git.
2. From the project root on the Mac, run `node server/tool/start.mjs --test`. It creates a disposable cluster and uses fictional accounts. The upgrade tests copy a baseline database to a backup, restore a separate copy, force a rollback, compare application records and test fresh and upgraded databases with and without the anonymous role. This tests local database recovery. Rehearse a hosted backup separately on a private copy before a hosted rollout.
3. Run `./server/tool/cloud.sh > build/hosted.sql` after creating the local build directory. This writes a file on the Mac. Review it before applying it to the isolated copy. The installer begins with the base schema, locks the upgrade history, then applies 11, 12 and 13 in that order. These files record versions 1, 2 and 3. They cover retry tracking and quotas, account controls and paged reads. Reapplying the installer keeps completed versions and refreshes the functions. Append a new numbered upgrade for future schema changes and include it in both installers and tests.
4. Run [review_pilot.sql](../server/tool/review_pilot.sql). Confirm the three versions appear once. Compare wallet balances, active holds, deal revisions, terms, sample counts, permissions and the ledger reconciliation in [hosting.md](hosting.md) with the pre-upgrade copy. Verify an existing member can sign in, an anonymous caller cannot run the entry point, and the old and new clients read matching records. Review any legacy photos that cannot open and replace them from the original files.
5. Stop on any mismatch. Roll back an open transaction. After a committed failure, pause writes, preserve the failed state, restore the verified backup into a separate database, reconcile any later writes, then test the matching app before switching traffic. Do not rerun older SQL over a newer database. Schedule a hosted change only after a successful rehearsal.

## Read access and refresh

A confirmed account needs a profile to access samples, messages and discovery. A review exposes its deal ID only to the two participants. Other members see a separate random review ID in the paged response.

The original `state` call still works during migration. Flutter requests version 2. Each response carries up to 40 rows per collection, the wallet and a change cursor. Flutter follows the last key on each metadata page to preserve search, ratings and history. The first sync fetches recent messages and one preview per conversation. In a chat use **Load older messages**. Search covers loaded messages. Polls request changes since the oldest transaction still open at the previous read. Updates can repeat when transactions overlap. Flutter merges matching IDs. Archived offers, account closures and removed bookmarks invalidate the affected caches.

## Pilot limits

Each window starts at the first successful action and resets after the stated interval. Counters and retry records commit with the action. Duplicate deliveries with an identical key and payload reuse the result before checking limits.

| Per member | Limit |
|---|---|
| New offers | 20 per day |
| Requests including questions | 60 per day |
| Chat messages including initial questions | 60 per minute |
| Images in changed galleries | 40 per day |
| Reports and closure requests together | 5 per day |
| All successful new commands including acknowledgements | 2,500 per day |
| Stored galleries including archived offers | 8,000,000 decoded bytes |

A gallery holds four still PNG or JPEG files, each at most 400,000 bytes and 950 × 950 pixels. Flutter decodes the first frame before upload. PostgreSQL checks canonical Base64, file structure, PNG checksums, dimensions and size before replacing the gallery. PostgreSQL does not decompress image pixels. A hostile client could still submit a structurally plausible corrupt compressed stream. Use a trusted decoding service before opening uploads to an untrusted public audience.

Monitor receipt counts, age and storage weekly with the read-only operator query. The current client retries a timed-out write once with the same key. Keep retry keys for at least 30 days and never replay a command outside that window. No cleanup runs automatically. Removing a key can make an old operation run again. Before pruning, confirm there are no queued retries, retain a backup and implement rejection of expired commands or permanent duplicate protection for critical actions.

## Moderation and account closure

Assign a named reviewer before inviting members. Use an individually attributable database login. If the SQL editor shares a role, include the operator's name in each private decision. Keep sensitive details out of notes. Agree on a review interval, escalation contact and retention policy for reports and audit records.

1. Students can flag a member from an offer or a deal. **Profile → Privacy & safety → Request account closure** submits a private request. It does not immediately remove data. Run [review_pilot.sql](../server/tool/review_pilot.sql) for open tickets. Verify the requester's identity, review relevant evidence and hear from both sides. A report does not suspend anyone automatically.
2. For a justified restriction, call `sm.manage_account(member_id, 'suspend', explanation)`. The account loses app access, its listings are archived and pending deals are cancelled. Suspended members cannot send or approve changes. If reinstated with `'reinstate'`, a member can restore listings explicitly. Cancelled deals remain cancelled.
3. Review active Skill Hours cases with [review_holds.sql](../server/tool/review_holds.sql) and the separate [hold procedure](hosting.md#review-reserved-skill-hours). Suspension preserves reserved minutes. A null requester on a hold case means the operator opened it. Never infer delivery from suspension. For an active non-credit deal, document the outcome with both parties before calling `sm.cancel_restricted_deal(member_id, deal_id, reviewed_update, explanation)`. This action cannot release or transfer minutes.
4. For a verified closure, resolve active deals first, reconcile available credits and explain that any remaining balance will be inaccessible. Review private records for personal details. Call `sm.manage_account(member_id, 'close', explanation)` only after confirming the account and consequences. This irreversible app operation blocks sign-in to the app, removes gallery files and personal profile fields, redacts authored messages, review text and deal descriptions, and detaches Auth. The anonymous profile ID, deal outcomes, credits, audit log and restricted case records remain. Another member's messages may still mention the person. Review those and backups under the pilot retention policy.
5. Verify the closure and ledger totals. An authorized identity administrator can now remove the matching Auth identity and revoke its sessions through the host. Do not delete the ledger profile. Record the result with `sm.review_report(ticket, decision)`. A dismissed report also needs a recorded outcome. These private functions are unavailable through the student API.
