import 'package:flutter/services.dart';

String formatThousands(num value) {
  final s = value.round().toString();
  final parts = <String>[];
  for (int i = s.length; i > 0; i -= 3) {
    final start = i - 3 < 0 ? 0 : i - 3;
    parts.insert(0, s.substring(start, i));
  }
  return parts.join('.');
}

String formatRupiah(dynamic value) {
  double v = 0;
  if (value is num) v = value.toDouble();
  if (value is String) v = double.tryParse(value) ?? 0;
  final negative = v < 0;
  final formatted = formatThousands(v.abs());
  return '${negative ? '-' : ''}Rp $formatted';
}

class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final normalized = digits.replaceFirst(RegExp(r'^0+'), '');
    final value = normalized.isEmpty ? '0' : normalized;
    final formatted = formatThousands(int.parse(value));

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
