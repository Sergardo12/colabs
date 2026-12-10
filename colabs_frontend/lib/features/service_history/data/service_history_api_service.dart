import 'package:dio/dio.dart';

import '../models/service_history_item.dart';

class ServiceHistoryApiService {
  final Dio _dio;

  ServiceHistoryApiService(this._dio);

  Future<List<ServiceHistoryItem>> getHistory() async {
    final response = await _dio.get<dynamic>('/service-requests/history');
    final data = response.data;

    if (data is! List) {
      throw FormatException(
        'Respuesta inesperada de service-requests/history: '
        '${data?.runtimeType ?? 'null'}',
      );
    }

    final items = <ServiceHistoryItem>[];
    for (final entry in data) {
      if (entry is Map) {
        items.add(
          ServiceHistoryItem.fromJson(Map<String, dynamic>.from(entry)),
        );
      }
    }
    return List<ServiceHistoryItem>.unmodifiable(items);
  }
}
