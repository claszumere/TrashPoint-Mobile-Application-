// lib/core/services/supabase_service.dart

import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static final SupabaseClient _client = Supabase.instance.client;

  /// Get Supabase client instance
  static SupabaseClient get client => _client;



  // ================= ✅ NEW: CONSTANTS FOR TYPES =================

  /// Trash type constants including "All Types"
  // ignore: constant_identifier_names
  static const Map<String, String> TRASH_TYPES = {
    'ALL_TYPES': 'All Types',
    'BIODEGRADABLE': 'Biodegradable',
    'NON_BIODEGRADABLE': 'Non-Biodegradable',
    'RECYCLABLE': 'Recyclable',
    'HAZARDOUS': 'Hazardous',
  };

  /// Violation type constants including "All Types"
  // ignore: constant_identifier_names
  static const Map<String, String> VIOLATION_TYPES = {
    'ALL_TYPES': 'All Types',
    'IMPROPER_SEGREGATION': 'Improper Segregation',
    'ILLEGAL_DUMPING': 'Illegal Dumping',
    'MISSED_COLLECTION': 'Missed Collection',
    'CONTAMINATION': 'Contamination',
    'OVERFLOWING_BIN': 'Overflowing Bin',
  };

  /// List of trash types for dropdowns
  static List<String> get trashTypesList => [
    'All Types',
    'Biodegradable',
    'Non-Biodegradable',
    'Recyclable',
    'Hazardous',
  ];

  /// List of violation types for dropdowns
  static List<String> get violationTypesList => [
    'All Types',
    'Improper Segregation',
    'Illegal Dumping',
    'Missed Collection',
    'Contamination',
    'Overflowing Bin',
  ];

  // ================= ✅ NEW: HELPER FUNCTIONS FOR "ALL TYPES" =================

  /// Check if a type value is "All Types"
  static bool isAllTypes(String? type) {
    if (type == null || type.isEmpty) return false;
    final normalizedType = type.toLowerCase().trim();
    return normalizedType == 'all types' || normalizedType == 'all';
  }

  /// Normalize trash type for consistent comparison
  static String normalizeTrashType(String? trashType) {
    if (trashType == null || trashType.isEmpty) return 'unknown';
    final lower = trashType.toLowerCase().trim();

    // Handle "All Types"
    if (lower == 'all types' || lower == 'all') return 'all_types';

    if (lower == 'biodegradable') return 'biodegradable';
    if (lower == 'non-biodegradable') return 'non_biodegradable';
    if (lower == 'recyclable' || lower == 'non-recyclable') return 'recyclable';
    if (lower == 'hazard' || lower == 'hazardous') return 'hazardous';

    return 'unknown';
  }

  /// Normalize violation type for consistent comparison
  static String normalizeViolationType(String? violationType) {
    if (violationType == null || violationType.isEmpty) return 'unknown';
    final lower = violationType.toLowerCase().trim();

    // Handle "All Types"
    if (lower == 'all types' || lower == 'all') return 'all_types';

    if (lower.contains('improper') || lower.contains('segregation')) {
      return 'improper_segregation';
    }
    if (lower.contains('illegal') || lower.contains('dumping')) {
      return 'illegal_dumping';
    }
    if (lower.contains('missed') || lower.contains('collection')) {
      return 'missed_collection';
    }
    if (lower.contains('contamination')) return 'contamination';
    if (lower.contains('overflow')) return 'overflowing_bin';

    return 'other';
  }

  /// Get display label for trash type
  static String getTrashTypeLabel(String? type) {
    if (type == null || type.isEmpty) return 'Unknown';
    if (isAllTypes(type)) return 'All Types';

    // Capitalize first letter of each word
    return type
        .split(RegExp(r'[-_\s]'))
        .map((word) => word.isNotEmpty
            ? '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}'
            : '')
        .join(' ');
  }

  /// Get color hex for trash type (for UI)
  static int getTrashTypeColor(String? type) {
    final normalizedType = normalizeTrashType(type);

    const colors = {
      'biodegradable': 0xFF22C55E, // Green
      'non_biodegradable': 0xFFEF4444, // Red
      'recyclable': 0xFF3B82F6, // Blue
      'hazardous': 0xFFF59E0B, // Orange/Amber
      'all_types': 0xFF8B5CF6, // Purple
      'unknown': 0xFF6B7280, // Gray
    };

    return colors[normalizedType] ?? colors['unknown']!;
  }

  /// Get color hex for violation type (for UI)
  static int getViolationTypeColor(String? violationType) {
    final normalizedType = normalizeViolationType(violationType);

    const colors = {
      'improper_segregation': 0xFFEF4444, // Red
      'illegal_dumping': 0xFFDC2626, // Dark Red
      'missed_collection': 0xFFF59E0B, // Amber
      'contamination': 0xFFEAB308, // Yellow
      'overflowing_bin': 0xFFF97316, // Orange
      'all_types': 0xFF8B5CF6, // Purple
      'other': 0xFF6B7280, // Gray
    };

    return colors[normalizedType] ?? colors['other']!;
  }

  // ============================================================
  // ✅ MULTI-SELECT: JSON Array Parsing & Encoding Helpers
  // ============================================================

  /// Parse trash_type from database - handles both JSON array and single string
  // ignore: unintended_html_in_doc_comment
  /// Returns List<String> of types
  static List<String> parseTrashTypes(dynamic value) {
    if (value == null) return [];
    
    // Already a list
    if (value is List) {
      return value.map((e) => e.toString()).toList();
    }
    
    // String - could be JSON array or single value
    if (value is String) {
      if (value.isEmpty) return [];
      
      // Try to parse as JSON array
      try {
        final decoded = jsonDecode(value);
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
        // Parsed but not a list - return as single item
        return [decoded.toString()];
      } catch (_) {
        // Not valid JSON - treat as single string value
        return [value];
      }
    }
    
    return [];
  }

  /// Encode trash types list to JSON string for database storage
  static String encodeTrashTypes(List<String> types) {
    if (types.isEmpty) return '[]';
    return jsonEncode(types);
  }

  // ignore: unintended_html_in_doc_comment
  /// Encode Set<String> to JSON string
  static String encodeTrashTypesFromSet(Set<String> types) {
    return encodeTrashTypes(types.toList());
  }

  /// All individual trash type options (excluding "All Types")
  static const List<String> allIndividualTrashTypes = [
    'Biodegradable',
    'Non-Biodegradable',
    'Recyclable',
    'Hazardous',
  ];

  /// Check if a list contains all individual trash types
  static bool isAllTypesSelected(List<String> types) {
    if (types.isEmpty) return false;
    return allIndividualTrashTypes.every(
      (type) => types.any((t) => t.toLowerCase() == type.toLowerCase())
    );
  }

  /// Check if a dynamic value represents "All Types" selected
  static bool hasAllTypesSelected(dynamic value) {
    final types = parseTrashTypes(value);
    return isAllTypesSelected(types);
  }

  /// Get display string for multiple trash types
  static String getTrashTypesDisplay(dynamic value) {
    final types = parseTrashTypes(value);
    
    if (types.isEmpty) return 'Unknown';
    if (isAllTypesSelected(types)) return 'All Types (${types.length})';
    if (types.length == 1) return types.first;
    if (types.length == 2) return types.join(', ');
    return '${types.take(2).join(', ')} +${types.length - 2} more';
  }

  /// Get short display for multiple trash types
  static String getTrashTypesShort(dynamic value) {
    final types = parseTrashTypes(value);
    
    if (types.isEmpty) return 'Unknown';
    if (isAllTypesSelected(types)) return 'All Types';
    if (types.length == 1) return types.first;
    return '${types.length} Types';
  }

  /// Check if a specific type is in the trash types value
  static bool containsTrashType(dynamic value, String typeToCheck) {
    final types = parseTrashTypes(value);
    return types.any((t) => t.toLowerCase() == typeToCheck.toLowerCase());
  }

  /// Get color for multi-select trash types (returns purple if all types)
  static int getMultiTrashTypeColor(dynamic value) {
    final types = parseTrashTypes(value);
    
    if (types.isEmpty) return 0xFF6B7280; // Gray
    if (isAllTypesSelected(types)) return 0xFF8B5CF6; // Purple for All Types
    if (types.length > 1) return 0xFF6366F1; // Indigo for multiple
    
    // Single type - use existing color function
    return getTrashTypeColor(types.first);
  }

  /// Count occurrences of each trash type from a list of records
  /// Each record's trash_type can be a JSON array
  static Map<String, int> countTrashTypesFromRecords(
    List<Map<String, dynamic>> records, {
    String fieldName = 'trash_type',
  }) {
    final Map<String, int> counts = {
      'biodegradable': 0,
      'nonBiodegradable': 0,
      'recyclable': 0,
      'hazardous': 0,
      'allTypes': 0,
      'unknown': 0,
    };
    
    for (final record in records) {
      final types = parseTrashTypes(record[fieldName]);
      
      // Check if all types are selected
      if (isAllTypesSelected(types)) {
        counts['allTypes'] = (counts['allTypes'] ?? 0) + 1;
      }
      
      // Count individual types
      for (final type in types) {
        final normalized = normalizeTrashType(type);
        switch (normalized) {
          case 'biodegradable':
            counts['biodegradable'] = (counts['biodegradable'] ?? 0) + 1;
            break;
          case 'non_biodegradable':
            counts['nonBiodegradable'] = (counts['nonBiodegradable'] ?? 0) + 1;
            break;
          case 'recyclable':
            counts['recyclable'] = (counts['recyclable'] ?? 0) + 1;
            break;
          case 'hazardous':
            counts['hazardous'] = (counts['hazardous'] ?? 0) + 1;
            break;
          default:
            counts['unknown'] = (counts['unknown'] ?? 0) + 1;
        }
      }
    }
    
    return counts;
  }

  /// Filter records by trash type - works with JSON arrays
  static List<Map<String, dynamic>> filterByTrashType(
    List<Map<String, dynamic>> records,
    String? filterType, {
    String fieldName = 'trash_type',
  }) {
    // No filter or "all" - return everything
    if (filterType == null || filterType.toLowerCase() == 'all') {
      return records;
    }
    
    // Filter by specific type
    return records.where((record) {
      final types = parseTrashTypes(record[fieldName]);
      
      // If filtering for "All Types", find records with all types selected
      if (isAllTypes(filterType)) {
        return isAllTypesSelected(types);
      }
      
      // Check if the filter type is in the record's types
      return types.any((t) => t.toLowerCase() == filterType.toLowerCase());
    }).toList();
  }


  // ================= AUTH SECTION =================

  /// Sign in user
  static Future<AuthResponse> login(String email, String password) async {
    return await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  /// Register user (basic auth only - use registerResident or registerCollector for full registration)
  static Future<AuthResponse> register(String email, String password) async {
    return await _client.auth.signUp(email: email, password: password);
  }

  /// Register Resident with full profile
  static Future<Map<String, dynamic>> registerResident({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String address,
    required String qrCode,
  }) async {
    try {
      debugPrint('🔄 Starting resident registration...');
      debugPrint('📧 Email: $email');
      debugPrint('👤 Name: $name');
      debugPrint('🔲 QR Code: $qrCode');

      final authResponse = await _client.auth.signUp(
        email: email,
        password: password,
      );

      if (authResponse.user == null) {
        debugPrint('❌ Failed to create auth user');
        return {'success': false, 'error': 'Failed to create account'};
      }

      debugPrint('✅ Auth user created: ${authResponse.user!.id}');

      final resident = await _client
          .from('residents')
          .insert({
            'id': authResponse.user!.id,
            'name': name,
            'email': email,
            'phone': phone,
            'address': address,
            'qr_code': qrCode,
            'is_active': true,
            'created_at': DateTime.now().toUtc().toIso8601String(),
          })
          .select()
          .single();

      debugPrint('✅ Resident record created with QR code!');
      debugPrint('📊 Resident data: $resident');

      return {
        'success': true,
        'user': authResponse.user,
        'userData': resident,
        'userType': 'resident',
        'message': 'Registration successful! Your QR code has been generated.',
      };
    } catch (e) {
      debugPrint('❌ Registration error: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Register Collector with full profile
  static Future<Map<String, dynamic>> registerCollector({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String vehicleNumber,
    String? assignedArea,
  }) async {
    try {
      final authResponse = await _client.auth.signUp(
        email: email,
        password: password,
      );

      if (authResponse.user == null) {
        return {'success': false, 'error': 'Failed to create account'};
      }

      final collector = await _client
          .from('collectors')
          .insert({
            'id': authResponse.user!.id,
            'name': name,
            'email': email,
            'phone': phone,
            'vehicle_number': vehicleNumber,
            'assigned_area': assignedArea,
            'is_active': true,
            'created_at': DateTime.now().toUtc().toIso8601String(),
          })
          .select()
          .single();

      return {
        'success': true,
        'user': authResponse.user,
        'userData': collector,
        'userType': 'collector'
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Get user data by type
  static Future<Map<String, dynamic>?> getUserData(String userType) async {
    try {
      final userId = currentUser?.id;
      if (userId == null) return null;

      final tableName = userType == 'resident' ? 'residents' : 'collectors';
      final data =
          await _client.from(tableName).select().match({'id': userId}).single();

      return data;
    } catch (e) {
      return null;
    }
  }

  /// Login user with role verification
  static Future<Map<String, dynamic>> loginWithRole({
    required String email,
    required String password,
    required String userType,
  }) async {
    try {
      debugPrint('🔄 Starting login...');
      debugPrint('📧 Email: $email');
      debugPrint('👤 User Type: $userType');

      final authResponse = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (authResponse.user == null) {
        return {'success': false, 'error': 'Invalid email or password'};
      }

      debugPrint('✅ Auth successful: ${authResponse.user!.id}');

      final tableName = userType == 'resident' ? 'residents' : 'collectors';

      final userData = await _client
          .from(tableName)
          .select()
          .match({'id': authResponse.user!.id}).maybeSingle();

      if (userData == null) {
        await _client.auth.signOut();
        return {
          'success': false,
          'error':
              'Account not found as $userType. Please check your account type.'
        };
      }

      if (userData['is_active'] == false) {
        await _client.auth.signOut();
        return {
          'success': false,
          'error': 'Your account has been deactivated. Please contact support.'
        };
      }

      debugPrint('✅ Login successful: ${userData['name']} ($userType)');

      return {
        'success': true,
        'user': authResponse.user,
        'userData': userData,
        'userType': userType,
        'message': 'Welcome back, ${userData['name']}!'
      };
    } catch (e) {
      debugPrint('❌ Error logging in: $e');
      return {
        'success': false,
        'error': 'Login failed: ${e.toString()}',
      };
    }
  }

  /// Sign out current user
  static Future<void> logout() async {
    await _client.auth.signOut();
  }

  // ================= PASSWORD RESET WITH OTP SECTION =================

  static Future<Map<String, dynamic>> sendPasswordResetOTP({
    required String email,
  }) async {
    try {
      debugPrint('🔄 Sending password reset OTP to: $email');

      await _client.auth.signInWithOtp(
        email: email,
        shouldCreateUser: false,
      );

      debugPrint('✅ Password reset OTP sent successfully!');

      return {
        'success': true,
        'message': 'A 6-digit code has been sent to your email address.',
      };
    } on AuthException catch (e) {
      debugPrint('❌ Auth error during OTP send: ${e.message}');

      String errorMessage = 'Failed to send verification code';

      if (e.message.toLowerCase().contains('user not found') ||
          e.message.toLowerCase().contains('no user found')) {
        errorMessage = 'No account found with this email address';
      } else if (e.message.toLowerCase().contains('rate limit')) {
        errorMessage = 'Too many requests. Please wait a moment and try again';
      } else if (e.message.toLowerCase().contains('invalid email')) {
        errorMessage = 'Please enter a valid email address';
      } else {
        errorMessage = e.message;
      }

      return {
        'success': false,
        'error': errorMessage,
      };
    } catch (e) {
      debugPrint('❌ Error sending password reset OTP: $e');
      return {
        'success': false,
        'error': 'An unexpected error occurred. Please try again.',
      };
    }
  }

  static Future<Map<String, dynamic>> verifyPasswordResetOTP({
    required String email,
    required String otpCode,
  }) async {
    try {
      debugPrint('🔄 Verifying OTP code for: $email');

      final response = await _client.auth.verifyOTP(
        email: email,
        token: otpCode,
        type: OtpType.email,
      );

      if (response.session != null) {
        debugPrint('✅ OTP verified successfully!');
        return {
          'success': true,
          'message': 'Code verified successfully!',
          'session': response.session,
        };
      } else {
        return {
          'success': false,
          'error': 'Invalid verification code',
        };
      }
    } on AuthException catch (e) {
      debugPrint('❌ Auth error during OTP verification: ${e.message}');

      String errorMessage = 'Invalid verification code';

      if (e.message.toLowerCase().contains('expired')) {
        errorMessage = 'Code has expired. Please request a new one';
      } else if (e.message.toLowerCase().contains('invalid')) {
        errorMessage = 'Invalid code. Please check and try again';
      } else {
        errorMessage = e.message;
      }

      return {
        'success': false,
        'error': errorMessage,
      };
    } catch (e) {
      debugPrint('❌ Error verifying OTP: $e');
      return {
        'success': false,
        'error': 'An unexpected error occurred. Please try again.',
      };
    }
  }

  static Future<Map<String, dynamic>> updatePasswordAfterReset({
    required String newPassword,
  }) async {
    try {
      debugPrint('🔄 Updating password...');

      final response = await _client.auth.updateUser(
        UserAttributes(password: newPassword),
      );

      if (response.user != null) {
        await _client.auth.signOut();

        debugPrint('✅ Password updated successfully!');
        return {
          'success': true,
          'message': 'Your password has been updated successfully!',
        };
      } else {
        return {
          'success': false,
          'error': 'Failed to update password',
        };
      }
    } on AuthException catch (e) {
      debugPrint('❌ Auth error during password update: ${e.message}');

      String errorMessage = 'Failed to update password';

      if (e.message.toLowerCase().contains('weak')) {
        errorMessage = 'Password is too weak. Please use a stronger password';
      } else if (e.message.toLowerCase().contains('same')) {
        errorMessage = 'New password cannot be the same as your old password';
      } else if (e.message.toLowerCase().contains('session')) {
        errorMessage = 'Session expired. Please start over';
      } else {
        errorMessage = e.message;
      }

      return {
        'success': false,
        'error': errorMessage,
      };
    } catch (e) {
      debugPrint('❌ Error updating password: $e');
      return {
        'success': false,
        'error': 'An unexpected error occurred. Please try again.',
      };
    }
  }

  static Future<Map<String, dynamic>> resendPasswordResetOTP({
    required String email,
  }) async {
    return await sendPasswordResetOTP(email: email);
  }

  static User? get currentUser => _client.auth.currentUser;

  static bool get isLoggedIn => currentUser != null;

      // ================= REGISTRATION WITH OTP VERIFICATION =================

  /// Check if email is already registered
  static Future<bool> isEmailRegistered(String email) async {
    try {
      // Try to check in residents table
      final resident = await _client
          .from('residents')
          .select('id')
          .eq('email', email)
          .maybeSingle();
      
      if (resident != null) return true;

      // Check in collectors table
      final collector = await _client
          .from('collectors')
          .select('id')
          .eq('email', email)
          .maybeSingle();
      
      return collector != null;
    } catch (e) {
      debugPrint('Error checking email: $e');
      return false;
    }
  }

  /// Step 1: Register and send OTP - DEFENSIVE VERSION
static Future<Map<String, dynamic>> registerAndSendOTP({
  required String email,
  required String password,
}) async {
  try {
    debugPrint('════════════════════════════════════════════');
    debugPrint('🚀 registerAndSendOTP() STARTED');
    debugPrint('📧 Email: $email');
    debugPrint('════════════════════════════════════════════');

    // ✅ DEFENSIVE: Sign out any existing session FIRST
    if (_client.auth.currentSession != null) {
      debugPrint('⚠️ Existing session found - signing out first');
      await _client.auth.signOut();
      await Future.delayed(const Duration(milliseconds: 300));
    }

    // Check if email already exists
    final emailExists = await isEmailRegistered(email);
    if (emailExists) {
      return {
        'success': false,
        'error': 'This email is already registered. Please login instead.',
      };
    }

    debugPrint('🔄 Creating auth user with signUp()...');

    final authResponse = await _client.auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: null,
    );

    debugPrint('📊 SignUp Response received:');
    debugPrint('   User ID: ${authResponse.user?.id}');
    debugPrint('   Session: ${authResponse.session != null ? "EXISTS ⚠️" : "NULL ✅"}');

    if (authResponse.user == null) {
      return {
        'success': false,
        'error': 'Failed to create account. Please try again.',
      };
    }

    final userId = authResponse.user!.id;

    // ✅ CRITICAL: ALWAYS sign out after signUp, regardless of session status
    debugPrint('🔒 Force signing out to prevent auto-login...');
    try {
      await _client.auth.signOut();
      debugPrint('✅ Sign out completed');
    } catch (signOutError) {
      debugPrint('⚠️ Sign out error: $signOutError');
    }

    // Wait a bit for state to settle
    await Future.delayed(const Duration(milliseconds: 500));

    // ✅ Verify session is actually cleared
    if (_client.auth.currentSession != null) {
      debugPrint('⚠️ Session still exists after signOut! Trying again...');
      await _client.auth.signOut();
      await Future.delayed(const Duration(milliseconds: 300));
    }

    debugPrint('✅ Final session status: ${_client.auth.currentSession == null ? "CLEARED ✅" : "STILL EXISTS ❌"}');

    return {
      'success': true,
      'userId': userId,
      'email': email,
      'message': 'Verification code sent to your email.',
    };

  } on AuthException catch (e) {
    debugPrint('❌ AuthException: ${e.message}');
    
    // Try to sign out in case of error
    try {
      await _client.auth.signOut();
    } catch (_) {}
    
    String errorMessage = 'Registration failed';

    if (e.message.toLowerCase().contains('already registered') ||
        e.message.toLowerCase().contains('already exists')) {
      errorMessage = 'This email is already registered. Please login instead.';
    } else if (e.message.toLowerCase().contains('invalid email')) {
      errorMessage = 'Please enter a valid email address';
    } else if (e.message.toLowerCase().contains('weak password')) {
      errorMessage = 'Password is too weak. Use at least 6 characters.';
    } else if (e.message.toLowerCase().contains('rate limit')) {
      errorMessage = 'Too many attempts. Please wait a few minutes.';
    } else {
      errorMessage = e.message;
    }

    return {'success': false, 'error': errorMessage};
  } catch (e) {
    debugPrint('❌ Unexpected error: $e');
    
    // Try to sign out in case of error
    try {
      await _client.auth.signOut();
    } catch (_) {}
    
    return {'success': false, 'error': 'An unexpected error occurred: $e'};
  }
}

  /// Step 2: Verify OTP code
static Future<Map<String, dynamic>> verifyEmailOTP({
  required String email,
  required String otpCode,
}) async {
  try {
    debugPrint('════════════════════════════════════════════');
    debugPrint('🔐 verifyEmailOTP() STARTED');
    debugPrint('📧 Email: $email');
    debugPrint('🔢 OTP Code: $otpCode');
    debugPrint('════════════════════════════════════════════');

    // Try signup type first (for new registrations)
    try {
      debugPrint('🔄 Trying OtpType.signup...');
      final response = await _client.auth.verifyOTP(
        email: email,
        token: otpCode,
        type: OtpType.signup,
      );

      if (response.user != null) {
        debugPrint('✅ OTP verified with signup type!');
        debugPrint('   User ID: ${response.user!.id}');
        debugPrint('   Session: ${response.session != null}');
        
        return {
          'success': true,
          'userId': response.user!.id,
          'session': response.session,
          'message': 'Email verified successfully!',
        };
      }
    } on AuthException catch (e) {
      debugPrint('⚠️ Signup OTP failed: ${e.message}');
      // Continue to try email type
    }

    // Try email type as fallback
    try {
      debugPrint('🔄 Trying OtpType.email...');
      final response = await _client.auth.verifyOTP(
        email: email,
        token: otpCode,
        type: OtpType.email,
      );

      if (response.user != null) {
        debugPrint('✅ OTP verified with email type!');
        return {
          'success': true,
          'userId': response.user!.id,
          'session': response.session,
          'message': 'Email verified successfully!',
        };
      }
    } on AuthException catch (e) {
      debugPrint('⚠️ Email OTP failed: ${e.message}');
    }

    debugPrint('❌ All OTP verification attempts failed');
    return {
      'success': false,
      'error': 'Invalid verification code. Please try again.',
    };

  } on AuthException catch (e) {
    debugPrint('❌ AuthException: ${e.message}');

    String errorMessage = 'Invalid verification code';

    if (e.message.toLowerCase().contains('expired')) {
      errorMessage = 'Code expired. Please request a new one.';
    } else if (e.message.toLowerCase().contains('invalid') ||
               e.message.toLowerCase().contains('token')) {
      errorMessage = 'Invalid code. Please check and try again.';
    }

    return {'success': false, 'error': errorMessage};
  } catch (e) {
    debugPrint('❌ Unexpected error: $e');
    return {'success': false, 'error': 'Verification failed: $e'};
  }
}

  /// Step 3: Create profile after OTP verification
  static Future<Map<String, dynamic>> createProfileAfterVerification({
    required String visibleRegion,
    required String userId,
    required String userType,
    required String name,
    required String email,
    required String phone,
    String? address,
    String? vehicleNumber,
    String? assignedArea,
    String? qrCode,
  }) async {
    try {
      debugPrint('🔄 Creating $userType profile...');
      debugPrint('👤 User ID: $userId');

      if (userType == 'resident') {
        // Check if already exists
        final existing = await _client
            .from('residents')
            .select('id')
            .eq('id', userId)
            .maybeSingle();

        if (existing != null) {
          debugPrint('⚠️ Profile already exists');
          await _client.auth.signOut();
          return {'success': true, 'message': 'Profile exists. Please login.'};
        }

        final resident = await _client
            .from('residents')
            .insert({
              'id': userId,
              'name': name,
              'email': email,
              'phone': phone,
              'address': address ?? '',
              'qr_code': qrCode ?? 'QR-$userId',
              'is_active': true,
              'created_at': DateTime.now().toUtc().toIso8601String(),
            })
            .select()
            .single();

        debugPrint('✅ Resident profile created!');
        await _client.auth.signOut();

        return {
          'success': true,
          'userData': resident,
          'message': 'Registration complete! Please login.',
        };

      } else {
        // Collector
        final existing = await _client
            .from('collectors')
            .select('id')
            .eq('id', userId)
            .maybeSingle();

        if (existing != null) {
          debugPrint('⚠️ Profile already exists');
          await _client.auth.signOut();
          return {'success': true, 'message': 'Profile exists. Please login.'};
        }

        final collector = await _client
            .from('collectors')
            .insert({
              'id': userId,
              'name': name,
              'email': email,
              'phone': phone,
              'vehicle_number': vehicleNumber ?? '',
              'assigned_area': assignedArea,
              'is_active': true,
              'created_at': DateTime.now().toUtc().toIso8601String(),
            })
            .select()
            .single();

        debugPrint('✅ Collector profile created!');
        await _client.auth.signOut();

        return {
          'success': true,
          'userData': collector,
          'message': 'Registration complete! Please login.',
        };
      }
    } catch (e) {
      debugPrint('❌ Error creating profile: $e');
      return {'success': false, 'error': 'Failed to create profile: $e'};
    }
  }

  /// Resend OTP for registration
static Future<Map<String, dynamic>> resendOTP({required String email}) async {
  try {
    debugPrint('🔄 Resending OTP to: $email');

    await _client.auth.resend(
      type: OtpType.signup,
      email: email,
    );

    debugPrint('✅ OTP resent successfully!');
    return {'success': true, 'message': 'New code sent to your email.'};

  } on AuthException catch (e) {
    debugPrint('❌ Resend error: ${e.message}');
    
    if (e.message.toLowerCase().contains('rate limit')) {
      return {'success': false, 'error': 'Please wait before requesting another code.'};
    }
    
    return {'success': false, 'error': e.message};
  } catch (e) {
    debugPrint('❌ Error: $e');
    return {'success': false, 'error': 'Failed to resend code.'};
  }
}

  // ================= END REGISTRATION WITH OTP =================

  // ================= ANNOUNCEMENTS SECTION =================

  static Future<List<Map<String, dynamic>>> fetchAnnouncements({
    String? targetAudience,
  }) async {
    try {
      final response = await _client
          .from('announcements')
          .select()
          .eq('is_active', true)
          .order('created_at', ascending: false);

      List<Map<String, dynamic>> announcements =
          List<Map<String, dynamic>>.from(response);

      debugPrint(
          '📢 Fetched ${announcements.length} announcements from database');

      if (targetAudience != null) {
        final targetLower = targetAudience.toLowerCase().trim();

        announcements = announcements.where((announcement) {
          final audience = announcement['target_audience']
                  ?.toString()
                  .toLowerCase()
                  .trim() ??
              'all';

          if (audience == 'all') return true;
          if (audience == targetLower) return true;
          if (audience == '${targetLower}s') return true;
          if ('${audience}s' == targetLower) return true;
          if (audience.endsWith('s') &&
              audience.substring(0, audience.length - 1) == targetLower) {
            return true;
          }

          return false;
        }).toList();

        debugPrint(
            '📢 After audience filter ($targetAudience): ${announcements.length} announcements');
      }

      return announcements;
    } catch (e) {
      debugPrint('❌ Error fetching announcements: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>?> getAnnouncementById(String id) async {
    try {
      final response =
          await _client.from('announcements').select().match({'id': id}).single();
      return response;
    } catch (e) {
      debugPrint('❌ Error fetching announcement by ID: $e');
      return null;
    }
  }

  // ================= SCHEDULES SECTION =================

  static Future<List<Map<String, dynamic>>> fetchSchedules({
    String? status,
    String? targetAudience,
    String? collectorId,
  }) async {
    try {
      debugPrint('📅 Fetching schedules...');
      debugPrint('   Status filter: $status');
      debugPrint('   Target audience: $targetAudience');
      debugPrint('   Collector ID: $collectorId');

      final response = await _client
          .from('schedules')
          .select('''
            *,
            collectors (
              id,
              name,
              vehicle_number
            )
          ''')
          .order('schedule_date', ascending: true)
          .order('schedule_time', ascending: true);

      List<Map<String, dynamic>> schedules =
          List<Map<String, dynamic>>.from(response);

      debugPrint('📅 Fetched ${schedules.length} schedules from database');

      if (status != null && status != 'all') {
        schedules = schedules
            .where((s) =>
                s['status']?.toString().toLowerCase() == status.toLowerCase())
            .toList();
        debugPrint('📅 After status filter: ${schedules.length} schedules');
      }

      if (targetAudience != null) {
        final targetLower = targetAudience.toLowerCase().trim();

        schedules = schedules.where((s) {
          final audience =
              s['target_audience']?.toString().toLowerCase().trim() ?? 'all';

          if (audience == 'all') return true;
          if (audience == targetLower) return true;
          if (audience == '${targetLower}s') return true;
          if ('${audience}s' == targetLower) return true;
          if (audience.endsWith('s') &&
              audience.substring(0, audience.length - 1) == targetLower) {
            return true;
          }
          if (targetLower == 'collector' && audience == 'specific') {
            return true;
          }

          return false;
        }).toList();

        debugPrint(
            '📅 After audience filter ($targetAudience): ${schedules.length} schedules');
      }

      if (collectorId != null) {
        schedules = schedules.where((s) {
          final assignedId = s['assigned_collector_id'] ?? s['assigned_collector'];
          final audience = s['target_audience']?.toString().toLowerCase() ?? 'all';

          if (audience == 'specific') {
            return assignedId == collectorId;
          } else if (audience == 'all' || audience == 'collectors') {
            return true;
          }

          return false;
        }).toList();

        debugPrint(
            '📅 After collector filter ($collectorId): ${schedules.length} schedules');
      }

      return schedules;
    } catch (e) {
      debugPrint('❌ Error fetching schedules: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchCollectorSchedules({
    required String collectorId,
    String? status,
    bool includeCompleted = true,
  }) async {
    try {
      debugPrint('📅 Fetching collector schedules for: $collectorId');

      final response = await _client
          .from('schedules')
          .select('''
            *,
            collectors (
              id,
              name,
              vehicle_number
            )
          ''')
          .order('schedule_date', ascending: true)
          .order('schedule_time', ascending: true);

      List<Map<String, dynamic>> schedules =
          List<Map<String, dynamic>>.from(response);

      schedules = schedules.where((s) {
        final audience = s['target_audience']?.toString().toLowerCase() ?? 'all';
        final assignedId = s['assigned_collector_id'] ?? s['assigned_collector'];

        if (audience == 'all') return true;
        if (audience == 'collectors') return true;
        if (audience == 'specific' && assignedId == collectorId) return true;

        return false;
      }).toList();

      if (status != null && status != 'all') {
        schedules = schedules
            .where((s) => s['status']?.toString().toLowerCase() == status.toLowerCase())
            .toList();
      }

      if (!includeCompleted) {
        schedules = schedules
            .where((s) => s['status']?.toString().toLowerCase() != 'completed')
            .toList();
      }

      debugPrint('📅 Found ${schedules.length} schedules for collector');
      return schedules;
    } catch (e) {
      debugPrint('❌ Error fetching collector schedules: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchTodaySchedules({
    String? collectorId,
  }) async {
    try {
      final today = DateTime.now().toIso8601String().split('T')[0];
      debugPrint('📅 Fetching today\'s schedules for: $today');

      final response = await _client
          .from('schedules')
          .select('''
            *,
            collectors (
              id,
              name,
              vehicle_number
            )
          ''')
          .eq('schedule_date', today)
          .order('schedule_time', ascending: true);

      List<Map<String, dynamic>> schedules =
          List<Map<String, dynamic>>.from(response);

      if (collectorId != null) {
        schedules = schedules.where((s) {
          final audience = s['target_audience']?.toString().toLowerCase() ?? 'all';
          final assignedId = s['assigned_collector_id'] ?? s['assigned_collector'];

          if (audience == 'all') return true;
          if (audience == 'collectors') return true;
          if (audience == 'specific' && assignedId == collectorId) return true;

          return false;
        }).toList();
      }

      debugPrint('📅 Found ${schedules.length} schedules for today');
      return schedules;
    } catch (e) {
      debugPrint('❌ Error fetching today schedules: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchUpcomingSchedules({
    required String collectorId,
    int limit = 10,
  }) async {
    try {
      final today = DateTime.now().toIso8601String().split('T')[0];
      debugPrint('📅 Fetching upcoming schedules from: $today');

      final response = await _client
          .from('schedules')
          .select('''
            *,
            collectors (
              id,
              name,
              vehicle_number
            )
          ''')
          .gte('schedule_date', today)
          .neq('status', 'completed')
          .neq('status', 'cancelled')
          .order('schedule_date', ascending: true)
          .order('schedule_time', ascending: true)
          .limit(limit);

      List<Map<String, dynamic>> schedules =
          List<Map<String, dynamic>>.from(response);

      schedules = schedules.where((s) {
        final audience = s['target_audience']?.toString().toLowerCase() ?? 'all';
        final assignedId = s['assigned_collector_id'] ?? s['assigned_collector'];

        if (audience == 'all') return true;
        if (audience == 'collectors') return true;
        if (audience == 'specific' && assignedId == collectorId) return true;

        return false;
      }).toList();

      debugPrint('📅 Found ${schedules.length} upcoming schedules');
      return schedules;
    } catch (e) {
      debugPrint('❌ Error fetching upcoming schedules: $e');
      return [];
    }
  }

  static Future<bool> updateScheduleStatus(
      String scheduleId, String status) async {
    try {
      await _client.from('schedules').update({
        'status': status,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', scheduleId);
      debugPrint('✅ Schedule status updated to: $status');
      return true;
    } catch (e) {
      debugPrint('❌ Error updating schedule status: $e');
      return false;
    }
  }

  // ================= REPORTS/VIOLATIONS SECTION (✅ UPDATED WITH "ALL TYPES") =================

  static Future<List<Map<String, dynamic>>> fetchViolations(
      String userId) async {
    try {
      final response = await _client
          .from('reports')
          .select('''
            *,
            collectors (
              id,
              name,
              email
            )
          ''')
          .eq('resident_id', userId)
          .order('timestamp', ascending: false);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('❌ Error fetching violations: $e');
      return [];
    }
  }

    /// ✅ MULTI-SELECT: Updated fetchAllReports with JSON array support
  static Future<List<Map<String, dynamic>>> fetchAllReports({
    String? status,
    String? trashType,
    String? violationType,
  }) async {
    try {
      var query = _client.from('reports').select('''
            *,
            residents (
              id,
              name,
              address,
              phone,
              email
            ),
            collectors (
              id,
              name,
              email
            )
          ''');

      final response = await query.order('timestamp', ascending: false);

      List<Map<String, dynamic>> reports = List<Map<String, dynamic>>.from(response);

      debugPrint('📋 Fetched ${reports.length} reports from database');

      // Apply status filter
      if (status != null && status != 'all') {
        reports = reports.where((r) => r['status'] == status).toList();
        debugPrint('📋 After status filter: ${reports.length} reports');
      }

      // ✅ MULTI-SELECT: Apply trash type filter using new method
      if (trashType != null && trashType != 'all') {
        reports = filterByTrashType(reports, trashType);
        debugPrint('📋 After trash type filter ($trashType): ${reports.length} reports');
      }

      // ✅ MULTI-SELECT: Apply violation type filter if present
      if (violationType != null && violationType != 'all' && !isAllTypes(violationType)) {
        reports = filterByTrashType(reports, violationType, fieldName: 'violation_type');
        debugPrint('📋 After violation type filter ($violationType): ${reports.length} reports');
      }

      // ✅ MULTI-SELECT: Log statistics
      int allTypesCount = 0;
      int multiTypeCount = 0;
      for (final report in reports) {
        final types = parseTrashTypes(report['trash_type']);
        if (isAllTypesSelected(types)) allTypesCount++;
        if (types.length > 1) multiTypeCount++;
      }
      
      if (allTypesCount > 0 || multiTypeCount > 0) {
        debugPrint('📋 Reports with "All Types": $allTypesCount');
        debugPrint('📋 Reports with multiple types: $multiTypeCount');
      }

      return reports;
    } catch (e) {
      debugPrint('❌ Error fetching reports: $e');
      return [];
    }
  }

  /// ✅ NEW: Fetch reports by violation type with "All Types" support
  static Future<List<Map<String, dynamic>>> fetchReportsByViolationType(
      String violationType) async {
    try {
      debugPrint('📋 Fetching reports by violation type: $violationType');

      // If "All Types", return all reports
      if (isAllTypes(violationType)) {
        debugPrint('📋 "All Types" filter - returning all reports');
        return fetchAllReports();
      }

      final response = await _client
          .from('reports')
          .select('''
            *,
            residents (
              id,
              name,
              address,
              phone,
              email
            ),
            collectors (
              id,
              name,
              email
            )
          ''')
          .ilike('violation_type', violationType)
          .order('timestamp', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('❌ Error fetching reports by violation type: $e');
      return [];
    }
  }

  /// ✅ NEW: Fetch reports that have "All Types" value
  static Future<List<Map<String, dynamic>>> fetchReportsWithAllTypes() async {
    try {
      debugPrint('📋 Fetching reports with "All Types" values...');

      final response = await _client
          .from('reports')
          .select('''
            *,
            residents (
              id,
              name,
              address,
              phone,
              email
            ),
            collectors (
              id,
              name,
              email
            )
          ''')
          .or('trash_type.ilike.all types,violation_type.ilike.all types')
          .order('timestamp', ascending: false);

      final reports = List<Map<String, dynamic>>.from(response);
      debugPrint('📋 Found ${reports.length} reports with "All Types"');

      return reports;
    } catch (e) {
      debugPrint('❌ Error fetching reports with All Types: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchReportsByCollector(
      String collectorId) async {
    try {
      final response = await _client
          .from('reports')
          .select('''
            *,
            residents (
              id,
              name,
              address,
              phone,
              email
            )
          ''')
          .eq('collector_id', collectorId)
          .order('timestamp', ascending: false);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('❌ Error fetching reports by collector: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> fetchReportsByStatus(
      String status) async {
    try {
      final response = await _client
          .from('reports')
          .select('''
            *,
            residents (
              id,
              name,
              address,
              phone,
              email
            ),
            collectors (
              id,
              name,
              email
            )
          ''')
          .eq('status', status)
          .order('timestamp', ascending: false);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('❌ Error fetching reports by status: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>> createReport({
    required String residentId,
    required String trashType,
    required String location,
    required double latitude,
    required double longitude,
    String? collectorId,
    String? binId,
    String? description,
    String? violationType,
  }) async {
    try {
      debugPrint('📤 Creating violation report...');
      
      // ✅ NEW: Log if "All Types" is being saved
      if (isAllTypes(trashType)) {
        debugPrint('📋 Creating report with "All Types" trash type');
      }
      if (violationType != null && isAllTypes(violationType)) {
        debugPrint('📋 Creating report with "All Types" violation type');
      }

      final report = await _client
          .from('reports')
          .insert({
            'resident_id': residentId,
            'collector_id': collectorId ?? currentUser?.id,
            'bin_id': binId,
            'trash_type': trashType,
            'violation_type': violationType,
            'location': location,
            'latitude': latitude,
            'longitude': longitude,
            'description': description,
            'status': 'reported',
            'timestamp': DateTime.now().toUtc().toIso8601String(),
            'created_at': DateTime.now().toUtc().toIso8601String(),
          })
          .select()
          .single();

      debugPrint('✅ Violation report created successfully!');
      return {'success': true, 'data': report};
    } catch (e) {
      debugPrint('❌ Error creating report: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

    static Future<Map<String, dynamic>> saveViolationReport({
    String? residentId,
    required String trashType,
    required String description,
    required String location,
    required double latitude,
    required double longitude,
    String? binId,
    String? violationType,
  }) async {
    try {
      final collectorId = currentUser?.id;

      if (collectorId == null) {
        return {'success': false, 'error': 'Not logged in'};
      }

      debugPrint('📤 Saving violation report...');
      
      // ✅ MULTI-SELECT: Parse and log types
      final parsedTypes = parseTrashTypes(trashType);
      if (parsedTypes.length > 1) {
        debugPrint('📋 Multi-select violation types: $parsedTypes (${parsedTypes.length} types)');
        if (isAllTypesSelected(parsedTypes)) {
          debugPrint('📋 All types are selected!');
        }
      } else if (isAllTypes(trashType)) {
        debugPrint('📋 Saving report with "All Types" trash type');
      }

      final report = await _client
          .from('reports')
          .insert({
            'collector_id': collectorId,
            'resident_id': residentId,
            'bin_id': binId?.isNotEmpty == true ? binId : null,
            'trash_type': trashType, // Stored as JSON string for multi-select
            'violation_type': violationType,
            'location': location.isNotEmpty ? location : 'Unknown Location',
            'latitude': latitude,
            'longitude': longitude,
            'description': description,
            'status': 'reported',
            'timestamp': DateTime.now().toUtc().toIso8601String(),
            'created_at': DateTime.now().toUtc().toIso8601String(),
          })
          .select()
          .single();

      debugPrint('✅ Violation report saved successfully!');
      return {'success': true, 'data': report};
    } catch (e) {
      debugPrint('❌ Error saving violation report: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> updateReportStatus(
      String reportId, String status) async {
    try {
      final report = await _client
          .from('reports')
          .update({'status': status})
          .eq('id', reportId)
          .select()
          .single();

      debugPrint('✅ Report status updated successfully!');
      return {'success': true, 'data': report};
    } catch (e) {
      debugPrint('❌ Error updating report status: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> deleteReport(String reportId) async {
    try {
      await _client.from('reports').delete().eq('id', reportId);
      debugPrint('✅ Report deleted successfully!');
      return {'success': true};
    } catch (e) {
      debugPrint('❌ Error deleting report: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

    /// ✅ MULTI-SELECT: Updated getReportStatistics with JSON array support
  static Future<Map<String, dynamic>> getReportStatistics({
    String? collectorId,
  }) async {
    try {
      var query = _client.from('reports').select('id, status, trash_type, violation_type');

      if (collectorId != null) {
        query = query.eq('collector_id', collectorId);
      }

      final response = await query;
      final reports = List<Map<String, dynamic>>.from(response);

      final reportedCount = reports.where((r) => r['status'] == 'reported').length;
      final reviewingCount = reports.where((r) => r['status'] == 'reviewing').length;
      final resolvedCount = reports.where((r) => r['status'] == 'resolved').length;

      // ✅ MULTI-SELECT: Use new counting method
      final typeCounts = countTrashTypesFromRecords(reports);

      // Count "All Types" entries
      int allTypesTrashCount = 0;
      int multiTypeCount = 0;
      
      for (final report in reports) {
        final types = parseTrashTypes(report['trash_type']);
        if (hasAllTypesSelected(report['trash_type'])) {
          allTypesTrashCount++;
        }
        if (types.length > 1) {
          multiTypeCount++;
        }
      }

      debugPrint('📊 Report statistics:');
      debugPrint('   Total: ${reports.length}');
      debugPrint('   All Types records: $allTypesTrashCount');
      debugPrint('   Multi-type records: $multiTypeCount');

      return {
        'success': true,
        'total': reports.length,
        'byStatus': {
          'reported': reportedCount,
          'reviewing': reviewingCount,
          'resolved': resolvedCount,
        },
        'byTrashType': {
          'biodegradable': typeCounts['biodegradable'],
          'nonBiodegradable': typeCounts['nonBiodegradable'],
          'recyclable': typeCounts['recyclable'],
          'hazardous': typeCounts['hazardous'],
          'allTypes': allTypesTrashCount,
          'unknown': typeCounts['unknown'],
        },
        'multiTypeCount': multiTypeCount,
      };
    } catch (e) {
      debugPrint('❌ Error getting report statistics: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  // ================= COLLECTION LOGS SECTION (✅ UPDATED WITH "ALL TYPES") =================

    static Future<Map<String, dynamic>> insertCollectionLog({
    required String collectorId,
    required String? residentId,
    required String qrCode,
    required String trashType,
    required String location,
    required double latitude,
    required double longitude,
    String? notes,
    String status = 'collected',
  }) async {
    try {
      debugPrint('📤 Inserting collection log...');
      
      // ✅ MULTI-SELECT: Parse and log trash types
      final parsedTypes = parseTrashTypes(trashType);
      if (parsedTypes.length > 1) {
        debugPrint('📦 Multi-select trash types: $parsedTypes (${parsedTypes.length} types)');
        if (isAllTypesSelected(parsedTypes)) {
          debugPrint('📦 All types are selected!');
        }
      } else if (isAllTypes(trashType)) {
        debugPrint('📦 Creating collection log with "All Types" trash type');
      }

      final log = await _client
          .from('collection_logs')
          .insert({
            'collector_id': collectorId,
            'resident_id': residentId,
            'qr_code': qrCode,
            'trash_type': trashType, // Stored as JSON string for multi-select
            'location': location,
            'latitude': latitude,
            'longitude': longitude,
            'status': status,
            'notes': notes,
            'timestamp': DateTime.now().toIso8601String(),
            'synced': true,
          })
          .select()
          .single();

      debugPrint('✅ Collection log inserted successfully!');
      return {'success': true, 'data': log};
    } catch (e) {
      debugPrint('❌ Error inserting collection log: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>> saveCollectionLog({
    String? residentId,
    required String qrCode,
    required String trashType,
    required String location,
    required double latitude,
    required double longitude,
    String? notes,
  }) async {
    final collectorId = currentUser?.id;

    if (collectorId == null) {
      return {'success': false, 'error': 'Not logged in'};
    }

    return insertCollectionLog(
      collectorId: collectorId,
      residentId: residentId,
      qrCode: qrCode,
      trashType: trashType,
      location: location,
      latitude: latitude,
      longitude: longitude,
      notes: notes,
    );
  }

    /// ✅ MULTI-SELECT: Updated fetchCollectionLogs with JSON array support
  static Future<List<Map<String, dynamic>>> fetchCollectionLogs({
    String? collectorId,
    String? trashType,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final response = await _client.from('collection_logs').select('''
            *,
            residents (
              id,
              name,
              address,
              phone,
              email
            ),
            collectors (
              id,
              name,
              vehicle_number
            )
          ''').order('timestamp', ascending: false);

      List<Map<String, dynamic>> logs = List<Map<String, dynamic>>.from(response);

      debugPrint('📦 Fetched ${logs.length} collection logs from database');

      if (collectorId != null) {
        logs = logs.where((log) => log['collector_id'] == collectorId).toList();
        debugPrint('📦 After collector filter: ${logs.length} logs');
      }

      // ✅ MULTI-SELECT: Filter by trash type using new method
      if (trashType != null && trashType != 'all') {
        logs = filterByTrashType(logs, trashType);
        debugPrint('📦 After trash type filter ($trashType): ${logs.length} logs');
      }

      if (startDate != null) {
        logs = logs.where((log) {
          final logDate = DateTime.tryParse(log['timestamp'] ?? '');
          return logDate != null && logDate.isAfter(startDate);
        }).toList();
      }

      if (endDate != null) {
        logs = logs.where((log) {
          final logDate = DateTime.tryParse(log['timestamp'] ?? '');
          return logDate != null && logDate.isBefore(endDate);
        }).toList();
      }

      // ✅ MULTI-SELECT: Log statistics about multi-type records
      int allTypesCount = 0;
      int multiTypeCount = 0;
      for (final log in logs) {
        final types = parseTrashTypes(log['trash_type']);
        if (isAllTypesSelected(types)) allTypesCount++;
        if (types.length > 1) multiTypeCount++;
      }
      
      if (allTypesCount > 0 || multiTypeCount > 0) {
        debugPrint('📦 Logs with "All Types": $allTypesCount');
        debugPrint('📦 Logs with multiple types: $multiTypeCount');
      }

      debugPrint('📦 Returning ${logs.length} collection logs');
      return logs;
    } catch (e) {
      debugPrint('❌ Error fetching collection logs: $e');
      return [];
    }
  }

  /// ✅ NEW: Fetch collection logs that have "All Types" value
  static Future<List<Map<String, dynamic>>> fetchCollectionLogsWithAllTypes() async {
    try {
      debugPrint('📦 Fetching collection logs with "All Types"...');

      final response = await _client
          .from('collection_logs')
          .select('''
            *,
            residents (
              id,
              name,
              address,
              phone,
              email
            ),
            collectors (
              id,
              name,
              vehicle_number
            )
          ''')
          .ilike('trash_type', 'all types')
          .order('timestamp', ascending: false);

      final logs = List<Map<String, dynamic>>.from(response);
      debugPrint('📦 Found ${logs.length} collection logs with "All Types"');

      return logs;
    } catch (e) {
      debugPrint('❌ Error fetching collection logs with All Types: $e');
      return [];
    }
  }

    /// ✅ MULTI-SELECT: Updated getCollectionStatistics with JSON array support
  static Future<Map<String, dynamic>> getCollectionStatistics({
    String? collectorId,
  }) async {
    try {
      var query = _client.from('collection_logs').select('id, trash_type, timestamp');

      if (collectorId != null) {
        query = query.eq('collector_id', collectorId);
      }

      final response = await query;
      final logs = List<Map<String, dynamic>>.from(response);

      // ✅ MULTI-SELECT: Use new counting method
      final typeCounts = countTrashTypesFromRecords(logs);

      // Count "All Types" entries (records where all 4 types are selected)
      int allTypesCount = 0;
      for (final log in logs) {
        if (hasAllTypesSelected(log['trash_type'])) {
          allTypesCount++;
        }
      }

      final today = DateTime.now();
      final todayStart = DateTime(today.year, today.month, today.day);
      final todayCount = logs.where((l) {
        final logDate = DateTime.tryParse(l['timestamp'] ?? '');
        return logDate != null && logDate.isAfter(todayStart);
      }).length;

      // ✅ MULTI-SELECT: Count records with multiple types
      int multiTypeCount = 0;
      for (final log in logs) {
        final types = parseTrashTypes(log['trash_type']);
        if (types.length > 1) multiTypeCount++;
      }

      debugPrint('📊 Collection statistics:');
      debugPrint('   Total: ${logs.length}');
      debugPrint('   Today: $todayCount');
      debugPrint('   All Types records: $allTypesCount');
      debugPrint('   Multi-type records: $multiTypeCount');

      return {
        'success': true,
        'total': logs.length,
        'today': todayCount,
        'byTrashType': {
          'biodegradable': typeCounts['biodegradable'],
          'nonBiodegradable': typeCounts['nonBiodegradable'],
          'recyclable': typeCounts['recyclable'],
          'hazardous': typeCounts['hazardous'],
          'allTypes': allTypesCount,
          'unknown': typeCounts['unknown'],
        },
        'multiTypeCount': multiTypeCount,
      };
    } catch (e) {
      debugPrint('❌ Error getting collection statistics: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// ✅ NEW: Get combined statistics for both reports and collection logs
  static Future<Map<String, dynamic>> getCombinedStatistics({
    String? collectorId,
  }) async {
    try {
      debugPrint('📊 Fetching combined statistics...');

      final reportStats = await getReportStatistics(collectorId: collectorId);
      final collectionStats = await getCollectionStatistics(collectorId: collectorId);

      if (reportStats['success'] != true || collectionStats['success'] != true) {
        return {
          'success': false,
          'error': 'Failed to fetch statistics',
        };
      }

      final reportByType = reportStats['byTrashType'] as Map<String, dynamic>;
      final collectionByType = collectionStats['byTrashType'] as Map<String, dynamic>;

      // Combine trash type counts
      final combinedByTrashType = {
        'biodegradable': (reportByType['biodegradable'] ?? 0) + (collectionByType['biodegradable'] ?? 0),
        'nonBiodegradable': (reportByType['nonBiodegradable'] ?? 0) + (collectionByType['nonBiodegradable'] ?? 0),
        'recyclable': (reportByType['recyclable'] ?? 0) + (collectionByType['recyclable'] ?? 0),
        'hazardous': (reportByType['hazardous'] ?? 0) + (collectionByType['hazardous'] ?? 0),
        'allTypes': (reportByType['allTypes'] ?? 0) + (collectionByType['allTypes'] ?? 0), // ✅ NEW
      };

      final totalReports = reportStats['total'] as int? ?? 0;
      final totalCollections = collectionStats['total'] as int? ?? 0;
      final total = totalReports + totalCollections;

      // Calculate percentages
      final percentages = <String, double>{};
      combinedByTrashType.forEach((key, value) {
        percentages[key] = total > 0 ? (value / total * 100) : 0.0;
      });

      debugPrint('📊 Combined statistics:');
      debugPrint('   Total reports: $totalReports');
      debugPrint('   Total collections: $totalCollections');
      debugPrint('   All Types count: ${combinedByTrashType['allTypes']}');

      return {
        'success': true,
        'totalReports': totalReports,
        'totalCollections': totalCollections,
        'total': total,
        'todayCollections': collectionStats['today'] ?? 0,
        'byTrashType': combinedByTrashType,
        'percentages': percentages,
        'byStatus': reportStats['byStatus'],
      };
    } catch (e) {
      debugPrint('❌ Error getting combined statistics: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// ✅ NEW: Get "All Types" summary
  static Future<Map<String, dynamic>> getAllTypesSummary({
    String? collectorId,
  }) async {
    try {
      debugPrint('📊 Fetching "All Types" summary...');

      // Fetch reports with "All Types"
      final reportsResponse = await _client
          .from('reports')
          .select('id, status, created_at, trash_type, violation_type')
          .or('trash_type.ilike.all types,violation_type.ilike.all types');

      // Fetch collection logs with "All Types"
      final logsResponse = await _client
          .from('collection_logs')
          .select('id, created_at, trash_type')
          .ilike('trash_type', 'all types');

      final reports = List<Map<String, dynamic>>.from(reportsResponse);
      final logs = List<Map<String, dynamic>>.from(logsResponse);

      // Filter by collector if specified
      List<Map<String, dynamic>> filteredReports = reports;
      List<Map<String, dynamic>> filteredLogs = logs;

      if (collectorId != null) {
        // Note: Would need to modify queries above to include collector_id
        // For now, this returns all "All Types" entries
      }

      // Get recent items (last 7 days)
      final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));

      final recentReports = filteredReports.where((r) {
        final createdAt = DateTime.tryParse(r['created_at'] ?? '');
        return createdAt != null && createdAt.isAfter(sevenDaysAgo);
      }).toList();

      final recentLogs = filteredLogs.where((l) {
        final createdAt = DateTime.tryParse(l['created_at'] ?? '');
        return createdAt != null && createdAt.isAfter(sevenDaysAgo);
      }).toList();

      // Count by status
      final reportedCount = filteredReports.where((r) => r['status'] == 'reported').length;
      final reviewingCount = filteredReports.where((r) => r['status'] == 'reviewing').length;
      final resolvedCount = filteredReports.where((r) => r['status'] == 'resolved').length;

      debugPrint('📊 "All Types" summary:');
      debugPrint('   Reports: ${filteredReports.length} (recent: ${recentReports.length})');
      debugPrint('   Collections: ${filteredLogs.length} (recent: ${recentLogs.length})');

      return {
        'success': true,
        'total': filteredReports.length + filteredLogs.length,
        'reports': {
          'total': filteredReports.length,
          'recent': recentReports.length,
          'byStatus': {
            'reported': reportedCount,
            'reviewing': reviewingCount,
            'resolved': resolvedCount,
          },
        },
        'collections': {
          'total': filteredLogs.length,
          'recent': recentLogs.length,
        },
      };
    } catch (e) {
      debugPrint('❌ Error getting All Types summary: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  // ================= QR CODE SECTION =================

  static Future<Map<String, dynamic>> decodeQRCode(String qrCode) async {
    try {
      debugPrint('🔍 Decoding QR code: $qrCode');

      var response = await _client
          .from('residents')
          .select()
          .eq('qr_code', qrCode)
          .maybeSingle();

      response ??= await _client
          .from('residents')
          .select()
          .eq('id', qrCode)
          .maybeSingle();

      if (response == null) {
        debugPrint('❌ QR code not found in database');
        return {
          'success': false,
          'error': 'Invalid QR code - Resident not found'
        };
      }

      debugPrint('✅ QR code decoded successfully');
      debugPrint('   Resident: ${response['name']}');

      return {
        'success': true,
        'residentId': response['id'],
        'resident_id': response['id'],
        'id': response['id'],
        'name': response['name'],
        'address': response['address'],
        'phone': response['phone'],
        'email': response['email'],
        'qr_code': response['qr_code'],
      };
    } catch (e) {
      debugPrint('❌ Error decoding QR code: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>?> getResidentByQRCode(
      String qrCode) async {
    try {
      final response = await _client
          .from('residents')
          .select()
          .eq('qr_code', qrCode)
          .maybeSingle();
      return response;
    } catch (e) {
      debugPrint('❌ Error getting resident by QR code: $e');
      return null;
    }
  }

  static Future<Map<String, dynamic>?> getResidentById(String id) async {
    try {
      final response =
          await _client.from('residents').select().eq('id', id).maybeSingle();
      return response;
    } catch (e) {
      debugPrint('❌ Error getting resident by ID: $e');
      return null;
    }
  }

  // ================= NOTIFICATIONS SECTION =================

  static Future<List<Map<String, dynamic>>> fetchNotifications({
    required String userId,
    required String userType,
  }) async {
    try {
      final response = await _client
          .from('notifications')
          .select()
          .match({'user_id': userId, 'user_type': userType}).order('created_at',
              ascending: false);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('❌ Error fetching notifications: $e');
      return [];
    }
  }

  static Future<void> markNotificationAsRead(String notificationId) async {
    try {
      await _client
          .from('notifications')
          .update({'is_read': true}).eq('id', notificationId);
    } catch (e) {
      debugPrint('❌ Error marking notification as read: $e');
    }
  }

  static Future<void> markAllNotificationsAsRead(
      String userId, String userType) async {
    try {
      await _client
          .from('notifications')
          .update({'is_read': true}).match({'user_id': userId, 'user_type': userType});
    } catch (e) {
      debugPrint('❌ Error marking all notifications as read: $e');
    }
  }

  static Future<int> getUnreadCount(String userId, String userType) async {
    try {
      final response = await _client.from('notifications').select('id').match(
          {'user_id': userId, 'user_type': userType, 'is_read': false});

      return (response as List).length;
    } catch (e) {
      debugPrint('❌ Error getting unread count: $e');
      return 0;
    }
  }

  static Future<Map<String, dynamic>> createNotification({
    required String userId,
    required String userType,
    required String title,
    required String message,
    String? type,
    String? referenceId,
  }) async {
    try {
      final notification = await _client
          .from('notifications')
          .insert({
            'user_id': userId,
            'user_type': userType,
            'title': title,
            'message': message,
            'type': type,
            'reference_id': referenceId,
            'is_read': false,
            'created_at': DateTime.now().toUtc().toIso8601String(),
          })
          .select()
          .single();

      return {'success': true, 'data': notification};
    } catch (e) {
      debugPrint('❌ Error creating notification: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

    // ================= FEEDBACK SECTION =================

  static Future<bool> submitFeedback({
    String? collectorId,
    String? residentId,
    required String message,
    int? rating,
    String? qrData,
  }) async {
    try {
      await _client.from('feedback').insert({
        'collector_id': collectorId ?? currentUser?.id,
        'resident_id': residentId,
        'message': message,
        'rating': rating,
        'qr_data': qrData,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('❌ Error submitting feedback: $e');
      return false;
    }
  }

  // ================= SYNC SECTION =================

  /// ✅ FIXED: Enhanced syncOfflineLogs with proper column handling
  static Future<Map<String, dynamic>> syncOfflineLogs(
      List<Map<String, dynamic>> offlineLogs) async {
    int successCount = 0;
    int failCount = 0;
    List<String> errors = [];
    List<String> syncedLocalIds = [];

    debugPrint('═══════════════════════════════════════');
    debugPrint('📤 SYNCING ${offlineLogs.length} OFFLINE COLLECTION LOGS');
    debugPrint('═══════════════════════════════════════');

    if (offlineLogs.isEmpty) {
      debugPrint('📋 No offline logs to sync');
      return {
        'success': true,
        'synced': 0,
        'failed': 0,
        'errors': [],
        'syncedLocalIds': [],
      };
    }

    for (int i = 0; i < offlineLogs.length; i++) {
      final log = offlineLogs[i];
      final localId = log['local_id']?.toString() ?? 'unknown_$i';

      try {
        debugPrint('───────────────────────────────────────');
        debugPrint('📦 Syncing log ${i + 1}/${offlineLogs.length} (ID: $localId)');

        // ✅ Validate required fields
        final collectorId = log['collector_id'];
        if (collectorId == null || collectorId.toString().isEmpty) {
          throw Exception('Missing collector_id');
        }

        final qrCode = log['qr_code'] ?? log['qr_data'];
        if (qrCode == null || qrCode.toString().isEmpty) {
          throw Exception('Missing qr_code');
        }

        // ✅ Parse and validate coordinates properly
        double? latitude = _parseCoordinate(log['latitude']);
        double? longitude = _parseCoordinate(log['longitude']);

        if (latitude != null && longitude != null) {
          debugPrint('   📍 Coordinates: $latitude, $longitude');
        } else {
          debugPrint('   ⚠️ No valid coordinates - record will sync but won\'t show on map');
        }

        // ✅ Ensure timestamp is valid ISO8601 format
        String timestamp = _parseTimestamp(log['timestamp']);
        debugPrint('   🕐 Timestamp: $timestamp');

        // ✅ Get trash type and log if "All Types"
        final trashType = log['trash_type']?.toString() ?? 'unknown';
        if (isAllTypes(trashType)) {
          debugPrint('   🗂️ Trash type: "All Types"');
        }

        // ✅ Build insert data with ONLY columns that exist
        final Map<String, dynamic> insertData = {
          'collector_id': collectorId,
          'qr_code': qrCode.toString(),
          'trash_type': trashType,
          'location': log['location']?.toString() ?? 'Unknown Location',
          'timestamp': timestamp,
          'status': log['status']?.toString() ?? 'collected',
        };

        // ✅ Add optional fields only if they have values
        final residentId = log['resident_id'];
        if (residentId != null && residentId.toString().isNotEmpty) {
          final residentExists = await _checkResidentExists(residentId.toString());
          if (residentExists) {
            insertData['resident_id'] = residentId;
          } else {
            debugPrint('   ⚠️ Resident ID $residentId not found, skipping resident_id field');
          }
        }

        // Add coordinates only if valid
        if (latitude != null) {
          insertData['latitude'] = latitude;
        }
        if (longitude != null) {
          insertData['longitude'] = longitude;
        }

        // Add notes only if present
        final notes = log['notes'];
        if (notes != null && notes.toString().isNotEmpty) {
          insertData['notes'] = notes.toString();
        }

        // Log the data being sent
        debugPrint('   📊 Data: collector=$collectorId, qr=$qrCode, type=$trashType');
        debugPrint('   📋 Insert fields: ${insertData.keys.toList()}');

        // ✅ Insert into Supabase with better error handling
        try {
          await _client.from('collection_logs').insert(insertData);

          successCount++;
          syncedLocalIds.add(localId);
          debugPrint('   ✅ Synced successfully!');
        } on PostgrestException catch (dbError) {
          throw _handleDatabaseError(dbError, 'collection_logs', insertData);
        }
      } catch (e) {
        failCount++;
        final errorMsg = 'Log $localId: ${_getReadableSyncError(e)}';
        errors.add(errorMsg);
        debugPrint('   ❌ Error: $e');

        _logFailedSyncData('collection', log);
      }
    }

    _logSyncSummary('COLLECTION LOGS', successCount, failCount, errors);

    return {
      'success': failCount == 0,
      'synced': successCount,
      'failed': failCount,
      'errors': errors,
      'syncedLocalIds': syncedLocalIds,
    };
  }

  /// ✅ FIXED: Enhanced syncOfflineReports with proper column handling
  static Future<Map<String, dynamic>> syncOfflineReports(
      List<Map<String, dynamic>> offlineReports) async {
    int successCount = 0;
    int failCount = 0;
    List<String> errors = [];
    List<String> syncedLocalIds = [];

    debugPrint('═══════════════════════════════════════');
    debugPrint('📤 SYNCING ${offlineReports.length} OFFLINE VIOLATION REPORTS');
    debugPrint('═══════════════════════════════════════');

    if (offlineReports.isEmpty) {
      debugPrint('📋 No offline reports to sync');
      return {
        'success': true,
        'synced': 0,
        'failed': 0,
        'errors': [],
        'syncedLocalIds': [],
      };
    }

    for (int i = 0; i < offlineReports.length; i++) {
      final report = offlineReports[i];
      final localId = report['local_id']?.toString() ?? 'unknown_$i';

      try {
        debugPrint('───────────────────────────────────────');
        debugPrint('📋 Syncing report ${i + 1}/${offlineReports.length} (ID: $localId)');

        // ✅ Validate required fields
        final collectorId = report['collector_id'];
        if (collectorId == null || collectorId.toString().isEmpty) {
          throw Exception('Missing collector_id');
        }

        // ✅ Parse coordinates
        double? latitude = _parseCoordinate(report['latitude']);
        double? longitude = _parseCoordinate(report['longitude']);

        if (latitude != null && longitude != null) {
          debugPrint('   📍 Coordinates: $latitude, $longitude');
        } else {
          debugPrint('   ⚠️ No valid coordinates');
        }

        // ✅ Ensure timestamps are valid
        String timestamp = _parseTimestamp(report['timestamp']);
        debugPrint('   🕐 Timestamp: $timestamp');

        // ✅ Get types and log if "All Types"
        final trashType = report['trash_type']?.toString() ?? 'unknown';
        final violationType = report['violation_type']?.toString();
        
        if (isAllTypes(trashType)) {
          debugPrint('   🗂️ Trash type: "All Types"');
        }
        if (violationType != null && isAllTypes(violationType)) {
          debugPrint('   🗂️ Violation type: "All Types"');
        }

        // ✅ Build insert data matching saveViolationReport()
        final Map<String, dynamic> insertData = {
          'collector_id': collectorId,
          'trash_type': trashType,
          'location': report['location']?.toString() ?? 'Unknown Location',
          'description': report['description']?.toString() ?? '',
          'status': report['status']?.toString() ?? 'reported',
          'timestamp': timestamp,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        };

        // ✅ Add violation_type if present
        if (violationType != null && violationType.isNotEmpty) {
          insertData['violation_type'] = violationType;
        }

        // ✅ Handle resident_id carefully
        final residentId = report['resident_id'];
        if (residentId != null && residentId.toString().isNotEmpty) {
          final residentExists = await _checkResidentExists(residentId.toString());
          if (residentExists) {
            insertData['resident_id'] = residentId;
          } else {
            debugPrint('   ⚠️ Resident ID $residentId not found, skipping');
          }
        }

        // ✅ Handle bin_id
        final binId = report['bin_id'];
        if (binId != null && binId.toString().isNotEmpty) {
          insertData['bin_id'] = binId;
        }

        // Add coordinates only if valid
        if (latitude != null) {
          insertData['latitude'] = latitude;
        }
        if (longitude != null) {
          insertData['longitude'] = longitude;
        }

        debugPrint('   📊 Data: collector=$collectorId, type=$trashType');
        debugPrint('   📋 Insert fields: ${insertData.keys.toList()}');

        // ✅ Insert into Supabase with better error handling
        try {
          await _client.from('reports').insert(insertData);

          successCount++;
          syncedLocalIds.add(localId);
          debugPrint('   ✅ Synced successfully!');
        } on PostgrestException catch (dbError) {
          throw _handleDatabaseError(dbError, 'reports', insertData);
        }
      } catch (e) {
        failCount++;
        final errorMsg = 'Report $localId: ${_getReadableSyncError(e)}';
        errors.add(errorMsg);
        debugPrint('   ❌ Error: $e');

        _logFailedSyncData('violation', report);
      }
    }

    _logSyncSummary('VIOLATION REPORTS', successCount, failCount, errors);

    return {
      'success': failCount == 0,
      'synced': successCount,
      'failed': failCount,
      'errors': errors,
      'syncedLocalIds': syncedLocalIds,
    };
  }

  // ================= SYNC HELPER METHODS =================

  /// Check if a resident exists in the database
  static Future<bool> _checkResidentExists(String residentId) async {
    try {
      final result = await _client
          .from('residents')
          .select('id')
          .eq('id', residentId)
          .maybeSingle();
      return result != null;
    } catch (e) {
      debugPrint('   ⚠️ Could not verify resident: $e');
      return false;
    }
  }

  /// Parse and validate coordinates
  static double? _parseCoordinate(dynamic value) {
    if (value == null) return null;

    double? result;

    if (value is double) {
      result = value;
    } else if (value is int) {
      result = value.toDouble();
    } else if (value is String) {
      result = double.tryParse(value);
    }

    // Validate the result
    if (result == null) return null;
    if (result == 0.0) return null;
    if (result.isNaN) return null;
    if (result.isInfinite) return null;
    if (result.abs() > 180) return null;

    return result;
  }

  /// Parse and validate timestamps
  static String _parseTimestamp(dynamic value) {
    if (value == null) {
      return DateTime.now().toUtc().toIso8601String();
    }

    if (value is String && value.isNotEmpty) {
      try {
        final parsed = DateTime.parse(value);
        return parsed.toUtc().toIso8601String();
      } catch (e) {
        debugPrint('   ⚠️ Invalid timestamp "$value", using current time');
        return DateTime.now().toUtc().toIso8601String();
      }
    }

    return DateTime.now().toUtc().toIso8601String();
  }

  /// Handle database errors with better messages
  static Exception _handleDatabaseError(
    PostgrestException error,
    String tableName,
    Map<String, dynamic> data,
  ) {
    final message = error.message.toLowerCase();
    final code = error.code ?? '';

    debugPrint('   🔴 Database error: ${error.message}');
    debugPrint('   🔴 Error code: $code');
    debugPrint('   🔴 Details: ${error.details}');

    // Column doesn't exist
    if (message.contains('column') && message.contains('does not exist')) {
      final columnMatch = RegExp(r'column "(\w+)"').firstMatch(message);
      final columnName = columnMatch?.group(1) ?? 'unknown';
      return Exception('Database schema mismatch: column "$columnName" does not exist in $tableName');
    }

    // Foreign key violation
    if (message.contains('foreign key') ||
        message.contains('violates foreign key') ||
        code == '23503') {
      return Exception('Referenced record not found (foreign key constraint)');
    }

    // Unique constraint violation
    if (message.contains('unique') ||
        message.contains('duplicate') ||
        code == '23505') {
      return Exception('Duplicate entry - record may already exist');
    }

    // Not null violation
    if (message.contains('not-null') ||
        message.contains('null value') ||
        code == '23502') {
      return Exception('Required field is missing');
    }

    // Check constraint violation
    if (code == '23514') {
      return Exception('Data validation failed');
    }

    return Exception('Database error: ${error.message}');
  }

  /// Get readable sync error message
  static String _getReadableSyncError(dynamic error) {
    final errorStr = error.toString().toLowerCase();

    if (errorStr.contains('column') && errorStr.contains('does not exist')) {
      return 'Database schema mismatch';
    }
    if (errorStr.contains('foreign key')) {
      return 'Referenced record not found';
    }
    if (errorStr.contains('duplicate') || errorStr.contains('unique')) {
      return 'Duplicate entry';
    }
    if (errorStr.contains('not-null') || errorStr.contains('required field')) {
      return 'Missing required data';
    }
    if (errorStr.contains('network') || errorStr.contains('connection')) {
      return 'Network error';
    }
    if (errorStr.contains('timeout')) {
      return 'Request timeout';
    }

    // Truncate long error messages
    final cleanError = error.toString();
    if (cleanError.length > 100) {
      return '${cleanError.substring(0, 100)}...';
    }
    return cleanError;
  }

  /// Log failed sync data for debugging
  static void _logFailedSyncData(String type, Map<String, dynamic> data) {
    debugPrint('   📋 Failed $type data:');
    debugPrint('      collector_id: ${data['collector_id']}');
    debugPrint('      resident_id: ${data['resident_id']}');
    if (type == 'collection') {
      debugPrint('      qr_code: ${data['qr_code'] ?? data['qr_data']}');
    }
    debugPrint('      trash_type: ${data['trash_type']}');
    debugPrint('      latitude: ${data['latitude']}');
    debugPrint('      longitude: ${data['longitude']}');
    debugPrint('      timestamp: ${data['timestamp']}');
  }

  /// Log sync summary
  static void _logSyncSummary(
    String type,
    int success,
    int failed,
    List<String> errors,
  ) {
    debugPrint('═══════════════════════════════════════');
    debugPrint('📊 $type SYNC COMPLETE');
    debugPrint('   ✅ Synced: $success');
    debugPrint('   ❌ Failed: $failed');
    if (errors.isNotEmpty) {
      debugPrint('   ⚠️ Errors:');
      for (final error in errors.take(5)) {
        debugPrint('      - $error');
      }
      if (errors.length > 5) {
        debugPrint('      ... and ${errors.length - 5} more');
      }
    }
    debugPrint('═══════════════════════════════════════');
  }

  // ================= REALTIME SUBSCRIPTIONS =================

  /// Subscribe to announcements changes
  static RealtimeChannel subscribeToAnnouncements(
      Function(Map<String, dynamic>) onNewAnnouncement) {
    debugPrint('📡 Subscribing to announcements channel...');
    return _client
        .channel('announcements_channel')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'announcements',
          callback: (payload) {
            debugPrint('📢 New announcement received!');
            onNewAnnouncement(payload.newRecord);
          },
        )
        .subscribe((status, [error]) {
          debugPrint('📡 Announcements channel status: $status');
          if (error != null) {
            debugPrint('❌ Announcements channel error: $error');
          }
        });
  }

  /// Subscribe to schedules changes with better filtering
  static RealtimeChannel subscribeToSchedules(
      Function(Map<String, dynamic>) onNewSchedule) {
    debugPrint('📡 Subscribing to schedules channel...');
    return _client
        .channel('schedules_channel')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'schedules',
          callback: (payload) {
            debugPrint('📅 Schedule change received!');
            debugPrint('   Event: ${payload.eventType}');
            debugPrint('   New Record: ${payload.newRecord}');
            onNewSchedule({
              'event': payload.eventType.name,
              'old': payload.oldRecord,
              'new': payload.newRecord,
            });
          },
        )
        .subscribe((status, [error]) {
          debugPrint('📡 Schedules channel status: $status');
          if (error != null) {
            debugPrint('❌ Schedules channel error: $error');
          }
        });
  }

  /// Subscribe to schedules for a specific collector
  static RealtimeChannel subscribeToCollectorSchedules(
    String collectorId,
    Function(Map<String, dynamic>) onScheduleChange,
  ) {
    debugPrint('📡 Subscribing to collector schedules: $collectorId');
    return _client
        .channel('collector_schedules_$collectorId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'schedules',
          callback: (payload) {
            debugPrint('📅 Schedule event for collector!');
            final newRecord = payload.newRecord;

            // ignore: unnecessary_null_comparison
            if (newRecord != null) {
              final audience = newRecord['target_audience']?.toString().toLowerCase() ?? 'all';
              final assignedId = newRecord['assigned_collector_id'] ?? newRecord['assigned_collector'];

              bool isRelevant = false;

              if (audience == 'all') {
                isRelevant = true;
              } else if (audience == 'collectors') {
                isRelevant = true;
              } else if (audience == 'specific' && assignedId == collectorId) {
                isRelevant = true;
              }

              if (isRelevant) {
                debugPrint('✅ Schedule is relevant to collector');
                onScheduleChange({
                  'event': payload.eventType.name,
                  'old': payload.oldRecord,
                  'new': newRecord,
                });
              } else {
                debugPrint('⏭️ Schedule not relevant to this collector');
              }
            }
          },
        )
        .subscribe((status, [error]) {
          debugPrint('📡 Collector schedules channel status: $status');
          if (error != null) {
            debugPrint('❌ Collector schedules channel error: $error');
          }
        });
  }

  /// Subscribe to reports/violations changes
  static RealtimeChannel subscribeToReports(
      Function(Map<String, dynamic>) onReportChange) {
    debugPrint('📡 Subscribing to reports channel...');
    return _client
        .channel('reports_channel')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'reports',
          callback: (payload) {
            debugPrint('📋 Report change received!');
            onReportChange({
              'event': payload.eventType.name,
              'old': payload.oldRecord,
              'new': payload.newRecord,
            });
          },
        )
        .subscribe((status, [error]) {
          debugPrint('📡 Reports channel status: $status');
          if (error != null) {
            debugPrint('❌ Reports channel error: $error');
          }
        });
  }

  /// Subscribe to collection logs changes
  static RealtimeChannel subscribeToCollectionLogs(
      Function(Map<String, dynamic>) onLogChange) {
    debugPrint('📡 Subscribing to collection logs channel...');
    return _client
        .channel('collection_logs_channel')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'collection_logs',
          callback: (payload) {
            debugPrint('📦 Collection log change received!');
            onLogChange({
              'event': payload.eventType.name,
              'old': payload.oldRecord,
              'new': payload.newRecord,
            });
          },
        )
        .subscribe((status, [error]) {
          debugPrint('📡 Collection logs channel status: $status');
          if (error != null) {
            debugPrint('❌ Collection logs channel error: $error');
          }
        });
  }

  /// Subscribe to user notifications
  static RealtimeChannel subscribeToNotifications(
    String userId,
    Function(Map<String, dynamic>) onNewNotification,
  ) {
    debugPrint('📡 Subscribing to notifications for user: $userId');
    return _client
        .channel('notifications_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            debugPrint('🔔 New notification received!');
            onNewNotification(payload.newRecord);
          },
        )
        .subscribe((status, [error]) {
          debugPrint('📡 Notifications channel status: $status');
          if (error != null) {
            debugPrint('❌ Notifications channel error: $error');
          }
        });
  }

  /// Subscribe to violation reports for a specific resident
  static RealtimeChannel subscribeToResidentViolations(
    String residentId,
    Function(Map<String, dynamic>) onViolationChange,
  ) {
    debugPrint('📡 Subscribing to violations for resident: $residentId');
    return _client
        .channel('violations_$residentId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'reports',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'resident_id',
            value: residentId,
          ),
          callback: (payload) {
            debugPrint('⚠️ Violation change received!');
            onViolationChange({
              'event': payload.eventType.name,
              'old': payload.oldRecord,
              'new': payload.newRecord,
            });
          },
        )
        .subscribe((status, [error]) {
          debugPrint('📡 Violations channel status: $status');
          if (error != null) {
            debugPrint('❌ Violations channel error: $error');
          }
        });
  }

  /// Unsubscribe from a channel
  static Future<void> unsubscribe(RealtimeChannel channel) async {
    debugPrint('📡 Unsubscribing from channel...');
    await _client.removeChannel(channel);
  }

  /// Unsubscribe from all channels
  static Future<void> unsubscribeAll() async {
    debugPrint('📡 Unsubscribing from all channels...');
    await _client.removeAllChannels();
  }

  // ================= PROFILE SECTION =================

  static Future<bool> updateProfile({
    required String userType,
    required Map<String, dynamic> updates,
  }) async {
    try {
      final userId = currentUser?.id;
      if (userId == null) return false;

      final tableName = userType == 'resident' ? 'residents' : 'collectors';

      await _client
          .from(tableName)
          .update(updates)
          .eq('id', userId);

      debugPrint('✅ Profile updated successfully');
      return true;
    } catch (e) {
      debugPrint('❌ Error updating profile: $e');
      return false;
    }
  }

  static Future<Map<String, dynamic>?> getCurrentUserProfile(
      String userType) async {
    try {
      final userId = currentUser?.id;
      if (userId == null) return null;

      final tableName = userType == 'resident' ? 'residents' : 'collectors';
      return await _client.from(tableName).select().eq('id', userId).single();
    } catch (e) {
      debugPrint('❌ Error getting current user profile: $e');
      return null;
    }
  }

  static Future<Map<String, dynamic>> updateUserProfile({
    required String userType,
    required String name,
    String? phone,
    String? address,
    String? profileImageUrl,
  }) async {
    try {
      final userId = currentUser?.id;
      if (userId == null) {
        return {'success': false, 'error': 'User not logged in'};
      }

      debugPrint('🔄 Updating user profile...');

      final tableName = userType.toLowerCase() == 'resident'
          ? 'residents'
          : 'collectors';

      final Map<String, dynamic> updateData = {
        'name': name,
      };

      if (phone != null) {
        updateData['phone'] = phone;
      }

      if (profileImageUrl != null) {
        updateData['profile_image_url'] = profileImageUrl;
      }

      if (address != null) {
        if (userType.toLowerCase() == 'resident') {
          updateData['address'] = address;
        } else {
          updateData['assigned_area'] = address;
        }
      }

      final updatedUser = await _client
          .from(tableName)
          .update(updateData)
          .eq('id', userId)
          .select()
          .single();

      debugPrint('✅ Profile updated successfully!');

      return {
        'success': true,
        'data': updatedUser,
        'message': 'Profile updated successfully!',
      };
    } catch (e) {
      debugPrint('❌ Error updating profile: $e');
      return {
        'success': false,
        'error': _getReadableProfileError(e),
      };
    }
  }

  /// Helper to convert profile update errors to user-friendly messages
  static String _getReadableProfileError(dynamic error) {
    final errorString = error.toString().toLowerCase();

    if (errorString.contains('column') && errorString.contains('not found')) {
      return 'Unable to update profile. Please try again later.';
    }

    if (errorString.contains('duplicate') || errorString.contains('unique')) {
      if (errorString.contains('phone')) {
        return 'This phone number is already in use.';
      }
      if (errorString.contains('email')) {
        return 'This email is already in use.';
      }
      return 'This information is already in use by another account.';
    }

    if (errorString.contains('network') ||
        errorString.contains('connection') ||
        errorString.contains('socket')) {
      return 'Network error. Please check your internet connection.';
    }

    if (errorString.contains('permission') ||
        errorString.contains('denied') ||
        errorString.contains('forbidden')) {
      return 'You don\'t have permission to update this profile.';
    }

    return 'Failed to update profile. Please try again.';
  }

  // ================= ENHANCED PROFILE IMAGE SECTION =================

  /// 🆕 Upload profile image and update database in one call
  /// Returns the new image URL on success
  static Future<Map<String, dynamic>> uploadAndUpdateProfileImage({
    required File imageFile,
    required String userId,
    required String userType,
    String? oldImageUrl,
  }) async {
    try {
      debugPrint('🔄 Uploading and updating profile image...');
      debugPrint('   User ID: $userId');
      debugPrint('   User Type: $userType');

      // Step 1: Delete old image if exists
      
      if (oldImageUrl != null && oldImageUrl.isNotEmpty) {
        final oldPath = _extractPathFromUrl(oldImageUrl);
        if (oldPath != null) {
          debugPrint('   🗑️ Deleting old image: $oldPath');
          await deleteProfileImage(oldPath);
        }
      }

      // Step 2: Upload new image
      final uploadResult = await uploadProfileImage(
        imageFile: imageFile,
        userId: userId,
      );

      if (uploadResult['success'] != true) {
        return uploadResult;
      }

      final newImageUrl = uploadResult['url'] as String;
      debugPrint('   ✅ Image uploaded: $newImageUrl');

      // Step 3: Update database
      final updateResult = await updateProfileImageUrl(
        userType: userType,
        imageUrl: newImageUrl,
      );

      if (updateResult['success'] != true) {
        // Rollback: delete the uploaded image
        final newPath = uploadResult['path'] as String?;
        if (newPath != null) {
          await deleteProfileImage(newPath);
        }
        return updateResult;
      }

      debugPrint('✅ Profile image updated successfully!');

      return {
        'success': true,
        'url': newImageUrl,
        'path': uploadResult['path'],
        'message': 'Profile picture updated successfully!',
      };
    } catch (e) {
      debugPrint('❌ Error uploading and updating profile image: $e');
      return {
        'success': false,
        'error': 'Failed to update profile picture. Please try again.',
      };
    }
  }

  /// 🆕 Remove profile image completely (from storage and database)
static Future<Map<String, dynamic>> removeProfileImage({
  required String userId,
  required String userType,
  String? currentImageUrl,
}) async {
  try {
    debugPrint('🔄 Removing profile image...');
    debugPrint('   User ID: $userId');
    debugPrint('   User Type: $userType');
    debugPrint('   Current URL: $currentImageUrl');

    // Step 1: Delete from storage if URL exists
    if (currentImageUrl != null && currentImageUrl.isNotEmpty) {
      final imagePath = _extractPathFromUrl(currentImageUrl);
      if (imagePath != null) {
        debugPrint('   🗑️ Deleting from storage: $imagePath');
        
        try {
          await _client.storage.from(_avatarsBucket).remove([imagePath]);
          debugPrint('   ✅ Deleted from storage');
        } catch (storageError) {
          debugPrint('   ⚠️ Storage deletion error (continuing): $storageError');
          // Continue even if storage deletion fails
        }
      }
      
      // ✅ Also try to delete all images in user's folder (cleanup old images)
      try {
        final files = await _client.storage.from(_avatarsBucket).list(path: userId);
        if (files.isNotEmpty) {
          final filePaths = files.map((f) => '$userId/${f.name}').toList();
          await _client.storage.from(_avatarsBucket).remove(filePaths);
          debugPrint('   ✅ Cleaned up ${filePaths.length} files from user folder');
        }
      } catch (cleanupError) {
        debugPrint('   ⚠️ Cleanup error (non-critical): $cleanupError');
      }
    }

    // Step 2: Set profile_image_url to null in database
    final tableName = userType.toLowerCase() == 'resident'
        ? 'residents'
        : 'collectors';

    debugPrint('   🔄 Updating database: setting profile_image_url to null');

    await _client.from(tableName).update({
      'profile_image_url': null,
    }).eq('id', userId);

    debugPrint('✅ Profile image removed successfully!');

    return {
      'success': true,
      'message': 'Profile picture removed successfully!',
    };
  } catch (e) {
    debugPrint('❌ Error removing profile image: $e');
    return {
      'success': false,
      'error': 'Failed to remove profile picture. Please try again.',
    };
  }
}

  /// 🆕 Extract storage path from public URL
  static String? _extractPathFromUrl(String url) {
    try {
      // URL format: https://xxx.supabase.co/storage/v1/object/public/avatars/profiles/filename.jpg
      final uri = Uri.parse(url);
      final pathSegments = uri.pathSegments;

      // Find 'avatars' bucket in path and get everything after it
      final avatarsIndex = pathSegments.indexOf('avatars');
      if (avatarsIndex != -1 && avatarsIndex < pathSegments.length - 1) {
        return pathSegments.sublist(avatarsIndex + 1).join('/');
      }

      // Alternative: Try to extract 'profiles/...' part
      final profilesIndex = pathSegments.indexOf('profiles');
      if (profilesIndex != -1) {
        return pathSegments.sublist(profilesIndex).join('/');
      }

      debugPrint('⚠️ Could not extract path from URL: $url');
      return null;
    } catch (e) {
      debugPrint('⚠️ Error extracting path from URL: $e');
      return null;
    }
  }

  /// 🆕 Get profile image URL for a user
  static Future<String?> getProfileImageUrl({
    required String userId,
    required String userType,
  }) async {
    try {
      final tableName = userType.toLowerCase() == 'resident'
          ? 'residents'
          : 'collectors';

      final response = await _client
          .from(tableName)
          .select('profile_image_url')
          .eq('id', userId)
          .maybeSingle();

      return response?['profile_image_url'] as String?;
    } catch (e) {
      debugPrint('❌ Error getting profile image URL: $e');
      return null;
    }
  }

  /// 🆕 Check if user has a profile image
  static Future<bool> hasProfileImage({
    required String userId,
    required String userType,
  }) async {
    final url = await getProfileImageUrl(userId: userId, userType: userType);
    return url != null && url.isNotEmpty;
  }

  /// 🆕 Validate image file before upload
  static Map<String, dynamic> validateImageFile(File imageFile) {
    try {
      // Check if file exists
      if (!imageFile.existsSync()) {
        return {
          'isValid': false,
          'error': 'Image file not found',
        };
      }

      // Check file size (max 5MB)
      final fileSizeInBytes = imageFile.lengthSync();
      final fileSizeInMB = fileSizeInBytes / (1024 * 1024);
      
      if (fileSizeInMB > 5) {
        return {
          'isValid': false,
          'error': 'Image size must be less than 5MB (current: ${fileSizeInMB.toStringAsFixed(2)}MB)',
        };
      }

      // Check file extension
      final extension = imageFile.path.split('.').last.toLowerCase();
      final allowedExtensions = ['jpg', 'jpeg', 'png', 'gif', 'webp'];
      
      if (!allowedExtensions.contains(extension)) {
        return {
          'isValid': false,
          'error': 'Invalid image format. Allowed: ${allowedExtensions.join(', ')}',
        };
      }

      return {
        'isValid': true,
        'fileSize': fileSizeInMB,
        'extension': extension,
      };
    } catch (e) {
      return {
        'isValid': false,
        'error': 'Failed to validate image: $e',
      };
    }
  }

  /// 🆕 Upload profile image with validation
  static Future<Map<String, dynamic>> uploadProfileImageWithValidation({
    required File imageFile,
    required String userId,
    required String userType,
    String? oldImageUrl,
  }) async {
    // Validate first
    final validation = validateImageFile(imageFile);
    if (validation['isValid'] != true) {
      return {
        'success': false,
        'error': validation['error'],
      };
    }

    debugPrint('✅ Image validation passed:');
    debugPrint('   Size: ${validation['fileSize']?.toStringAsFixed(2)}MB');
    debugPrint('   Format: ${validation['extension']}');

    // Proceed with upload
    return uploadAndUpdateProfileImage(
      imageFile: imageFile,
      userId: userId,
      userType: userType,
      oldImageUrl: oldImageUrl,
    );
  }

  static Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      debugPrint('🔄 Changing password...');

      final email = currentUser?.email;
      if (email == null) {
        return {'success': false, 'error': 'User not logged in'};
      }

      try {
        await _client.auth.signInWithPassword(
          email: email,
          password: currentPassword,
        );
      } catch (e) {
        return {'success': false, 'error': 'Current password is incorrect'};
      }

      final response = await _client.auth.updateUser(
        UserAttributes(password: newPassword),
      );

      if (response.user != null) {
        debugPrint('✅ Password changed successfully!');
        return {
          'success': true,
          'message': 'Password changed successfully!',
        };
      } else {
        return {'success': false, 'error': 'Failed to change password'};
      }
    } on AuthException catch (e) {
      debugPrint('❌ Auth error changing password: ${e.message}');

      String errorMessage = 'Failed to change password';
      if (e.message.toLowerCase().contains('weak')) {
        errorMessage = 'New password is too weak. Use at least 6 characters.';
      } else if (e.message.toLowerCase().contains('same')) {
        errorMessage = 'New password must be different from current password';
      }

      return {'success': false, 'error': errorMessage};
    } catch (e) {
      debugPrint('❌ Error changing password: $e');
      return {
        'success': false,
        'error': 'An unexpected error occurred. Please try again.',
      };
    }
  }

  static Future<Map<String, dynamic>?> getUserProfileById({
    required String userId,
    required String userType,
  }) async {
    try {
      final tableName = userType.toLowerCase() == 'resident'
          ? 'residents'
          : 'collectors';

      final response = await _client
          .from(tableName)
          .select()
          .eq('id', userId)
          .maybeSingle();

      return response;
    } catch (e) {
      debugPrint('❌ Error getting user profile by ID: $e');
      return null;
    }
  }

  static Future<bool> isEmailInUse(String email) async {
    try {
      final residentCheck = await _client
          .from('residents')
          .select('id')
          .eq('email', email)
          .neq('id', currentUser?.id ?? '')
          .maybeSingle();

      if (residentCheck != null) return true;

      final collectorCheck = await _client
          .from('collectors')
          .select('id')
          .eq('email', email)
          .neq('id', currentUser?.id ?? '')
          .maybeSingle();

      return collectorCheck != null;
    } catch (e) {
      debugPrint('❌ Error checking email: $e');
      return false;
    }
  }

  static Future<bool> isPhoneInUse(String phone) async {
    try {
      final residentCheck = await _client
          .from('residents')
          .select('id')
          .eq('phone', phone)
          .neq('id', currentUser?.id ?? '')
          .maybeSingle();

      if (residentCheck != null) return true;

      final collectorCheck = await _client
          .from('collectors')
          .select('id')
          .eq('phone', phone)
          .neq('id', currentUser?.id ?? '')
          .maybeSingle();

      return collectorCheck != null;
    } catch (e) {
      debugPrint('❌ Error checking phone: $e');
      return false;
    }
  }

  static Future<Map<String, dynamic>> deactivateAccount({
    required String userType,
    required String password,
  }) async {
    try {
      final email = currentUser?.email;
      if (email == null) {
        return {'success': false, 'error': 'User not logged in'};
      }

      try {
        await _client.auth.signInWithPassword(
          email: email,
          password: password,
        );
      } catch (e) {
        return {'success': false, 'error': 'Incorrect password'};
      }

      final userId = currentUser?.id;
      if (userId == null) {
        return {'success': false, 'error': 'User not found'};
      }

      final tableName = userType.toLowerCase() == 'resident'
          ? 'residents'
          : 'collectors';

      await _client.from(tableName).update({
        'is_active': false,
      }).eq('id', userId);

      await _client.auth.signOut();

      debugPrint('✅ Account deactivated successfully');

      return {
        'success': true,
        'message': 'Your account has been deactivated',
      };
    } catch (e) {
      debugPrint('❌ Error deactivating account: $e');
      return {
        'success': false,
        'error': 'Failed to deactivate account. Please try again.',
      };
    }
  }

  static Future<Map<String, dynamic>> getUserActivitySummary({
    required String userId,
    required String userType,
  }) async {
    try {
      if (userType.toLowerCase() == 'resident') {
        final violations = await _client
            .from('reports')
            .select('id')
            .eq('resident_id', userId);

        final collections = await _client
            .from('collection_logs')
            .select('id')
            .eq('resident_id', userId);

        return {
          'success': true,
          'violations': (violations as List).length,
          'collections': (collections as List).length,
          'memberSince': null,
        };
      } else {
        final reports = await _client
            .from('reports')
            .select('id')
            .eq('collector_id', userId);

        final collections = await _client
            .from('collection_logs')
            .select('id')
            .eq('collector_id', userId);

        final today = DateTime.now().toIso8601String().split('T')[0];
        final todayCollections = await _client
            .from('collection_logs')
            .select('id')
            .eq('collector_id', userId)
            .gte('timestamp', today);

        return {
          'success': true,
          'reportsCreated': (reports as List).length,
          'totalCollections': (collections as List).length,
          'todayCollections': (todayCollections as List).length,
          'memberSince': null,
        };
      }
    } catch (e) {
      debugPrint('❌ Error getting user activity summary: $e');
      return {
        'success': false,
        'error': 'Unable to load activity summary.',
      };
    }
  }

  // ================= PUSH TOKEN REGISTRATION =================

  /// Register FCM push token for notifications
  static Future<Map<String, dynamic>> registerPushToken({
    required String userId,
    required String userType,
    required String token,
    String? deviceId,
    String? platform,
  }) async {
    try {
      debugPrint('🔔 Registering push token for user: $userId');

      // Check if token already exists
      final existing = await _client
          .from('push_tokens')
          .select()
          .eq('user_id', userId)
          .eq('token', token)
          .maybeSingle();

      if (existing != null) {
        // Update existing token
        await _client
            .from('push_tokens')
            .update({
              'updated_at': DateTime.now().toIso8601String(),
              'is_active': true,
            })
            .eq('id', existing['id']);

        debugPrint('✅ Push token updated');
        return {'success': true, 'message': 'Token updated'};
      }

      // Insert new token
      await _client.from('push_tokens').insert({
        'user_id': userId,
        'user_type': userType,
        'token': token,
        'device_id': deviceId,
        'platform': platform ?? 'unknown',
        'is_active': true,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });

      debugPrint('✅ Push token registered');
      return {'success': true, 'message': 'Token registered'};
    } catch (e) {
      debugPrint('❌ Error registering push token: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Unregister push token (on logout)
  static Future<void> unregisterPushToken(String token) async {
    try {
      await _client
          .from('push_tokens')
          .update({'is_active': false})
          .eq('token', token);
      debugPrint('✅ Push token deactivated');
    } catch (e) {
      debugPrint('❌ Error unregistering push token: $e');
    }
  }

  /// Remove push token completely
  static Future<void> removePushToken(String token) async {
    try {
      await _client.from('push_tokens').delete().eq('token', token);
      debugPrint('✅ Push token removed');
    } catch (e) {
      debugPrint('❌ Error removing push token: $e');
    }
  }
  
    // ================= STORAGE: PROFILE IMAGE METHODS =================

  /// Storage bucket name for profile images
  static const String _avatarsBucket = 'avatars';

  /// Delete profile image from storage
  static Future<bool> deleteProfileImage(String imagePath) async {
    try {
      debugPrint('🗑️ Deleting profile image: $imagePath');
      
      await _client.storage.from(_avatarsBucket).remove([imagePath]);
      
      debugPrint('✅ Profile image deleted successfully');
      return true;
    } catch (e) {
      debugPrint('⚠️ Error deleting profile image: $e');
      // Don't fail if delete fails - image might not exist
      return false;
    }
  }

  /// Upload profile image to Supabase Storage
  static Future<Map<String, dynamic>> uploadProfileImage({
    required File imageFile,
    required String userId,
  }) async {
    try {
      debugPrint('📤 Uploading profile image...');
      debugPrint('   User ID: $userId');
      debugPrint('   File path: ${imageFile.path}');

      // Validate file exists
      if (!imageFile.existsSync()) {
        return {
          'success': false,
          'error': 'Image file not found',
        };
      }

      // Get file extension
      final extension = imageFile.path.split('.').last.toLowerCase();
      final allowedExtensions = ['jpg', 'jpeg', 'png', 'gif', 'webp'];
      
      if (!allowedExtensions.contains(extension)) {
        return {
          'success': false,
          'error': 'Invalid image format. Allowed: ${allowedExtensions.join(', ')}',
        };
      }

      // Create unique file path: profiles/{userId}/avatar_{timestamp}.{ext}
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'avatar_$timestamp.$extension';
      final filePath = '$userId/$fileName';

      debugPrint('   📁 Storage path: $filePath');

      // Read file bytes
      final fileBytes = await imageFile.readAsBytes();
      
      debugPrint('   📊 File size: ${(fileBytes.length / 1024).toStringAsFixed(2)} KB');

      // Determine content type
      String contentType;
      switch (extension) {
        case 'png':
          contentType = 'image/png';
          break;
        case 'gif':
          contentType = 'image/gif';
          break;
        case 'webp':
          contentType = 'image/webp';
          break;
        case 'jpg':
        case 'jpeg':
        default:
          contentType = 'image/jpeg';
      }

      // Upload to Supabase Storage
      final uploadResponse = await _client.storage.from(_avatarsBucket).uploadBinary(
        filePath,
        fileBytes,
        fileOptions: FileOptions(
          contentType: contentType,
          upsert: true, // Overwrite if exists
        ),
      );

      debugPrint('   ✅ Upload response: $uploadResponse');

      // Get public URL
      final publicUrl = _client.storage.from(_avatarsBucket).getPublicUrl(filePath);

      debugPrint('   🔗 Public URL: $publicUrl');

      return {
        'success': true,
        'url': publicUrl,
        'path': filePath,
        'fileName': fileName,
      };
    } on StorageException catch (e) {
      debugPrint('❌ Storage error uploading profile image: ${e.message}');
      debugPrint('   Status code: ${e.statusCode}');
      debugPrint('   Error: ${e.error}');
      
      String errorMessage = 'Failed to upload image';
      
      if (e.statusCode == '404' || e.message.contains('not found')) {
        errorMessage = 'Storage bucket not found. Please contact support.';
      } else if (e.statusCode == '403' || e.message.contains('permission') || e.message.contains('policy')) {
        errorMessage = 'Permission denied. Please try logging in again.';
      } else if (e.message.contains('size') || e.message.contains('too large')) {
        errorMessage = 'Image is too large. Please use an image under 5MB.';
      } else if (e.message.contains('type') || e.message.contains('mime')) {
        errorMessage = 'Invalid image type. Please use JPG, PNG, GIF, or WebP.';
      }
      
      return {
        'success': false,
        'error': errorMessage,
        'details': e.message,
      };
    } catch (e) {
      debugPrint('❌ Error uploading profile image: $e');
      return {
        'success': false,
        'error': 'Failed to upload image. Please try again.',
        'details': e.toString(),
      };
    }
  }

  /// Update profile image URL in database
  static Future<Map<String, dynamic>> updateProfileImageUrl({
    required String userType,
    required String imageUrl,
  }) async {
    try {
      final userId = currentUser?.id;
      if (userId == null) {
        return {
          'success': false,
          'error': 'User not logged in',
        };
      }

      debugPrint('🔄 Updating profile image URL in database...');
      debugPrint('   User ID: $userId');
      debugPrint('   User Type: $userType');
      debugPrint('   Image URL: $imageUrl');

      final tableName = userType.toLowerCase() == 'resident'
          ? 'residents'
          : 'collectors';

      await _client.from(tableName).update({
        'profile_image_url': imageUrl,
      }).eq('id', userId);

      debugPrint('✅ Profile image URL updated in database');

      return {
        'success': true,
        'url': imageUrl,
      };
    } catch (e) {
      debugPrint('❌ Error updating profile image URL: $e');
      return {
        'success': false,
        'error': 'Failed to save profile picture. Please try again.',
      };
    }
  }

  /// Upload profile image from bytes (for web/cross-platform support)
  static Future<Map<String, dynamic>> uploadProfileImageFromBytes({
    required Uint8List imageBytes,
    required String userId,
    required String fileName,
  }) async {
    try {
      debugPrint('📤 Uploading profile image from bytes...');
      debugPrint('   User ID: $userId');
      debugPrint('   File name: $fileName');
      debugPrint('   Size: ${(imageBytes.length / 1024).toStringAsFixed(2)} KB');

      // Get file extension
      final extension = fileName.split('.').last.toLowerCase();
      final allowedExtensions = ['jpg', 'jpeg', 'png', 'gif', 'webp'];
      
      if (!allowedExtensions.contains(extension)) {
        return {
          'success': false,
          'error': 'Invalid image format. Allowed: ${allowedExtensions.join(', ')}',
        };
      }

      // Create unique file path
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final newFileName = 'avatar_$timestamp.$extension';
      final filePath = '$userId/$newFileName';

      debugPrint('   📁 Storage path: $filePath');

      // Determine content type
      String contentType;
      switch (extension) {
        case 'png':
          contentType = 'image/png';
          break;
        case 'gif':
          contentType = 'image/gif';
          break;
        case 'webp':
          contentType = 'image/webp';
          break;
        case 'jpg':
        case 'jpeg':
        default:
          contentType = 'image/jpeg';
      }

      // Upload to Supabase Storage
      await _client.storage.from(_avatarsBucket).uploadBinary(
        filePath,
        imageBytes,
        fileOptions: FileOptions(
          contentType: contentType,
          upsert: true,
        ),
      );

      // Get public URL
      final publicUrl = _client.storage.from(_avatarsBucket).getPublicUrl(filePath);

      debugPrint('   ✅ Upload successful!');
      debugPrint('   🔗 Public URL: $publicUrl');

      return {
        'success': true,
        'url': publicUrl,
        'path': filePath,
        'fileName': newFileName,
      };
    } on StorageException catch (e) {
      debugPrint('❌ Storage error: ${e.message}');
      
      String errorMessage = 'Failed to upload image';
      
      if (e.statusCode == '404') {
        errorMessage = 'Storage bucket not found. Please contact support.';
      } else if (e.statusCode == '403') {
        errorMessage = 'Permission denied. Please try logging in again.';
      }
      
      return {
        'success': false,
        'error': errorMessage,
      };
    } catch (e) {
      debugPrint('❌ Error uploading profile image: $e');
      return {
        'success': false,
        'error': 'Failed to upload image. Please try again.',
      };
    }
  }

  /// Delete all profile images for a user (cleanup)
  static Future<bool> deleteAllUserProfileImages(String userId) async {
    try {
      debugPrint('🗑️ Deleting all profile images for user: $userId');
      
      // List all files in user's folder
      final files = await _client.storage.from(_avatarsBucket).list(path: userId);
      
      if (files.isEmpty) {
        debugPrint('   No files to delete');
        return true;
      }

      // Delete all files
      final filePaths = files.map((f) => '$userId/${f.name}').toList();
      await _client.storage.from(_avatarsBucket).remove(filePaths);
      
      debugPrint('✅ Deleted ${filePaths.length} files');
      return true;
    } catch (e) {
      debugPrint('⚠️ Error deleting user profile images: $e');
      return false;
    }
  }

  // ================= ACTIVITY LOGGING =================

/// Log user activity to the activity_logs table
static Future<void> logActivity({
  required String action,
  required String description,
  Map<String, dynamic>? metadata,
  String? entityType,
  String? entityId,
  String? entityName,
}) async {
  try {
    final user = currentUser;
    await client.from('activity_logs').insert({
      'user_id': user?.id,
      'user_email': user?.email,
      'user_name': user?.userMetadata?['name'] ?? user?.email,
      'user_role': 'resident', // will be overridden by actual role
      'action': action,
      'entity_type': entityType ?? 'chatbot',
      'entity_id': entityId,
      'entity_name': entityName,
      'description': description,
      'metadata': metadata ?? {},
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    debugPrint('📝 Activity logged: $action - $description');
  } catch (e) {
    debugPrint('❌ Failed to log activity: $e');
  }
 }

      /// Send a live chat message and broadcast via realtime
static Future<void> sendLiveMessage({
  required String conversationId,
  required String senderId,
  required String message,
}) async {
  await client.from('live_chat_messages').insert({
    'sender_type': 'user',
    'sender_id': senderId,
    'conversation_id': conversationId,
    'message': message,
  });
}

/// Subscribe to a live conversation
static RealtimeChannel subscribeToLiveChat(
  String conversationId,
  Function(Map<String, dynamic>) onNewMessage,
) {
  return client
      .channel('live_chat:$conversationId')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'live_chat_messages',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'conversation_id',
          value: conversationId,
        ),
        callback: (payload) {
          debugPrint('📩 New live chat message received');
          onNewMessage(payload.newRecord);
        },
      )
      .subscribe();
  }
}