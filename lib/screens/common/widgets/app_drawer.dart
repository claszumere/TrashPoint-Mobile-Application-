// lib/screens/common/widgets/app_drawer.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:trash_point/routes/app_routes.dart';
import 'package:trash_point/core/constants/app_texts.dart';
import 'package:trash_point/providers/auth_provider.dart';

// Import the pages for navigation
import 'package:trash_point/screens/resident/resident_calendar.dart';
import 'package:trash_point/screens/resident/resident_announcements.dart';
import 'package:trash_point/screens/collector/collector_calendar.dart';
import 'package:trash_point/screens/collector/collector_scanner.dart';
import 'package:trash_point/screens/collector/collector_report_logs.dart';

// Import services for announcement badge
import 'package:trash_point/core/services/supabase_service.dart';
import 'package:trash_point/core/services/announcement_read_service.dart';
import 'package:trash_point/models/announcement_model.dart';

/// Common navigation drawer used across Resident and Collector dashboards.
/// Enhanced with profile feature, better user info display, and announcement badges.
class AppDrawer extends StatefulWidget {
  final String role;

  const AppDrawer({super.key, required this.role});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  // Announcement badge count
  int _unreadAnnouncementCount = 0;
  bool _isLoadingBadge = true;

  // 🆕 Track if we've attempted to load user data
  bool _hasAttemptedUserLoad = false;
  bool _isLoadingUser = false;

  @override
  void initState() {
    super.initState();
    _loadUnreadCount();
    // 🆕 Ensure user data is loaded when drawer opens
    _ensureUserDataLoaded();
  }

  // ============================================
  // 🆕 ENSURE USER DATA IS LOADED
  // ============================================

  /// Ensure user data is loaded - retry if null
  Future<void> _ensureUserDataLoaded() async {
    if (_hasAttemptedUserLoad) return;
    _hasAttemptedUserLoad = true;

    final authProvider = context.read<AuthProvider>();

    // If user is null, try to reload
    if (authProvider.currentUser == null) {
      debugPrint('⚠️ Drawer: User data is null, attempting to reload...');

      if (mounted) {
        setState(() {
          _isLoadingUser = true;
        });
      }

      try {
        // Try to initialize session again
        await authProvider.initializeSession();

        // If still null, try reloading user data
        if (authProvider.currentUser == null) {
          debugPrint('⚠️ Drawer: Still null after initializeSession, trying reloadUserData...');
          await authProvider.reloadUserData();
        }

        if (authProvider.currentUser != null) {
          debugPrint('✅ Drawer: User data loaded successfully: ${authProvider.currentUser?.fullName}');
        } else {
          debugPrint('❌ Drawer: Failed to load user data');
        }
      } catch (e) {
        debugPrint('❌ Drawer: Error loading user data: $e');
      } finally {
        if (mounted) {
          setState(() {
            _isLoadingUser = false;
          });
        }
      }
    } else {
      debugPrint('✅ Drawer: User data already available: ${authProvider.currentUser?.fullName}');
    }
  }

  /// Load unread announcement count
  Future<void> _loadUnreadCount() async {
    try {
      final readService = AnnouncementReadService();

      // Fetch announcements for this user's role
      final targetAudience = widget.role.toLowerCase();
      final response = await SupabaseService.fetchAnnouncements(
        targetAudience: targetAudience,
      );

      final announcements = response
          .map((map) => AnnouncementModel.fromMap(map))
          .where((a) => a.shouldDisplay && a.isVisibleTo(targetAudience))
          .toList();

      // Get unread count
      final announcementIds = announcements.map((a) => a.id).toList();
      final unreadCount = readService.getUnreadCount(announcementIds);

      if (mounted) {
        setState(() {
          _unreadAnnouncementCount = unreadCount;
          _isLoadingBadge = false;
        });
      }

      debugPrint('📬 Drawer badge: $unreadCount unread announcements');
    } catch (e) {
      debugPrint('❌ Error loading unread count: $e');
      if (mounted) {
        setState(() {
          _isLoadingBadge = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.white,
      child: Consumer<AuthProvider>(
        builder: (context, authProvider, child) {
          // 🆕 Debug log to track state
          debugPrint('🔄 Drawer rebuild - User: ${authProvider.currentUser?.fullName ?? "NULL"}');

          return Column(
            children: [
              // ============ Header Section ============
              _buildDrawerHeader(context, authProvider),

              // ============ Menu Items ============
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    const SizedBox(height: 8),

                    // Profile Section
                    _buildSectionTitle('Account'),
                    _buildMenuItem(
                      context,
                      icon: Icons.person_outline,
                      title: 'My Profile',
                      subtitle: 'View and edit your profile',
                      onTap: () {
                        Navigator.pop(context);
                        AppRoutes.goToProfile(context);
                      },
                    ),

                    const Divider(height: 24, indent: 16, endIndent: 16),

                    // Navigation Section
                    _buildSectionTitle('Navigation'),

                    // Home
                    _buildMenuItem(
                      context,
                      icon: Icons.home_outlined,
                      title: AppTexts.home,
                      subtitle: 'Go to dashboard',
                      isSelected: true,
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.pushReplacementNamed(
                          context,
                          widget.role == 'Resident'
                              ? AppRoutes.residentHome
                              : AppRoutes.collectorHome,
                        );
                      },
                    ),

                    // Calendar
                    _buildMenuItem(
                      context,
                      icon: Icons.calendar_today_outlined,
                      title: AppTexts.calendar,
                      subtitle: 'View collection schedule',
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => widget.role == 'Resident'
                                ? const ResidentCalendarPage()
                                : const CollectorCalendar(),
                          ),
                        );
                      },
                    ),

                    // Announcements with badge count
                    _buildMenuItem(
                      context,
                      icon: Icons.campaign_outlined,
                      title: 'Announcements',
                      subtitle: 'News and updates',
                      badgeCount: _unreadAnnouncementCount,
                      badgeLoading: _isLoadingBadge,
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ResidentAnnouncementsPage(),
                          ),
                        ).then((_) {
                          // Refresh badge count when returning from announcements
                          _loadUnreadCount();
                        });
                      },
                    ),

                    // Role-specific items
                    if (widget.role == 'Resident') ...[
                      const Divider(height: 24, indent: 16, endIndent: 16),
                      _buildSectionTitle('Resident'),

                      // My QR Code
                      _buildMenuItem(
                        context,
                        icon: Icons.qr_code,
                        title: 'My QR Code',
                        subtitle: 'Show your QR code',
                        onTap: () {
                          Navigator.pop(context);
                          _showQRCodeDialog(context, authProvider);
                        },
                      ),

                      // Violations
                      _buildMenuItem(
                        context,
                        icon: Icons.warning_amber_rounded,
                        title: AppTexts.yourViolations,
                        subtitle: 'View violation history',
                        iconColor: Colors.orange,
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.pushNamed(
                              context, AppRoutes.residentViolations);
                        },
                      ),
                    ],

                    if (widget.role == 'Collector') ...[
                      const Divider(height: 24, indent: 16, endIndent: 16),
                      _buildSectionTitle('Collector'),

                      // Scanner
                      _buildMenuItem(
                        context,
                        icon: Icons.qr_code_scanner,
                        title: 'Scan QR Code',
                        subtitle: 'Scan resident QR codes',
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CollectorScanner(),
                            ),
                          );
                        },
                      ),

                      // Report Logs
                      _buildMenuItem(
                        context,
                        icon: Icons.assignment_turned_in_outlined,
                        title: 'Report Logs',
                        subtitle: 'View collection history',
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CollectorReportLogs(),
                            ),
                          );
                        },
                      ),

                      // Today's Route
                      _buildMenuItem(
                        context,
                        icon: Icons.route_outlined,
                        title: "Today's Route",
                        subtitle: 'View assigned collections',
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CollectorCalendar(),
                            ),
                          );
                        },
                      ),
                    ],

                    const Divider(height: 24, indent: 16, endIndent: 16),

                    // Settings Section
                    _buildSectionTitle('Settings'),

                    // Settings
                    _buildMenuItem(
                      context,
                      icon: Icons.settings_outlined,
                      title: 'Settings',
                      subtitle: 'App preferences',
                      onTap: () {
                        Navigator.pop(context);
                        _showComingSoonSnackbar(context, 'Settings');
                      },
                    ),

                    // Help & Support
                    _buildMenuItem(
                      context,
                      icon: Icons.help_outline,
                      title: 'Help & Support',
                      subtitle: 'Get help or contact us',
                      onTap: () {
                        Navigator.pop(context);
                        _showHelpDialog(context);
                      },
                    ),

                    // About
                    _buildMenuItem(
                      context,
                      icon: Icons.info_outline,
                      title: 'About',
                      subtitle: 'App version & info',
                      onTap: () {
                        Navigator.pop(context);
                        _showAboutDialog(context);
                      },
                    ),

                    const SizedBox(height: 16),
                  ],
                ),
              ),

              // ============ Footer Section ============
              _buildDrawerFooter(context, authProvider),
            ],
          );
        },
      ),
    );
  }

  // ============================================
  // 🆕 ENHANCED HEADER WITH LOADING STATE & RETRY
  // ============================================

  Widget _buildDrawerHeader(BuildContext context, AuthProvider authProvider) {
    final user = authProvider.currentUser;
    final theme = Theme.of(context);

    // 🆕 Get display values with proper fallbacks
    final String displayName = user?.fullName ?? authProvider.displayName;
    final String displayEmail = user?.email ?? '';
    final String displayInitials = user?.initials ?? authProvider.userInitials;
    final bool hasImage = authProvider.hasProfileImage && authProvider.profileImageUrl != null;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.colorScheme.primary,
            theme.colorScheme.primary.withOpacity(0.8),
          ],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar and Edit Button Row
              Row(
                children: [
                  // 🆕 Enhanced Avatar with loading state
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      AppRoutes.goToProfile(context);
                    },
                    child: Stack(
                      children: [
                        // Avatar
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: _buildAvatar(
                            context,
                            hasImage: hasImage,
                            imageUrl: authProvider.profileImageUrl,
                            initials: displayInitials,
                            isLoading: _isLoadingUser,
                          ),
                        ),
                        // Online indicator
                        Positioned(
                          bottom: 2,
                          right: 2,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: user != null ? Colors.green : Colors.orange,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  // 🆕 Refresh button if user data is missing
                  if (user == null && !_isLoadingUser)
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _hasAttemptedUserLoad = false;
                        });
                        _ensureUserDataLoaded();
                      },
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.refresh,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      tooltip: 'Reload Profile',
                    ),
                  // Edit Profile Button
                  IconButton(
                    onPressed: () {
                      Navigator.pop(context);
                      AppRoutes.goToEditProfile(context);
                    },
                    icon: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.edit_outlined,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    tooltip: 'Edit Profile',
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // 🆕 User Name with loading indicator
              _isLoadingUser
                  ? _buildLoadingText(width: 150, height: 24)
                  : Text(
                      displayName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),

              const SizedBox(height: 4),

              // 🆕 Email with loading indicator
              _isLoadingUser
                  ? _buildLoadingText(width: 200, height: 16)
                  : Text(
                      displayEmail.isNotEmpty ? displayEmail : 'No email',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 14,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),

              const SizedBox(height: 12),

              // Role Badge (always shows since it's passed as prop)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      widget.role == 'Resident'
                          ? Icons.home_outlined
                          : Icons.local_shipping_outlined,
                      size: 16,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      widget.role,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              // 🆕 Warning if user data is missing
              if (user == null && !_isLoadingUser) ...[
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _hasAttemptedUserLoad = false;
                    });
                    _ensureUserDataLoaded();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.warning_amber,
                          color: Colors.white,
                          size: 14,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Tap to reload profile',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // 🆕 Build avatar with proper image loading
  Widget _buildAvatar(
    BuildContext context, {
    required bool hasImage,
    required String? imageUrl,
    required String initials,
    required bool isLoading,
  }) {
    final theme = Theme.of(context);

    if (isLoading) {
      return CircleAvatar(
        radius: 36,
        backgroundColor: theme.colorScheme.primary.withOpacity(0.3),
        child: const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      );
    }

    if (hasImage && imageUrl != null && imageUrl.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: imageUrl,
        imageBuilder: (context, imageProvider) => CircleAvatar(
          radius: 36,
          backgroundImage: imageProvider,
        ),
        placeholder: (context, url) => CircleAvatar(
          radius: 36,
          backgroundColor: theme.colorScheme.primary.withOpacity(0.3),
          child: const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ),
        errorWidget: (context, url, error) => _buildInitialsAvatar(
          initials,
          theme,
        ),
      );
    }

    return _buildInitialsAvatar(initials, theme);
  }

  // 🆕 Build initials avatar
  Widget _buildInitialsAvatar(String initials, ThemeData theme) {
    return CircleAvatar(
      radius: 36,
      backgroundColor: theme.colorScheme.primary.withOpacity(0.2),
      child: Text(
        initials,
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }

  // 🆕 Build loading text placeholder
  Widget _buildLoadingText({required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.3),
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }

  // ============================================
  // MENU ITEMS
  // ============================================

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: Colors.grey[600],
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  /// Menu item with badge loading state
Widget _buildMenuItem(
  BuildContext context, {
  required IconData icon,
  required String title,
  String? subtitle,
  Color? iconColor,
  bool isSelected = false,
  int badgeCount = 0,
  bool badgeLoading = false,
  required VoidCallback onTap,
}) {
  final theme = Theme.of(context);

  return Container(
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    decoration: BoxDecoration(
      color: isSelected
          ? theme.colorScheme.primary.withOpacity(0.1)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
    ),
    child: ListTile(
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isSelected
                  ? theme.colorScheme.primary.withOpacity(0.15)
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: iconColor ??
                  (isSelected ? theme.colorScheme.primary : Colors.grey[700]),
              size: 22,
            ),
          ),
          // Badge on icon for announcements
          if (badgeCount > 0 && !badgeLoading)
            Positioned(
              top: -4,
              right: -4,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                ),
                constraints: const BoxConstraints(
                  minWidth: 18,
                  minHeight: 18,
                ),
                child: Text(
                  badgeCount > 9 ? '9+' : badgeCount.toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
      // ✅ FIX: Wrap Row in a Flexible-aware layout
      title: Row(
        children: [
          // ✅ FIX: Use Flexible to allow text to shrink
          Flexible(
            child: Text(
              title,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? theme.colorScheme.primary : Colors.black87,
                fontSize: 15,
              ),
              overflow: TextOverflow.ellipsis, // ✅ FIX: Add ellipsis for long text
              maxLines: 1,
            ),
          ),
          // "New" indicator next to title
          if (badgeCount > 0 && !badgeLoading) ...[
            const SizedBox(width: 6), // ✅ Reduced spacing slightly
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2), // ✅ Slightly smaller padding
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                badgeCount > 99 ? '99+' : '$badgeCount new', // ✅ Shortened text
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
              overflow: TextOverflow.ellipsis, // ✅ FIX: Add ellipsis for subtitle too
              maxLines: 1,
            )
          : null,
      trailing: badgeLoading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.grey),
              ),
            )
          : Icon(
              Icons.chevron_right,
              color: Colors.grey[400],
              size: 20,
            ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      onTap: onTap,
    ),
  );
}

  // ============================================
  // FOOTER
  // ============================================

  Widget _buildDrawerFooter(BuildContext context, AuthProvider authProvider) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(
          top: BorderSide(color: Colors.grey.shade200),
        ),
      ),
      child: Column(
        children: [
          // Logout Button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _showLogoutConfirmation(context, authProvider),
              icon: const Icon(Icons.logout, color: Colors.red),
              label: const Text(
                AppTexts.logout,
                style: TextStyle(color: Colors.red),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.red),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // App Info
          Text(
            AppTexts.poweredBy,
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Version 1.0.0',
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================
  // HELPER METHODS
  // ============================================

  void _showComingSoonSnackbar(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.info_outline, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Text('$feature coming soon!'),
          ],
        ),
        backgroundColor: Colors.blue.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ============================================
  // DIALOGS
  // ============================================

  void _showLogoutConfirmation(
      BuildContext context, AuthProvider authProvider) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.logout, color: Colors.red[400]),
            ),
            const SizedBox(width: 12),
            const Text('Logout'),
          ],
        ),
        content: const Text(
          'Are you sure you want to logout from your account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Cancel',
              style: TextStyle(color: Colors.grey[600]),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              Navigator.pop(context);

              try {
                await authProvider.logout();
                debugPrint('✅ Logout successful from drawer');
              } catch (e) {
                debugPrint('❌ Logout error: $e');
              }

                // ✅ Always use the global navigator key for critical navigation
                    AppRoutes.navigatorKey.currentState?.pushNamedAndRemoveUntil(
                      AppRoutes.roleSelection,
                        (route) => false,
                          );
                final rootContext = AppRoutes.navigatorKey.currentContext;
                if (rootContext != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Logged out successfully!'),
                    backgroundColor: Colors.green,
                ),
              );
            }
          },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  void _showQRCodeDialog(BuildContext context, AuthProvider authProvider) {
    final qrCode = authProvider.getQRCode();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.qr_code,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            const Text('Your QR Code'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (qrCode != null && qrCode.isNotEmpty) ...[
              Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.qr_code_2,
                        size: 100,
                        color: Colors.grey[700],
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          qrCode,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 8,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Show this QR code to the garbage collector during collection.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[600],
                ),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 48,
                      color: Colors.orange[700],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'QR Code not generated yet',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.orange[800],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Please contact support if this issue persists.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.orange[700],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          if (qrCode != null && qrCode.isNotEmpty)
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Share feature coming soon!')),
                );
              },
              icon: const Icon(Icons.share, size: 18),
              label: const Text('Share'),
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.help_outline, color: Colors.blue[600]),
            ),
            const SizedBox(width: 12),
            const Text('Help & Support'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHelpItem(
              icon: Icons.email_outlined,
              title: 'Email Support',
              subtitle: 'support@trashpoint.com',
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Email copied to clipboard!')),
                );
              },
            ),
            const SizedBox(height: 12),
            _buildHelpItem(
              icon: Icons.phone_outlined,
              title: 'Phone Support',
              subtitle: '+1 (555) 123-4567',
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Phone number copied!')),
                );
              },
            ),
            const SizedBox(height: 12),
            _buildHelpItem(
              icon: Icons.question_answer_outlined,
              title: 'FAQ',
              subtitle: 'Frequently asked questions',
              onTap: () {
                Navigator.pop(context);
                _showComingSoonSnackbar(context, 'FAQ');
              },
            ),
            const SizedBox(height: 12),
            _buildHelpItem(
              icon: Icons.bug_report_outlined,
              title: 'Report a Bug',
              subtitle: 'Help us improve',
              onTap: () {
                Navigator.pop(context);
                _showComingSoonSnackbar(context, 'Bug reporting');
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.grey[700], size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: Colors.grey[400], size: 20),
          ],
        ),
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AboutDialog(
        applicationName: AppTexts.appName,
        applicationVersion: '1.0.0',
        applicationIcon: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(
            Icons.recycling,
            size: 48,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        applicationLegalese: '© 2026 TrashPoint. All rights reserved.',
        children: [
          const SizedBox(height: 16),
          const Text(
            'TrashPoint is a smart garbage management system that connects residents with collectors for efficient waste disposal.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}