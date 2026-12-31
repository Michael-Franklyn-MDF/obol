# Testing Obol

## Automated (CI runs these on every push and pull request)

```sh
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
flutter test
```

What the suite covers:

- `test/domain/parity_test.dart`: domain results identical to the old
  TypeScript app (summary, calendar, cycle, migration, formatting), from
  `test/fixtures/parity/`.
- `test/domain/cycle_test.dart`: pay-cycle rules (reserving, paying,
  undoing, rollover, editing without restarting).
- `test/domain/insights_test.dart`: the desktop overview's sums and
  sentences, against the mockup's sample money and awkward days.
- `test/data/storage_test.dart`: empty storage; stored v1 data migrates
  (every schema is covered by the parity fixtures); the pre-migration backup
  is written once; corrupt or too-new data fails without writing; saves,
  failed saves and retry; Undo; categories; paying bills inside and outside
  the cycle; backup round trip and invalid files; theme stored apart.
- `test/widgets/flows_test.dart`: welcome, onboarding, add expense and
  its tick, reading, deleting and editing one, keypad sums, drafts, marking a
  bill paid, calendar, plan add and
  validation, theme, payday rollover, the save-failure banner, the wide
  layout, the expense screen on a 360×640 phone, names for screen readers,
  and no overflow at 200% text on every screen and sheet, on a small phone
  and in wide windows.
- `test/data/desktop_store_test.dart` and `test/widgets/desktop_test.dart`:
  opening, replacing and removing a phone backup on a computer, bad files,
  full storage, its date, moving between the overview and the app, the menu,
  chart labels and hover details, reading a chart from the keyboard or a
  screen reader, trying out a what if, picking a category, the daily grid, few
  and many pay cycles, and every page at 840 to 1920 px and 200% text.
- `test/data/app_lock_test.dart` and `test/widgets/privacy_test.dart`: when
  the lock asks and when it does not, what it covers and keeps, turning it on
  and off, and no amount left showing on any page while they are hidden.
- `test/widgets/chart_axis_test.dart`: round axis steps and short labels.
- `test/widgets/motion_test.dart`: the dock shrinking and returning, the
  opening animation (landing, skipping, reduced motion), sheets opening and
  closing, taps while a page is still growing, and the iOS back swipe.
- `test/widgets/contrast_test.dart`: WCAG AA for every text and background
  pair in both themes.

Use dummy data only. Never commit real figures or backup files.

### Visual review

`tool/screenshots_test.dart` renders the main screens with the real fonts:

```sh
FLUTTER_ROOT=$(dirname $(dirname $(which flutter))) \
  flutter test tool/screenshots_test.dart --dart-define=OUT=/some/folder
```

## Manual checks

### Web (Chrome, then Safari on iPhone)

1. Serve a release build under `/obol/` (see README) and open it.
   No console errors.
2. DevTools → Application: manifest has no errors; `sw.js` is active.
3. Reload once, go offline, reload again: the app opens.
4. **Upgrade path**: with the old app installed (or its `sw.js` registered),
   deploy the new build and open the site once. It switches to Obol without
   a blank screen, and only the `obol-v3` cache remains.
5. Resize narrow and wide: dock on phones, sidebar from 840 px.

### Phone (installed web app, Android build, iOS)

1. **Data move**: export a backup from the old app, restore it in Obol.
   Plan items, spending and the pay cycle are all there, and "Safe to spend
   today" matches the old app on the same day.
2. **Persistence**: add a spend, close the app fully, reopen. It is there.
3. **Offline**: airplane mode, reopen. The app and fonts load.
4. **Light and dark**: switch the system theme. Both look right, including
   the launch screen; no white flash.
5. **Large text**: largest system text size. Nothing is cut off; the
   keypad and Add button are reachable.
6. **Payday**: on payday, confirm income and start the next cycle; unpaid
   bills carry over.
7. **Backup round trip**: export, clear all data, import. Everything
   returns.
8. **Back button** (Android): goes back through screens and leaves the app
   from Home.

9. **Lock** (Android): turn it on in Settings, close Obol fully and reopen;
   unlock with a fingerprint and with the phone's PIN. Cancel: it stays
   locked and Unlock asks again. Leave for longer than the chosen time and
   come back. Recent apps shows no figures. Export a backup with "Straight
   away" chosen.
10. **Hide amounts**: tap the eye, look through every tab, close and reopen.

## Release gate

Do not tag a release until the automated checks pass, web checks 1–4 and
phone checks 1–4 pass, and `docs/TASKS.md` is updated.
