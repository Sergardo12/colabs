import '../models/service_history_item.dart';

abstract class ServiceHistoryRepository {
  Future<List<ServiceHistoryItem>> getHistory();
}
