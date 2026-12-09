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
| Salesman | His own parties, plan, visits, receipts, rate list |

Logins are name + PIN. Demo PINs: Admin 9000, Manager 8000, salesmen 1001 to 1008
in alphabetical order (Anurag 1001 ... Shibu 1008). Change them in Setup > Team.
**These are demo logins, not real security.** Real per-person accounts need the
self-hosted version (planned: hosted app + database with proper sign-in).

## Files

- `app/index.src.html`: the app source (logo placeholder `__LOGO__`)
- `app/logo.webp`: Anurag Traders logo
- `app/index.html`: built single-file app (run `python3 build.py` after editing the source)

The current live version runs as a claude.ai artifact, which stores shared data.
Opened on its own (for example from GitHub Pages) it runs in preview mode: uploads stay
in that browser and nothing is shared or saved.

## Rule for this repository

**This repository is public. Never commit party lists, outstanding, receipts, rate lists
or any other business data.** `.gitignore` blocks Excel, CSV, XML and JSON files.
