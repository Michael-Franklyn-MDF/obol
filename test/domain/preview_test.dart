import 'package:flutter_test/flutter_test.dart';
import 'package:obol/data/app_store.dart';
import 'package:obol/data/storage.dart';
import 'package:obol/domain/cycle.dart';
import 'package:obol/domain/models.dart';

void main() {
  // A cycle that starts on 10 Nov, with lunch bought that day.
  var day = '2026-11-10';
  late AppStore store;
  late String lunchId;

  setUp(() {
    day = '2026-11-10';
    store = AppStore(store: MemoryStore(), clock: () => day);
    store.saveCycle(
      const CycleSetup(
        nextPayday: '2026-11-28',
        frequency: Frequency.monthly,
        expectedIncome: 60000,
        balance: 50000,
        reserveBills: true,
      ),
    );
    store.saveSpend(amount: 1800, category: 'cat-food', date: '2026-11-10');
    lunchId = store.state.dailySpend.single.id;
    day = '2026-11-12';
  });

  test('previewing a new expense matches the saved result', () {
    final preview = safeAfterSaving(
      store.state,
      day,
      const DailySpend(id: '_preview', amount: 500, category: 'cat-food', date: '2026-11-12'),
    );
    store.saveSpend(amount: 500, category: 'cat-food', date: '2026-11-12');
    expect(preview, store.allowanceToday.safe);
  });

  test('moving an older expense to today counts its old amount', () {
    final before = store.allowanceToday.safe;
    final preview = safeAfterSaving(
      store.state,
      day,
      DailySpend(id: lunchId, amount: 1800, category: 'cat-food', date: '2026-11-12'),
    );
    store.saveSpend(id: lunchId, amount: 1800, category: 'cat-food', date: '2026-11-12');
    expect(preview, store.allowanceToday.safe);
    // The old preview subtracted the amount from today's number and nothing
    // more, so it showed less than the saved result.
    expect(preview, greaterThan(before - 1800));
  });
}
