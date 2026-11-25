// Pure Dart formatters without external package dependencies

class Fmt {
  Fmt._();

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  static String usd(double v) {
    final sign = v < 0 ? '-' : '';
    final absV = v.abs();
    final parts = absV.toStringAsFixed(2).split('.');
    final whole = _addCommas(parts[0]);
    return '$sign\$$whole.${parts[1]}';
  }

  static String zwg(double v) {
    final sign = v < 0 ? '-' : '';
    final absV = v.abs();
    final parts = absV.toStringAsFixed(2).split('.');
    final whole = _addCommas(parts[0]);
    return '${sign}ZWG $whole.${parts[1]}';
  }

  static String _addCommas(String digits) {
    if (digits.length <= 3) return digits;
    final buffer = StringBuffer();
    final offset = digits.length % 3;
    if (offset > 0) {
      buffer.write(digits.substring(0, offset));
      if (digits.length > offset) buffer.write(',');
    }
    for (int i = offset; i < digits.length; i += 3) {
      buffer.write(digits.substring(i, i + 3));
      if (i + 3 < digits.length) buffer.write(',');
    }
    return buffer.toString();
  }

  static String date(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final mon = _months[d.month - 1];
    return '$day $mon ${d.year}';
  }

  static String dateShort(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final mon = _months[d.month - 1];
    return '$day $mon';
  }

  static String time(DateTime d) {
    final hour = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '$hour:$min';
  }

  static String dateTime(DateTime d) {
    return '${date(d)} · ${time(d)}';
  }

  static String qty(double v, {bool isWeighed = false}) =>
      isWeighed ? v.toStringAsFixed(3) : v.toStringAsFixed(0);

  static String percent(double v) => '${v.toStringAsFixed(1)}%';

  static String compact(double v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}K';
    return v.toStringAsFixed(0);
  }
}
