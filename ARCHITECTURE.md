# Hisaab — architecture

*Hisaab* (حساب) means "accounts" or "reckoning" in Urdu. To rename the app:
`applicationId` and `namespace` in `app/build.gradle.kts`, plus `app_name` in
`res/values/strings.xml`.

---

## 1. Shape of the application

```
app/
├── core/            pure Kotlin: money, dates, hashing. No Android, no Room.
│   ├── money/       Money (paise arithmetic), MoneyFormatter (PK grouping)
│   ├── time/        DateKeys — yyyyMMdd / yyyyMM integer dates
│   └── util/        Hashing (duplicate fingerprints), PinHasher (PBKDF2)
│
├── domain/          business rules. Pure functions over numbers.
│   ├── model/       enums: TransactionType, NeedWant, AccountType, Frequency…
│   ├── calc/        SpendingCalculator, BudgetCalculator, NeedsWantsCalculator,
│   │                HealthScore, GoalCalculator
│   ├── insight/     InsightEngine — turns figures into sentences
│   ├── recurring/   RecurrenceEngine — due dates, catch-up, month-end clamping
│   └── report/      MonthlyReport, YearlyOverview value types
│
├── data/
│   ├── local/       Room: entities, DAOs, converters, migrations, seed data
│   │   └── projection/  read models for aggregate queries
│   ├── prefs/       SettingsRepository (DataStore)
│   ├── repo/        TransactionRepository, CatalogRepository, BudgetRepository,
│   │                GoalRepository, RecurringRepository, AnalyticsRepository
│   └── backup/      JSON backup/restore, CSV export, CSV import
│
├── ui/              Compose. One package per feature: ViewModel + Screen.
│   ├── theme/ components/ charts/ nav/
│   └── home/ addtx/ transactions/ analytics/ budgets/ goals/ bills/
│       accounts/ categories/ report/ settings/ onboarding/ lock/
│
├── work/            WorkManager: DailyWorker, WorkScheduler, Notifications
├── widget/          home-screen widget, Quick Settings tile
├── report/          PdfReportWriter (Android's own PdfDocument)
├── voice/           VoiceExpenseParser
└── di/              AppContainer, ViewModelFactory
```

**Dependency direction:** `ui → data → domain → core`. `domain` never imports
`ui`, and `core` imports nothing of the app's own. Anything expensive to get
wrong lives in `domain` or `core`, which is also where the unit tests are.

---

## 2. Technology choices, including three that went against the brief

Everything the brief asked for is used: Kotlin, Jetpack Compose, Material 3,
Room, MVVM, Coroutines and Flow, DataStore, WorkManager, notifications. Three
decisions went the other way, and the brief asked to be told why.

### Manual dependency injection instead of Hilt

Hilt is the conventional choice and a good library. This is a single-module app
with one database and seven repositories; Hilt would add a second annotation
processor on top of Room's, in exchange for code generation this app does not
need. `AppContainer` is forty lines of explicit construction — readable top to
bottom, impossible to misconfigure, and with no runtime cost.
`ViewModelFactory.kt` lists the ViewModels, which is the entire price.

Migrating later is mechanical: the graph is already explicit and already a
singleton.

### Charts drawn by hand on Canvas instead of a charting library

The good Compose charting options each add a dependency with its own version to
keep in step with Compose, and none draws exactly what this app needs: a muted
bar set with one highlighted column and a dashed average line, a donut whose
hole holds the total, a calendar heat map scaled to this person's own heaviest
day. All of it came to roughly four hundred lines in `ui/charts/`. A dependency
you can replace with code you understand is not worth having.

### minSdk 26 rather than 21

API 26 gives `java.time` natively, which removes a class of date bug, and covers
the overwhelming majority of devices in use. Core library desugaring is enabled
anyway as a belt-and-braces measure.

### And one thing that is simply absent: the INTERNET permission

It is not in the manifest. This is the strongest available form of the privacy
promise: the app *cannot* send financial data anywhere, because the operating
system will not let it open a socket. (Voice entry uses Android's own speech
recogniser, which runs in a different process; the app itself never touches a
network.)

---

## 3. Database schema

SQLite via Room, version 1, schemas exported to `app/schemas/`.

### accounts — where money is, *and* how you pay

An account and a "payment method" are the same thing here. Choosing Easypaisa on
the Add screen *is* choosing the Easypaisa wallet, so its balance stays correct
without a second concept to maintain.

| column | type | notes |
|---|---|---|
| id | INTEGER PK | |
| name | TEXT | |
| type | TEXT | CASH, BANK, DEBIT_CARD, CREDIT_CARD, EASYPAISA, JAZZCASH, SAVINGS, OTHER |
| opening_balance | INTEGER | paise |
| credit_limit | INTEGER? | credit cards only |
| is_archived | INTEGER | accounts are archived, never deleted |
| include_in_total | INTEGER | |

### categories — two levels

A group ("Food & Dining") and its children ("Lunch", "Tea/Coffee"), the child
pointing at its parent. `usage_count` and `last_used_at` are what make the Add
screen fast: it offers the categories you actually use, in the order you
actually use them.

| column | notes |
|---|---|
| id, name, kind | kind = EXPENSE or INCOME |
| parent_id | self FK, ON DELETE SET NULL |
| default_need_want | pre-fills the need/want chip; always overridable |
| is_hidden / is_system | seeded categories can be renamed or hidden, not deleted |
| usage_count, last_used_at | drives the quick-pick row |

### transactions — the ledger

| column | notes |
|---|---|
| id | |
| type | EXPENSE, INCOME, TRANSFER, REFUND |
| amount | paise, **always positive** |
| date_key | yyyyMMdd, in the local calendar |
| account_id | FK, ON DELETE RESTRICT |
| to_account_id | FK, non-null only for TRANSFER |
| category_id | FK, ON DELETE SET NULL; null for TRANSFER |
| need_want | NEED / WANT / UNEXPECTED / null |
| title, note | both optional |
| is_excluded | hidden from reports, still moves balances |
| recurring_rule_id, goal_id | provenance |
| fingerprint | duplicate detection |
| is_impulse | optional reflection on larger purchases |

Indices on `date_key`, `account_id`, `to_account_id`, `category_id`,
`(type, date_key)` and `fingerprint`.

**The key modelling decision:** amounts are stored positive and the *type*
carries the direction. That is what makes "income is not a negative expense" and
"a transfer is not spending" true by construction rather than by convention.

### budgets

`month_key = 0` means the repeating default; a row with a real `yyyyMM`
overrides it for that month. That is how you raise the food budget for one
Ramadan without having to remember to put it back afterwards. Resolution is
`MAX(month_key)` over the two candidates, which costs nothing.

Upserts go through a lookup rather than relying on the unique index, because
SQLite treats NULLs as distinct — two "overall" rows for one month would both
satisfy a unique constraint on `(month_key, category_id)`.

### goals and goal_contributions

Contributions are their own rows rather than a running total on the goal, so
progress has a history, a mistaken entry can be removed, and the figure can
always be recomputed from source.

### recurring_rules

| column | notes |
|---|---|
| frequency, interval | 3 + MONTHLY = quarterly |
| anchor_day | the day the person chose, **not** the day a short month forced |
| next_due_date_key | the only state that decides what is owed |
| last_generated_date_key | what has already been written |
| action | AUTO_POST or REMIND_ONLY |
| is_subscription | feeds the subscription review |

### presets

One-tap expenses. The feature that makes the three-second promise real.

### Relationships

```
accounts ──< transactions >── categories ──< categories (parent)
   │              │   │                         │
   │              │   └── recurring_rules       └──< budgets
   │              └── goal_contributions >── goals
   └──< presets
```

---

## 4. Financial rules, and where each one is enforced

The brief's section 9, point by point.

| Rule | Enforced by |
|---|---|
| Income is not a negative expense | Schema: amounts positive, type carries direction. `observeIncome` sums `type='INCOME'` only |
| Transfers are not spending | The `observeExpense` CASE never matches TRANSFER. One row debits and credits, so the two halves cannot drift apart |
| Savings transfers not double-counted | Saving *is* a transfer. There is deliberately no "Savings" expense category |
| Refunds adjust spending | `CASE WHEN type='REFUND' THEN -amount`, in the same expression as expenses |
| Credit-card purchase counted once, bill payment not again | Purchase = EXPENSE on the card. Bill payment = TRANSFER bank → card. The card settles to zero |
| Consistent month boundaries | `date_key` is the **local** date as an integer. A purchase at 11:40pm on the 31st cannot slide into the next month |
| Appropriate decimal precision | All money is `Long` paise. No Float or Double anywhere near a balance |
| Prevent duplicate recurring entries | `next_due_date_key` advances exactly once per row written; generation is idempotent and catches up after the phone has been off |
| Never lose transactions on update | `fallbackToDestructiveMigration()` is **not called anywhere**. Schemas are exported and committed |

Each of these has a unit test in `app/src/test/`.

### The health score, in full

| Component | Points | Full marks at | Zero at |
|---|---|---|---|
| Savings rate | 30 | saving 30% of income | saving nothing |
| Budget discipline | 25 | every budget kept | every one blown |
| Spending trend | 15 | flat or falling | up 30% or more |
| Recording habit | 15 | logged every day | logged nothing |
| Wants share | 15 | 30% of spend or less | 60% or more |

Two deliberate choices: *recording habit* measures the habit rather than the
money, because a tracker only works if it is used; and having set **no** budget
scores a neutral 15 of 25 rather than zero, because not having made a plan is
not the same as having broken one.

---

## 5. Screens

Five tabs, as specified, and no more.

| Tab | Contains |
|---|---|
| **Home** | Hero spend figure, budget bar, safe-daily-spend, income/saved/per-day tiles, quick-add row, up to three insights, daily bar chart, category donut, upcoming bills, account balances, recent activity, health score |
| **Activity** | Full ledger grouped by day with per-day subtotals; search and filters by type, need/want and account |
| **Insights** | Five sections — Overview (observations, heaviest day, weekend premium, small purchases, most-bought, biggest), Categories (donut with drill-down), Trends (six months), Needs & wants, Calendar heat map |
| **Budgets** | Overall budget, per-category bars with 70/90/100 status, carry-over, copy to next month, a suggestion drawn from your own three-month average |
| **Settings** | Accounts, categories, quick-add buttons, goals, bills, appearance, numbers, entry options, reminders, app lock, backup, about |

Reached from within a tab: Add/Edit, Accounts, Categories, Quick-add buttons,
Goals, Bills, Monthly report, Yearly overview, Health score, Backup and import,
Security, About. Plus Onboarding and Lock, which sit in front of everything.

The Add screen is the one that matters. The keypad is always on screen with
64dp keys; there is a `00` key because prices here are round hundreds;
long-press backspace clears; every key gives haptic feedback; the category row
is ordered by your own usage; account and date are pre-filled from last time.
Nothing is mandatory except an amount.

---

## 6. Implementation challenges, and how each was handled

**Month-end clamping in recurring rules.** A rule anchored on the 31st must fire
on the 28th in February. The naive fix — moving the rule to the 28th — makes it
walk backwards down the calendar forever. Solved by storing the anchor day
separately and clamping at read time.

**Idempotent background generation.** WorkManager promises only that a job will
run, possibly more than once. A worker that cannot tolerate that will eventually
duplicate someone's salary. `next_due_date_key` is the single piece of state,
advanced exactly once per row written, with a fingerprint check behind it.

**Month-on-month comparison mid-month.** Comparing a half-finished month against
a whole one makes every month look like an improvement. Comparisons are made
against the *same point* in the previous month.

**Daily average.** Dividing by days in the month rather than days elapsed tells
someone on the 5th that they are spending a fifth of what they really are.

**Insights that are not horoscopes.** Every rule carries a minimum evidence
threshold: no month-on-month comparison before day 7, no "small purchases" line
under eight of them, no needs-versus-wants conclusion under 50% labelled.
Unlabelled spending is its own bucket and is never quietly counted as a want.

**Duplicate protection that does not block real repeats.** People genuinely do
buy chai twice. A fingerprint match warns and offers "save anyway" rather than
refusing.

**Notification fatigue.** Budget alerts are tracked per month, per category, per
threshold in settings, so the 90% alert fires once rather than on every worker
run. The daily reminder only fires if nothing has been recorded that day.

**Restore atomicity.** A half-restored ledger is worse than a failed restore, so
it runs inside one `withTransaction` block.

---

## 7. What is deliberately absent

- **Direct bank integration.** No Pakistani bank offers a usable one, and the
  alternative — asking for your banking login — is not something this app will
  ever do. CSV import with column mapping, preview and duplicate detection
  covers the same ground honestly.
- **A "Savings" expense category.** Money put aside is not money spent. Saving is
  recorded as a transfer, which the Goals screen performs for you.
- **Cloud sync and accounts.** Out of scope by request, and the reason there is
  no INTERNET permission.
- **R8 minification in release builds.** Left off for a first personal build: the
  APK is small, and R8 plus Room plus kotlinx.serialization is one more thing
  that can break a build you cannot easily debug. The rules are written in
  `proguard-rules.pro` for when you want to turn it on.
