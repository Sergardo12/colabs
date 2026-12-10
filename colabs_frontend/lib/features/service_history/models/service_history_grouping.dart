import 'package:equatable/equatable.dart';

import 'service_history_item.dart';

class ServiceHistoryDayGroup extends Equatable {
  final DateTime dayUtc;
  final List<ServiceHistoryItem> items;

  const ServiceHistoryDayGroup({required this.dayUtc, required this.items});

  @override
  List<Object?> get props => [dayUtc, items];
}

/// Agrupa por día UTC preservando el orden recibido del backend.
///
/// No usa la zona horaria del dispositivo: la clave del grupo se calcula
/// siempre con [DateTime.utc] a partir del instante en UTC.
List<ServiceHistoryDayGroup> groupServiceHistoryByUtcDay(
  List<ServiceHistoryItem> items,
) {
  final order = <String>[];
  final dayByKey = <String, DateTime>{};
  final itemsByKey = <String, List<ServiceHistoryItem>>{};

  for (final item in items) {
    final utc = item.historyDate.toUtc();
    final day = DateTime.utc(utc.year, utc.month, utc.day);
    final key = '${day.year}-${day.month}-${day.day}';

    if (!itemsByKey.containsKey(key)) {
      order.add(key);
      dayByKey[key] = day;
      itemsByKey[key] = <ServiceHistoryItem>[];
    }
    itemsByKey[key]!.add(item);
  }

  return order
      .map(
        (key) => ServiceHistoryDayGroup(
          dayUtc: dayByKey[key]!,
          items: List<ServiceHistoryItem>.unmodifiable(itemsByKey[key]!),
        ),
      )
      .toList(growable: false);
}
