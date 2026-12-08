import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';

class AppTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool numeric;
  final bool decimal;
  final String? prefix;
  final String? suffix;
  final bool required;
  final int maxLines;
  final int? maxLength;
  final String? Function(String?)? extraValidator;
  final ValueChanged<String>? onChanged;

  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.numeric = false,
    this.decimal = false,
    this.prefix,
    this.suffix,
    this.required = false,
    this.maxLines = 1,
    this.maxLength,
    this.extraValidator,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      maxLength: maxLength,
      onChanged: onChanged,
      keyboardType: numeric
          ? TextInputType.numberWithOptions(decimal: decimal)
          : TextInputType.text,
      inputFormatters: numeric
          ? [
              FilteringTextInputFormatter.allow(
                  decimal ? RegExp(r'[0-9.,]') : RegExp(r'[0-9]')),
            ]
          : null,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        prefixText: prefix == null ? null : '$prefix ',
        suffixText: suffix,
        counterText: '',
      ),
      validator: (v) {
        if (required && (v == null || v.trim().isEmpty)) {
          return '$label wajib diisi';
        }
        return extraValidator?.call(v);
      },
    );
  }
}

/// Parsing angka bulat dari input (abaikan titik pemisah ribuan).
int? parseInt(String? s) {
  if (s == null || s.trim().isEmpty) return null;
  return int.tryParse(s.replaceAll('.', '').replaceAll(',', '').trim());
}

/// Parsing desimal; koma atau titik sebagai pemisah desimal.
double? parseDouble(String? s) {
  if (s == null || s.trim().isEmpty) return null;
  return double.tryParse(s.replaceAll(',', '.').trim());
}

class DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;

  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: value ?? DateTime.now(),
          firstDate: firstDate ?? DateTime(2000),
          lastDate: lastDate ?? DateTime(2100),
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 20),
        ),
        child: Text(value == null ? 'Pilih tanggal' : formatDate(value!)),
      ),
    );
  }
}

/// Kontrol segmen bergaya pill (seperti tab "Serviced / Top-up" di referensi).
class PillSegments<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  const PillSegments({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFF12161C),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFF2A313B)),
      ),
      child: Row(
        children: [
          for (final (v, label) in options)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(v),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: v == value
                        ? const Color(0xFF4A9BDC)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: v == value ? Colors.white : const Color(0xFF9AA4B2),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
