import 'package:intl/intl.dart';

class FormatRupiah {
  const FormatRupiah._();

  static final NumberFormat _decimalFormat = NumberFormat('#,##0', 'id_ID');

  static String format(num amount, {bool withSymbol = true}) {
    final isNegative = amount < 0;
    final formatted = _decimalFormat.format(amount.abs().round());
    final prefix = withSymbol ? 'Rp ' : '';
    return isNegative ? '-$prefix$formatted' : '$prefix$formatted';
  }

  static String compact(num amount) {
    final isNegative = amount < 0;
    final abs = amount.abs().toDouble();
    String text;
    if (abs >= 1000000000) {
      text = 'Rp ${(abs / 1000000000).toStringAsFixed(1).replaceAll('.', ',')} M';
    } else if (abs >= 1000000) {
      text = 'Rp ${(abs / 1000000).toStringAsFixed(1).replaceAll('.', ',')} jt';
    } else if (abs >= 1000) {
      text = 'Rp ${(abs / 1000).toStringAsFixed(0)} rb';
    } else {
      text = 'Rp ${abs.round()}';
    }
    return isNegative ? '-$text' : text;
  }

  static String formatQuantity(num value, [String? unit]) {
    final bool isWhole = value == value.roundToDouble();
    final numberText = isWhole
        ? _decimalFormat.format(value.round())
        : value.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
    if (unit == null || unit.trim().isEmpty) return numberText;
    return '$numberText ${unit.trim()}';
  }

  static String formatDate(DateTime date) {
    final months = const [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}';
  }

  static String formatDateTime(DateTime date) {
    final time =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    return '${formatDate(date)}, $time';
  }

  static String formatApiDate(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }
}
