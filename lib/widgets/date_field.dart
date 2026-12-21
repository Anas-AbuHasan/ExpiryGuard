import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../services/expiry_service.dart';

/// Tap-to-pick date field storing an ISO `YYYY-MM-DD` string.
class DateField extends FormField<String> {
  DateField({
    super.key,
    required String label,
    required IconData icon,
    String? initialIso,
    super.validator,
    ValueChanged<String?>? onChanged,
    DateTime? firstDate,
    DateTime? lastDate,
  }) : super(
         initialValue: initialIso,
         builder: (state) {
           final context = state.context;
           final iso = state.value;
           Future<void> pick() async {
             final parsed = IsoDate.parse(iso);
             final now = DateTime.now();
             final initial = parsed == null
                 ? DateTime(now.year, now.month, now.day)
                 : DateTime(parsed.year, parsed.month, parsed.day);
             final picked = await showDatePicker(
               context: context,
               initialDate: initial,
               firstDate: firstDate ?? DateTime(2000),
               lastDate: lastDate ?? DateTime(2100),
               helpText: S.selectDate,
               cancelText: S.cancel,
               confirmText: S.confirm,
             );
             if (picked != null && state.mounted) {
               // Only year/month/day are used, so no timezone shift occurs.
               final value = IsoDate.format(picked);
               state.didChange(value);
               onChanged?.call(value);
             }
           }

           return InkWell(
             borderRadius: BorderRadius.circular(14),
             onTap: pick,
             child: InputDecorator(
               decoration: InputDecoration(
                 labelText: label,
                 prefixIcon: Icon(icon),
                 suffixIcon: const Icon(Icons.calendar_month_outlined),
                 errorText: state.errorText,
               ),
               child: Text(
                 iso == null ? S.selectDate : S.formatIsoDate(iso),
                 style: TextStyle(
                   color: iso == null
                       ? Theme.of(context).hintColor
                       : Theme.of(context).colorScheme.onSurface,
                 ),
               ),
             ),
           );
         },
       );
}
