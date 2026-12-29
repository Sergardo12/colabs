import 'package:dio/dio.dart';
import '../models/occupation_model.dart';

class ProfileService {
  final Dio _dio;

  ProfileService(this._dio);

  /// Lista todas las ocupaciones activas — endpoint público
  Future<List<OccupationItem>> getOccupations() async {
    final response = await _dio.get('/occupations');
    return (response.data as List<dynamic>)
        .map((e) => OccupationItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Obtiene el perfil del usuario autenticado
  Future<Map<String, dynamic>> getMyProfile({
    required String token,
  }) async {
    final response = await _dio.get(
      '/auth/me',
      options: Options(
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
    return response.data as Map<String, dynamic>;
  }

  /// Obtiene el perfil de colaborador del usuario autenticado
  /// Retorna null si el usuario no es colaborador.
  /// Lanza excepción ante errores de red/servidor para no confundirlos con "sin perfil".
  Future<Map<String, dynamic>?> getMyColabProfile({
    required String token,
  }) async {
    try {
      final response = await _dio.get(
        '/profile-colab/me',
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
        ),
      );
      return response.data as Map<String, dynamic>;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Obtiene el perfil público de un usuario por ID
  Future<Map<String, dynamic>> getPublicProfile({
    required String token,
    required String userId,
  }) async {
    final response = await _dio.get(
      '/users/$userId',
      options: Options(
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
    return response.data as Map<String, dynamic>;
  }

  /// Obtiene las calificaciones de un colaborador
  Future<Map<String, dynamic>> getProfileReviews({
    required String token,
    required String profileColabId,
  }) async {
    final response = await _dio.get(
      '/comment-requests/colab/$profileColabId',
      options: Options(
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
    return response.data as Map<String, dynamic>;
  }

  /// Actualiza los datos del usuario
  Future<Map<String, dynamic>> updateUserProfile({
    required String token,
    required Map<String, dynamic> data,
  }) async {
    final response = await _dio.patch(
      '/users/profile',
      data: data,
      options: Options(
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
    return response.data as Map<String, dynamic>;
  }

  /// Actualiza el perfil de colaborador
  Future<Map<String, dynamic>> updateColabProfile({
    required String token,
    required Map<String, dynamic> data,
  }) async {
    final response = await _dio.patch(
      '/profile-colab/me',
      data: data,
      options: Options(
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
    return response.data as Map<String, dynamic>;
  }

  /// Activa la disponibilidad del colaborador y publica su ubicación en Redis
  Future<void> updateLocation({
    required String token,
    required double lat,
    required double lng,
  }) async {
    await _dio.put(
      '/profile-colab/me/location',
      data: {'lat': lat, 'lng': lng},
      options: Options(
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
  }

  /// Desactiva la disponibilidad del colaborador (elimina de Redis)
  Future<void> deactivateLocation({
    required String token,
  }) async {
    await _dio.delete(
      '/profile-colab/me/location',
      options: Options(
        headers: {'Authorization': 'Bearer $token'},
      ),
    );
  }
}