# TASK: Build "Gist Money" — a polished, optimised Android expense tracker (Flutter), DARK MODE ONLY

I attached 7 screenshots of a reference app. They are the **exact visual spec**: replicate layout, spacing, corner radii, fonts, colours, icons and all text copy as closely as possible. Colour-pick values from the screenshots (the hex values below are approximations). Recreate illustrations/icons as vector assets.

**All 7 reference screenshots are in the same folder as this file** (the `screenshots/` folder). Their filenames are random numbers, so identify each one by its content using the map below. The same folder also contains the **app logo** (an image file that is not a screenshot). Use that logo as the app's launcher icon (adaptive icon, with a dark background layer and the logo as foreground, correctly padded to the safe zone), on the native splash screen, and on the About screen. Do not redraw or replace it. Open and study all 7 screenshots and the logo before writing any code.

**Screenshot map:** 1 = More (scrolled), 2 = More (top), 3 = Accounts, 4 = Analysis (empty), 5 = Import transactions, 6 = Home (empty state), 7 = Add transaction.

## RULES (read first)

- **Zero paywall.** No "Go Premium", "Unlock Premium", pricing, lock icons or subscription FAQs anywhere. Instead, EVERY feature the reference app locks behind Premium is built and fully unlocked for everyone: unlimited transactions / categories / accounts, analysis tools, app lock, budget alerts, scheduled transactions, lending & borrowing, automatic backup, export/import, tags, credit card bill reminders, receipt attachments.
- Do not ask me questions. Make sensible decisions and log them in `NOTES.md`.
- No TODOs, no dead buttons, no placeholder logic, no fake data (the only demo data is the Home empty-state preview cards).
- Do not invent features beyond this spec. Do not rewrite whole files to make small fixes. Commit to git after each release.
- Work in releases (see end). Do ONE release at a time, then STOP and report.

## STACK (fixed)

Flutter (latest stable), Dart, Riverpod, GoRouter, **Drift** (SQLite) for local storage, `firebase_auth` + `google_sign_in` (Google Sign-In), `cloud_firestore`, `workmanager`, `flutter_local_notifications` (+ `timezone`), `local_auth`, `image_picker` + `flutter_image_compress`, `file_picker`, `share_plus`, `excel` (xlsx), `pdf`, `intl` (en_IN), `fl_chart` for line/bar charts. Donut charts drawn with `CustomPainter`. Bundle Outfit + Inter fonts as assets (no runtime font download). Android only, minSdk 26, latest targetSdk.

Money is stored as **int minor units (paise)**, never double. Format with Indian grouping (₹1,00,000). Date format "03 Dec 2026", time "12:21 PM".

## DESIGN SYSTEM (dark only)

- Scaffold ≈ `#121519`. Cards/tiles ≈ `#1E2129` with 1dp border ≈ `#2A2E37`. Radii: cards/tiles 24–28dp, buttons/segmented controls fully rounded.
- Primary button = white pill, black bold text (centre FAB, "+ Add an expense", "Select File", Save FAB). Text white; secondary ≈ `#8C919B`; subtle ≈ `#5C6370`.
- Expense ≈ `#C75B5B` (muted red), income muted green `#22C55E`.
- Category palette from SS6 donut: terracotta `#A0583F`, amber `#A8661E`, blue `#2F86B5`, dark teal `#2F5A5A`, crimson `#8B2E3C`, green `#4C8A4F`, purple `#5B3F8F`.
- Fonts: Outfit for titles/numbers, Inter for body. Tabular figures for all currency values.
- Bottom bar: Home, Analysis, [centre white circular FAB "+" overlapping the bar], Accounts, More. Bar ≈ `#1F2229`, rounded top corners; active = white icon+label, inactive ≈ `#6B7079`.
- Edge-to-edge, dark status/nav bars, light icons. Icon accents: Transactions blue, Scheduled Txns teal, Budgets pink, Categories green, Tags cyan, Cash green.

## SCREENS

### 1. HOME (SS6)
Avatar + "Good Morning/Afternoon/Evening," + bold user name. Donut card for this month's spending by category (thick ring, round icon badges and coloured % labels around the ring; tap a slice to highlight). Recent transactions below as cards (tinted icon tile, title, category, right-aligned amount; tap to edit).

**Empty state exactly as SS6:** faded stacked demo cards (Netflix · Entertainment · -₹649, Housing · Rent · -₹18,000, Groceries · -₹2,400) over a dimmed demo donut, headline "Start with your first expense.", subtext "Add something you spent today and start seeing your spending take shape.", white pill "+ Add an expense", text button "Import transactions". Real data replaces the demo once 1 transaction exists.

### 2. ANALYSIS (SS4)
Title, circular export button top-right (export the selected period as CSV, XLSX or PDF via share sheet). Segmented Week | Month | Year | Custom (Custom = date range picker). Period card with ‹ › arrows: "December 2026" + "N TRANSACTIONS". Empty state as SS4 ("No transactions"). With data:
- Income / expense / net summary.
- **Total spending:** cumulative line chart over the days of the period plus a PREDICTION line and text "Prediction: Based on your past trends, your total spending by the end of <Month> will be ₹X" (project from average daily spend and previous months' pattern).
- **Day-wise spending:** bars per day with a dashed AVERAGE line labelled "Average: ₹X".
- **"Compare with <previous month>"** toggle overlaying the previous period on both charts.
- Category donut + ranked list with % and progress bars; tag-wise spending.
- Sections adapt for Week / Year / Custom.

### 3. ACCOUNTS (SS3)
"All Accounts" + info icon, "+ Add account" pill. Line "Transactions based balance, act…" + "Show balance" switch (default OFF = every amount masked as "*****"). Two cards: Available Balance (Cash/Bank/Wallet totals), Available Credit (remaining credit-card limits). Accounts grouped by type with header icon: Cash, Bank, Credit Card, Wallet/UPI, Savings, Investments. Default "Cash" account on first launch. Add/edit account: name, type, opening balance, colour; credit cards also credit limit, statement day, payment due day, and a bill-reminder toggle. Tap an account = its transactions.

### 4. MORE (SS2 + SS1)
- Profile card: avatar, "Guest User" + edit icon (rename), "Sign in" (Google), shield icon = Privacy & Security (app lock: biometric/PIN).
- Backup row: warning icon + "Your data hasn't been backed up in a while." + "Backup now" (when never synced / changes pending); otherwise "All changes backed up · last synced <time>" with a check.
- 2-column tiles, same 3-row grid as SS2: Transactions, Scheduled Txns, Budgets, Categories, Tags, **Lending & Borrowing** (takes the slot where Go Premium was).
- "Views": Day, Calendar, Custom tiles.
- "More options" list card exactly as SS1: Settings, Invite a friend (share intent), Rate app (Play Store), Query/feedback (email intent), FAQs (app help only, no premium questions), About app.
- NO Go Premium tile, NO "Unlock Premium Features" banner.
- Day = transactions grouped by day. Calendar = month grid with daily totals/dots, tap a day to list it. Custom = filter by date range, accounts, categories, tags, min/max amount, search.

### 5. ADD / EDIT TRANSACTION (SS7)
Back button + "Add transaction". Segmented Expense | Income | Transfer (Transfer = from → to account). Date and time pickers (default now). Amount with ₹, autofocus, calculator button opening a built-in calculator sheet (+ − × ÷ =) that writes into the amount. Category row (default "Others") opens a searchable picker with create-on-the-fly. Payment mode row (default "Cash") opens the account picker. "Other details": Write a note; Add tags (? help icon; suggested chips vacation🌴, amazon📦, business; unlimited custom tags); Add attachment (gallery or camera, compressed, full-screen pinch-zoom viewer). White circular save FAB bottom-right. Validate amount > 0. Saving updates balances, checks budgets, triggers sync. Support edit and delete.

### 6. IMPORT TRANSACTIONS (SS5)
Reachable from Home empty state, Transactions screen and Settings. Back button + "Import transactions", hero banner, "Preparing Your File for Import" + Excel-to-CSV note, underlined dashed "Download a sample CSV file." (generates a valid template and shares/saves it), "See more details" expanding to column spec (Date, Time, Type, Amount, Category, Account, Note, Tags), bottom card with dashed drop-zone "Select a CSV file to import transactions" + white "Select File" button. Parse in an isolate, show preview + validation errors, skip duplicates, bulk-import valid rows with progress.

### 7. SUPPORTING SCREENS
- **Transactions:** search, filters, grouped by day, edit/delete, import/export.
- **Scheduled Txns:** daily/weekly/monthly/yearly expense/income/bills; auto-created by WorkManager, optional reminder.
- **Budgets:** monthly overall + per-category limits, progress bars, budget alerts at 80% and 100%.
- **Categories:** unlimited expense/income categories (defaults: Food & Dining, Groceries, Shopping, Entertainment, Travel, Bills, Rent, Health, Education, Transport, Salary, Others) with icon + colour.
- **Tags:** unlimited, with emoji + colour, tag-wise totals.
- **Lending & Borrowing:** person, direction (I lent / I borrowed), amount, date, optional due date, note; partial repayments, status (Pending / Partially paid / Settled), summary cards ("You will get ₹X" / "You owe ₹Y"), per-person history, optional linked transaction when settling, due-date reminders.
- **Credit Card Bill Reminders:** notify 3 days before and on the due day with the outstanding amount; "Mark as paid" creates a transfer from a chosen account to the card.
- **Settings:** currency (default INR ₹), first day of week/month, default account, date/time format, app lock, notification preferences, import/export, delete all data, sign out.

## DATA, AUTH, AUTO-SAVE

- **Local-first:** Drift is the source of truth. Every add/edit/delete is written instantly, so nothing is lost if the app is killed. All rows use UUID ids, `updatedAt` (UTC ms) and `deletedAt` (soft-delete tombstone).
- Fully usable as **Guest**. Google Sign-In via Firebase Auth (follow the current official FlutterFire docs for the `google_sign_in` version in use).
- **First sign-in:** if the cloud account is empty, upload local data; if it already has data, merge (union by id, last-write-wins on `updatedAt`). Guest data is never lost.
- **Automatic sync:** after any change, a network-constrained background job (with backoff) pushes pending changes to Firestore under `users/{uid}/{collection}`; a `lastSyncedAt` cursor pulls only newer remote changes (quota-friendly, no full re-reads), with Firestore offline persistence on. "Backup now" forces an immediate sync. Signing in on a new phone restores everything. This replaces the reference's "Automatic G-Drive Backups".
- **Sign out:** blocked until pending changes are synced (warn if offline); then clear local data and return to a fresh Guest.
- Write `firestore.rules`: a user can only read/write `users/{uid}/**`.
- Attachments stay on-device (compressed). Do not use Cloud Storage.

## PERFORMANCE & ANDROID QUALITY

`const` widgets, `ListView.builder` with keys, Riverpod `select` to limit rebuilds, `RepaintBoundary` around charts, Drift indexes (date, accountId, categoryId), pagination for long lists, CSV/XLSX/PDF work in isolates, nothing heavy on the UI thread, cold start under 1s, no unused packages, release build with R8/shrinking and `--split-per-abi`, dark native splash and adaptive launcher icon both using the provided logo, predictive back enabled, Android 13+ notification permission handled, small and large screens and large font scales supported. Avoid exact-alarm permissions (use inexact scheduling).

## BUILD IN RELEASES (ONE at a time, then STOP and report)

After every release: `flutter analyze` has zero issues, `flutter build apk --debug` succeeds, the app runs on the emulator, and EVERY built screen is compared against its screenshot and fixed. Add unit tests for money math, CSV parsing and (in Release 3) sync merge.

- **Release 1 (no Firebase):** project setup, theme and fonts, Drift schema (Accounts, Transactions, Categories, Tags, Budgets, ScheduledTxns, Lending, Attachments) with default seeds, bottom nav + centre FAB, Home (donut, feed, empty state), Add/Edit Transaction (calculator, tags, attachments), Accounts (privacy toggle, credit-card fields), Transactions list, basic Analysis (summary, category donut, ranked list), Categories, Tags, More screen with ALL tiles and rows exactly as SS1/SS2 (tiles for later-release features open a simple empty screen titled with the feature name), CSV import and export.
- **Release 2:** Budgets + alerts, Scheduled Txns, Lending & Borrowing, credit-card bill reminders, advanced Analysis (prediction, day-wise chart with average line, compare with previous month), Day/Calendar/Custom views, Settings, app lock, XLSX/PDF export, notification channels.
- **Release 3:** Google Sign-In, Firestore auto-sync, backup status, `firestore.rules`, and a `README.md` listing the manual steps I must do (create Firebase project, `flutterfire configure`, add SHA-1/SHA-256 of the SAME keystore I will always sign with, enable Google provider, create Firestore DB, publish rules).
- **Release 4 (optional, only after 1–3 are verified):** manual "Backup to Google Drive / Restore from Drive" in Settings using the Drive `appDataFolder` scope. Firestore stays the primary sync.
