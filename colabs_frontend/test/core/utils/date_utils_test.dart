import 'package:flutter_test/flutter_test.dart';
import 'package:colabs_frontend/core/utils/date_utils.dart';

void main() {
  group('AppDate.nextHalfHour', () {
    test('redondea al siguiente bloque de 30 minutos', () {
      expect(
        AppDate.nextHalfHour(DateTime(2026, 12, 20, 17, 14)),
        DateTime(2026, 12, 20, 17, 30),
      );
      expect(
        AppDate.nextHalfHour(DateTime(2026, 12, 20, 8, 43)),
        DateTime(2026, 12, 20, 9, 0),
      );
      expect(
        AppDate.nextHalfHour(DateTime(2026, 12, 20, 17, 30)),
        DateTime(2026, 12, 20, 18, 0),
      );
      expect(
        AppDate.nextHalfHour(DateTime(2026, 12, 20, 23, 45)),
        DateTime(2026, 12, 21, 0, 0),
      );
      expect(
        AppDate.nextHalfHour(DateTime(2026, 12, 20, 11, 59)),
        DateTime(2026, 12, 20, 12, 0),
      );
    });
  });

  group('AppDate.isFuture', () {
    test('valida si la fecha es futura respecto al momento actual', () {
      final now = DateTime(2026, 12, 20, 17, 29);
      expect(AppDate.isFuture(DateTime(2026, 12, 20, 17, 30), now: now), isTrue);
      expect(AppDate.isFuture(DateTime(2026, 12, 20, 17, 29), now: now), isFalse);
      expect(AppDate.isFuture(DateTime(2026, 12, 20, 17, 0), now: now), isFalse);
    });
  });

  group('AppDate.formatDateOnly', () {
    test('formatea solo la fecha en hora local', () {
      final iso = DateTime(2026, 12, 20, 22, 30).toUtc().toIso8601String();
      final local = DateTime.parse(iso).toLocal();
      final expected =
          '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
      expect(AppDate.formatDateOnly(iso), expected);
    });

    test('convierte UTC a local antes de tomar el día', () {
      const iso = '2026-10-13T01:30:00Z';
      final local = DateTime.parse(iso).toLocal();
      final expected =
          '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
      expect(AppDate.formatDateOnly(iso), expected);
    });

    test('usa la fecha local aunque el instante UTC caiga en otro día', () {
      final lateLocal = DateTime(2026, 10, 12, 23, 30);
      expect(
        AppDate.formatDateOnly(lateLocal.toUtc().toIso8601String()),
        '12/10/2026',
      );

      final yearEndLocal = DateTime(2026, 12, 31, 23, 30);
      expect(
        AppDate.formatDateOnly(yearEndLocal.toUtc().toIso8601String()),
        '31/12/2026',
      );
    });
  });

  group('AppDate.formatScheduled', () {
    test('formatea fecha y hora local con notación 12h', () {
      final iso = DateTime(2026, 12, 20, 22, 30).toUtc().toIso8601String();
      final local = DateTime.parse(iso).toLocal();
      final expectedHour24 = local.hour;
      final hour12 = expectedHour24 % 12 == 0 ? 12 : expectedHour24 % 12;
      final suffix = expectedHour24 >= 12 ? 'p. m.' : 'a. m.';
      final expected =
          '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} • $hour12:${local.minute.toString().padLeft(2, '0')} $suffix';
      expect(AppDate.formatScheduled(iso), expected);
    });
  });

  group('AppDate.timeAgo', () {
    final now = DateTime(2026, 5, 10, 12, 0, 0);

    test('retorna hace un momento para diferencias menores a un minuto', () {
      final iso = DateTime(2026, 5, 10, 11, 59, 30).toUtc().toIso8601String();
      expect(AppDate.timeAgo(iso, now: now), 'hace un momento');
    });

    test('retorna singular para 1 minuto y 1 hora', () {
      final minute = DateTime(2026, 5, 10, 11, 59, 0).toUtc().toIso8601String();
      final hour = DateTime(2026, 5, 10, 11, 0, 0).toUtc().toIso8601String();
      expect(AppDate.timeAgo(minute, now: now), 'hace 1 minuto');
      expect(AppDate.timeAgo(hour, now: now), 'hace 1 hora');
    });

    test('retorna plural para horas y días', () {
      final hours = DateTime(2026, 5, 10, 10, 0, 0).toUtc().toIso8601String();
      final days = DateTime(2026, 5, 8, 12, 0, 0).toUtc().toIso8601String();
      expect(AppDate.timeAgo(hours, now: now), 'hace 2 horas');
      expect(AppDate.timeAgo(days, now: now), 'hace 2 días');
    });

    test('maneja fechas en el futuro como hace un momento', () {
      final future = DateTime(2026, 5, 10, 12, 5, 0).toUtc().toIso8601String();
      expect(AppDate.timeAgo(future, now: now), 'hace un momento');
    });
  });
}
