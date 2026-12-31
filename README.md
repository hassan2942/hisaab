# Hisaab

A personal expense tracker for Android, built for one person's daily use and
nobody else's servers.

Native Kotlin and Jetpack Compose. Offline-first, no account, no subscription,
no backend — and no `INTERNET` permission, so financial data cannot leave the
phone even by accident.

---

## Why it exists

Most expense trackers get abandoned because recording an expense takes too long.
Everything here is arranged around one number: **the time from opening the app
to the expense being saved.** The keypad is already open, the category row shows
what you actually use, the payment method and date are pre-filled from last
time, and a one-tap button records chai without any screen at all.

The second thing it does is explain where the money went, in sentences rather
than only charts, using your own figures:

> Rs 4,200 in small purchases — 31 purchases under Rs 500 add up to 18% of
> everything you spent this month.

> On track to go over by Rs 6,000 — spending Rs 1,850 a day from here would keep
> you inside your budget.

Every insight is computed from your transactions. None of it is a generic tip.

---

## What is in it

**Recording** — expense, income, transfer and refund; a keypad with a `00` key
and long-press clear; one-tap presets; optional need/want label; optional
planned/impulse reflection on larger purchases; smart category suggestion from
what you called it last time; duplicate protection that warns rather than
refuses.

**Dashboard** — spend, income, savings and savings rate; remaining budget and
what that allows per day for the rest of the month; run-rate projection;
comparison with the same point last month; daily bar chart; category donut;
upcoming bills; account balances; recent activity; financial health score.

**Analysis** — highest spending categories and days; weekly and monthly trends;
month comparisons; most frequently bought items; biggest purchases; purchases
grouped by size; weekday versus weekend per day; needs versus wants; spending
calendar; no-spend days.

**Money management** — overall and per-category budgets with alerts at 70%, 90%
and 100% and optional carry-over; savings goals with an honest projected finish
date alongside the target; bills and subscriptions with reminders and a yearly
cost total; recurring salary and bills, with variable bills asking what you
actually paid rather than inventing a figure.

**Accounts** — cash, bank, debit and credit cards, Easypaisa, JazzCash, savings;
multiple accounts with opening balances; transfers between your own accounts;
cash versus digital split; credit-card utilisation.

**Reports** — a full monthly report with three observations and concrete
suggestions for next month, exportable as PDF or CSV; a yearly overview.

**Everything else** — home-screen widget with one-tap buttons; Quick Settings
tile; optional evening reminder; PIN or fingerprint lock; full JSON backup and
restore; CSV export; CSV import with column mapping, preview and duplicate
detection; optional voice entry; dark and light themes; Pakistani number
grouping (1,50,000) as the default, switchable.

---

## Getting it running

See **[BUILD.md](BUILD.md)**. In short: open the folder in Android Studio, let
it sync, press Run.

Design, schema and the reasoning behind each decision: **[ARCHITECTURE.md](ARCHITECTURE.md)**.

---

## How the numbers work

Because this is the part that has to be right:

- All money is a whole number of **paise** in a 64-bit integer. There is no
  Float or Double anywhere near a balance.
- **Income** is income. It is never recorded as a negative expense.
- A **transfer** between your own accounts changes two balances and counts as
  neither income nor spending. That is why paying a credit-card bill, or moving
  money into savings, does not appear twice.
- A **refund** reduces spending in the category it came from rather than
  inflating your income.
- A **month** runs from the 1st to the last day in your own calendar, so an
  expense recorded at 11:40pm on the 31st stays in that month.
- The **health score** is explained component by component in the app. Nothing
  about it is hidden or random.

Every one of these is covered by a unit test. Run `./gradlew test`.

---

## Your data

It lives in one SQLite file in this app's private storage. There is no account,
no server, no analytics, and no network permission.

The flip side is real: **nobody can recover it for you.** Take a backup
occasionally from Settings → Backup and keep the file somewhere other than this
phone.

---

## Licence

Written for personal use. Do what you like with it.
