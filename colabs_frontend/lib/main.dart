import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'app.dart';
import 'core/network/api_client.dart';
import 'core/network/interceptors/auth_interceptor.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/data/auth_service.dart';
import 'features/home/bloc/home_bloc.dart';
import 'features/home/bloc/popular_occupations_bloc.dart';
import 'features/home/bloc/popular_occupations_event.dart';
import 'features/home/data/home_repository.dart';
import 'features/home/data/home_service.dart';
import 'features/profile/bloc/availability_bloc.dart';
import 'features/profile/bloc/profile_bloc.dart';
import 'features/profile/bloc/report_colab_bloc.dart';
import 'features/profile/data/availability_repository.dart';
import 'features/profile/data/profile_repository.dart';
import 'features/profile/data/profile_service.dart';
import 'features/public_profile/bloc/public_profile_bloc.dart';
import 'features/public_profile/data/public_profile_repository.dart';
import 'features/search/bloc/search_bloc.dart';
import 'features/search/data/search_repository.dart';
import 'features/search/data/search_service.dart';
import 'features/profile/bloc/become_colab_bloc.dart';
import 'features/profile/data/become_colab_repository.dart';
import 'features/profile/data/become_colab_service.dart';
import 'features/profile/data/support_repository.dart';
import 'features/profile/data/support_service.dart';
import 'features/profile/bloc/edit_profile_bloc.dart';
import 'features/statistics/data/statistics_api_repository.dart';
import 'features/statistics/data/statistics_api_service.dart';
import 'features/statistics/data/statistics_repository.dart';
import 'features/service_history/data/service_history_api_repository.dart';
import 'features/service_history/data/service_history_api_service.dart';
import 'features/service_history/data/service_history_repository.dart';
import 'features/comments/data/comments_repository.dart';
import 'features/comments/data/comments_service.dart';
import 'features/chat/bloc/chat_bloc.dart';
import 'features/chat/data/chat_repository.dart';
import 'features/chat/data/chat_service.dart';
import 'features/chat/data/chat_socket_service.dart';
import 'features/service_request/bloc/service_request_bloc.dart';
import 'features/service_request/data/service_request_repository.dart';
import 'features/service_request/data/service_request_service.dart';
import 'features/service_request/data/map_geocoding_service.dart';
import 'features/service_request/data/places_autocomplete_service.dart';
import 'features/service_request/bloc/request_map_bloc.dart';
import 'features/favorites/bloc/favorites_bloc.dart';
import 'features/favorites/data/favorite_repository.dart';
import 'features/favorites/data/favorite_service.dart';
import 'features/favorites/bloc/post_favorites_bloc.dart';
import 'features/favorites/data/post_favorite_repository.dart';
import 'features/favorites/data/post_favorite_service.dart';
import 'features/notifications/bloc/notification_bloc.dart';
import 'features/notifications/data/notification_repository.dart';
import 'features/notifications/data/notification_service.dart';
import 'core/bloc/theme/theme_bloc.dart';
import 'core/services/location_service.dart';
import 'core/storage/theme_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await LiquidGlass.precache();
  } catch (_) {
    debugPrint('Liquid glass precache skipped');
  }

  // Tema — se carga antes de runApp para evitar flash de tema al arrancar
  final themeRepository = const ThemeRepository();
  final initialIsDark = await themeRepository.isDark();

  final secureStorage = const FlutterSecureStorage();
  final dio = ApiClient.create();
  dio.interceptors.add(AuthInterceptor(secureStorage));

  // Auth
  final authService = AuthService(dio);
  final authRepository = AuthRepository(
    authService: authService,
    secureStorage: secureStorage,
  );

  // Home
  final homeService = HomeService(dio);
  final homeRepository = HomeRepository(
    homeService: homeService,
    secureStorage: secureStorage,
  );

  // Profile
  final profileService = ProfileService(dio);
  final profileRepository = ProfileRepository(
    profileService: profileService,
    secureStorage: secureStorage,
  );

  // Availability
  final availabilityRepository = AvailabilityRepository(
    profileRepository: profileRepository,
  );

  // Search
  final searchService = SearchService(dio);
  final searchRepository = SearchRepository(
    searchService: searchService,
    secureStorage: secureStorage,
  );

  // Become Colab
  final becomeColabService = BecomeColabService(dio);
  final becomeColabRepository = BecomeColabRepository(
    becomeColabService: becomeColabService,
    secureStorage: secureStorage,
  );

  // Chat
  final chatService = ChatService(dio);
  final chatSocketService = ChatSocketService();
  final chatRepository = ChatRepository(
    chatService: chatService,
    socketService: chatSocketService,
    secureStorage: secureStorage,
  );

  // Service Request
  final serviceRequestService = ServiceRequestService(dio);
  final serviceRequestRepository = ServiceRequestRepository(
    service: serviceRequestService,
    secureStorage: secureStorage,
  );
  final mapGeocodingService = MapGeocodingService();
  final placesAutocompleteService = PlacesAutocompleteService();
  final locationService = LocationService();

  // Public Profile
  final publicProfileRepository = PublicProfileRepository(
    profileService: profileService,
    homeService: homeService,
    secureStorage: secureStorage,
  );

  // Favorites
  final favoriteService = FavoriteService(dio);
  final favoriteRepository = FavoriteRepository(
    favoriteService: favoriteService,
    secureStorage: secureStorage,
  );

  // Posts favoritos
  final postFavoriteService = PostFavoriteService(dio);
  final postFavoriteRepository = PostFavoriteRepository(
    postFavoriteService: postFavoriteService,
    secureStorage: secureStorage,
  );

  // Comentarios de posts
  final commentsService = CommentsService(dio);
  final commentsRepository = CommentsRepository(commentsService);

  // Notificaciones
  final notificationService = NotificationService(dio);
  final notificationRepository = NotificationRepository(
    notificationService: notificationService,
    secureStorage: secureStorage,
  );

  // Support
  final supportService = SupportService(dio);
  final supportRepository = SupportRepository(
    service: supportService,
    secureStorage: secureStorage,
  );

  // Statistics
  final statisticsService = StatisticsApiService(dio);
  final statisticsRepository = StatisticsApiRepository(statisticsService);

  // Service history
  final serviceHistoryService = ServiceHistoryApiService(dio);
  final serviceHistoryRepository = ServiceHistoryApiRepository(
    serviceHistoryService,
  );

  runApp(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider<BecomeColabRepository>(
          create: (_) => becomeColabRepository,
        ),
        RepositoryProvider<SupportRepository>(create: (_) => supportRepository),
        RepositoryProvider<ProfileRepository>(create: (_) => profileRepository),
        RepositoryProvider<ChatRepository>(create: (_) => chatRepository),
        RepositoryProvider<StatisticsRepository>(
          create: (_) => statisticsRepository,
        ),
        RepositoryProvider<ServiceHistoryRepository>(
          create: (_) => serviceHistoryRepository,
        ),
        RepositoryProvider<CommentsRepository>(create: (_) => commentsRepository),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => ThemeBloc(
              themeRepository: themeRepository,
              initialIsDark: initialIsDark,
            ),
          ),
          BlocProvider(create: (_) => AuthBloc(authRepository: authRepository)),
          BlocProvider(create: (_) => HomeBloc(homeRepository: homeRepository)),
          BlocProvider(
            create: (_) => PopularOccupationsBloc(
              repository: becomeColabRepository,
            )..add(const PopularOccupationsRequested()),
          ),
          BlocProvider(
            create: (_) => ProfileBloc(profileRepository: profileRepository),
          ),
          BlocProvider(
            create: (_) => AvailabilityBloc(
              repository: availabilityRepository,
              locationService: locationService,
            ),
          ),
          BlocProvider(
            create: (_) => SearchBloc(searchRepository: searchRepository),
          ),
          BlocProvider(
            create: (_) => BecomeColabBloc(repository: becomeColabRepository),
          ),
          BlocProvider(
            create: (_) =>
                EditProfileBloc(profileRepository: profileRepository),
          ),
          BlocProvider(
            create: (_) =>
                PublicProfileBloc(repository: publicProfileRepository),
          ),
          BlocProvider(create: (_) => ChatBloc(chatRepository: chatRepository)),
          BlocProvider(
            create: (_) => FavoritesBloc(repository: favoriteRepository),
          ),
          BlocProvider(
            create: (_) => PostFavoritesBloc(
              postFavoriteRepository: postFavoriteRepository,
            ),
          ),
          BlocProvider(
            create: (_) =>
                ServiceRequestBloc(repository: serviceRequestRepository),
          ),
          BlocProvider(
            create: (_) => ReportColabBloc(
              serviceRequestRepository: serviceRequestRepository,
              supportRepository: supportRepository,
            ),
          ),
          BlocProvider(
            create: (_) => RequestMapBloc(
              repository: becomeColabRepository,
              geocodingService: mapGeocodingService,
              placesService: placesAutocompleteService,
              currentLocationProvider: () async {
                final point = await locationService.getCurrentPosition();
                if (point == null) return null;
                return (lat: point.lat, lng: point.lng);
              },
            ),
          ),
          BlocProvider(
            create: (_) => NotificationBloc(
              notificationRepository: notificationRepository,
            ),
          ),
        ],
        child: const ColabsApp(),
      ),
    ),
  );
}
