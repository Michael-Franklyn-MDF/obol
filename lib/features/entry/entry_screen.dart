import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/app_store.dart';
import '../../domain/amount_expression.dart';
import '../../domain/cycle.dart';
import '../../domain/format.dart';
import '../../domain/models.dart';
import '../../ui/store_scope.dart';
import '../../ui/theme/tokens.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/done_button.dart';
import '../../ui/widgets/icons.dart';
import '../../ui/widgets/tick_arc.dart';
import 'keypad.dart';

/// Add or edit an expense, or record income received, with a keypad that
/// accepts simple sums. A new entry's draft survives leaving the screen.
class EntryScreen extends StatefulWidget {
  const EntryScreen({super.key, this.income = false, this.editId});
  final bool income;
  final String? editId;

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  late final AppStore _store = context.storeRead;
  final _note = TextEditingController();
  final _keypadFocus = FocusNode(debugLabel: 'keypad');
  String _expression = '';
  String _category = 'cat-food';
  late String _date = _store.today;
  DailySpend? _editing;
  String? _error;
  bool _restoredDraft = false;

  /// Saved and about to close: the numbers already include this entry.
  bool _saved = false;
  String _initialSignature = '';

  bool get _isEdit => _editing != null;

  @override
  void initState() {
    super.initState();
    final categories = _store.state.categories;
    if (!categories.any((c) => c.id == _category)) _category = categories.first.id;

    if (widget.editId != null) {
      for (final x in _store.state.dailySpend) {
        if (x.id == widget.editId) _editing = x;
      }
      if (_editing != null) {
        _expression = formatNumber(_editing!.amount).replaceAll(',', '');
        _category = _editing!.category;
        _date = _editing!.date;
        _note.text = _editing!.note;
      }
    } else if (_store.draft case final draft?
        when draft.isIncome == widget.income && draft.editingId == null) {
      _expression = draft.expression;
      _category = categories.any((c) => c.id == draft.category) ? draft.category : _category;
      _date = draft.date ?? _date;
      _note.text = draft.note;
      _restoredDraft = draft.isDirty;
    }
    _initialSignature = _signature;
    _note.addListener(_persistDraft);
  }

  @override
  void dispose() {
    _note.dispose();
    _keypadFocus.dispose();
    super.dispose();
  }

  String get _signature => '$_expression|$_category|$_date|${_note.text}';

  void _persistDraft() {
    if (_saved || _isEdit || widget.editId != null) return;
    _store.setDraft(
      EntryDraft(
        expression: _expression,
        category: _category,
        date: _date,
        note: _note.text,
        isIncome: widget.income,
      ),
    );
  }

  void _onKey(String key) {
    if (_saved) return;
    setState(() {
      _expression = applyKey(_expression, key);
      _error = null;
    });
    _persistDraft();
  }

  double? get _value {
    if (_expression.isEmpty) return null;
    final complete = isIncompleteExpression(_expression)
        ? _expression.substring(0, _expression.length - 1)
        : _expression;
    return complete.isEmpty ? null : evaluateAmount(complete);
  }

  bool get _hasOperator =>
      RegExp('[$plus$minus$times$divide]').hasMatch(_expression.replaceFirst(RegExp('^-'), ''));

  /// Saves at once; the button then shows it worked and closes the screen.
  bool _save() {
    final amount = _value;
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return false;
    }
    if (widget.income) {
      _store.recordIncome(amount: amount, date: _date, note: _note.text);
    } else {
      _store.saveSpend(id: _editing?.id, amount: amount, category: _category, date: _date, note: _note.text);
    }
    if (!_isEdit) _store.setDraft(null);
    setState(() => _saved = true);
    return true;
  }

  void _delete() {
    final entry = _editing!;
    final messenger = ScaffoldMessenger.of(context);
    final before = _store.deleteSpend(entry.id);
    _close();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Expense of ${formatMoney(entry.amount)} deleted'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(label: 'Undo', onPressed: () => _store.restore(before)),
      ),
    );
  }

  void _close() => context.canPop() ? context.pop() : context.go('/home');

  void _clearDraft() {
    setState(() {
      _expression = '';
      _note.clear();
      _date = _store.today;
      _restoredDraft = false;
    });
    _store.setDraft(null);
  }

  Future<void> _onBack() async {
    if (_isEdit && _signature != _initialSignature) {
      final discard = await confirmAction(
        context,
        title: 'Discard changes?',
        message: 'Your changes to this expense haven’t been saved.',
        confirmLabel: 'Discard',
        cancelLabel: 'Keep editing',
      );
      if (!discard || !mounted) return;
    }
    _close();
  }

  /// What saving would do to today's numbers: in words (null when there is
  /// nothing useful to say: no amount yet, no cycle, or another day), whether
  /// that is a warning, and the safe amount it would leave.
  ({String? text, bool over, double? after}) _impact(AppStore store, double? value) {
    const none = (text: null, over: false, after: null);
    if (value == null || value <= 0 || !store.hasCycle) return none;
    final a = store.allowanceToday;
    if (a.expired) return none;
    if (_saved) {
      if (widget.income) return (text: '${formatMoney(a.free)} free until payday', over: false, after: null);
      if (_date != store.today) return none;
      return a.safe >= 0
          ? (text: '${formatMoney(a.safe)} safe today', over: false, after: null)
          : (text: '${formatMoney(-a.safe)} over today’s allowance', over: true, after: null);
    }
    if (widget.income) {
      return (text: 'Free until payday becomes ${formatMoney(a.free + value)}', over: false, after: null);
    }
    if (_date != store.today) return none;
    // Today's number as it will be once saved, so an edit that moves an
    // older expense to today counts its old amount correctly.
    final after = safeAfterSaving(
      store.state,
      store.today,
      DailySpend(id: _editing?.id ?? '_preview', amount: value, category: _category, date: store.today),
    );
    return after >= 0
        ? (text: 'Leaves ${formatMoney(after)} safe today', over: false, after: after)
        : (text: 'Goes ${formatMoney(-after)} over today’s allowance', over: true, after: after);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final c = context.colors;
    final cycle = store.state.cycle;
    final title = widget.income ? 'Record income' : (_isEdit ? 'Edit expense' : 'Add expense');
    final value = _value;
    final firstDate = widget.income && cycle != null ? cycle.start : '2000-01-01';
    final dirtyEdit = !_saved && _isEdit && _signature != _initialSignature;
    final wide = context.isWide;

    if (widget.editId != null && _editing == null) {
      return PageFrame(
        title: 'Expense not found',
        children: [Text('It may have been deleted.', style: Styles.body.copyWith(color: c.muted))],
      );
    }

    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final height = MediaQuery.sizeOf(context).height;
    final a = store.allowanceToday;
    final (:text, :over, :after) = _impact(store, value);
    final amount = _AmountDisplay(
      value: value,
      expression: _hasOperator ? _expression : null,
      error: _error,
      impact: text,
      over: over,
    );
    final date = _DatePill(
      date: _date,
      today: store.today,
      firstDate: firstDate,
      onChanged: (d) {
        setState(() => _date = d);
        _persistDraft();
      },
    );
    final heading = Semantics(
      header: true,
      child: Text(title, maxLines: 1, style: Styles.headline.copyWith(color: wide ? c.text : c.onHero)),
    );

    final panel = HeroPanel(
      padding: const EdgeInsets.fromLTRB(0, Space.m, 0, Space.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            child: Row(
              children: [
                if (!wide) HeroIconButton(icon: Icons.close_rounded, tooltip: 'Cancel', onPressed: _onBack),
                const SizedBox(width: Space.s),
                Expanded(
                  child: wide ? const SizedBox.shrink() : FittedBox(fit: BoxFit.scaleDown, child: heading),
                ),
                const SizedBox(width: Space.s),
                ConstrainedBox(constraints: const BoxConstraints(maxWidth: 140), child: date),
                if (_isEdit) ...[
                  const SizedBox(width: Space.s),
                  HeroIconButton(
                    icon: Icons.delete_outline_rounded,
                    tooltip: 'Delete expense',
                    onPressed: _delete,
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 140),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.xl, vertical: Space.xs),
                // The gauge is about today; other days and income have none.
                child:
                    widget.income ||
                        large ||
                        !store.hasCycle ||
                        a.expired ||
                        a.daily <= 0 ||
                        _date != store.today
                    ? Center(
                        child: FittedBox(fit: BoxFit.scaleDown, child: amount),
                      )
                    : TickArc(
                        value: a.safe / a.daily,
                        after: after == null ? null : after / a.daily,
                        child: amount,
                      ),
              ),
            ),
          ),
          if (!widget.income)
            _CategoryPills(
              categories: store.state.categories,
              selected: _category,
              onSelected: (id) {
                setState(() => _category = id);
                _persistDraft();
              },
            ),
        ],
      ),
    );

    return PopScope(
      canPop: !dirtyEdit,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: AbsorbPointer(
        absorbing: _saved,
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Focus(
                  focusNode: _keypadFocus,
                  autofocus: true,
                  onKeyEvent: (node, event) {
                    final key = keyForEvent(event);
                    if (key == null) return KeyEventResult.ignored;
                    _onKey(key);
                    return KeyEventResult.handled;
                  },
                  child: CustomScrollView(
                    slivers: [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        // Desktop: a form of comfortable height, centred in the
                        // pane, rather than stretched down a tall window.
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxHeight: wide ? 680 : double.infinity),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(Space.s, Space.xs, Space.s, Space.m),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (wide)
                                    Row(
                                      children: [
                                        BackLink(label: 'Cancel', onPressed: _onBack),
                                        const Spacer(),
                                        if (ToolbarTitle.of(context) != title) heading,
                                      ],
                                    ),
                                  Expanded(child: panel),
                                  const SizedBox(height: Space.s),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: Space.m),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        if (_restoredDraft)
                                          Align(
                                            alignment: AlignmentDirectional.centerStart,
                                            child: ActionChip(
                                              avatar: const Icon(Icons.close_rounded, size: 16),
                                              label: const Text('Clear draft'),
                                              onPressed: _clearDraft,
                                            ),
                                          ),
                                        TextField(
                                          controller: _note,
                                          maxLength: 120,
                                          textCapitalization: TextCapitalization.sentences,
                                          style: Styles.body,
                                          decoration: InputDecoration(
                                            isDense: true,
                                            counterText: '',
                                            hintText: widget.income
                                                ? 'Where it came from (optional)'
                                                : 'Note (optional)',
                                            contentPadding: const EdgeInsets.symmetric(
                                              horizontal: Space.l,
                                              vertical: 13,
                                            ),
                                          ),
                                          onSubmitted: (_) => _keypadFocus.requestFocus(),
                                        ),
                                        const SizedBox(height: Space.s),
                                        SizedBox(
                                          height: wide ? 260 : (height * 0.37).clamp(212.0, 330.0),
                                          child: AmountKeypad(onKey: _onKey),
                                        ),
                                        const SizedBox(height: Space.s),
                                        DoneButton(
                                          style: FilledButton.styleFrom(minimumSize: const Size(48, 56)),
                                          onSave: _save,
                                          onDone: _close,
                                          doneLabel: widget.income
                                              ? 'Income recorded'
                                              : (_isEdit ? 'Expense updated' : 'Expense added'),
                                          label: widget.income
                                              ? 'Record income'
                                              : _isEdit
                                              ? 'Save changes'
                                              : (value != null && value > 0
                                                    ? 'Save ${formatMoney(value, show: true)}'
                                                    : 'Add expense'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AmountDisplay extends StatelessWidget {
  const _AmountDisplay({
    required this.value,
    required this.expression,
    required this.error,
    required this.impact,
    required this.over,
  });
  final double? value;
  final String? expression;
  final String? error;
  final String? impact;

  /// Whether [impact] is a warning.
  final bool over;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final note = error ?? impact;
    return Semantics(
      liveRegion: true,
      label:
          'Amount ${formatMoney(value ?? 0, show: true)}${expression != null ? ', from $expression' : ''}'
          '${note != null ? '. ${spoken(note)}' : ''}',
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 20),
              child: expression == null
                  ? null
                  : Text('$expression =', style: Styles.small.copyWith(color: c.heroMuted), maxLines: 1),
            ),
            // A very long amount shrinks by itself, not the words with it.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: MoneyText(
                value ?? 0,
                show: true,
                style: money(60),
                color: value == null ? c.heroMuted : c.onHero,
                symbolColor: c.heroMuted,
              ),
            ),
            const SizedBox(height: Space.xs),
            // The error, or what saving would leave, in one slot.
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 22),
              child: note == null
                  ? null
                  : Text(
                      note,
                      style: Styles.label.copyWith(
                        fontSize: 14,
                        color: error != null || over ? c.heroDanger : c.pop,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryPills extends StatelessWidget {
  const _CategoryPills({required this.categories, required this.selected, required this.onSelected});
  final List<Category> categories;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.6,
    child: SizedBox(
      height: 48,
      child: ShaderMask(
        shaderCallback: (rect) => const LinearGradient(
          colors: [Colors.black, Colors.black, Colors.transparent],
          stops: [0, 0.9, 1],
        ).createShader(rect),
        blendMode: BlendMode.dstIn,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.xl, 0),
          children: [
            for (final cat in categories) ...[
              HeroPill(
                icon: iconForCategory(cat),
                label: cat.name,
                selected: cat.id == selected,
                dark: true,
                onTap: () => onSelected(cat.id),
              ),
              const SizedBox(width: Space.s),
            ],
            HeroPill(
              icon: Icons.tune_rounded,
              label: 'Manage',
              dark: true,
              onTap: () => context.push('/settings/categories'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DatePill extends StatelessWidget {
  const _DatePill({
    required this.date,
    required this.today,
    required this.firstDate,
    required this.onChanged,
  });
  final String date;
  final String today;
  final String firstDate;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => HeroPill(
    label: formatRelativeDate(date, today),
    semanticLabel: 'Date, ${formatLongDate(date)}. Change date',
    onTap: () async {
      DateTime asLocal(String d) => DateTime.parse(d);
      final picked = await showDatePicker(
        context: context,
        initialDate: asLocal(date),
        firstDate: asLocal(firstDate),
        lastDate: asLocal(today),
        currentDate: asLocal(today),
        helpText: 'Date',
      );
      if (picked != null) {
        onChanged(
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}'
          '-${picked.day.toString().padLeft(2, '0')}',
        );
      }
    },
  );
}
