import 'dart:math';

/// User model representing both Residents and Garbage Collectors.
/// Compatible with the unified database (residents & collectors tables).
class UserModel {
  final String id;
  final String fullName;
  final String email;
  final String role; // 'Resident' or 'Collector'
  final String? phone;
  final String? address; // For Residents (address) or Collectors (assigned_area)
  final String? qrCode; // For Residents only
  final String? vehicleNumber; // For Collectors only
  final bool isActive;
  final String? createdAt;
  final String? profileImageUrl; // 🆕 Added for profile feature

  UserModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.phone,
    this.address,
    this.qrCode,
    this.vehicleNumber,
    this.isActive = true,
    this.createdAt,
    this.profileImageUrl, // 🆕 Added
  });

  // ============================================
  // 🆕 STATIC QR CODE GENERATION METHODS
  // ============================================

  /// Generate a unique QR code string for a resident
  /// Format: RESIDENT-{timestamp}-{randomString}
  /// Example: RESIDENT-1766983567733-abc123xyz
  static String generateQRCode() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final randomStr = _generateRandomString(9);
    return 'RESIDENT-$timestamp-$randomStr';
  }

  /// Generate a random alphanumeric string
  static String _generateRandomString(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random();
    return List.generate(length, (index) => chars[random.nextInt(chars.length)])
        .join();
  }

  /// Validate if a QR code string is in the correct format
  static bool isValidQRCode(String? qrCode) {
    if (qrCode == null || qrCode.isEmpty) return false;
    final regex = RegExp(r'^RESIDENT-\d+-[a-z0-9]+$');
    return regex.hasMatch(qrCode);
  }

  // ============================================
  // FACTORY CONSTRUCTORS
  // ============================================

  /// Convert Supabase map object into UserModel
  /// Works with both residents and collectors tables
  factory UserModel.fromMap(Map<String, dynamic> map, {String? userType}) {
    // Determine role from userType parameter or map data
    String role = 'Resident';
    if (userType != null) {
      role = userType.toLowerCase() == 'resident' ? 'Resident' : 'Collector';
    } else if (map['role'] != null) {
      role = map['role'];
    } else if (map['vehicle_number'] != null) {
      // If has vehicle_number, likely a collector
      role = 'Collector';
    }

    return UserModel(
      id: map['id']?.toString() ?? '',
      fullName: map['name'] ?? map['full_name'] ?? '',
      email: map['email'] ?? '',
      role: role,
      phone: map['phone']?.toString(),
      address: map['address'] ?? map['assigned_area'],
      qrCode: map['qr_code'],
      vehicleNumber: map['vehicle_number'],
      isActive: map['is_active'] ?? true,
      createdAt: map['created_at'],
      profileImageUrl: map['profile_image_url'], // 🆕 Added
    );
  }

  /// Create a new Resident user with auto-generated QR code
  factory UserModel.createResident({
    String? id,
    required String fullName,
    required String email,
    String? phone,
    String? address,
    String? qrCode,
    String? profileImageUrl,
  }) {
    return UserModel(
      id: id ?? '',
      fullName: fullName,
      email: email,
      role: 'Resident',
      phone: phone,
      address: address,
      qrCode: qrCode ?? generateQRCode(), // Auto-generate if not provided
      isActive: true,
      createdAt: DateTime.now().toIso8601String(),
      profileImageUrl: profileImageUrl,
    );
  }

  /// Create a new Collector user
  factory UserModel.createCollector({
    String? id,
    required String fullName,
    required String email,
    String? phone,
    String? assignedArea,
    required String vehicleNumber,
    String? profileImageUrl,
  }) {
    return UserModel(
      id: id ?? '',
      fullName: fullName,
      email: email,
      role: 'Collector',
      phone: phone,
      address: assignedArea,
      vehicleNumber: vehicleNumber,
      isActive: true,
      createdAt: DateTime.now().toIso8601String(),
      profileImageUrl: profileImageUrl,
    );
  }

  /// From JSON (alias for fromMap)
  factory UserModel.fromJson(Map<String, dynamic> json) =>
      UserModel.fromMap(json);

  // ============================================
  // CONVERSION METHODS
  // ============================================

  /// Converts instance to map format (for Supabase insert or update)
  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'id': id,
      'name': fullName,
      'email': email,
      'is_active': isActive,
      'created_at': createdAt ?? DateTime.now().toIso8601String(),
    };

    // Add phone if available
    if (phone != null && phone!.isNotEmpty) {
      map['phone'] = phone;
    }

    // 🆕 Add profile image URL if available
    if (profileImageUrl != null && profileImageUrl!.isNotEmpty) {
      map['profile_image_url'] = profileImageUrl;
    }

    // Add role-specific fields
    if (role == 'Resident') {
      if (address != null && address!.isNotEmpty) {
        map['address'] = address;
      }
      // 🆕 IMPORTANT: Always include qr_code for residents
      if (qrCode != null && qrCode!.isNotEmpty) {
        map['qr_code'] = qrCode;
      }
    } else if (role == 'Collector') {
      if (vehicleNumber != null && vehicleNumber!.isNotEmpty) {
        map['vehicle_number'] = vehicleNumber;
      }
      if (address != null && address!.isNotEmpty) {
        map['assigned_area'] = address;
      }
    }

    return map;
  }

  /// Convert to map for Resident table specifically
  Map<String, dynamic> toResidentMap() {
    return {
      'id': id,
      'name': fullName,
      'email': email,
      'phone': phone,
      'address': address,
      'qr_code': qrCode ?? generateQRCode(), // Ensure QR code exists
      'is_active': isActive,
      'created_at': createdAt ?? DateTime.now().toIso8601String(),
      'profile_image_url': profileImageUrl, // 🆕 Added
    };
  }

  /// Convert to map for Collector table specifically
  Map<String, dynamic> toCollectorMap() {
    return {
      'id': id,
      'name': fullName,
      'email': email,
      'phone': phone,
      'vehicle_number': vehicleNumber,
      'assigned_area': address,
      'is_active': isActive,
      'created_at': createdAt ?? DateTime.now().toIso8601String(),
      'profile_image_url': profileImageUrl, // 🆕 Added
    };
  }

  /// To JSON for local storage or debugging
  Map<String, dynamic> toJson() => toMap();

  // ============================================
  // 🆕 PROFILE UPDATE METHODS
  // ============================================

  /// Convert to map for profile update (excludes immutable fields)
  /// Only includes fields that users can actually edit
  Map<String, dynamic> toProfileUpdateMap() {
    final map = <String, dynamic>{
      'name': fullName,
    };

    // Add phone if available
    if (phone != null) {
      map['phone'] = phone;
    }

    // Add profile image URL if available
    if (profileImageUrl != null) {
      map['profile_image_url'] = profileImageUrl;
    }

    // Add role-specific editable fields
    if (role == 'Resident') {
      if (address != null) {
        map['address'] = address;
      }
    } else if (role == 'Collector') {
      if (address != null) {
        map['assigned_area'] = address;
      }
      // Note: vehicle_number might be admin-only, adjust as needed
    }

    return map;
  }

  /// Get list of editable fields based on role
  List<String> get editableFields {
    final common = ['fullName', 'phone', 'profileImageUrl'];
    if (isResident) {
      return [...common, 'address'];
    } else if (isCollector) {
      return [...common, 'address']; // assigned_area
    }
    return common;
  }

  /// Check if profile is complete
  bool get isProfileComplete {
    final hasBasicInfo = fullName.isNotEmpty && email.isNotEmpty;
    if (isResident) {
      return hasBasicInfo && address != null && address!.isNotEmpty;
    } else if (isCollector) {
      return hasBasicInfo &&
          vehicleNumber != null &&
          vehicleNumber!.isNotEmpty;
    }
    return hasBasicInfo;
  }

  /// Get profile completion percentage
  int get profileCompletionPercentage {
    int total = 4; // name, email, phone, address/area
    int filled = 0;

    if (fullName.isNotEmpty) filled++;
    if (email.isNotEmpty) filled++;
    if (phone != null && phone!.isNotEmpty) filled++;
    if (address != null && address!.isNotEmpty) filled++;
    if (profileImageUrl != null && profileImageUrl!.isNotEmpty) {
      total++;
      filled++;
    }

    return ((filled / total) * 100).round();
  }

  // ============================================
  // HELPER METHODS
  // ============================================

  /// Clone with updates - ✅ FIXED to handle null values
UserModel copyWith({
  String? id,
  String? fullName,
  String? email,
  String? role,
  String? phone,
  String? address,
  String? vehicleNumber,
  String? qrCode,
  bool? isActive,
  String? createdAt,
  String? profileImageUrl,
  bool clearProfileImage = false, // ✅ NEW: Flag to explicitly clear image
}) {
  return UserModel(
    id: id ?? this.id,
    fullName: fullName ?? this.fullName,
    email: email ?? this.email,
    role: role ?? this.role,
    phone: phone ?? this.phone,
    address: address ?? this.address,
    vehicleNumber: vehicleNumber ?? this.vehicleNumber,
    qrCode: qrCode ?? this.qrCode,
    isActive: isActive ?? this.isActive,
    createdAt: createdAt ?? this.createdAt,
    // ✅ FIXED: Allow explicitly setting to null
    profileImageUrl: clearProfileImage ? null : (profileImageUrl ?? this.profileImageUrl),
  );
}

  /// 🆕 Create a copy with a new QR code (regenerate)
  UserModel withNewQRCode() {
    if (!isResident) return this;
    return copyWith(qrCode: generateQRCode());
  }

  /// 🆕 Create a copy ensuring QR code exists
  UserModel ensureQRCode() {
    if (!isResident) return this;
    if (qrCode != null && qrCode!.isNotEmpty) return this;
    return copyWith(qrCode: generateQRCode());
  }

  // ============================================
  // GETTERS & COMPUTED PROPERTIES
  // ============================================

  /// Check if user is a resident
  bool get isResident => role.toLowerCase() == 'resident';

  /// Check if user is a collector
  bool get isCollector => role.toLowerCase() == 'collector';

  /// Check if user has a valid QR code
  bool get hasQRCode => qrCode != null && qrCode!.isNotEmpty;

  /// Check if user has a valid QR code in correct format
  bool get hasValidQRCode => isValidQRCode(qrCode);

  /// 🆕 Check if user has profile image
  bool get hasProfileImage =>
      profileImageUrl != null && profileImageUrl!.isNotEmpty;

  /// Get display name with role
  String get displayNameWithRole => '$fullName ($role)';

  /// Get formatted phone number
  String get formattedPhone => phone ?? 'No phone';

  /// Get formatted address
  String get formattedAddress => address ?? 'No address';

  /// Get QR code or vehicle info based on role
  String get roleSpecificInfo {
    if (isResident) {
      return hasQRCode ? 'QR: $qrCode' : 'No QR Code';
    } else if (isCollector && vehicleNumber != null) {
      return 'Vehicle: $vehicleNumber';
    }
    return 'No info';
  }

  /// Get short QR code display (last 12 characters)
  String get shortQRCode {
    if (!hasQRCode) return 'N/A';
    if (qrCode!.length <= 12) return qrCode!;
    return '...${qrCode!.substring(qrCode!.length - 12)}';
  }

  /// Get initials for avatar
  String get initials {
    final names = fullName.trim().split(' ');
    if (names.isEmpty) return '?';
    if (names.length == 1) return names[0][0].toUpperCase();
    return '${names[0][0]}${names[names.length - 1][0]}'.toUpperCase();
  }

  /// Get created at as DateTime
  DateTime? get createdAtDate {
    if (createdAt == null) return null;
    return DateTime.tryParse(createdAt!);
  }

  /// Get formatted created date
  String get formattedCreatedAt {
    final date = createdAtDate;
    if (date == null) return 'Unknown';
    return '${date.day}/${date.month}/${date.year}';
  }

  // ============================================
  // VALIDATION METHODS
  // ============================================

  /// 🆕 Validate profile update data
  Map<String, dynamic> validateProfileUpdate() {
    final errors = <String>[];

    if (fullName.trim().isEmpty) {
      errors.add('Full name is required');
    } else if (fullName.trim().length < 2) {
      errors.add('Full name must be at least 2 characters');
    }

    if (phone != null && phone!.isNotEmpty) {
      if (!_isValidPhone(phone!)) {
        errors.add('Invalid phone number format');
      }
    }

    if (isResident && (address == null || address!.trim().isEmpty)) {
      errors.add('Address is required for residents');
    }

    return {
      'isValid': errors.isEmpty,
      'errors': errors,
    };
  }

  /// 🆕 Validate if this user model is complete for registration
  Map<String, dynamic> validateForRegistration() {
    final errors = <String>[];

    if (fullName.trim().isEmpty) {
      errors.add('Full name is required');
    }

    if (email.trim().isEmpty) {
      errors.add('Email is required');
    } else if (!_isValidEmail(email)) {
      errors.add('Invalid email format');
    }

    if (isResident) {
      if (address == null || address!.trim().isEmpty) {
        errors.add('Address is required for residents');
      }
      // QR code will be auto-generated, so no validation needed
    }

    if (isCollector) {
      if (vehicleNumber == null || vehicleNumber!.trim().isEmpty) {
        errors.add('Vehicle number is required for collectors');
      }
    }

    return {
      'isValid': errors.isEmpty,
      'errors': errors,
    };
  }

  /// Helper to validate email format
  static bool _isValidEmail(String email) {
    final regex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    return regex.hasMatch(email);
  }

  /// 🆕 Helper to validate phone format
  static bool _isValidPhone(String phone) {
    // Accepts formats: +1234567890, 1234567890, 123-456-7890, (123) 456-7890
    final regex = RegExp(r'^[\+]?[(]?[0-9]{1,4}[)]?[-\s\./0-9]*$');
    return regex.hasMatch(phone) && phone.replaceAll(RegExp(r'[^\d]'), '').length >= 10;
  }

  // ============================================
  // EQUALITY & STRING
  // ============================================

  @override
  String toString() {
    return 'UserModel(id: $id, name: $fullName, role: $role, email: $email, phone: $phone, qrCode: ${hasQRCode ? "Yes" : "No"}, active: $isActive)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserModel &&
        other.id == id &&
        other.email == email &&
        other.role == role;
  }

  @override
  int get hashCode => id.hashCode ^ email.hashCode ^ role.hashCode;
}