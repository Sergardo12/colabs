class AppDate {
  AppDate._();

  static final RegExp _hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$');

  /// Instante del API (UTC) -> hora local del dispositivo.
  static DateTime fromApi(String iso) {
    final s = _hasZone.hasMatch(iso) ? iso : '${iso}Z';
    return DateTime.parse(s).toLocal();
  }

  static DateTime? tryFromApi(String? iso) =>
      iso == null ? null : fromApi(iso);

  /// Instante local -> UTC ISO 8601 para enviar al API.
  static String toApi(DateTime d) => d.toUtc().toIso8601String();

  static DateTime nextHalfHour(DateTime now) {
    final base = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    final minute = base.minute;
    final addMinutes = minute < 30 ? (30 - minute) : (60 - minute);
    final next = base.add(Duration(minutes: addMinutes == 0 ? 30 : addMinutes));
    return DateTime(next.year, next.month, next.day, next.hour, next.minute);
  }

  static bool isFuture(DateTime value, {DateTime? now}) {
    return value.isAfter(now ?? DateTime.now());
  }

  static String formatDateOnly(String iso) {
    final d = fromApi(iso);
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    final year = d.year.toString();
    return '$day/$month/$year';
  }

  static String formatScheduled(String iso) {
    final d = fromApi(iso);
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    final year = d.year.toString();
    final hour24 = d.hour;
    final minute = d.minute.toString().padLeft(2, '0');
    final isPm = hour24 >= 12;
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final suffix = isPm ? 'p. m.' : 'a. m.';
    return '$day/$month/$year • $hour12:$minute $suffix';
  }

  static String hhmm(String iso) {
    final d = fromApi(iso);
    return '${d.hour.toString().padLeft(2, '0')}:'
        '${d.minute.toString().padLeft(2, '0')}';
  }

  static String timeAgo(String iso, {DateTime? now}) {
    final date = fromApi(iso);
    final reference = now ?? DateTime.now();
    final diff = reference.difference(date);
    if (diff.isNegative) return 'hace un momento';
    if (diff.inSeconds < 60) return 'hace un momento';
    if (diff.inMinutes < 60) {
      final minutes = diff.inMinutes;
      return minutes == 1 ? 'hace 1 minuto' : 'hace $minutes minutos';
    }
    if (diff.inHours < 24) {
      final hours = diff.inHours;
      return hours == 1 ? 'hace 1 hora' : 'hace $hours horas';
    }
    if (diff.inDays < 30) {
      final days = diff.inDays;
      return days == 1 ? 'hace 1 día' : 'hace $days días';
    }
    if (diff.inDays < 365) {
      final months = (diff.inDays / 30).floor();
      return months == 1 ? 'hace 1 mes' : 'hace $months meses';
    }
    final years = (diff.inDays / 365).floor();
    return years == 1 ? 'hace 1 año' : 'hace $years años';
  }
}
