import 'package:flutter/material.dart'
    show
        DatePickerThemeData,
        DefaultMaterialLocalizations,
        TextButtonThemeData,
        Theme,
        ThemeData,
        TimeOfDay,
        TimePickerThemeData,
        showDatePicker,
        showTimePicker;
import 'package:flutter/widgets.dart';

import '../../core/theme/token_scope.dart';
import '../../core/theme/tokens.dart';
import '../../core/time/date_utils.dart';
import 'picker_field.dart';

/// The only Material surfaces allowed by PLAN.md 3: `showDatePicker` and
/// `showTimePicker`, themed entirely from the tokens.
class Pickers {
  const Pickers._();

  static ThemeData theme(CalyxTokens t) {
    final base = ThemeData(brightness: t.isDark ? Brightness.dark : Brightness.light);
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: t.accent,
        onPrimary: t.onAccent,
        surface: t.surface,
        onSurface: t.text,
        secondary: t.accent,
        tertiary: t.accent,
        outline: t.line,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: t.surface,
        headerBackgroundColor: t.accent,
        headerForegroundColor: t.onAccent,
        dayForegroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? t.onAccent : t.text),
        dayBackgroundColor:
            WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? t.accent : null),
        todayForegroundColor: WidgetStatePropertyAll<Color>(t.accent),
        todayBorder: BorderSide(color: t.accent),
        yearForegroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? t.onAccent : t.text),
        yearBackgroundColor:
            WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? t.accent : null),
        dividerColor: t.hair,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.rLg)),
        surfaceTintColor: const Color(0x00000000),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: t.surface,
        dialBackgroundColor: t.surface2,
        hourMinuteColor: t.surface2,
        hourMinuteTextColor: t.text,
        dayPeriodColor: t.accentSoft,
        dayPeriodTextColor: t.text,
        dialHandColor: t.accent,
        dialTextColor: t.text,
        entryModeIconColor: t.muted,
        hourMinuteShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.rMd)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(t.rLg)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: base.textButtonTheme.style?.copyWith(
          foregroundColor: WidgetStatePropertyAll<Color>(t.accent),
        ),
      ),
    );
  }

  static Future<String?> date(BuildContext context, {String? initial, String? first, String? last}) async {
    final t = context.t;
    final now = DateTime.now();
    final start = first != null ? pd(first) : DateTime(now.year - 5, 1, 1);
    final end = last != null ? pd(last) : DateTime(now.year + 10, 12, 31);
    var selected = initial != null && initial.isNotEmpty ? pd(initial) : now;
    if (selected.isBefore(start)) selected = start;
    if (selected.isAfter(end)) selected = end;
    final picked = await showDatePicker(
      context: context,
      initialDate: selected,
      firstDate: start,
      lastDate: end,
      builder: (context, child) => Localizations(
        locale: const Locale('en', 'US'),
        delegates: const <LocalizationsDelegate<dynamic>>[
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        child: Theme(data: theme(t), child: child!),
      ),
    );
    return picked == null ? null : ymd(picked);
  }

  static Future<String?> time(BuildContext context, {String? initial}) async {
    final t = context.t;
    final base = initial != null && initial.isNotEmpty ? minOf(initial) : minOf(fmtNow());
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: base ~/ 60, minute: base % 60),
      builder: (context, child) => Localizations(
        locale: const Locale('en', 'US'),
        delegates: const <LocalizationsDelegate<dynamic>>[
          DefaultMaterialLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        child: Theme(data: theme(t), child: child!),
      ),
    );
    if (picked == null) return null;
    return hm(picked.hour * 60 + picked.minute);
  }

  static String fmtNow() {
    final n = DateTime.now();
    return '${pad2(n.hour)}:${pad2(n.minute)}';
  }
}

/// Date and time rows used by the composer, rendered as `.inp` fields.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.display,
    this.first,
    this.last,
  });
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final String? display;
  final String? first;
  final String? last;

  @override
  Widget build(BuildContext context) {
    return Fld(
      label: label,
      child: PickerInp(
        kind: 'date',
        value: display ?? value,
        placeholder: 'Pick a date',
        onTap: () async {
          final k = await Pickers.date(context, initial: value, first: first, last: last);
          if (k != null) onChanged(k);
        },
      ),
    );
  }
}

class TimeField extends StatelessWidget {
  const TimeField({super.key, required this.label, required this.value, required this.onChanged, this.display});
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final String? display;

  @override
  Widget build(BuildContext context) {
    return Fld(
      label: label,
      child: PickerInp(
        kind: 'time',
        value: display ?? value,
        placeholder: 'Pick a time',
        onTap: () async {
          final k = await Pickers.time(context, initial: value);
          if (k != null) onChanged(k);
        },
      ),
    );
  }
}
