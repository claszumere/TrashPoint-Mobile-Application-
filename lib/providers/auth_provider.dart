// lib/providers/auth_provider.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart'; // ✅ NEW IMPORT
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:trash_point/core/services/supabase_service.dart';
import 'package:trash_point/core/services/offline_storage_service.dart';
import 'package:trash_point/core/services/sync_service.dart';
import 'package:trash_point/models/user_model.dart';

/// Provides authentication logic and user session management for TrashPoint.
/// ✅ UPDATED: Fixed notifyListeners() called during build issue
class AuthProvider extends ChangeNotifier {
  UserModel? _currentUser;
  String? _currentUserType; // 'resident' or 'collector'
  Map<String, dynamic>? _userData; // Full user data from DB
  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;
  Map<String, dynamic>? _activitySummary;

  final SupabaseClient _supabase = SupabaseService.client;
  
  // Reference to offline storage service
  final OfflineStorageService _offlineStorage = OfflineStorageService();
  
  // Reference to sync service
  final SyncService _syncService = SyncService();

  // ✅ NEW: Flag to prevent recursive notifications
  bool _isNotifying = false;

  // ============================================
  // ✅ NEW: SAFE NOTIFY LISTENERS METHOD
  // ============================================

  /// Safely notify listeners, avoiding calls during build phase
  void _safeNotifyListeners() {
    if (_isNotifying) return;
    
    try {
      final schedulerPhase = SchedulerBinding.instance.schedulerPhase;
      
      if (schedulerPhase == SchedulerPhase.persistentCallbacks ||
          schedulerPhase == SchedulerPhase.midFrameMicrotasks) {
        // We're during a build, schedule for after
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _doNotify();
        });
      } else {
        // Safe to notify immediately
        _doNotify();
      }
    } catch (e) {
      // Fallback: schedule for next frame
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _doNotify();
      });
    }
  }

  void _doNotify() {
    if (!_isNotifying) {
      _isNotifying = true;
      notifyListeners();
      _isNotifying = false;
    }
  }

  // ============================================
  // GETTERS
  // ============================================

  UserModel? get currentUser => _currentUser;
  String? get currentUserType => _currentUserType;
  Map<String, dynamic>? get userData => _userData;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;
  Map<String, dynamic>? get activitySummary => _activitySummary;

  /// Check if a user is currently authenticated
  bool get isAuthenticated => _currentUser != null;

  /// Check if current user is a resident
  bool get isResident => _currentUserType?.toLowerCase() == 'resident';

  /// Check if current user is a collector
  bool get isCollector => _currentUserType?.toLowerCase() == 'collector';

  /// Get user's display name
  String get displayName => _currentUser?.fullName ?? 'User';

  /// Get user's initials for avatar
  String get userInitials => _currentUser?.initials ?? '?';

  /// Get user's profile image URL
  String? get profileImageUrl => _currentUser?.profileImageUrl;

  /// Check if user has profile image
  bool get hasProfileImage => _currentUser?.hasProfileImage ?? false;

  /// Get profile completion percentage
  int get profileCompletionPercentage =>
      _currentUser?.profileCompletionPercentage ?? 0;

  /// Check if profile is complete
  bool get isProfileComplete => _currentUser?.isProfileComplete ?? false;

  // ============================================
  // SETTERS (Private) - ✅ UPDATED TO USE SAFE NOTIFY
  // ============================================

  void _setLoading(bool value) {
    _isLoading = value;
    _safeNotifyListeners();
  }

  void _setError(String? message) {
    _errorMessage = message;
    _successMessage = null;
    _safeNotifyListeners();
  }

  void _setSuccess(String? message) {
    _successMessage = message;
    _errorMessage = null;
    _safeNotifyListeners();
  }

  void _clearMessages() {
    _errorMessage = null;
    _successMessage = null;
  }

  // ============================================
  // OFFLINE STORAGE & SYNC INTEGRATION
  // ============================================

  /// Set up offline storage and sync service for the current user
  Future<void> _setupOfflineStorageForUser(String userId) async {
    try {
      debugPrint('🔄 Setting up offline storage for user: $userId');
      
      // Initialize offline storage if not already done
      await _offlineStorage.initialize();
      
      // Set the current user for data isolation
      _offlineStorage.setCurrentUser(userId);
      
      // Also set user in sync service
      _syncService.setCurrentUser(userId);
      
      debugPrint('✅ Offline storage and sync service configured for user: $userId');
      
      // Debug: Print current offline data status
      if (_offlineStorage.isAvailable) {
        final pendingCount = await _offlineStorage.getTotalPendingCount();
        debugPrint('📊 User has $pendingCount pending items to sync');
        
        // Log detailed status
        final status = await _offlineStorage.getPendingItemsStatus();
        debugPrint('📋 Pending items status: $status');
      }
    } catch (e) {
      debugPrint('⚠️ Error setting up offline storage: $e');
      // Don't fail login if offline storage fails
    }
  }

  /// Clear offline storage and sync service user reference (call on logout)
  Future<void> _clearOfflineStorageUser() async {
    try {
      debugPrint('🔄 Clearing offline storage user reference...');
      
      // Call the logout handler in offline storage
      await _offlineStorage.onUserLogout();
      
      // Also clear user in sync service
      _syncService.clearCurrentUser();
      
      debugPrint('✅ Offline storage and sync service user cleared');
    } catch (e) {
      debugPrint('⚠️ Error clearing offline storage user: $e');
    }
  }

  /// Handle offline data before logout
  Future<void> _handleOfflineDataBeforeLogout() async {
    try {
      // Check if there's pending data to sync
      final hasPending = await _offlineStorage.hasPendingItems();
      
      if (hasPending) {
        final count = await _offlineStorage.getTotalPendingCount();
        debugPrint('⚠️ User has $count pending items that are not synced');
        debugPrint('   Data will be preserved for when user logs back in');
      }
      
      // Clear user reference from offline storage and sync service
      // Note: This does NOT delete the data, just clears the current user reference
      // Data remains in SQLite associated with the user's collector_id
      await _clearOfflineStorageUser();
      
    } catch (e) {
      debugPrint('⚠️ Error handling offline data before logout: $e');
    }
  }

  // ============================================
  // SESSION MANAGEMENT
  // ============================================

  /// Initialize session (autoload on app start)
  Future<void> initializeSession() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        debugPrint('🔄 Initializing session for user: ${user.id}');

        // Try to load as resident first
        await _loadUserDetails(user.id, 'resident');

        // If not found as resident, try collector
        if (_currentUser == null) {
          await _loadUserDetails(user.id, 'collector');
        }

        if (_currentUser != null) {
          debugPrint(
              '✅ Session initialized: ${_currentUser!.fullName} ($_currentUserType)');
          
          // Set up offline storage for this user
          await _setupOfflineStorageForUser(_currentUser!.id);
          
          // Load activity summary
          await loadActivitySummary();
        } else {
          debugPrint('⚠️ User authenticated but no profile found');
          // Clear offline storage user since profile not found
          _offlineStorage.clearCurrentUser();
          _syncService.clearCurrentUser();
        }
      } else {
        debugPrint('ℹ️ No authenticated user found');
        // Ensure offline storage has no user set
        _offlineStorage.clearCurrentUser();
        _syncService.clearCurrentUser();
      }
    } catch (e) {
      debugPrint('❌ Error initializing session: $e');
      _errorMessage = 'Failed to initialize session';
    }
    _safeNotifyListeners(); // ✅ FIXED
  }

  /// Internal method: fetch user details from Supabase
  Future<void> _loadUserDetails(String userId, String userType) async {
    try {
      final tableName = userType == 'resident' ? 'residents' : 'collectors';

      final response = await _supabase
          .from(tableName)
          .select()
          .match({'id': userId}).maybeSingle();

      if (response != null) {
        debugPrint('✅ User data loaded from $tableName table');

        _userData = response;
        _currentUserType = userType;

        // Create UserModel with all fields including profile image
        _currentUser = UserModel(
          id: response['id'],
          fullName: response['name'],
          email: response['email'],
          role: userType == 'resident' ? 'Resident' : 'Collector',
          phone: response['phone'],
          address: response['address'] ?? response['assigned_area'],
          vehicleNumber: response['vehicle_number'],
          qrCode: response['qr_code'],
          isActive: response['is_active'] ?? true,
          createdAt: response['created_at'],
          profileImageUrl: response['profile_image_url'],
        );
      }
    } catch (e) {
      debugPrint('❌ Error loading user details from $userType: $e');
    }
  }

  /// Reload current user data from database
  Future<bool> reloadUserData() async {
    if (_currentUser == null || _currentUserType == null) {
      return false;
    }

    try {
      await _loadUserDetails(_currentUser!.id, _currentUserType!);
      await loadActivitySummary();
      _safeNotifyListeners(); // ✅ FIXED
      return true;
    } catch (e) {
      debugPrint('❌ Error reloading user data: $e');
      return false;
    }
  }

  // ============================================
  // AUTHENTICATION
  // ============================================

  /// Log in user with email, password, and role
  Future<bool> loginWithRole({
    required String email,
    required String password,
    required String userType,
  }) async {
    _setLoading(true);
    _clearMessages();

    try {
      debugPrint('🔄 Attempting login as $userType');

      // Clear any previous user's offline storage reference
      // This prevents data leakage when switching accounts
      _offlineStorage.clearCurrentUser();
      _syncService.clearCurrentUser();

      final result = await SupabaseService.loginWithRole(
        email: email,
        password: password,
        userType: userType.toLowerCase(),
      );

      if (result['success'] == true) {
        _userData = result['userData'];
        _currentUserType = result['userType'];

        // Create UserModel with all fields
        _currentUser = UserModel(
          id: _userData!['id'],
          fullName: _userData!['name'],
          email: _userData!['email'],
          role: userType.toLowerCase() == 'resident' ? 'Resident' : 'Collector',
          phone: _userData!['phone'],
          address: _userData!['address'] ?? _userData!['assigned_area'],
          vehicleNumber: _userData!['vehicle_number'],
          qrCode: _userData!['qr_code'],
          isActive: _userData!['is_active'] ?? true,
          createdAt: _userData!['created_at'],
          profileImageUrl: _userData!['profile_image_url'],
        );

        debugPrint('✅ Login successful: ${_currentUser!.fullName}');

        // Set up offline storage for this user
        await _setupOfflineStorageForUser(_currentUser!.id);

        // Load activity summary after login
        await loadActivitySummary();

        _setLoading(false);
        _setSuccess('Welcome back, ${_currentUser!.fullName}!');
        return true;
      } else {
        _setError(result['error'] ?? 'Login failed');
        debugPrint('❌ Login failed: $_errorMessage');
      }
    } catch (e) {
      _setError('Unexpected error: $e');
      debugPrint('❌ Login error: $e');
    }

    _setLoading(false);
    return false;
  }

  /// Register a new resident
  /// ⚠️ DEPRECATED: Use the new OTP flow in register_page.dart instead
  Future<bool> registerResident({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String address,
  }) async {
    _setLoading(true);
    _clearMessages();

    try {
      debugPrint('🔄 Registering resident: $name');
      debugPrint('⚠️ WARNING: Using deprecated registration method');

      // Generate QR code for resident
      final qrCode = UserModel.generateQRCode();

      final result = await SupabaseService.registerResident(
        email: email,
        password: password,
        name: name,
        phone: phone,
        address: address,
        qrCode: qrCode,
      );

      if (result['success'] == true) {
        _userData = result['userData'];
        _currentUserType = 'resident';

        _currentUser = UserModel(
          id: _userData!['id'],
          fullName: _userData!['name'],
          email: _userData!['email'],
          role: 'Resident',
          phone: _userData!['phone'],
          address: _userData!['address'],
          qrCode: _userData!['qr_code'],
          isActive: true,
          createdAt: _userData!['created_at'],
          profileImageUrl: _userData!['profile_image_url'],
        );

        debugPrint('✅ Registration successful: ${_currentUser!.fullName}');
        
        // Set up offline storage for new user
        await _setupOfflineStorageForUser(_currentUser!.id);
        
        _setLoading(false);
        _setSuccess('Registration successful! Welcome to TrashPoint!');
        return true;
      } else {
        _setError(result['error'] ?? 'Registration failed');
        debugPrint('❌ Registration failed: $_errorMessage');
      }
    } catch (e) {
      _setError('Unexpected error: $e');
      debugPrint('❌ Registration error: $e');
    }

    _setLoading(false);
    return false;
  }

  /// Register a new collector
  /// ⚠️ DEPRECATED: Use the new OTP flow in register_page.dart instead
  Future<bool> registerCollector({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String vehicleNumber,
    String? assignedArea,
  }) async {
    _setLoading(true);
    _clearMessages();

    try {
      debugPrint('🔄 Registering collector: $name');
      debugPrint('⚠️ WARNING: Using deprecated registration method');

      final result = await SupabaseService.registerCollector(
        email: email,
        password: password,
        name: name,
        phone: phone,
        vehicleNumber: vehicleNumber,
        assignedArea: assignedArea,
      );

      if (result['success'] == true) {
        _userData = result['userData'];
        _currentUserType = 'collector';

        _currentUser = UserModel(
          id: _userData!['id'],
          fullName: _userData!['name'],
          email: _userData!['email'],
          role: 'Collector',
          phone: _userData!['phone'],
          vehicleNumber: _userData!['vehicle_number'],
          address: _userData!['assigned_area'],
          isActive: true,
          createdAt: _userData!['created_at'],
          profileImageUrl: _userData!['profile_image_url'],
        );

        debugPrint('✅ Registration successful: ${_currentUser!.fullName}');
        
        // Set up offline storage for new user
        await _setupOfflineStorageForUser(_currentUser!.id);
        
        _setLoading(false);
        _setSuccess('Registration successful! Welcome to TrashPoint!');
        return true;
      } else {
        _setError(result['error'] ?? 'Registration failed');
        debugPrint('❌ Registration failed: $_errorMessage');
      }
    } catch (e) {
      _setError('Unexpected error: $e');
      debugPrint('❌ Registration error: $e');
    }

    _setLoading(false);
    return false;
  }

  /// Logout current user
  Future<void> logout() async {
    try {
      debugPrint('🔄 Logging out user: ${_currentUser?.fullName}');
      
      // Handle offline storage before logout
      await _handleOfflineDataBeforeLogout();
      
      // Sign out from Supabase
      await _supabase.auth.signOut();
      
      // Clear all local data
      _currentUser = null;
      _currentUserType = null;
      _userData = null;
      _activitySummary = null;
      _errorMessage = null;
      _successMessage = null;
      
      debugPrint('✅ Logout successful - all data cleared');
    } catch (e) {
      debugPrint('❌ Logout error: $e');
      // Still clear local data even if Supabase signout fails
      _currentUser = null;
      _currentUserType = null;
      _userData = null;
      _activitySummary = null;
      
      // Still clear offline storage and sync service user reference
      _offlineStorage.clearCurrentUser();
      _syncService.clearCurrentUser();
    }
    
    _safeNotifyListeners(); // ✅ FIXED
  }

  /// Force logout with option to clear offline data
  Future<void> forceLogout({bool clearOfflineData = false}) async {
    try {
      debugPrint('🔄 Force logging out user: ${_currentUser?.fullName}');
      debugPrint('   Clear offline data: $clearOfflineData');
      
      if (clearOfflineData) {
        // Delete all pending offline data for this user
        await _offlineStorage.clearAllPendingData();
        debugPrint('🗑️ Cleared all pending offline data');
      }
      
      // Clear offline storage and sync service user reference
      await _clearOfflineStorageUser();
      
      // Sign out from Supabase
      await _supabase.auth.signOut();
      
      // Clear all local data
      _currentUser = null;
      _currentUserType = null;
      _userData = null;
      _activitySummary = null;
      _errorMessage = null;
      _successMessage = null;
      
      debugPrint('✅ Force logout successful');
    } catch (e) {
      debugPrint('❌ Force logout error: $e');
      _currentUser = null;
      _currentUserType = null;
      _userData = null;
      _activitySummary = null;
      _offlineStorage.clearCurrentUser();
      _syncService.clearCurrentUser();
    }
    
    _safeNotifyListeners(); // ✅ FIXED
  }

  // ============================================
  // OFFLINE DATA HELPERS
  // ============================================

  /// Get pending sync count for current user
  Future<int> getPendingSyncCount() async {
    try {
      if (_currentUser == null) return 0;
      return await _offlineStorage.getTotalPendingCount();
    } catch (e) {
      debugPrint('❌ Error getting pending sync count: $e');
      return 0;
    }
  }

  /// Check if user has pending data to sync
  Future<bool> hasPendingDataToSync() async {
    try {
      if (_currentUser == null) return false;
      return await _offlineStorage.hasPendingItems();
    } catch (e) {
      debugPrint('❌ Error checking pending data: $e');
      return false;
    }
  }

  /// Get detailed pending sync status
  Future<Map<String, dynamic>> getPendingSyncStatus() async {
    try {
      if (_currentUser == null) {
        return {
          'collections': 0,
          'violations': 0,
          'total': 0,
        };
      }
      return await _offlineStorage.getPendingItemsStatus();
    } catch (e) {
      debugPrint('❌ Error getting pending sync status: $e');
      return {
        'collections': 0,
        'violations': 0,
        'total': 0,
      };
    }
  }

  /// Trigger manual sync
  Future<SyncResult> triggerSync() async {
    try {
      if (_currentUser == null) {
        return SyncResult(
          noUserSet: true,
          error: 'Please log in to sync data',
        );
      }
      return await _syncService.syncAll();
    } catch (e) {
      debugPrint('❌ Error triggering sync: $e');
      return SyncResult(error: e.toString());
    }
  }

  /// Get sync status stream
  Stream<SyncStatus> get syncStatusStream => _syncService.syncStatusStream;

  /// Get pending count stream
  Stream<int> get pendingCountStream => _syncService.pendingCountStream;

  /// Get current sync status
  SyncStatus get currentSyncStatus => _syncService.currentStatus;

  /// Check if sync is in progress
  bool get isSyncing => _syncService.isSyncing;

  // ============================================
  // PROFILE MANAGEMENT
  // ============================================

  /// Update user profile with all fields
  Future<bool> updateProfile({
    required String name,
    String? phone,
    String? address,
  }) async {
    if (_currentUser == null || _currentUserType == null) {
      _setError('No user logged in');
      return false;
    }

    _setLoading(true);
    _clearMessages();

    try {
      debugPrint('🔄 Updating profile for: ${_currentUser!.fullName}');

      final result = await SupabaseService.updateUserProfile(
        userType: _currentUserType!,
        name: name,
        phone: phone,
        address: address,
      );

      if (result['success'] == true) {
        // Reload user data to get updated info
        await _loadUserDetails(_currentUser!.id, _currentUserType!);

        _setLoading(false);
        _setSuccess('Profile updated successfully!');
        debugPrint('✅ Profile updated successfully');
        return true;
      } else {
        _setError(result['error'] ?? 'Failed to update profile');
        debugPrint('❌ Profile update failed: ${result['error']}');
      }
    } catch (e) {
      _setError('Failed to update profile: $e');
      debugPrint('❌ Error updating profile: $e');
    }

    _setLoading(false);
    return false;
  }

  /// Update profile with Map (legacy support)
  Future<bool> updateProfileWithMap(Map<String, dynamic> updates) async {
    if (_currentUser == null || _currentUserType == null) {
      _setError('No user logged in');
      return false;
    }

    _setLoading(true);
    _clearMessages();

    try {
      final success = await SupabaseService.updateProfile(
        userType: _currentUserType!,
        updates: updates,
      );

      if (success) {
        // Reload user data
        await _loadUserDetails(_currentUser!.id, _currentUserType!);
        _setLoading(false);
        _setSuccess('Profile updated successfully!');
        return true;
      } else {
        _setError('Failed to update profile');
      }
    } catch (e) {
      _setError('Failed to update profile: $e');
      debugPrint('❌ Error updating profile: $e');
    }

    _setLoading(false);
    return false;
  }

  // ============================================
  // ENHANCED PROFILE IMAGE MANAGEMENT
  // ============================================

  /// Update profile image with validation and old image cleanup
  Future<bool> updateProfileImage(File imageFile) async {
    if (_currentUser == null || _currentUserType == null) {
      _setError('No user logged in');
      return false;
    }

    _setLoading(true);
    _clearMessages();

    try {
      debugPrint('🔄 Uploading profile image...');

      // Step 1: Validate image file
      final validation = SupabaseService.validateImageFile(imageFile);
      if (validation['isValid'] != true) {
        _setError(validation['error'] ?? 'Invalid image file');
        _setLoading(false);
        return false;
      }

      debugPrint('✅ Image validation passed');
      debugPrint('   Size: ${validation['fileSize']?.toStringAsFixed(2)}MB');
      debugPrint('   Format: ${validation['extension']}');

      // Step 2: Use enhanced upload method that handles old image cleanup
      final result = await SupabaseService.uploadAndUpdateProfileImage(
        imageFile: imageFile,
        userId: _currentUser!.id,
        userType: _currentUserType!,
        oldImageUrl: _currentUser!.profileImageUrl,
      );

      if (result['success'] == true) {
        final imageUrl = result['url'] as String;

        // Update local user model
        _currentUser = _currentUser!.copyWith(profileImageUrl: imageUrl);
        _userData?['profile_image_url'] = imageUrl;

        _setLoading(false);
        _setSuccess('Profile picture updated successfully!');
        debugPrint('✅ Profile image updated: $imageUrl');
        return true;
      } else {
        _setError(result['error'] ?? 'Failed to upload image');
        debugPrint('❌ Profile image upload failed: ${result['error']}');
      }
    } catch (e) {
      _setError('Failed to update profile picture: $e');
      debugPrint('❌ Error updating profile image: $e');
    }

    _setLoading(false);
    return false;
  }

  /// Remove profile image completely (from storage and database)
  Future<bool> removeProfileImage() async {
    if (_currentUser == null || _currentUserType == null) {
      _setError('No user logged in');
      return false;
    }

    // Check if user has a profile image to remove
    if (!hasProfileImage) {
      debugPrint('ℹ️ No profile image to remove');
      // Still update local state to ensure UI is clean
      _currentUser = _currentUser!.copyWith(clearProfileImage: true);
      _userData?['profile_image_url'] = null;
      _safeNotifyListeners(); // ✅ FIXED
      return true;
    }

    _setLoading(true);
    _clearMessages();

    try {
      debugPrint('🔄 Removing profile image...');
      debugPrint('   Current URL: ${_currentUser!.profileImageUrl}');

      // Use enhanced remove method that handles storage cleanup
      final result = await SupabaseService.removeProfileImage(
        userId: _currentUser!.id,
        userType: _currentUserType!,
        currentImageUrl: _currentUser!.profileImageUrl,
      );

      if (result['success'] == true) {
        // CRITICAL: Update local user model IMMEDIATELY
        _currentUser = _currentUser!.copyWith(
          profileImageUrl: null,
        );
        
        // Also clear from userData map
        _userData?['profile_image_url'] = null;
        
        // Force clear the profile image URL
        if (_currentUser!.profileImageUrl != null) {
          // If copyWith didn't work, manually create new user
          _currentUser = UserModel(
            id: _currentUser!.id,
            fullName: _currentUser!.fullName,
            email: _currentUser!.email,
            role: _currentUser!.role,
            phone: _currentUser!.phone,
            address: _currentUser!.address,
            vehicleNumber: _currentUser!.vehicleNumber,
            qrCode: _currentUser!.qrCode,
            isActive: _currentUser!.isActive,
            createdAt: _currentUser!.createdAt,
            profileImageUrl: null,
          );
        }

        debugPrint('✅ Profile image removed - local state updated');
        debugPrint('   New profileImageUrl: ${_currentUser!.profileImageUrl}');
        debugPrint('   hasProfileImage: $hasProfileImage');

        _setLoading(false);
        _setSuccess('Profile picture removed successfully!');
        
        // Force notify listeners to update UI
        _safeNotifyListeners(); // ✅ FIXED
        
        return true;
      } else {
        _setError(result['error'] ?? 'Failed to remove profile picture');
        debugPrint('❌ Profile image removal failed: ${result['error']}');
      }
    } catch (e) {
      _setError('Failed to remove profile picture: $e');
      debugPrint('❌ Error removing profile image: $e');
    }

    _setLoading(false);
    return false;
  }

  /// Alias for removeProfileImage (used in profile_page.dart)
  Future<bool> removeProfilePicture() async {
    return await removeProfileImage();
  }

  /// Upload profile image with progress callback
  Future<bool> updateProfileImageWithProgress(
    File imageFile, {
    Function(double progress)? onProgress,
  }) async {
    if (_currentUser == null || _currentUserType == null) {
      _setError('No user logged in');
      return false;
    }

    _setLoading(true);
    _clearMessages();

    try {
      debugPrint('🔄 Uploading profile image with progress...');

      // Validate image file
      final validation = SupabaseService.validateImageFile(imageFile);
      if (validation['isValid'] != true) {
        _setError(validation['error'] ?? 'Invalid image file');
        _setLoading(false);
        return false;
      }

      // Simulate progress updates
      onProgress?.call(0.1);

      // Delete old image if exists
      if (_currentUser!.profileImageUrl != null &&
          _currentUser!.profileImageUrl!.isNotEmpty) {
        onProgress?.call(0.2);
      }

      onProgress?.call(0.3);

      // Upload new image
      final result = await SupabaseService.uploadAndUpdateProfileImage(
        imageFile: imageFile,
        userId: _currentUser!.id,
        userType: _currentUserType!,
        oldImageUrl: _currentUser!.profileImageUrl,
      );

      onProgress?.call(0.8);

      if (result['success'] == true) {
        final imageUrl = result['url'] as String;

        // Update local user model
        _currentUser = _currentUser!.copyWith(profileImageUrl: imageUrl);
        _userData?['profile_image_url'] = imageUrl;

        onProgress?.call(1.0);

        _setLoading(false);
        _setSuccess('Profile picture updated successfully!');
        debugPrint('✅ Profile image updated with progress');
        return true;
      } else {
        _setError(result['error'] ?? 'Failed to upload image');
      }
    } catch (e) {
      _setError('Failed to update profile picture: $e');
      debugPrint('❌ Error updating profile image: $e');
    }

    _setLoading(false);
    return false;
  }

  /// Check if current profile image URL is valid
  Future<bool> validateCurrentProfileImage() async {
    if (!hasProfileImage || profileImageUrl == null) {
      return false;
    }

    try {
      // Try to fetch the image headers to verify it exists
      final uri = Uri.parse(profileImageUrl!);
      final request = await HttpClient().headUrl(uri);
      final response = await request.close();
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('⚠️ Profile image validation failed: $e');
      return false;
    }
  }

  /// Refresh profile image URL from database
  Future<String?> refreshProfileImageUrl() async {
    if (_currentUser == null || _currentUserType == null) {
      return null;
    }

    try {
      final url = await SupabaseService.getProfileImageUrl(
        userId: _currentUser!.id,
        userType: _currentUserType!,
      );

      if (url != _currentUser!.profileImageUrl) {
        _currentUser = _currentUser!.copyWith(profileImageUrl: url);
        _userData?['profile_image_url'] = url;
        _safeNotifyListeners(); // ✅ FIXED
      }

      return url;
    } catch (e) {
      debugPrint('❌ Error refreshing profile image URL: $e');
      return null;
    }
  }

  // ============================================
  // PASSWORD & ACCOUNT MANAGEMENT
  // ============================================

  /// Change password
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _setLoading(true);
    _clearMessages();

    try {
      debugPrint('🔄 Changing password...');

      final result = await SupabaseService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );

      if (result['success'] == true) {
        _setLoading(false);
        _setSuccess(result['message'] ?? 'Password changed successfully!');
        debugPrint('✅ Password changed successfully');
        return true;
      } else {
        _setError(result['error'] ?? 'Failed to change password');
        debugPrint('❌ Password change failed: ${result['error']}');
      }
    } catch (e) {
      _setError('Failed to change password: $e');
      debugPrint('❌ Error changing password: $e');
    }

    _setLoading(false);
    return false;
  }

  /// Deactivate account
  Future<bool> deactivateAccount(String password) async {
    if (_currentUser == null || _currentUserType == null) {
      _setError('No user logged in');
      return false;
    }

    _setLoading(true);
    _clearMessages();

    try {
      debugPrint('🔄 Deactivating account...');

      // Remove profile image before deactivating
      if (hasProfileImage) {
        await removeProfileImage();
      }

      // Clear offline data before deactivating
      await _offlineStorage.clearAllPendingData();
      await _clearOfflineStorageUser();

      final result = await SupabaseService.deactivateAccount(
        userType: _currentUserType!,
        password: password,
      );

      if (result['success'] == true) {
        // Clear local data
        _currentUser = null;
        _currentUserType = null;
        _userData = null;
        _activitySummary = null;

        _setLoading(false);
        _setSuccess(result['message'] ?? 'Account deactivated');
        debugPrint('✅ Account deactivated');
        return true;
      } else {
        _setError(result['error'] ?? 'Failed to deactivate account');
      }
    } catch (e) {
      _setError('Failed to deactivate account: $e');
    }

    _setLoading(false);
    return false;
  }

  /// Load user activity summary
  Future<void> loadActivitySummary() async {
    if (_currentUser == null || _currentUserType == null) return;

    try {
      final result = await SupabaseService.getUserActivitySummary(
        userId: _currentUser!.id,
        userType: _currentUserType!,
      );

      if (result['success'] == true) {
        _activitySummary = result;
        _activitySummary!['memberSince'] = _currentUser!.formattedCreatedAt;

        // Add pending sync count to activity summary
        final pendingCount = await getPendingSyncCount();
        _activitySummary!['pendingSyncCount'] = pendingCount;

        _safeNotifyListeners(); // ✅ FIXED
      }
    } catch (e) {
      debugPrint('❌ Error loading activity summary: $e');
    }
  }

  /// Validate profile data before update
  Map<String, dynamic> validateProfileData({
    required String name,
    String? phone,
    String? address,
  }) {
    final errors = <String>[];

    // Validate name
    if (name.trim().isEmpty) {
      errors.add('Name is required');
    } else if (name.trim().length < 2) {
      errors.add('Name must be at least 2 characters');
    } else if (name.trim().length > 100) {
      errors.add('Name must be less than 100 characters');
    }

    // Validate phone (optional but if provided, must be valid)
    if (phone != null && phone.isNotEmpty) {
      final phoneRegex = RegExp(r'^[\+]?[(]?[0-9]{1,4}[)]?[-\s\./0-9]*$');
      final digitsOnly = phone.replaceAll(RegExp(r'[^\d]'), '');

      if (!phoneRegex.hasMatch(phone) || digitsOnly.length < 10) {
        errors.add('Please enter a valid phone number');
      }
    }

    // Validate address based on user type
    if (_currentUserType == 'resident') {
      if (address == null || address.trim().isEmpty) {
        errors.add('Address is required for residents');
      } else if (address.trim().length < 5) {
        errors.add('Please enter a complete address');
      }
    }

    return {
      'isValid': errors.isEmpty,
      'errors': errors,
    };
  }

  /// Check if phone number is available
  Future<bool> checkPhoneAvailability(String phone) async {
    if (phone.isEmpty) return true;

    try {
      final isInUse = await SupabaseService.isPhoneInUse(phone);
      return !isInUse;
    } catch (e) {
      debugPrint('❌ Error checking phone availability: $e');
      return true; // Assume available on error
    }
  }

  // ============================================
  // HELPER METHODS
  // ============================================

  /// Get current user's full data
  Map<String, dynamic>? getUserData() {
    return _userData;
  }

  /// Get user ID
  String? getUserId() {
    return _currentUser?.id;
  }

  /// Get user email
  String? getUserEmail() {
    return _currentUser?.email;
  }

  /// Get user role
  String? getUserRole() {
    return _currentUser?.role;
  }

  /// Get user's QR code (for residents)
  String? getQRCode() {
    return _currentUser?.qrCode;
  }

  /// Get user's vehicle number (for collectors)
  String? getVehicleNumber() {
    return _currentUser?.vehicleNumber;
  }

  /// Get formatted member since date
  String getMemberSince() {
    return _currentUser?.formattedCreatedAt ?? 'Unknown';
  }

  /// Clear error message
  void clearError() {
    _errorMessage = null;
    _safeNotifyListeners(); // ✅ FIXED
  }

  /// Clear success message
  void clearSuccess() {
    _successMessage = null;
    _safeNotifyListeners(); // ✅ FIXED
  }

  /// Clear all messages
  void clearAllMessages() {
    _errorMessage = null;
    _successMessage = null;
    _safeNotifyListeners(); // ✅ FIXED
  }

  // ============================================
  // PROFILE GETTERS FOR UI
  // ============================================

  /// Get profile data formatted for display
  Map<String, String> getProfileDisplayData() {
    if (_currentUser == null) {
      return {};
    }

    final data = <String, String>{
      'Name': _currentUser!.fullName,
      'Email': _currentUser!.email,
      'Phone': _currentUser!.formattedPhone,
      'Role': _currentUser!.role,
      'Member Since': _currentUser!.formattedCreatedAt,
    };

    if (isResident) {
      data['Address'] = _currentUser!.formattedAddress;
      data['QR Code'] = _currentUser!.hasQRCode ? 'Generated' : 'Not Generated';
    } else if (isCollector) {
      data['Assigned Area'] = _currentUser!.formattedAddress;
      data['Vehicle Number'] = _currentUser!.vehicleNumber ?? 'Not Assigned';
    }

    return data;
  }

  /// Get editable profile fields
  Map<String, dynamic> getEditableProfileData() {
    if (_currentUser == null) {
      return {};
    }

    return {
      'name': _currentUser!.fullName,
      'phone': _currentUser!.phone ?? '',
      'address': _currentUser!.address ?? '',
      'profileImageUrl': _currentUser!.profileImageUrl,
    };
  }

  /// Get activity stats for profile page
  Map<String, dynamic> getActivityStats() {
    if (_activitySummary == null) {
      return {
        'stat1Label': isResident ? 'Collections' : 'Total Collections',
        'stat1Value': '0',
        'stat2Label': isResident ? 'Violations' : 'Reports Created',
        'stat2Value': '0',
        'stat3Label': 'Member Since',
        'stat3Value': getMemberSince(),
        'pendingSyncCount': '0',
      };
    }

    if (isResident) {
      return {
        'stat1Label': 'Collections',
        'stat1Value': _activitySummary!['collections']?.toString() ?? '0',
        'stat2Label': 'Violations',
        'stat2Value': _activitySummary!['violations']?.toString() ?? '0',
        'stat3Label': 'Member Since',
        'stat3Value': _activitySummary!['memberSince'] ?? getMemberSince(),
        'pendingSyncCount': _activitySummary!['pendingSyncCount']?.toString() ?? '0',
      };
    } else {
      return {
        'stat1Label': 'Total Collections',
        'stat1Value': _activitySummary!['totalCollections']?.toString() ?? '0',
        'stat2Label': 'Today\'s Collections',
        'stat2Value': _activitySummary!['todayCollections']?.toString() ?? '0',
        'stat3Label': 'Reports Created',
        'stat3Value': _activitySummary!['reportsCreated']?.toString() ?? '0',
        'pendingSyncCount': _activitySummary!['pendingSyncCount']?.toString() ?? '0',
      };
    }
  }

  // ============================================
  // DEBUG METHODS
  // ============================================

  /// Debug: Print current state for troubleshooting
  Future<void> debugPrintState() async {
    debugPrint('═══════════════════════════════════════════');
    debugPrint('🔍 DEBUG: AuthProvider State');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('Current User: ${_currentUser?.fullName ?? "None"}');
    debugPrint('User ID: ${_currentUser?.id ?? "None"}');
    debugPrint('User Type: $_currentUserType');
    debugPrint('Is Authenticated: $isAuthenticated');
    debugPrint('Is Collector: $isCollector');
    debugPrint('Is Resident: $isResident');
    debugPrint('');
    debugPrint('Offline Storage User: ${_offlineStorage.currentUserId}');
    debugPrint('Sync Service User: ${_syncService.currentUserId}');
    debugPrint('');
    
    if (_currentUser != null) {
      final pendingCount = await getPendingSyncCount();
      debugPrint('Pending Sync Count: $pendingCount');
      
      final hasPending = await hasPendingDataToSync();
      debugPrint('Has Pending Data: $hasPending');
    }
    
    debugPrint('═══════════════════════════════════════════');
  }

  /// Debug: Get current state as map
  Map<String, dynamic> getDebugState() {
    return {
      'currentUser': _currentUser?.fullName,
      'userId': _currentUser?.id,
      'userType': _currentUserType,
      'isAuthenticated': isAuthenticated,
      'isCollector': isCollector,
      'isResident': isResident,
      'offlineStorageUser': _offlineStorage.currentUserId,
      'syncServiceUser': _syncService.currentUserId,
      'syncStatus': _syncService.currentStatus.toString(),
      'isSyncing': _syncService.isSyncing,
    };
  }
}