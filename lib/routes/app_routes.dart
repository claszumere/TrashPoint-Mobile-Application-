// lib/routes/app_routes.dart

import 'package:flutter/material.dart';

// ====== Screens ======
import 'package:trash_point/screens/splash/splash_screen.dart';
import 'package:trash_point/screens/landing/landing_page.dart';
import 'package:trash_point/screens/auth/role_selection.dart';
import 'package:trash_point/screens/auth/login_page.dart';
import 'package:trash_point/screens/auth/register_page.dart';
import 'package:trash_point/screens/auth/forgot_password_page.dart';

// Resident Screens
import 'package:trash_point/screens/resident/resident_home.dart';
import 'package:trash_point/screens/resident/resident_calendar.dart';
import 'package:trash_point/screens/resident/resident_announcements.dart';
import 'package:trash_point/screens/resident/resident_violations.dart';

// Collector Screens
import 'package:trash_point/screens/collector/collector_home.dart';
import 'package:trash_point/screens/collector/collector_calendar.dart';
import 'package:trash_point/screens/collector/collector_scanner.dart';
import 'package:trash_point/screens/collector/collector_report_logs.dart';

// Profile Screens
import 'package:trash_point/screens/common/profile/profile_page.dart';
import 'package:trash_point/screens/common/profile/edit_profile_page.dart';
import 'package:trash_point/screens/common/profile/change_password_page.dart';

// ✅ NEW: Chatbot Screen
import 'package:trash_point/screens/common/chatbot/chatbot_page.dart';
import 'package:trash_point/models/chat_message_model.dart';

// Add this with the other auth imports
import 'package:trash_point/screens/auth/otp_verification_page.dart';

class AppRoutes {
  // ====== Route Names ======
  
  // Auth Routes
  static const String splash = '/';
  static const String landing = '/landing';
  static const String roleSelection = '/roleSelection';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String otpVerification = '/otp-verification'; // 🆕 ADD THIS

  // Home Routes
  static const String residentHome = '/residentHome';
  static const String collectorHome = '/collectorHome';

  // Resident Routes
  static const String residentCalendar = '/resident/calendar';
  static const String residentAnnouncements = '/resident/announcements';
  static const String residentViolations = '/resident/violations';

  // Collector Routes
  static const String collectorCalendar = '/collector/calendar';
  static const String collectorScanner = '/collector/scanner';
  static const String collectorReportLogs = '/collector/report-logs';

  // Profile Routes
  static const String profile = '/profile';
  static const String editProfile = '/edit-profile';
  static const String changePassword = '/change-password';

  // ✅ NEW: Chatbot Route
  static const String chatbot = '/chatbot';

  // ====== Route Generator ======
  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      // ============ Auth Routes ============
      case splash:
        return _buildRoute(const SplashScreen(), settings);

      case landing:
        return _buildRoute(const LandingPage(), settings);

      case roleSelection:
        return _buildRoute(const RoleSelectionPage(), settings);

      case login:
        return _buildRoute(const LoginPage(), settings);

      case register:
        return _buildRoute(const RegisterPage(), settings);

      case forgotPassword:
        return _buildRoute(const ForgotPasswordPage(), settings);
      
      // 🆕 ADD THIS CASE
      case otpVerification:
        return _buildRoute(const OTPVerificationPage(), settings);

      // ============ Resident Routes ============
      case residentHome:
        return _buildRoute(const ResidentHomePage(), settings);

      case residentCalendar:
        return _buildSlideRoute(const ResidentCalendarPage(), settings);

      case residentAnnouncements:
        return _buildSlideRoute(const ResidentAnnouncementsPage(), settings);

      case residentViolations:
        return _buildSlideRoute(const ResidentViolationsPage(), settings);

      // ============ Collector Routes ============
      case collectorHome:
        return _buildRoute(const CollectorHomePage(), settings);

      case collectorCalendar:
        return _buildSlideRoute(const CollectorCalendar(), settings);

      case collectorScanner:
        return _buildSlideRoute(const CollectorScanner(), settings);

      case collectorReportLogs:
        return _buildSlideRoute(const CollectorReportLogs(), settings);

      // ============ Profile Routes ============
      case profile:
        return _buildSlideRoute(const ProfilePage(), settings);

      case editProfile:
        return _buildSlideRoute(const EditProfilePage(), settings);

      case changePassword:
        return _buildSlideRoute(const ChangePasswordPage(), settings);

      // ============ ✅ NEW: Chatbot Route ============
      case chatbot:
        // Get user role from arguments (default to resident)
        final args = settings.arguments as Map<String, dynamic>?;
        final userRole = args?['userRole'] as UserRole? ?? UserRole.resident;
        
        return _buildSlideUpRoute(
          ChatbotPage(userRole: userRole),
          settings,
        );

      // ============ Default (404) ============
      default:
        return _buildRoute(
          Scaffold(
            appBar: AppBar(
              title: const Text('Page Not Found'),
              centerTitle: true,
            ),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 80,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Page not found 😢',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Route: ${settings.name}',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Builder(
                    builder: (context) => ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pushNamedAndRemoveUntil(
                          context,
                          roleSelection,
                          (route) => false,
                        );
                      },
                      icon: const Icon(Icons.home),
                      label: const Text('Go Home'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          settings,
        );
    }
  }

  // ====== Helper Methods ======

  /// Build route with consistent transition
  static Route<dynamic> _buildRoute(Widget page, RouteSettings settings) {
    return MaterialPageRoute(
      builder: (_) => page,
      settings: settings,
    );
  }

  /// Build route with slide transition (for secondary pages)
  static Route<dynamic> _buildSlideRoute(Widget page, RouteSettings settings) {
    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(1.0, 0.0);
        const end = Offset.zero;
        const curve = Curves.easeInOut;

        var tween = Tween(begin: begin, end: end).chain(
          CurveTween(curve: curve),
        );

        return SlideTransition(
          position: animation.drive(tween),
          child: child,
        );
      },
      transitionDuration: const Duration(milliseconds: 300),
    );
  }

  /// ✅ NEW: Build route with slide up transition (for chatbot modal-like feel)
  static Route<dynamic> _buildSlideUpRoute(Widget page, RouteSettings settings) {
    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, 1.0); // Slide from bottom
        const end = Offset.zero;
        const curve = Curves.easeOutCubic;

        var tween = Tween(begin: begin, end: end).chain(
          CurveTween(curve: curve),
        );

        return SlideTransition(
          position: animation.drive(tween),
          child: child,
        );
      },
      transitionDuration: const Duration(milliseconds: 350),
    );
  }

  /// Build route with fade transition
  // ignore: unused_element
  static Route<dynamic> _buildFadeRoute(Widget page, RouteSettings settings) {
    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: animation,
          child: child,
        );
      },
      transitionDuration: const Duration(milliseconds: 200),
    );
  }

  // Global navigator key (useful for navigation from anywhere)
  static final GlobalKey<NavigatorState> _navigatorKey =
      GlobalKey<NavigatorState>();

  static GlobalKey<NavigatorState> get navigatorKey => _navigatorKey;

  // ====== Navigation Helper Methods ======

  /// Navigate to profile page
  static void goToProfile(BuildContext context) {
    Navigator.pushNamed(context, profile);
  }

  /// Navigate to edit profile page
  static void goToEditProfile(BuildContext context) {
    Navigator.pushNamed(context, editProfile);
  }

  /// Navigate to change password page
  static void goToChangePassword(BuildContext context) {
    Navigator.pushNamed(context, changePassword);
  }

  /// Navigate to login and clear all previous routes
  static void goToLoginAndClear(BuildContext context) {
    Navigator.pushNamedAndRemoveUntil(context, login, (route) => false);
  }

  /// Navigate to home based on user type
  static void goToHome(BuildContext context, String userType) {
    final route =
        userType.toLowerCase() == 'resident' ? residentHome : collectorHome;
    Navigator.pushNamedAndRemoveUntil(context, route, (route) => false);
  }

  /// Navigate back
  static void goBack(BuildContext context) {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  /// Navigate back with result
  static void goBackWithResult<T>(BuildContext context, T result) {
    Navigator.pop(context, result);
  }

  /// Check if can navigate back
  static bool canGoBack(BuildContext context) {
    return Navigator.canPop(context);
  }

  // ====== Feature-Specific Navigation ======

  /// Navigate to calendar based on user type
  static void goToCalendar(BuildContext context, String userType) {
    final route = userType.toLowerCase() == 'resident'
        ? residentCalendar
        : collectorCalendar;
    Navigator.pushNamed(context, route);
  }

  /// Navigate to announcements
  static void goToAnnouncements(BuildContext context) {
    Navigator.pushNamed(context, residentAnnouncements);
  }

  /// Navigate to violations (resident only)
  static void goToViolations(BuildContext context) {
    Navigator.pushNamed(context, residentViolations);
  }

  /// Navigate to scanner (collector only)
  static void goToScanner(BuildContext context) {
    Navigator.pushNamed(context, collectorScanner);
  }

  /// Navigate to report logs (collector only)
  static void goToReportLogs(BuildContext context) {
    Navigator.pushNamed(context, collectorReportLogs);
  }

  // ====== ✅ NEW: Chatbot Navigation ======

  /// Navigate to chatbot as resident
  static void goToChatbotAsResident(BuildContext context) {
    Navigator.pushNamed(
      context,
      chatbot,
      arguments: {'userRole': UserRole.resident},
    );
  }

  /// Navigate to chatbot as collector
  static void goToChatbotAsCollector(BuildContext context) {
    Navigator.pushNamed(
      context,
      chatbot,
      arguments: {'userRole': UserRole.collector},
    );
  }

  /// Navigate to chatbot with specified role
  static void goToChatbot(BuildContext context, String userType) {
    final userRole = userType.toLowerCase() == 'resident'
        ? UserRole.resident
        : UserRole.collector;
    
    Navigator.pushNamed(
      context,
      chatbot,
      arguments: {'userRole': userRole},
    );
  }
}