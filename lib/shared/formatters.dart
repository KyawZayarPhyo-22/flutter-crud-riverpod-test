import 'package:flutter/services.dart';

String formatThousands(String value, {bool decimal = false}) {
  final normalized = _normalizeNumber(value, decimal: decimal);
  if (normalized.isEmpty) return '';

  final hasDecimalPoint = decimal && normalized.contains('.');
  final parts = normalized.split('.');
  final groupedInteger = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  if (!hasDecimalPoint) return groupedInteger;
  return '$groupedInteger.${parts.length > 1 ? parts[1] : ''}';
}

String formatPrice(double price) {
  return '${formatThousands(price.toStringAsFixed(2), decimal: true)} MMK';
}

String formatDateTime(DateTime? value) {
  if (value == null) return '—';
  final local = value.toLocal();
  final year = local.year.toString().padLeft(4, '0');
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$year-$month-$day $hour:$minute';
}

class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  const ThousandsSeparatorInputFormatter({this.decimal = false});

  final bool decimal;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final cursorOffset = newValue.selection.isValid
        ? newValue.selection.extentOffset
              .clamp(0, newValue.text.length)
              .toInt()
        : newValue.text.length;
    final rawBeforeCursor = _normalizeNumber(
      newValue.text.substring(0, cursorOffset),
      decimal: decimal,
    );
    final normalized = _normalizeNumber(newValue.text, decimal: decimal);
    final formatted = formatThousands(normalized, decimal: decimal);

    if (!newValue.selection.isCollapsed) {
      return TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }

    final targetCharacterCount = rawBeforeCursor.length;
    var seenCharacters = 0;
    var formattedCursor = 0;
    for (var index = 0; index < formatted.length; index++) {
      if (formatted[index] != ',') seenCharacters++;
      formattedCursor = index + 1;
      if (seenCharacters >= targetCharacterCount) break;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formattedCursor),
    );
  }
}

String _normalizeNumber(String value, {required bool decimal}) {
  final withoutCommas = value.replaceAll(',', '');
  final digitsAndPoint = decimal
      ? withoutCommas.replaceAll(RegExp(r'[^0-9.]'), '')
      : withoutCommas.replaceAll(RegExp(r'[^0-9]'), '');
  if (!decimal) return digitsAndPoint;

  final pointIndex = digitsAndPoint.indexOf('.');
  if (pointIndex < 0) return digitsAndPoint;
  final integerPart = digitsAndPoint.substring(0, pointIndex);
  final decimalPart = digitsAndPoint
      .substring(pointIndex + 1)
      .replaceAll('.', '');
  return '$integerPart.$decimalPart';
}
