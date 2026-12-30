# Obol redesign: build plan

Status: approved 2026-12-30; building on `claude/eloquent-gates-mmblq1`. Look: "Round 3: light and dark" in the
[design canvas](https://claude.ai/artifact/HoN4QhWy7oippuEcShEQgJ#page-round3)
(private to the owner).

## Goal

Restyle the app to the round 3 design in light and dark. How money is worked
out, how data is stored and how backups work do not change: `lib/data` stays
as it is, and `lib/domain` only gains read-only helpers for the two charts.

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
| Desktop sidebar, toolbar and two columns | Keep; the panel becomes a card in the left column |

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
- [ ] **D9 Desktop.** Sidebar, toolbar and two columns at 840 px and wider.
- [ ] **D10 Finish.** 200% text, reduced motion, screen reader labels, web
  offline check, remove unused styles, update
  `ARCHITECTURE.md` and `PRD.md` §6.

## Release

1. Owner exports a backup from the installed app.
2. Owner tries the finished branch's Android build and checks the list in
   `TESTING.md`. It must be signed with the release key to install over the
   current copy.
3. Merge to `main`, which updates the live web app.
4. If something is wrong, revert the merge. Saved data is unaffected because
   its format does not change.

## Decisions for the owner

| Question | Suggested |
|---|---|
| Replace Lora and Inter with Geist everywhere? | Yes; the mockup uses one font |
| Keep "Coming up" on Home? | Yes; it is the quickest way to see what is due |
| Change the app icon and launch navy (`#102C46`)? | No; leave the icon as it is |

## Not included

Home screen widgets, new features, and any change to how "safe to spend" is
worked out.
