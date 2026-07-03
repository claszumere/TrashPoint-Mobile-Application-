import 'package:flutter/material.dart';
import 'package:trash_point/core/services/supabase_service.dart';
import 'package:trash_point/models/violation_model.dart';
import 'package:trash_point/models/user_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:math';

/// Provides data and logic for Resident-related features:
/// - Profile & QR Code Management
/// - Announcements
/// - Violations/Reports
/// - Collection Schedule
/// - Notifications
class ResidentProvider extends ChangeNotifier {
  bool isLoading = false;
  bool hasError = false;
  String? errorMessage;

  // ============================================
  // 🆕 RESIDENT PROFILE & QR CODE
  // ============================================
  UserModel? currentResident;
  String? residentQRCode;
  bool isProfileLoading = false;

  List<Map<String, dynamic>> announcements = [];
  List<ViolationModel> violations = [];
  List<Map<String, dynamic>> schedules = [];
  List<Map<String, dynamic>> notifications = [];
  int unreadNotificationsCount = 0;

  // Real-time subscription channels
  RealtimeChannel? _announcementsChannel;
  RealtimeChannel? _schedulesChannel;
  RealtimeChannel? _notificationsChannel;
  RealtimeChannel? _violationsChannel;

  // ============================================
  // 🆕 QR CODE GENERATION METHODS
  // ============================================

  /// Generate a unique QR code string for a resident
  /// Format: RESIDENT-{timestamp}-{randomString}
  static String generateQRCode() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final randomStr = _generateRandomString(9);
    return 'RESIDENT-$timestamp-$randomStr';
  }

  /// Generate a random alphanumeric string
  static String _generateRandomString(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random();
    return List.generate(length, (index) => chars[random.nextInt(chars.length)]).join();
  }

  /// Validate if a QR code string is in the correct format
  static bool isValidQRCode(String? qrCode) {
    if (qrCode == null || qrCode.isEmpty) return false;
    final regex = RegExp(r'^RESIDENT-\d+-[a-z0-9]+$');
    return regex.hasMatch(qrCode);
  }

  // ============================================
  // 🆕 RESIDENT PROFILE METHODS
  // ============================================

  /// Load resident profile and QR code
  Future<void> loadResidentProfile(String userId) async {
    isProfileLoading = true;
    notifyListeners();

    try {
      print('🔄 Loading resident profile for: $userId');
      
      final userData = await SupabaseService.getUserData('resident');
      
      if (userData != null) {
        currentResident = UserModel.fromMap(userData, userType: 'resident');
        residentQRCode = userData['qr_code'];
        
        print('✅ Resident profile loaded: ${currentResident?.fullName}');
        print('🔲 QR Code: ${residentQRCode ?? "NOT SET"}');
        
        // If no QR code exists, generate one
        if (residentQRCode == null || residentQRCode!.isEmpty) {
          print('⚠️ No QR code found, generating one...');
          await generateAndSaveQRCode(userId);
        }
      } else {
        print('⚠️ No resident data found for user: $userId');
      }
    } catch (e) {
      print('❌ Error loading resident profile: $e');
      errorMessage = 'Failed to load profile: $e';
    } finally {
      isProfileLoading = false;
      notifyListeners();
    }
  }

  /// Generate and save QR code for resident
  Future<bool> generateAndSaveQRCode(String userId) async {
    try {
      final newQRCode = generateQRCode();
      print('🔲 Generated new QR code: $newQRCode');
      
      // Update in Supabase
      final success = await SupabaseService.updateProfile(
        userType: 'resident',
        updates: {'qr_code': newQRCode},
      );

      if (success) {
        residentQRCode = newQRCode;
        if (currentResident != null) {
          currentResident = currentResident!.copyWith(qrCode: newQRCode);
        }
        print('✅ QR code saved successfully');
        notifyListeners();
        return true;
      } else {
        print('❌ Failed to save QR code');
        return false;
      }
    } catch (e) {
      print('❌ Error generating/saving QR code: $e');
      errorMessage = 'Failed to generate QR code: $e';
      return false;
    }
  }

  /// Regenerate QR code (if needed)
  Future<bool> regenerateQRCode(String userId) async {
    print('🔄 Regenerating QR code for user: $userId');
    return await generateAndSaveQRCode(userId);
  }

  /// Check if resident has a valid QR code
  bool get hasValidQRCode => isValidQRCode(residentQRCode);

  /// Get QR code display (shortened version)
  String get qrCodeDisplay {
    if (residentQRCode == null || residentQRCode!.isEmpty) {
      return 'No QR Code';
    }
    if (residentQRCode!.length <= 20) return residentQRCode!;
    return '${residentQRCode!.substring(0, 20)}...';
  }

  // ============================================
  // DASHBOARD LOADING
  // ============================================

  /// Load all resident dashboard data concurrently
  Future<void> loadResidentDashboard(String userId) async {
    isLoading = true;
    hasError = false;
    errorMessage = null;
    notifyListeners();

    try {
      print('🔄 Loading resident dashboard for user: $userId');
      
      await Future.wait([
        loadResidentProfile(userId), // 🆕 Load profile with QR code
        fetchAnnouncements(),
        fetchViolations(userId),
        fetchSchedules(),
        fetchNotifications(userId),
      ]);
      
      print('✅ Resident dashboard loaded successfully');
      isLoading = false;
      notifyListeners();
    } catch (e) {
      print('❌ Error loading resident dashboard: $e');
      hasError = true;
      errorMessage = 'Failed to load data: $e';
      isLoading = false;
      notifyListeners();
    }
  }

  /// Fetch latest announcements for residents
  Future<void> fetchAnnouncements() async {
    try {
      print('🔄 Fetching announcements for residents...');
      
      final response = await SupabaseService.fetchAnnouncements(
        targetAudience: 'residents',
      );
      
      announcements = List<Map<String, dynamic>>.from(response);
      print('✅ Fetched ${announcements.length} announcements');
    } catch (e) {
      print('❌ Error loading announcements: $e');
      hasError = true;
      errorMessage = 'Error loading announcements: $e';
    }
  }

  /// Fetch resident-specific violations/reports
  Future<void> fetchViolations(String userId) async {
    try {
      print('🔄 Fetching violations for user: $userId');
      
      final data = await SupabaseService.fetchViolations(userId);
      violations = data.map((v) => ViolationModel.fromMap(v)).toList();
      
      print('✅ Fetched ${violations.length} violations');
    } catch (e) {
      print('❌ Error loading violations: $e');
      hasError = true;
      errorMessage = 'Error loading violations: $e';
    }
  }

  /// Fetch waste collection schedules for residents
  Future<void> fetchSchedules() async {
    try {
      print('🔄 Fetching schedules for residents...');
      
      final response = await SupabaseService.fetchSchedules(
        targetAudience: 'residents',
        status: 'scheduled',
      );
      
      schedules = List<Map<String, dynamic>>.from(response);
      print('✅ Fetched ${schedules.length} schedules');
    } catch (e) {
      print('❌ Error loading schedules: $e');
      hasError = true;
      errorMessage = 'Error loading schedule: $e';
      
      // Fallback to default schedule
      schedules = [
        {
          'id': 'fallback-1',
          'title': 'Biodegradable Collection',
          'schedule_date': DateTime.now().add(const Duration(days: 1)).toIso8601String().split('T')[0],
          'schedule_time': '08:00:00',
          'trash_type': 'biodegradable',
          'day': 'Monday',
        },
        {
          'id': 'fallback-2',
          'title': 'Non-Biodegradable Collection',
          'schedule_date': DateTime.now().add(const Duration(days: 3)).toIso8601String().split('T')[0],
          'schedule_time': '08:00:00',
          'trash_type': 'non-biodegradable',
          'day': 'Wednesday',
        },
        {
          'id': 'fallback-3',
          'title': 'Recyclable Collection',
          'schedule_date': DateTime.now().add(const Duration(days: 5)).toIso8601String().split('T')[0],
          'schedule_time': '08:00:00',
          'trash_type': 'recyclable',
          'day': 'Friday',
        },
      ];
    }
  }

  /// Fetch notifications for resident
  Future<void> fetchNotifications(String userId) async {
    try {
      print('🔄 Fetching notifications for user: $userId');
      
      final response = await SupabaseService.fetchNotifications(
        userId: userId,
        userType: 'resident',
      );
      
      notifications = List<Map<String, dynamic>>.from(response);
      
      // Count unread notifications
      unreadNotificationsCount = notifications.where((n) => n['is_read'] == false).length;
      
      print('✅ Fetched ${notifications.length} notifications ($unreadNotificationsCount unread)');
    } catch (e) {
      print('❌ Error loading notifications: $e');
      errorMessage = 'Error loading notifications: $e';
    }
  }

  // ============================================
  // NOTIFICATION METHODS
  // ============================================

  /// Mark notification as read
  Future<void> markNotificationAsRead(String notificationId) async {
    try {
      await SupabaseService.markNotificationAsRead(notificationId);
      
      // Update local state
      final index = notifications.indexWhere((n) => n['id'] == notificationId);
      if (index != -1) {
        notifications[index]['is_read'] = true;
        unreadNotificationsCount = notifications.where((n) => n['is_read'] == false).length;
        notifyListeners();
      }
    } catch (e) {
      print('❌ Error marking notification as read: $e');
    }
  }

  /// Mark all notifications as read
  Future<void> markAllNotificationsAsRead(String userId) async {
    try {
      await SupabaseService.markAllNotificationsAsRead(userId, 'resident');
      
      // Update local state
      for (var notification in notifications) {
        notification['is_read'] = true;
      }
      unreadNotificationsCount = 0;
      notifyListeners();
      
      print('✅ All notifications marked as read');
    } catch (e) {
      print('❌ Error marking all notifications as read: $e');
    }
  }

  // ============================================
  // SCHEDULE HELPER METHODS
  // ============================================

  /// Get upcoming schedules (next 7 days)
  List<Map<String, dynamic>> getUpcomingSchedules() {
    final now = DateTime.now();
    final nextWeek = now.add(const Duration(days: 7));
    
    return schedules.where((schedule) {
      try {
        final scheduleDate = DateTime.parse(schedule['schedule_date']);
        return scheduleDate.isAfter(now) && scheduleDate.isBefore(nextWeek);
      } catch (e) {
        return false;
      }
    }).toList();
  }

  /// Get today's schedules
  List<Map<String, dynamic>> getTodaySchedules() {
    final today = DateTime.now().toIso8601String().split('T')[0];
    
    return schedules.where((schedule) {
      return schedule['schedule_date'] == today;
    }).toList();
  }

  /// Get next collection date for a specific trash type
  Map<String, dynamic>? getNextCollectionForType(String trashType) {
    final now = DateTime.now();
    
    try {
      final typeSchedules = schedules.where((schedule) {
        final scheduleDate = DateTime.tryParse(schedule['schedule_date'] ?? '');
        final type = schedule['trash_type']?.toString().toLowerCase();
        return scheduleDate != null && 
               scheduleDate.isAfter(now) && 
               type == trashType.toLowerCase();
      }).toList();

      if (typeSchedules.isNotEmpty) {
        typeSchedules.sort((a, b) {
          final dateA = DateTime.parse(a['schedule_date']);
          final dateB = DateTime.parse(b['schedule_date']);
          return dateA.compareTo(dateB);
        });
        return typeSchedules.first;
      }
    } catch (e) {
      print('❌ Error getting next collection: $e');
    }
    return null;
  }

  // ============================================
// VIOLATION HELPER METHODS
// ============================================

/// Get recent violations (last 30 days)
List<ViolationModel> getRecentViolations() {
  final thirtyDaysAgo = DateTime.now().subtract(const Duration(days: 30));
  
  return violations.where((violation) {
    // Parse the timestamp string to DateTime
    final dateString = violation.timestamp;
    if (dateString == null) return false;
    
    // Try to parse the string to DateTime
    final date = DateTime.tryParse(dateString);
    return date != null && date.isAfter(thirtyDaysAgo);
  }).toList();
}

  /// Get violation count by status
  Map<String, int> getViolationCountByStatus() {
    return {
      'reported': violations.where((v) => v.status == 'reported').length,
      'reviewing': violations.where((v) => v.status == 'reviewing').length,
      'resolved': violations.where((v) => v.status == 'resolved').length,
      'total': violations.length,
    };
  }

  /// Get violation count by trash type
  Map<String, int> getViolationCountByType() {
    return {
      'biodegradable': violations.where((v) => v.trashType.toLowerCase() == 'biodegradable').length,
      'non-biodegradable': violations.where((v) => v.trashType.toLowerCase() == 'non-biodegradable').length,
      'recyclable': violations.where((v) => v.trashType.toLowerCase() == 'recyclable' || v.trashType.toLowerCase() == 'non-recyclable').length,
      'hazardous': violations.where((v) => v.trashType.toLowerCase() == 'hazardous' || v.trashType.toLowerCase() == 'hazard').length,
    };
  }

  // ============================================
  // REAL-TIME SUBSCRIPTIONS
  // ============================================

  /// Subscribe to real-time announcements
  void subscribeToAnnouncements() {
    _announcementsChannel?.unsubscribe();
    
    _announcementsChannel = SupabaseService.subscribeToAnnouncements(
      (newAnnouncement) {
        print('🔔 New announcement received: ${newAnnouncement['title']}');
        
        // Check if it's for residents
        final targetAudience = newAnnouncement['target_audience'];
        if (targetAudience == 'all' || targetAudience == 'residents') {
          announcements.insert(0, newAnnouncement);
          notifyListeners();
        }
      },
    );
  }

  /// Subscribe to real-time schedules
  void subscribeToSchedules() {
    _schedulesChannel?.unsubscribe();
    
    _schedulesChannel = SupabaseService.subscribeToSchedules(
      (newSchedule) {
        print('🔔 New schedule received: ${newSchedule['title']}');
        
        // Check if it's for residents
        final targetAudience = newSchedule['target_audience'];
        if (targetAudience == 'all' || targetAudience == 'residents') {
          schedules.insert(0, newSchedule);
          notifyListeners();
        }
      },
    );
  }

  /// Subscribe to real-time notifications
  void subscribeToNotifications(String userId) {
    _notificationsChannel?.unsubscribe();
    
    _notificationsChannel = SupabaseService.subscribeToNotifications(
      userId,
      (newNotification) {
        print('🔔 New notification received: ${newNotification['title']}');
        
        notifications.insert(0, newNotification);
        unreadNotificationsCount++;
        notifyListeners();
      },
    );
  }

  /// 🆕 Subscribe to real-time violations for this resident
  void subscribeToViolations(String userId) {
    _violationsChannel?.unsubscribe();
    
    _violationsChannel = SupabaseService.subscribeToResidentViolations(
      userId,
      (violationChange) {
        print('🔔 Violation change received: ${violationChange['event']}');
        
        final event = violationChange['event'];
        final newData = violationChange['new'] as Map<String, dynamic>?;
        
        if (event == 'INSERT' && newData != null) {
          // New violation added
          violations.insert(0, ViolationModel.fromMap(newData));
          notifyListeners();
        } else if (event == 'UPDATE' && newData != null) {
          // Violation updated
          final index = violations.indexWhere((v) => v.id == newData['id']);
          if (index != -1) {
            violations[index] = ViolationModel.fromMap(newData);
            notifyListeners();
          }
        } else if (event == 'DELETE') {
          // Violation deleted
          final oldData = violationChange['old'] as Map<String, dynamic>?;
          if (oldData != null) {
            violations.removeWhere((v) => v.id == oldData['id']);
            notifyListeners();
          }
        }
      },
    );
  }

  /// Initialize real-time subscriptions
  void initializeRealtimeSubscriptions(String userId) {
    print('🔄 Initializing real-time subscriptions for resident...');
    subscribeToAnnouncements();
    subscribeToSchedules();
    subscribeToNotifications(userId);
    subscribeToViolations(userId); // 🆕 Subscribe to violations
  }

  /// Unsubscribe from all real-time channels
  void unsubscribeAll() {
    print('🔄 Unsubscribing from all real-time channels...');
    _announcementsChannel?.unsubscribe();
    _schedulesChannel?.unsubscribe();
    _notificationsChannel?.unsubscribe();
    _violationsChannel?.unsubscribe();
  }

  // ============================================
  // DATA MANAGEMENT
  // ============================================

  /// Manually refresh all resident data
  Future<void> refreshData(String userId) async {
    print('🔄 Refreshing resident data...');
    await loadResidentDashboard(userId);
  }

  /// Refresh only QR code data
  Future<void> refreshQRCode(String userId) async {
    print('🔄 Refreshing QR code...');
    await loadResidentProfile(userId);
  }

  /// Clear all data (for logout)
  void clearData() {
    currentResident = null;
    residentQRCode = null;
    announcements = [];
    violations = [];
    schedules = [];
    notifications = [];
    unreadNotificationsCount = 0;
    hasError = false;
    errorMessage = null;
    unsubscribeAll();
    notifyListeners();
  }

  // ============================================
  // 🆕 PROFILE UPDATE METHODS
  // ============================================

  /// Update resident profile
  Future<bool> updateResidentProfile({
    String? name,
    String? phone,
    String? address,
  }) async {
    try {
      final updates = <String, dynamic>{};
      if (name != null) updates['name'] = name;
      if (phone != null) updates['phone'] = phone;
      if (address != null) updates['address'] = address;

      if (updates.isEmpty) return true;

      final success = await SupabaseService.updateProfile(
        userType: 'resident',
        updates: updates,
      );

      if (success && currentResident != null) {
        currentResident = currentResident!.copyWith(
          fullName: name ?? currentResident!.fullName,
          phone: phone ?? currentResident!.phone,
          address: address ?? currentResident!.address,
        );
        notifyListeners();
        print('✅ Profile updated successfully');
      }

      return success;
    } catch (e) {
      print('❌ Error updating profile: $e');
      errorMessage = 'Failed to update profile: $e';
      return false;
    }
  }

  // ============================================
  // GETTERS FOR UI
  // ============================================

  /// Get resident name
  String get residentName => currentResident?.fullName ?? 'Resident';

  /// Get resident email
  String get residentEmail => currentResident?.email ?? '';

  /// Get resident address
  String get residentAddress => currentResident?.address ?? 'No address';

  /// Get resident phone
  String get residentPhone => currentResident?.phone ?? 'No phone';

  /// Check if profile is loaded
  bool get isProfileLoaded => currentResident != null;

  /// Get total unresolved violations
  int get unresolvedViolationsCount => 
      violations.where((v) => v.status != 'resolved').length;

  /// Check if there are any active violations
  bool get hasActiveViolations => unresolvedViolationsCount > 0;

  @override
  void dispose() {
    unsubscribeAll();
    super.dispose();
  }
}