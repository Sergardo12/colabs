import 'package:colabs_frontend/features/service_history/models/service_history_item.dart';
import 'package:colabs_frontend/features/service_history/models/service_history_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ServiceHistoryLabels.dayHeader', () {
    test('usa el mes en minúsculas sin año cuando coincide con el año UTC', () {
      final header = ServiceHistoryLabels.dayHeader(
        DateTime.utc(2026, 1, 24),
        nowUtc: DateTime.utc(2026, 6, 1),
      );

      expect(header, '24 ene');
    });

    test('agrega el año cuando difiere del año UTC actual', () {
      final header = ServiceHistoryLabels.dayHeader(
        DateTime.utc(2025, 12, 24),
        nowUtc: DateTime.utc(2026, 6, 1),
      );

      expect(header, '24 dic 2025');
    });

    test('no rellena con cero el día', () {
      final header = ServiceHistoryLabels.dayHeader(
        DateTime.utc(2026, 12, 5),
        nowUtc: DateTime.utc(2026, 6, 1),
      );

      expect(header, '5 dic');
    });
  });

  group('ServiceHistoryLabels.price', () {
    test('formatea con dos decimales usando punto', () {
      expect(ServiceHistoryLabels.price(10), 'S/ 10.00');
      expect(ServiceHistoryLabels.price(16.5), 'S/ 16.50');
      expect(ServiceHistoryLabels.price(0), 'S/ 0.00');
    });
  });

  group('ServiceHistoryLabels.cancellationText', () {
    test('demandante cancelado por demandante', () {
      expect(
        ServiceHistoryLabels.cancellationText(
          viewerRole: ServiceHistoryViewerRole.demandante,
          cancelledBy: ServiceHistoryCancelledBy.demandante,
        ),
        'Tu cancelaste',
      );
    });

    test('demandante cancelado por colaborador', () {
      expect(
        ServiceHistoryLabels.cancellationText(
          viewerRole: ServiceHistoryViewerRole.demandante,
          cancelledBy: ServiceHistoryCancelledBy.colaborador,
        ),
        'Colaborador canceló',
      );
    });

    test('colaborador cancelado por colaborador', () {
      expect(
        ServiceHistoryLabels.cancellationText(
          viewerRole: ServiceHistoryViewerRole.colaborador,
          cancelledBy: ServiceHistoryCancelledBy.colaborador,
        ),
        'Tu cancelaste',
      );
    });

    test('colaborador cancelado por demandante', () {
      expect(
        ServiceHistoryLabels.cancellationText(
          viewerRole: ServiceHistoryViewerRole.colaborador,
          cancelledBy: ServiceHistoryCancelledBy.demandante,
        ),
        'Demandante canceló',
      );
    });

    test('cancelledBy null usa el texto genérico', () {
      expect(
        ServiceHistoryLabels.cancellationText(
          viewerRole: ServiceHistoryViewerRole.demandante,
          cancelledBy: null,
        ),
        'Servicio cancelado',
      );
    });

    test('valores desconocidos usan el texto genérico', () {
      expect(
        ServiceHistoryLabels.cancellationText(
          viewerRole: ServiceHistoryViewerRole.unknown,
          cancelledBy: ServiceHistoryCancelledBy.unknown,
        ),
        'Servicio cancelado',
      );
    });
  });
}
