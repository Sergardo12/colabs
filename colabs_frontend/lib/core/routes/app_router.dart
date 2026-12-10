import 'package:colabs_frontend/features/auth/pages/login_page.dart';
import 'package:colabs_frontend/features/auth/pages/register_page.dart';
import 'package:colabs_frontend/features/home/pages/home_shell.dart';
import 'package:colabs_frontend/features/profile/pages/profile_page.dart';
import 'package:colabs_frontend/features/public_profile/pages/public_profile_page.dart';
import 'package:colabs_frontend/features/splash/pages/welcome_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../features/splash/pages/splash_page.dart';
import '../../features/profile/pages/become_colab_page.dart';
import '../../features/profile/pages/edit_colab_profile_page.dart';
import '../../features/profile/bloc/profile_bloc.dart';
import '../../features/profile/bloc/profile_state.dart';
import '../../features/chat/pages/chat_page.dart';
import '../../features/chat/pages/conversations_page.dart';
import '../../features/chat/models/conversation_model.dart';
import '../../features/home/models/post_model.dart';
import '../../features/service_request/pages/request_map_page.dart';
import '../../features/favorites/pages/favorites_page.dart';
import '../../features/statistics/pages/statistics_page.dart';
import '../../features/service_history/pages/service_history_page.dart';
import '../../features/notifications/pages/notifications_page.dart';
import '../../features/notifications/models/notification_model.dart';
import '../../features/service_request/pages/service_request_detail_page.dart';
import '../../features/profile/pages/help_center_page.dart';
import '../../features/profile/pages/support_request_page.dart';
import '../../features/profile/pages/report_colab_page.dart';
import '../../features/profile/pages/suggestion_service_page.dart';
import '../../features/profile/pages/contact_us_page.dart';
import '../../features/profile/models/occupation_model.dart';
import '../../features/service_request/pages/my_request_detail_page.dart';
import '../../features/service_request/pages/my_requests_page.dart';
import '../../features/service_request/models/service_request_model.dart';

class AppRouter {
  AppRouter._();

  static const String splash = '/';
  static const String welcome = '/welcome';
  static const String login = '/login';
  static const String register = '/register';
  static const String home = '/home';
  static const String profile = '/profile';
  static const String becomeColab = '/become-colab';
  static const String editColabProfile = '/edit-colab-profile';
  static const String publicProfile = '/public-profile';
  static const String chat = '/chat';
  static const String conversations = '/conversations';
  static const String requestMap = '/request-map';
  static const String favorites = '/favorites';
  static const String statistics = '/statistics';
  static const String serviceHistory = '/service-history';
  static const String notifications = '/notifications';
  static const String serviceRequestDetail = '/service-request-detail';
  static const String myRequestDetail      = '/my-request-detail';
  static const String helpCenter       = '/help-center';
  static const String supportRequest   = '/support-request';
  static const String reportColab      = '/report-colab';
  static const String suggestionService = '/suggestion-service';
  static const String contactUs        = '/contact-us';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case splash:
        return MaterialPageRoute(builder: (_) => const SplashPage());
      case welcome:
        return MaterialPageRoute(builder: (_) => const WelcomePage());
      case login:
        return MaterialPageRoute(builder: (_) => const LoginPage());
      case register:
        return MaterialPageRoute(builder: (_) => const RegisterPage());
      case home:
        return MaterialPageRoute(builder: (_) => const HomeShell());
      case profile:
        return MaterialPageRoute(builder: (_) => const ProfilePage());
      case becomeColab:
        return MaterialPageRoute(builder: (_) => const BecomeColabPage());
      case editColabProfile:
        return MaterialPageRoute(builder: (_) => const EditColabProfilePage());
      case publicProfile:
        return MaterialPageRoute(
          builder: (_) => PublicProfilePage(
            userId: settings.arguments as String,
          ),
        );
      case conversations:
        return MaterialPageRoute(builder: (_) => const ConversationsPage());
      case requestMap:
        final args = settings.arguments;
        OccupationItem? preOccupation;
        String?         preDirection;
        if (args is Map) {
          preOccupation = args['occupation'] as OccupationItem?;
          preDirection  = args['direction']  as String?;
        }
        return MaterialPageRoute(
          builder: (_) => RequestMapPage(
            preselectedOccupation: preOccupation,
            prefilledDirection:    preDirection,
          ),
        );
      case favorites:
        return MaterialPageRoute(
          builder: (_) => const StandaloneFavoritesPage(),
        );
      case statistics:
        return MaterialPageRoute(builder: (_) => const StatisticsPage());
      case serviceHistory:
        return MaterialPageRoute(builder: (_) => const ServiceHistoryPage());
      case notifications:
        return MaterialPageRoute(builder: (_) => const NotificationsPage());
      case serviceRequestDetail:
        return MaterialPageRoute(
          builder: (_) => ServiceRequestDetailPage(
            notification: settings.arguments as NotificationModel,
          ),
        );
      case myRequestDetail:
        final args = settings.arguments;
        if (args is ServiceRequestModel) {
          return MaterialPageRoute(
            builder: (_) => MyRequestDetailPage(request: args),
          );
        }
        return MaterialPageRoute(builder: (_) => const MyRequestsPage());
      case helpCenter:
        return MaterialPageRoute(builder: (_) => const HelpCenterPage());
      case supportRequest:
        return MaterialPageRoute(builder: (_) => const SupportRequestPage());
      case reportColab:
        return MaterialPageRoute(builder: (_) => const ReportColabPage());
      case suggestionService:
        return MaterialPageRoute(builder: (_) => const SuggestionServicePage());
      case contactUs:
        return MaterialPageRoute(builder: (_) => const ContactUsPage());
      case chat:
        final args = settings.arguments;
        if (args is Map) {
          final conversation = args['conversation'] as ConversationModel?;
          final post         = args['post']         as PostModel?;
          if (conversation != null) {
            return MaterialPageRoute(
              builder: (context) {
                final profileState  = context.read<ProfileBloc>().state;
                final currentUserId = profileState is ProfileSuccess
                    ? profileState.user.id
                    : '';
                return ChatPage(
                  conversation:  conversation,
                  currentUserId: currentUserId,
                  post:          post,
                );
              },
            );
          }
        }
        return MaterialPageRoute(builder: (_) => const ConversationsPage());
      default:
        return MaterialPageRoute(builder: (_) => const SplashPage());
    }
  }
}
