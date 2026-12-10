import 'package:colabs_frontend/features/service_history/models/service_history_grouping.dart';
import 'package:colabs_frontend/features/service_history/models/service_history_item.dart';
import 'package:flutter_test/flutter_test.dart';

ServiceHistoryItem _item(String id, String date) => ServiceHistoryItem(
  id: id,
  status: ServiceHistoryStatus.completed,
  viewerRole: ServiceHistoryViewerRole.demandante,
  cancelledBy: null,
  occupation: const ServiceHistoryOccupation(
    id: 'o-1',
    name: 'Electricidad',
    image: '',
  ),
  direction: 'dir',
  description: 'desc',
  finalPrice: 10,
  historyDate: DateTime.parse(date).toUtc(),
);

void main() {
  group('groupServiceHistoryByUtcDay', () {
    test(
      'agrupa por día UTC en el límite de medianoche y preserva el orden',
      () {
        final items = [
          _item('a', '2026-01-24T23:30:00Z'),
          _item('b', '2026-01-25T00:10:00Z'),
          _item('c', '2026-01-25T09:00:00Z'),
          _item('d', '2026-01-23T10:00:00Z'),
        ];

        final groups = groupServiceHistoryByUtcDay(items);

        expect(groups, hasLength(3));
        expect(groups[0].dayUtc, DateTime.utc(2026, 1, 24));
        expect(groups[0].items.map((item) => item.id), ['a']);
        expect(groups[1].dayUtc, DateTime.utc(2026, 1, 25));
        expect(groups[1].items.map((item) => item.id), ['b', 'c']);
        expect(groups[2].dayUtc, DateTime.utc(2026, 1, 23));
        expect(groups[2].items.map((item) => item.id), ['d']);
      },
    );

    test('devuelve una lista vacía cuando no hay elementos', () {
      expect(groupServiceHistoryByUtcDay(const []), isEmpty);
    });
  });
}
