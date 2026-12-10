import 'package:colabs_frontend/features/service_history/models/service_history_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ServiceHistoryItem.fromJson', () {
    test(
      'parsea un completado con cancelledBy null, image vacía y precio entero',
      () {
        final item = ServiceHistoryItem.fromJson({
          'id': 'sr-1',
          'status': 'completed',
          'viewerRole': 'demandante',
          'cancelledBy': null,
          'occupation': {'id': 'o-1', 'name': 'Electricidad', 'image': ''},
          'direction': 'Av. Siempre Viva 123',
          'description': 'Instalación de luminaria',
          'finalPrice': 16,
          'historyDate': '2026-11-25T16:49:11.931Z',
        });

        expect(item.id, 'sr-1');
        expect(item.status, ServiceHistoryStatus.completed);
        expect(item.viewerRole, ServiceHistoryViewerRole.demandante);
        expect(item.cancelledBy, isNull);
        expect(item.occupation.name, 'Electricidad');
        expect(item.occupation.image, '');
        expect(item.finalPrice, 16.0);
        expect(item.isCancelled, isFalse);
        expect(item.historyDate.isUtc, isTrue);
        expect(item.historyDate, DateTime.utc(2026, 11, 25, 16, 49, 11, 931));
      },
    );

    test(
      'parsea un cancelado con precio decimal y cancelledBy colaborador',
      () {
        final item = ServiceHistoryItem.fromJson({
          'id': 'sr-2',
          'status': 'cancelled',
          'viewerRole': 'demandante',
          'cancelledBy': 'colaborador',
          'occupation': {
            'id': 'o-1',
            'name': 'Gasfitería',
            'image': 'https://cdn.test/img.png',
          },
          'direction': 'Calle 1',
          'description': 'Reparación',
          'finalPrice': 16.5,
          'historyDate': '2026-11-25T16:49:11.931Z',
        });

        expect(item.status, ServiceHistoryStatus.cancelled);
        expect(item.cancelledBy, ServiceHistoryCancelledBy.colaborador);
        expect(item.finalPrice, 16.5);
        expect(item.isCancelled, isTrue);
      },
    );

    test('usa valores por defecto ante datos faltantes', () {
      final item = ServiceHistoryItem.fromJson({});

      expect(item.id, '');
      expect(item.status, ServiceHistoryStatus.unknown);
      expect(item.viewerRole, ServiceHistoryViewerRole.unknown);
      expect(item.cancelledBy, isNull);
      expect(item.occupation.id, '');
      expect(item.occupation.name, '');
      expect(item.occupation.image, '');
      expect(item.finalPrice, 0);
      expect(item.historyDate.isUtc, isTrue);
      expect(item.historyDate.millisecondsSinceEpoch, 0);
    });

    test('mapea valores desconocidos sin lanzar excepción', () {
      final item = ServiceHistoryItem.fromJson({
        'status': 'weird',
        'viewerRole': 'otro',
        'cancelledBy': 'otro',
        'finalPrice': 'no-es-numero',
        'occupation': 'no-es-mapa',
      });

      expect(item.status, ServiceHistoryStatus.unknown);
      expect(item.viewerRole, ServiceHistoryViewerRole.unknown);
      expect(item.cancelledBy, ServiceHistoryCancelledBy.unknown);
      expect(item.finalPrice, 0);
      expect(item.occupation.image, '');
    });

    test('interpreta una fecha sin zona como UTC', () {
      final item = ServiceHistoryItem.fromJson({
        'historyDate': '2026-01-24T23:30:00',
      });

      expect(item.historyDate.isUtc, isTrue);
      expect(item.historyDate, DateTime.utc(2026, 1, 24, 23, 30));
    });

    test('cae a epoch UTC con una fecha inválida', () {
      final item = ServiceHistoryItem.fromJson({'historyDate': 'not-a-date'});

      expect(item.historyDate.isUtc, isTrue);
      expect(item.historyDate.millisecondsSinceEpoch, 0);
    });
  });
}
