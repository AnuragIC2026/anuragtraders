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
assignments (SATISH BAISHYA to BIKASH, ASSAM ELECTRIC CO and CAS COMPUTERS to ANURAG),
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
