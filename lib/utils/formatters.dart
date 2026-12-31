class IdFormatters {
  static const List<String> _monthsShort = [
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

  static const List<String> _monthsLong = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _daysShort = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  /// When true, all rupiah() and compactRupiah() outputs are masked for privacy.
  static bool maskAmounts = false;

  /// Formats integer rupiah amount, e.g. 1250000 -> "Rp 1.250.000".
  /// Respects [maskAmounts] (Sensor Saldo).
  static String rupiah(int amount, {bool showSign = false}) {
    if (maskAmounts) return 'Rp ••••••';
    return rupiahRaw(amount, showSign: showSign);
  }

  /// Unmasked rupiah formatter (used for exports and clipboard summaries).
  static String rupiahRaw(int amount, {bool showSign = false}) {
    final isNegative = amount < 0;
    final absVal = amount.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < absVal.length; i++) {
      final posFromEnd = absVal.length - i;
      buffer.write(absVal[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) {
        buffer.write('.');
      }
    }
    final prefix = isNegative
        ? '-Rp '
        : (showSign && amount > 0 ? '+Rp ' : 'Rp ');
    return '$prefix$buffer';
  }

  /// Compact rupiah for chart labels, e.g. 1500000 -> "1,5 jt".
  static String compactRupiah(int amount) {
    if (maskAmounts) return 'Rp •••';
    final absVal = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (absVal >= 1000000000) {
      return '$sign${_oneDecimal(absVal / 1000000000)} M';
    }
    if (absVal >= 1000000) {
      return '$sign${_oneDecimal(absVal / 1000000)} jt';
    }
    if (absVal >= 1000) {
      return '$sign${_oneDecimal(absVal / 1000)} rb';
    }
    return '$sign$absVal';
  }

  static String _oneDecimal(double val) {
    final fixed = val.toStringAsFixed(1);
    if (fixed.endsWith('.0')) {
      return fixed.substring(0, fixed.length - 2);
    }
    return fixed.replaceAll('.', ',');
  }

  static String digitsWithDots(int amount) {
    final absVal = amount.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < absVal.length; i++) {
      final posFromEnd = absVal.length - i;
      buffer.write(absVal[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) {
        buffer.write('.');
      }
    }
    return buffer.toString();
  }

  static int parseRupiahInput(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    return int.tryParse(digits) ?? 0;
  }

  static String shortDate(DateTime date) {
    return '${date.day} ${_monthsShort[date.month - 1]} ${date.year}';
  }

  static String monthYear(DateTime date) {
    return '${_monthsLong[date.month - 1]} ${date.year}';
  }

  static String dayShort(DateTime date) {
    return _daysShort[date.weekday - 1];
  }

  static String groupDateLabel(DateTime date, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Hari Ini, ${shortDate(date)}';
    if (diff == 1) return 'Kemarin, ${shortDate(date)}';
    return '${dayShort(date)}, ${shortDate(date)}';
  }

  static bool isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static bool isSameMonth(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month;
  }
}
