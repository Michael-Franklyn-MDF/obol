# Obol redesign: build plan

Status: approved 2026-12-30; building on `claude/eloquent-gates-mmblq1`. Look: "Round 3: light and dark" in the
[design canvas](https://claude.ai/artifact/HoN4QhWy7oippuEcShEQgJ#page-round3)
(private to the owner).

## Goal

Restyle the app to the round 3 design in light and dark. How money is worked
out does not change. Through D8 neither did stored data or backups; the
[desktop overview](#desktop-overview-d9) adds two optional fields.

## Rules

- All work stays on one branch. A push to `main` deploys the live web app, so
  nothing merges until every screen is done.
- Every step ends with format, analyze and all tests passing, plus
  screenshots in light and dark. Baseline: 130 tests pass on Flutter 3.50.1.
- No feature is lost. The mockup is a guide to the look, not a feature list.
- No new packages. The arc and both charts are drawn with `CustomPainter`.

## What the mockup leaves out, and where it goes

| In the app today | In the redesign |
|---|---|
| Home: "Coming up" bills | Keep, below "Spent today" |
| Home: payday date and days left | "Free" tile reads "Free until Sat 28 Nov" with the days |
| Home: payday card, over-budget and bills-too-high messages | Keep, restyled |
| Entry: note, Manage categories, edit, delete, income mode | Keep; note sits between the panel and the keypad |
| Entry: the running sum (`500+2×350 =`) | Keep, above the amount |
| Calendar: change month, go to today | Arrows beside the month name |
| Calendar: several bills on one day, paid and unpaid | Keep the list; each bill has its own Mark paid |
| Plan: pay amount and next payday (opens the pay cycle) | Keep, as a row under the panel |
| Plan: debt-free date | Keep, above the debt cards |
| Dock shrinking, growing screens, splash into the hero | Keep; the splash lands on the new panel |
| Desktop sidebar, toolbar and two columns | Replaced on computers by the desktop overview (D9); kept for tablets |

## Changes from the mockup

1. **Panel colours.** The panel's bright lower edge is too light for text:
   white reaches 3.7:1 on `#3F86DB` (dark) and less on `#4C93E6` (light),
   and AA needs 4.5:1. Text must sit where the panel is `#1E57A8` or darker,
   or on a dark tile. The over-budget colour also needs lightening there.
   The contrast test gains these pairs. Activity, Calendar and Plan carry
   text down to the edge, so their panels leave the bright part out.
2. **Panel height.** Home's panel covers over half the screen. It scrolls
   with the page, and the arc gets smaller on short phones.
3. **Large text.** At 200% text the arc gives way to a plain number and bar,
   so nothing is cut off on a 360×640 phone.

## Steps

One focused commit or more per step, in this order.

- [x] **D1 Foundations.** Bundle Geist (169 KB, OFL, tabular figures) with
  its licence. New colour roles in `tokens.dart` for both themes, type
  styles, radii, contrast pairs. Existing screens still work.
- [x] **D2 Shared parts.** `HeroPanel`, `TickArc`, list rows, pill buttons,
  sheets and the new dock (all four labels, citron Add).
  Tests for the arc: full, partly spent, zero, overspent, screen reader label.
- [x] **D3 Home.** Panel, arc, Income and Breakdown, tiles, Spent today,
  Coming up, payday and overspent states, splash landing.
- [x] **D4 Add expense and income.** Arc preview, category chips, date, note,
  four-column keypad, drafts, edit and delete.
- [x] **Check-in: owner tries Home and Add expense on the phone.** What
  changed after it: an expense opens a sheet to read (Delete, and Edit one
  step further) instead of the keypad; pages close by shrinking whole into
  what opened them; tiles and buttons in a panel open from themselves; saving
  shows a tick in the button (`DoneButton`) instead of a snackbar.
- [x] **D5 Activity.** Seven-day chart and grouped list. New helper: total
  spent per day, tested for month ends and days with nothing spent.
- [x] **D6 Calendar.** Month in the panel, markers, day list, Mark paid and
  back again.
- [x] **D7 Plan.** Balance-to-payday chart. New helper: balance after each
  unpaid bill, tested for paid, carried-over and same-day bills, no bills,
  and money running out before payday.
- [x] **D8 Everything else.** Welcome, setup, payday, pay cycle, categories,
  data, help, settings, recovery, and the segmented control's
  shape. These were not mocked up; they take the
  same parts.
- [ ] **D9 Desktop.** An overview to look at, not a copy of the phone app. See
  [Desktop overview](#desktop-overview-d9), steps D9.1 to D9.8.
- [ ] **D10 Finish.** 200% text (the tablet toolbar overflows at 840 px), reduced motion, screen reader labels, web
  offline check, remove unused styles, update
  `ARCHITECTURE.md` and `PRD.md` §6.

## Release

1. Owner exports a backup from the installed app.
2. Owner tries the finished branch's Android build and checks the list in
   `TESTING.md`. It must be signed with the release key to install over the
   current copy.
3. Merge to `main`, which updates the live web app.
4. If something is wrong, revert the merge. The older version still opens the
   saved data and backups, but drops the saved pay cycles the next time it
   saves, so export a backup before reverting.

## Desktop overview (D9)

Look: "Desktop 2: K + L" in the
[design canvas](https://claude.ai/artifact/HoN4QhWy7oippuEcShEQgJ), design M.
Status: planned 2026-12-30, being built.

### What it is

- Five pages in a side menu: Overview, To payday, Spending, Trends, Pay cycles.
  Each opens with one sentence that answers its question, then the charts.
- It shows a phone backup opened on the computer. Look only: the one thing to
  play with is "what if", which never changes or saves anything.
- Automatic sync is left for later, if Obol goes public.

### Rules

1. **Nothing is overwritten.** An opened backup is kept under its own key
   (`obol-desktop-view`), never in `salary-planner-v1`. It stays in that
   browser and is not sent anywhere. "Remove from this computer" deletes it.
2. **Figures are as of the backup.** "Today" is the backup's date, not the
   computer's, or averages would sink as the file gets older. The date is
   always shown, with a reminder once payday has passed.
3. **Only in a computer-sized browser window**: web, at least 840 px wide and
   480 px high (small laptops zoomed in have little more), so a phone turned sideways keeps the phone app. The Android
   app does not change. A smaller window shows the phone app as now.
4. **Data already in that browser stays reachable.** If someone uses Obol in
   the browser itself, the overview reads that data until a backup is opened,
   and the menu has "Open the full app", which is today's wide layout.
5. No new packages: opening uses the file picker the app already has.

### Data to add

Both are optional fields, so `schemaVersion` stays 4. Older copies of Obol
still open these backups; they ignore the new fields.

| Field | What it holds |
|---|---|
| `cycles` (app data) | One `FinishedCycle` per finished cycle: start, end, money in, bills paid, bills carried over, everyday spending, left over, and whether bills were set aside |
| `exportedAt` (backup file only) | When the backup was made. Without it: the date in the file name, then the newest entry |

`rollover` writes the record, so Undo on payday takes it back too. The parts
always add up: money in = bills paid + bills carried over + spending + left
over. Money in is the opening balance (last cycle's leftover included) plus
income received and any corrections to the balance. A cycle that did not set
bills aside has no bill figures, because its balance never included them.

Finished cycles are not saved today, so Pay cycles starts with the current
cycle only and gains a row each payday. Everyday spending has always been
kept by date, so Spending and Trends work from the first backup. Where the
last cycle has no record, its dates are worked back from the pay frequency.

### How the figures are worked out

| Figure | Rule |
|---|---|
| Your pace | Everyday spending this cycle ÷ days so far, today included |
| Left at payday | Balance − unpaid bills − pace × the days from tomorrow to the day before payday |
| Running out | The first day that line falls below zero |
| Compared with last time | Spending up to the same day number of the last cycle |
| Expensive days | Average per weekday, days with nothing spent included and today left out; named only if 15% above the average |

Left at payday is a forecast and is worded as one ("about", "at this pace").
Safe to spend, set aside and free come from `allowance` and match the phone.

### Sentences

Each headline is picked by a rule, in plain Dart with no AI, and covers good
news, bad news and too little to say: ahead or behind, short by payday, about
the same (within 5%), first cycle, nothing spent, fewer than 5 days in. No
sentence compares with a cycle that has no data.

### Steps

- [x] **D9.1 Save finished pay cycles.** `cycles` and `exportedAt`, with tests
  for payday, Undo, late paydays, carried bills, cycles that do not set bills
  aside, old backups and round trips. Then a signed Android build, so history
  starts at the next payday.
- [x] **D9.2 The sums.** `lib/domain/insights.dart` and `headlines.dart`: pace, forecast and what-if
  line, categories, comparison, weekday averages, daily grid, cycles, and the
  sentences. Checked against the mockup's sample money.
- [x] **D9.3 Opening a backup.** Its own store, the first screen (how to export
  on the phone, then Open backup), opening a newer one, bad files, removing it.
- [x] **D9.4 Frame and Overview.** Side menu, headline panel, four figures and
  a section per question; light and dark. The other four pages open with their
  sentence and chart, and are filled in by the next steps.
- [x] **D9.5 To payday and what if.** Balance chart; sliders for daily
  spending, one bill's amount and a one-off purchase; leave a bill out; Reset.
  Any bill can be picked or left out, not only the mockup's rent and wedding.
- [x] **D9.6 Spending and Trends.** Categories with biggest expenses,
  this cycle against the last, weekday bars, the daily grid. Every weekday
  shows its average, not only the top one.
- [x] **D9.7 Pay cycles.** Bars and table, and how it looks with 0, 1 and
  12 or more cycles. The table says money in rather than income, because it
  includes what was carried over, and starts with the latest 12.
- [ ] **Check-in: owner tries it with a real backup.**
- [ ] **D9.8 Finish.** Keyboard and screen reader (every chart has its figures
  as text), 200% text, reduced motion, offline, window sizes from 840 to
  1920 px, docs and `TESTING.md`.

### To settle

- **Trying it before release.** The live site only updates from `main`, so the
  check-in needs a private preview. If there is no good way to host one, the
  check-in uses pictures, and the owner tries it after release.

## Decisions for the owner

| Question | Suggested |
|---|---|
| Replace Lora and Inter with Geist everywhere? | Yes; the mockup uses one font |
| Keep "Coming up" on Home? | Yes; it is the quickest way to see what is due |
| Change the app icon and launch navy (`#102C46`)? | No; leave the icon as it is |

## Not included

Home screen widgets, automatic sync, editing on the desktop, and any change to how "safe to spend" is
worked out.
