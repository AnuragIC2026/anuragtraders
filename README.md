# Anurag Traders Field App

Web app for Anurag Traders' office and salesmen: daily visit plan, outstanding, receipts,
rate list, visit and payment-promise records, attendance check-in, and an admin dashboard.

**Tally stays read-only.** The app never connects to Tally. Data comes in as Excel exports
uploaded by the admin or manager:

| File | From Tally / office | How often |
|---|---|---|
| Party sheet | Office Excel: PARTY LIST, VISITORS (salesman), PLACE (area), LIMIT | When parties change |
| Outstanding | Group Summary of Sundry Debtors, exported to Excel | Daily |
| Receipts | Receipt Register, exported to Excel | Daily or monthly |
| Rate list | Monthly rate list workbook | When prices change |

## Roles

| Role | Sees |
|---|---|
| Admin | Everything, dashboard charts, logins and PINs, sign-in log |
| Manager | Upload screens only (upload, new parties, areas) |
| Salesman | His own parties, daily beat route, visits, monthly visit report, bounced cheques, receipts, rate list |

Logins: tap your name, then enter a 4-digit PIN on the keypad. Demo PINs: Admin 9000, Manager 8000, salesmen 1001 to 1008
in alphabetical order (Anurag 1001 ... Shibu 1008). Change them in Setup > Team.
**These are demo logins, not real security.** Real per-person accounts need the
self-hosted version (planned: hosted app + database with proper sign-in).

## Files

- `app/index.src.html`: the app source (logo placeholder `__LOGO__`)
- `app/logo.webp`: Anurag Traders logo
- `index.html`, `app/index.html` and `docs/index.html`: built single-file app (root and docs both work for GitHub Pages) (run `python3 build.py` after editing the source)

## Where it runs

- **GitHub Pages** (`docs/index.html`): https://anuragic2026.github.io/anuragtraders/
  Runs in demo mode. Uploaded files and recorded visits are kept in that browser only
  and are not shared between phones.
- **claude.ai artifact**: the same app with shared storage, so uploads and visits are
  shared across the team (each person needs a claude.ai login).

Shared data on the GitHub Pages version needs a database (planned).

## Rule for this repository

**This repository is public. Never commit party lists, outstanding, receipts, rate lists
or any other business data.** `.gitignore` blocks Excel, CSV, XML and JSON files.

## Pending receipts report

Receipts > No payment this month. A party is pending when its OUTS. (debit balance from
the latest outstanding upload, the same figure the party sheet's OUTS column holds) is
strictly above ₹301 and no positive receipt is recorded in the selected month. Every party
line of every receipt voucher counts, including continuation lines; vouchers are checked to
balance. Salesmen are ordered by total receipts. Downloads (GitHub Pages version only):
A4 PDF with one salesman per page, and an Excel file with salesman summary, pending
parties, party receipt review, transactions with source rows, and period and checks.
Downloads stay disabled until every paying party has a salesman.

## Receipt report

Receipts > Receipt report. Pick any start and end date (one month, several months or
specific days, both dates included). Every party line of every receipt voucher counts,
with no outstanding cutoff. Salesman comes from the party sheet, then standing
assignments (kept in the database, admin and manager only),
then assignments saved for that month only. Unassigned paying parties are asked three at
a time, with "this period only" or "every period". Coverage gaps are flagged, uploads for
the same dates replace each other, and each upload keeps its voucher-balance and
printed-total checks. Downloads: A4 PDF (salesman totals, then one salesman per page) and
Excel (salesman totals, party totals, transactions with source rows, assignments, period
and checks).

## Outstanding report (Outstanding → Outstanding report, admin)

Follows the Outstanding Calculation process. The app reproduces the master macro's logic; it does not run the macro.

- Reads the Group Summary party name and Debit amount only. No credit column, no netting. Credit-only parties show 0 with an Advance tag.
- Leaves out `DAMAGED (OUT OF WARRANTY PRODUCT)`.
- Earlier = the previous OUTS. Re-uploading a file with the same "as of" date counts as the same run, so Earlier is not copied again.
- Existing parties missing from the file get OUTS 0. New parties with no balance are skipped. New parties with a balance get Earlier 0 and Limit 0 and are listed for a salesperson and area.
- Saved assignments (13 parties, confirmed through 31 Mar 2027) apply to outstanding and party views. Receipts keep their own standing list.
- Reconciliation: file total less left-out rows = imported total = app total.
- Downloads: per-salesperson Excel and PDF (not Anurag or Raju), `all.pdf` with every salesperson (highest OUTS first, bookmarks), the updated party sheet (Sundry Debtors, Sheet1, New Parties with ZTOTAL rows), or everything in a dated ZIP folder.

## Uploading (admin and manager)

- Pick one file or several at once under Setup → Upload. The app detects each file's type (party sheet, Group Summary, Day Book or Receipt Register, rate list). "Save all" saves them in a safe order: party sheet, outstanding, receipts, rates.
- Day Book: only Receipt vouchers count as money received. Sales, credit notes, journals and other vouchers are listed as left out.
- Checks before saving:
  - Blocked: a Group Summary whose rows do not add up to Tally's own Grand Total (cut off or edited file).
  - Needs a tick: a file older than what is saved, or a receipt file with fewer lines than what is saved for that period.
  - Flagged but saved: unbalanced vouchers, duplicates, credit-only parties, unknown parties.
- Upload history shows who uploaded what, when, and every flag.

## Tasks and working days

- Admin and manager create tasks for one person: once, every working day, weekly or monthly.
- Salesmen see and tick their own tasks (Tasks tab, and a card on Today). Office staff are added under Tasks, People and WhatsApp; their tasks are ticked by admin or manager.
- Send on WhatsApp opens WhatsApp with that person's list for the day already typed. You still press send.
- Sundays and 26 Jan, 15 Aug and 2 Oct are off. Add other holidays and switch any single day under Tasks, Working days. Daily tasks skip days off; weekly and monthly tasks that land on a day off move to the next working day.
- Tasks are stored apart from Tally data. In the claude.ai version: tasks and working days are written by admin and editors, ticks by anyone with access, WhatsApp numbers are readable by admin and editors only.

## Admin guide (Help tab)

- Admin-only Help tab: 47 topics in 9 sections, every feature explained point by point (where, who, points, steps, if in doubt), with search that highlights matches.

## Payment and sales health (Outstanding)

- Two colours per party and per salesman, payment and sales. See Notes in the app for the exact rules (30% short = yellow; no payment in 90 days = red; contractors use 6 months).
- Day Books now also read Sales invoices and Credit notes (credit notes are taken off sales). Receipts and sales history accumulate across uploads; outstanding uploads are kept as dated snapshots.
- Conflicts: a file whose figures differ from saved figures for the same dates is not saved until the admin approves; managers are blocked.
- Outstanding tab: salesman cards, filters (status, payment, sales, salesman, area, over limit, advance, no payment, up/down, new, phone only), sorting, and drill-down dashboards for each salesman and party with 13-month charts.
- Contractor parties are phone-only: kept out of routes, visit plans and not-visited lists.

## Monthly targets (Receipts, Targets)

- Admin sets a sales and a collection target per salesman per month (5L, 80k or 500000), or copies last month's.
- Progress to the last Day Book date, needed amount per remaining working day (uses the Tasks working-day calendar), colour by pace.
- Copy text for one salesman or the whole team, ready for WhatsApp. Salesmen see only their own.
- Stored with tasks and the calendar (cfg/tg_YYYY-MM), so sample data never wipes them.

## Receipts: received, expected, promises

- Received: month total vs collection target, daily bars with drill-down, by salesman, cash/bank split by ledger, copyable day summary.
- Expected: last month's sales due this month (capped at dues), received vs still to come by salesman and party. Contractors excluded.
- Promises: visit promises by due month; kept (95%+ paid between visit and due date + 2 days), part paid, missed, not due, waiting for receipts; kept rate by salesman.

## Party setup

- The Excel party sheet stays the master. Parties in the sheet with no salesman are listed under Setup, New parties along with parties missing from the sheet.
- Change salesman (admin, manager) on the party report: from this month or next month. Earlier months keep the old salesman in every screen and report. History shown on the party, with undo.
- Uploading a party sheet that still shows the old salesman keeps the app change and lists which parties to update in Excel; the updated party sheet download includes the changes.
- Dated salesman changes decided by the owner are kept in the database with the other standing assignments.
- Contractors need no area and are no longer counted as area problems.

### Database security (Supabase)
- 0001_init: tables, access rules per role, grants. Applied 20 Dec 2026.
- 0002_private_helpers: role checks moved to a private schema, Supabase auto-RLS helper locked. Applied 20 Dec 2026.
- Checked: signed-out visitors cannot read any table; a signed-in user with no profile sees nothing and cannot upload.
- One advisor warning stays on purpose: db_size_mb() is callable when signed in but returns a value to admin only (storage meter).

### Live mode on Supabase (from 20 Dec 2026)
- The GitHub Pages address now runs live: sign-in and all data go to Supabase. Add `?demo=1` to the address for the old device-only demo.
- Sign-in: user ID plus password (15 to 64 characters, NIST SP 800-63B-4). Phones stay signed in until Sign out.
- First visit, while no staff exist, shows **First-time setup** to create the admin login. It disappears for good once an admin exists.
- Admin manages logins in Setup, Staff: add, set a temporary password, edit role or Tally name, switch off. Staff must choose their own password at first sign-in; everyone can change theirs with the Password button. Common passwords and ones containing the user ID are refused.
- Staff accounts are handled by the `staff` function in `supabase/functions/staff`. PINs are never stored in app data.
- Data reads and writes go to the `docs` table, collection by collection, with live updates between phones.

### Security (20 Dec 2026)
- **Sign-in:** goes through the `staff` service. The real Supabase password is HMAC-SHA256(secret pepper, user ID + PIN). The pepper is created inside the database (`app_private.secrets`) and only the service can read it, so guessing PINs directly against Supabase sign-in is useless.
- **Lockout:** 5 wrong PINs lock a user ID for 15 minutes, 10 for 1 hour, 15 for 24 hours. 20 wrong tries from one address block that address for 1 hour. Unknown user IDs get the same message as wrong PINs. Admin setting a new PIN clears the lock.
- **Database:** row-level security on every table; role checks run in the database. Document names and sizes are checked, unknown collections refused. Who saved what is stamped by the database and recorded in `app_private.docs_audit`. Sign-in log names come from the staff list.
- **Page (live site):** no outside code. All libraries and the font are in `vendor/`, pinned to exact versions from npm and checked with SHA-384 integrity hashes. A strict Content Security Policy allows only this site's own scripts plus the app's one inline script (by hash) and connections to the Supabase project. The page refuses to run inside another site's frame and sends no referrer.
- **Libraries:** jsPDF 4.2.1 and jspdf-autotable 5.0.9 (fixes CVE-2025-29907 and CVE-2025-57810). SheetJS is 0.18.5, the last on npm; 0.20.3 fixes CVE-2023-30533 and CVE-2024-22363 and is only on cdn.sheetjs.com. To do: switch when that host can be reached.
- **Tests:** script-injection test with poisoned Excel files across 44 screens found nothing; the content policy also blocks injected scripts.
- **Per-salesman data (0004):** the full Tally data (book, master, outs, rcpt, sales, osnap, assign, cfg) is readable by manager and admin only. After every upload or change by admin or manager, the app rebuilds collection `sv`: one copy per salesman holding only his parties' rows, snapshots, assignments, routes and own targets, in rows whose `owner` is his Tally name. A salesman's phone reads only `sv` rows with his name, plus shared rates and tasks. Visits, check-ins, bounced cheques, routes and task ticks are owner-stamped by the database; a salesman reads and changes only his own. Tested: every amount on a salesman's screen equals admin's view of that salesman (108 of 108), and a salesman's login cannot pull any other data.

- **Passwords replace PINs (21 Dec 2026):** minimum 15 characters, as NIST SP 800-63B-4 requires for a password used alone; spaces allowed, no composition rules, blocklist of common passwords. Admin-set passwords are temporary (`app_metadata.must_change`). Accounts from the PIN days (`pw_v` 2) can sign in once with the PIN and must then set a password.
- **Activity log (0005, admin only):** Setup, Activity log. Server-recorded: every sign-in (with device and internet address), failed and blocked sign-ins (including unknown user IDs), sign-ins refused for switched-off logins, password changes and resets, staff added, edited, switched off or on, and every save or delete of app data (`app_private.docs_audit`, now with address). Phone-reported through `log_event()` (name and address filled in by the server): sign-outs and every download. Read with `activity_feed()`, which returns nothing unless the caller is admin. Filters by period, person and type, search, and Excel download. Uploads are grouped into one line per file. Automatic salesman copies are hidden unless ticked.
- **No business data in this public repository (21 Dec 2026):** the standing assignments (fixed salesman per party, receipt assignments, dated changes) moved from the code to the database record `cfg/std`, readable by admin and manager only. Each salesman's copy carries only the entries for his parties. Earlier versions in the git history still contain 15 party names.
- **Sign-in design (21 Dec 2026):** one form with user ID and password together (labels above fields, `autocomplete="username"` and `current-password` so phone password managers save and fill both), show-password toggle with `aria-pressed`, Caps Lock warning, clear messages for empty fields and wrong passwords (password cleared, cursor returned), Sign in button never disabled while typing, help for forgotten passwords, Enter key submits, fields near the top on phones. Frosted glass card over the brand gradient, used only on sign-in, first-time setup and choose-password screens; text contrast checked at 6:1 to 15:1 in light and dark mode, solid card when blur is unsupported or reduced transparency is set, no animation with reduced motion. Data screens stay solid for readability.
