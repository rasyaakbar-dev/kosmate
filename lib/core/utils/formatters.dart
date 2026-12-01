class Formatters {
  /// Formats numeric amount to Indonesian Rupiah representation: e.g. Rp 1.500.000
  static String formatCurrency(num amount) {
    final intVal = amount.round();
    final isNegative = intVal < 0;
    final str = intVal.abs().toString();
    final buffer = StringBuffer();
    int count = 0;

    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i != 0) {
        buffer.write('.');
      }
    }

    final formatted = buffer.toString().split('').reversed.join('');
    return isNegative ? '-Rp $formatted' : 'Rp $formatted';
  }

  /// Formats a date for Indonesian users, e.g. 6 Sep 2026.
  static String formatDate(DateTime? date) {
    if (date == null) return '-';
    return formatShortDate(date);
  }

  /// Formats DateTime to short readable date: e.g. "6 Sep 2026"
  static String formatShortDate(DateTime? date) {
    if (date == null) return '-';
    const months = [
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
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  /// Formats DateTime to month and year only: e.g. "Oktober 2026".
  static String formatMonthYear(DateTime? date) {
    if (date == null) return '-';
    const months = [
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
    return '${months[date.month - 1]} ${date.year}';
  }

  /// Formats DateTime to YYYY-MM-DD for database storage
  static String toDateString(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Formats DateTime with time: YYYY-MM-DD HH:mm
  static String formatDateTime(DateTime? dateTime) {
    if (dateTime == null) return '-';
    final date = formatDate(dateTime);
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$date $hour:$minute';
  }
}
