import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/format.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// Label above a control, as in the Obol forms.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, required this.child, this.helper, this.repeated = false});

  /// Whether the control already says [text] to screen readers.
  final bool repeated;
  final String text;
  final String? helper;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: EdgeInsets.symmetric(horizontal: context.isWide ? 0 : Space.l),
        child: ExcludeSemantics(
          excluding: repeated,
          child: Text(text, style: Styles.label),
        ),
      ),
      const SizedBox(height: 7),
      child,
      if (helper != null) ...[const SizedBox(height: Space.xs + 2), Note(helper!)],
    ],
  );
}

/// Parses user money input ("1,250.50", "1250") or returns null.
double? parseMoney(String text) {
  final clean = text.replaceAll(',', '').replaceAll(' ', '').trim();
  if (clean.isEmpty) return null;
  final value = double.tryParse(clean);
  return value != null && value.isFinite ? value : null;
}

final _moneyInput = FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'));

class MoneyField extends StatelessWidget {
  const MoneyField({
    super.key,
    required this.label,
    required this.controller,
    this.helper,
    this.errorText,
    this.autofocus = false,
    this.onChanged,
    this.textInputAction = TextInputAction.next,
  });

  final String label;
  final TextEditingController controller;
  final String? helper;
  final String? errorText;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) => FieldLabel(
    label,
    helper: helper,
    child: TextField(
      controller: controller,
      autofocus: autofocus,
      onChanged: onChanged,
      textInputAction: textInputAction,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [_moneyInput],
      style: Styles.body.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      decoration: InputDecoration(
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: Space.l, right: Space.s),
          child: Text('KSh', style: Styles.body.copyWith(color: context.colors.muted)),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        errorText: errorText,
        hintText: '0',
      ),
    ),
  );
}

class TextInput extends StatelessWidget {
  const TextInput({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.errorText,
    this.autofocus = false,
    this.capitalization = TextCapitalization.sentences,
    this.onSubmitted,
    this.maxLength = 80,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? errorText;
  final bool autofocus;
  final TextCapitalization capitalization;
  final ValueChanged<String>? onSubmitted;
  final int maxLength;

  @override
  Widget build(BuildContext context) => FieldLabel(
    label,
    child: TextField(
      controller: controller,
      autofocus: autofocus,
      textCapitalization: capitalization,
      textInputAction: TextInputAction.next,
      onSubmitted: onSubmitted,
      maxLength: maxLength,
      style: Styles.body,
      decoration: InputDecoration(hintText: hint, errorText: errorText, counterText: ''),
    ),
  );
}

/// A tappable field showing a date that opens the date picker.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    required this.today,
    this.helper,
    this.errorText,
    this.placeholder = 'Choose a date',
    this.allowClear = false,
  });

  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;
  final String firstDate;
  final String lastDate;
  final String today;
  final String? helper;
  final String? errorText;
  final String placeholder;
  final bool allowClear;

  Future<void> _pick(BuildContext context) async {
    DateTime asLocal(String d) {
      final p = parseDateKey(d);
      return DateTime(p.year, p.month, p.day);
    }

    var initial = value ?? today;
    if (initial.compareTo(firstDate) < 0) initial = firstDate;
    if (initial.compareTo(lastDate) > 0) initial = lastDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: asLocal(initial),
      firstDate: asLocal(firstDate),
      lastDate: asLocal(lastDate),
      currentDate: asLocal(today),
      helpText: label,
    );
    if (picked != null) onChanged(formatDateKey(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // "Tomorrow" helps; the same date again does not.
    final near = value == null ? '' : formatRelativeDate(value!, today);
    final text = value == null
        ? placeholder
        : near == formatShortDate(value!)
        ? formatLongDate(value!)
        : '${formatLongDate(value!)} · $near';
    return FieldLabel(
      label,
      helper: helper,
      repeated: true,
      child: Semantics(
        container: true,
        button: true,
        label: '$label, ${value == null ? 'not set' : formatLongDate(value!)}',
        onTap: () => _pick(context),
        // The clear button and an error are still read out.
        child: InkWell(
          excludeFromSemantics: true,
          borderRadius: BorderRadius.circular(context.softRadius),
          onTap: () => _pick(context),
          child: InputDecorator(
            isEmpty: false,
            decoration: InputDecoration(
              errorText: errorText,
              suffixIcon: allowClear && value != null
                  ? IconButton(
                      tooltip: 'Clear $label',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => onChanged(null),
                    )
                  : const Icon(Icons.calendar_today_rounded, size: 20),
            ),
            child: ExcludeSemantics(
              child: Text(text, style: Styles.body.copyWith(color: value == null ? c.muted : c.text)),
            ),
          ),
        ),
      ),
    );
  }
}

/// One choice from a list, on a single card.
class ChoiceList<T> extends StatelessWidget {
  const ChoiceList({super.key, required this.options, required this.value, required this.onChanged});
  final List<(T, String, String?)> options;
  final T? value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = context.isWide;
    return RadioGroup<T>(
      groupValue: value,
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
      child: ListGroup(
        indent: 56,
        children: [
          for (final (v, label, detail) in options)
            RadioListTile<T>(
              value: v,
              dense: wide,
              title: Text(label, style: wide ? Styles.bodyStrong.copyWith(fontSize: 14) : Styles.bodyStrong),
              subtitle: detail == null ? null : Text(detail, style: Styles.small.copyWith(color: c.muted)),
              activeColor: c.accent,
            ),
        ],
      ),
    );
  }
}

/// An on/off setting on its own card.
class SwitchCard extends StatelessWidget {
  const SwitchCard({
    super.key,
    required this.title,
    required this.detail,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String detail;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => ListGroup(
    children: [
      SwitchListTile(
        value: value,
        onChanged: onChanged,
        title: Text(title, style: Styles.bodyStrong),
        subtitle: Text(detail, style: Styles.small.copyWith(color: context.colors.muted)),
      ),
    ],
  );
}
