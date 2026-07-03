/// Centralized text constants used across the TrashPoint app.
/// Keeps all UI strings organized and easy to modify or localize.
class AppTexts {
  // ================= APP INFO =================
  static const String appName = 'TrashPoint';
  static const String appTagline = 'Smart QR-Based Trash Collection App';
  static const String poweredBy = 'Powered by Supabase + Flutter';

  // ================= GENERAL LABELS =================
  static const String login = 'Login';
  static const String register = 'Register';
  static const String logout = 'Logout';
  static const String home = 'Home';
  static const String calendar = 'Calendar';
  static const String schedule = 'Schedule';
  static const String announcements = 'Announcements';
  static const String violations = 'Violations';
  static const String yourViolations = 'Your Violations';
  static const String roleSelection = 'Select Role';
  static const String collector = 'Garbage Collector';
  static const String resident = 'Resident';
  static const String email = 'Email Address';
  static const String password = 'Password';
  static const String fullName = 'Full Name';
  static const String role = 'Role';
  static const String getStarted = 'Get Started';

  // ================= AUTH MESSAGES =================
  static const String welcomeBack = 'Welcome back!';
  static const String createAccount = 'Create your account';
  static const String forgotPassword = 'Forgot Password?';
  static const String noAccount = "Don't have an account?";
  static const String haveAccount = 'Already have an account?';
  static const String invalidCredentials = 'Invalid email or password.';
  static const String loginSuccess = 'Login successful!';
  static const String registerSuccess = 'Registration successful!';

  // ================= RESIDENT DASHBOARD =================
  static const String welcomeResident = 'Welcome, Resident 👋';
  static const String residentInfo =
      'Monitor your waste collection status, view announcements and track violations.';
  static const String noViolations = 'No violations recorded.';
  static const String noAnnouncements = 'No announcements available at the moment.';

  // ================= COLLECTOR DASHBOARD =================
  static const String welcomeCollector = 'Hello, Collector 👷‍♂️';
  static const String collectorInfo =
      'Scan resident QR codes to log collections, view schedules, and sync logs to the office.';
  static const String noLogs = 'No collection logs available.';
  static const String syncSuccess = 'Logs synced successfully!';
  static const String offlineMode = 'Offline mode enabled - logs will sync when online.';

  // ================= COMMON MESSAGES =================
  static const String loading = 'Loading...';
  static const String retry = 'Retry';
  static const String noData = 'No data available.';
  static const String connectionError = 'Unable to connect. Please check internet connection.';
  static const String actionSuccess = 'Action completed successfully.';
  static const String actionFailed = 'Something went wrong. Please try again.';
}