import '../models/service_history_item.dart';
import 'service_history_api_service.dart';
import 'service_history_repository.dart';

class ServiceHistoryApiRepository implements ServiceHistoryRepository {
  final ServiceHistoryApiService _service;

  ServiceHistoryApiRepository(this._service);

  @override
  Future<List<ServiceHistoryItem>> getHistory() => _service.getHistory();
}
