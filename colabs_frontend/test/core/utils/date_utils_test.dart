import 'package:flutter_test/flutter_test.dart';
import 'package:colabs_frontend/core/utils/date_utils.dart';

void main() {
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
