import 'package:dio/dio.dart';
import '../models/suggestion_cooldown_status.dart';

class SupportService {
  final Dio _dio;

  SupportService(this._dio);

  Future<void> createReport({
    required String token,
    required String category,
    String? reportedUserId,
    String? profileColabId,
    String? serviceRequestId,
    String? description,
  }) async {
    await _dio.post(
      '/reports',
      data: {
        'category': category,
        if (reportedUserId != null) 'reportedUserId': reportedUserId,
        if (profileColabId != null) 'profileColabId': profileColabId,
        if (serviceRequestId != null)
          'serviceRequestId': serviceRequestId,
        if (description != null && description.isNotEmpty)
          'description': description,
      },
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
  }

  Future<SuggestionCooldownStatus> createSuggestion({
    required String token,
    required String description,
  }) async {
    final response = await _dio.post(
      '/suggestions',
      data: {'description': description},
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    final data = response.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Respuesta inesperada de suggestions');
    }
    final remainingSeconds = (data['remainingSeconds'] as num?)?.toInt() ?? 0;
    final totalSeconds = (data['totalSeconds'] as num?)?.toInt() ?? 86400;
    return SuggestionCooldownStatus(
      canSend: remainingSeconds <= 0,
      remainingSeconds: remainingSeconds,
      totalSeconds: totalSeconds,
    );
  }

  Future<SuggestionCooldownStatus> getSuggestionCooldown({
    required String token,
  }) async {
    final response = await _dio.get(
      '/suggestions/cooldown',
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    final data = response.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Respuesta inesperada de suggestions/cooldown');
    }
    return SuggestionCooldownStatus.fromJson(data);
  }

  Future<void> createSupport({
    required String token,
    required String description,
  }) async {
    await _dio.post(
      '/support',
      data: {'description': description},
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
  }
}