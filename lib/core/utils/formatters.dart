/// Helper pemformatan lokal Indonesia yang aman tanpa membutuhkan inisialisasi
/// locale eksternal (`initializeDateFormatting`), sehingga bebas `LocaleDataException`.
abstract final class AppFormatters {
  static const List<String> _monthsShortId = <String>[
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

  /// Memformat nominal angka ke format Rupiah dengan pemisah titik ribuan Indonesia.
  ///
  /// Contoh:
  /// - `formatRupiah(25000)` -> `'Rp 25.000'`
  /// - `formatRupiah(25000, withSymbol: false)` -> `'25.000'`
  /// - `formatRupiah(-5000)` -> `'-Rp 5.000'`
  static String formatRupiah(num value, {bool withSymbol = true}) {
    final isNegative = value < 0;
    final rounded = value.abs().round();
    final grouped = _groupThousandsWithDot(rounded);
    final prefix = withSymbol ? 'Rp ' : '';
    return isNegative ? '-$prefix$grouped' : '$prefix$grouped';
  }

  /// Memformat kuantitas stok + satuan, membuang `.0` jika bilangan bulat.
  ///
  /// Contoh:
  /// - `formatStock(150.0, 'ml')` -> `'150 ml'`
  /// - `formatStock(12.5, 'gr')` -> `'12.5 gr'`
  /// - `formatStock(2500, 'gr')` -> `'2.500 gr'`
  static String formatStock(num value, String unit) {
    final cleanUnit = unit.trim();
    final numString = _formatCleanDecimal(value);
    return cleanUnit.isEmpty ? numString : '$numString $cleanUnit';
  }

  /// Memformat [DateTime] menjadi format tanggal & jam Indonesia yang ringkas.
  ///
  /// Contoh: `'31 Des 2026, 15:45'`.
  static String formatDateTimeId(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = _monthsShortId[local.month - 1];
    final year = local.year;
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day $month $year, $hour:$minute';
  }

  static String _groupThousandsWithDot(int value) {
    final digits = value.toString();
    if (digits.length <= 3) return digits;

    final buffer = StringBuffer();
    final firstGroupLen = digits.length % 3;
    var index = 0;

    if (firstGroupLen > 0) {
      buffer.write(digits.substring(0, firstGroupLen));
      index = firstGroupLen;
    }

    while (index < digits.length) {
      if (buffer.isNotEmpty) buffer.write('.');
      buffer.write(digits.substring(index, index + 3));
      index += 3;
    }
    return buffer.toString();
  }

  static String _formatCleanDecimal(num value) {
    final isNegative = value < 0;
    final absVal = value.abs();

    if (absVal == absVal.truncateToDouble()) {
      final formattedInt = _groupThousandsWithDot(absVal.toInt());
      return isNegative ? '-$formattedInt' : formattedInt;
    }

    final fixed = absVal.toStringAsFixed(2);
    final trimmed = fixed
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');

    final parts = trimmed.split('.');
    final intPart = int.tryParse(parts[0]) ?? 0;
    final groupedInt = _groupThousandsWithDot(intPart);
    final result = parts.length == 2 ? '$groupedInt.${parts[1]}' : groupedInt;
    return isNegative ? '-$result' : result;
  }
}

/// Fungsi top-level praktis untuk [AppFormatters.formatRupiah].
String formatRupiah(num value, {bool withSymbol = true}) =>
    AppFormatters.formatRupiah(value, withSymbol: withSymbol);

/// Fungsi top-level praktis untuk [AppFormatters.formatStock].
String formatStock(num value, String unit) =>
    AppFormatters.formatStock(value, unit);

/// Fungsi top-level praktis untuk [AppFormatters.formatDateTimeId].
String formatDateTimeId(DateTime date) => AppFormatters.formatDateTimeId(date);
