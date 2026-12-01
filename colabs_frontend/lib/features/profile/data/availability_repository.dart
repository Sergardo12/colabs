import 'package:shared_preferences/shared_preferences.dart';
import '../data/profile_repository.dart';

class AvailabilityRepository {
  final ProfileRepository _profileRepository;

  AvailabilityRepository({required this._profileRepository});

  static const String availableKey = 'colab_available';

  Future<bool> isOnline() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(availableKey) ?? false;
  }

  Future<void> setOnline(bool online) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(availableKey, online);
  }

  Future<void> publishLocation({required double lat, required double lng}) =>
      _profileRepository.updateLocation(lat: lat, lng: lng);

  Future<void> deactivate() => _profileRepository.deactivateLocation();
}
