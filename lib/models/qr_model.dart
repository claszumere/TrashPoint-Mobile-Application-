import 'dart:math';

/// Represents a QR Code registration assigned to a resident or household.
/// Can be used for:
/// 1. Standalone QR records (if using separate qr_codes table)
/// 2. QR code generation for residents table
class QrModel {
  final String? id; // Supabase record ID
  final String residentId; // linked user/resident ID
  final String code; // encoded QR data (unique per resident/bin)
  final String binType; // e.g., Biodegradable, Non-biodegradable, Recyclable
  final String location; // geographic or descriptive location reference
  final String createdAt;
  final bool isActive; // whether the QR code is active

  QrModel({
    this.id,
    required this.residentId,
    required this.code,
    required this.binType,
    required this.location,
    required this.createdAt,
    this.isActive = true,
  });

  // ============================================
  // 🆕 STATIC QR CODE GENERATION METHODS
  // ============================================

  /// Generate a unique QR code string for a resident
  /// Format: RESIDENT-{timestamp}-{randomString}
  /// Example: RESIDENT-1766983567733-abc123xyz
  static String generateResidentQRCode() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final randomStr = _generateRandomString(9);
    return 'RESIDENT-$timestamp-$randomStr';
  }

  /// Generate a unique QR code string for a bin
  /// Format: BIN-{binType}-{timestamp}-{randomString}
  /// Example: BIN-BIODEGRADABLE-1766983567733-abc123xyz
  static String generateBinQRCode(String binType) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final randomStr = _generateRandomString(9);
    final typeCode = binType.toUpperCase().replaceAll(' ', '-').replaceAll('_', '-');
    return 'BIN-$typeCode-$timestamp-$randomStr';
  }

  /// Generate a random alphanumeric string
  static String _generateRandomString(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random();
    return List.generate(length, (index) => chars[random.nextInt(chars.length)]).join();
  }

  /// Validate if a QR code string is in the correct format
  static bool isValidResidentQRCode(String qrCode) {
    // Check if it matches the pattern: RESIDENT-{numbers}-{alphanumeric}
    final regex = RegExp(r'^RESIDENT-\d+-[a-z0-9]+$');
    return regex.hasMatch(qrCode);
  }

  /// Validate if a QR code string is a valid bin QR code
  static bool isValidBinQRCode(String qrCode) {
    // Check if it matches the pattern: BIN-{TYPE}-{numbers}-{alphanumeric}
    final regex = RegExp(r'^BIN-[A-Z-]+-\d+-[a-z0-9]+$');
    return regex.hasMatch(qrCode);
  }

  /// Parse QR code to extract information
  static Map<String, dynamic> parseQRCode(String qrCode) {
    final parts = qrCode.split('-');
    
    if (parts.isEmpty) {
      return {'valid': false, 'error': 'Invalid QR code format'};
    }

    final type = parts[0].toUpperCase();

    if (type == 'RESIDENT' && parts.length >= 3) {
      return {
        'valid': true,
        'type': 'resident',
        'timestamp': parts[1],
        'uniqueId': parts.length > 2 ? parts.sublist(2).join('-') : '',
        'raw': qrCode,
      };
    } else if (type == 'BIN' && parts.length >= 4) {
      return {
        'valid': true,
        'type': 'bin',
        'binType': parts[1],
        'timestamp': parts[2],
        'uniqueId': parts.length > 3 ? parts.sublist(3).join('-') : '',
        'raw': qrCode,
      };
    }

    return {
      'valid': false,
      'type': 'unknown',
      'raw': qrCode,
      'error': 'Unrecognized QR code format',
    };
  }

  /// Get timestamp from QR code
  static DateTime? getTimestampFromQRCode(String qrCode) {
    try {
      final parts = qrCode.split('-');
      if (parts.length >= 2) {
        // For RESIDENT-{timestamp}-{random}
        if (parts[0] == 'RESIDENT' && parts.length >= 2) {
          final timestamp = int.tryParse(parts[1]);
          if (timestamp != null) {
            return DateTime.fromMillisecondsSinceEpoch(timestamp);
          }
        }
        // For BIN-{type}-{timestamp}-{random}
        if (parts[0] == 'BIN' && parts.length >= 3) {
          final timestamp = int.tryParse(parts[2]);
          if (timestamp != null) {
            return DateTime.fromMillisecondsSinceEpoch(timestamp);
          }
        }
      }
    } catch (e) {
      // Return null if parsing fails
    }
    return null;
  }

  // ============================================
  // FACTORY CONSTRUCTORS
  // ============================================

  /// Create instance from Supabase or local map
  factory QrModel.fromMap(Map<String, dynamic> map) {
    return QrModel(
      id: map['id']?.toString(),
      residentId: map['resident_id']?.toString() ?? '',
      code: map['code'] ?? map['qr_code'] ?? '',
      binType: map['bin_type'] ?? map['binType'] ?? 'General',
      location: map['location'] ?? 'Unspecified',
      createdAt: map['created_at'] ?? DateTime.now().toIso8601String(),
      isActive: map['is_active'] ?? true,
    );
  }

  /// Create a new QR model with auto-generated code for a resident
  factory QrModel.createForResident({
    required String residentId,
    String binType = 'General',
    String location = 'Unspecified',
  }) {
    return QrModel(
      residentId: residentId,
      code: generateResidentQRCode(),
      binType: binType,
      location: location,
      createdAt: DateTime.now().toIso8601String(),
      isActive: true,
    );
  }

  /// Create from a resident map (when QR is stored in residents table)
  factory QrModel.fromResident(Map<String, dynamic> resident) {
    return QrModel(
      id: resident['id']?.toString(),
      residentId: resident['id']?.toString() ?? '',
      code: resident['qr_code'] ?? '',
      binType: 'General',
      location: resident['address'] ?? 'Unspecified',
      createdAt: resident['created_at'] ?? DateTime.now().toIso8601String(),
      isActive: resident['is_active'] ?? true,
    );
  }

  // ============================================
  // CONVERSION METHODS
  // ============================================

  /// Convert model to Map for insertion or upload
  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'resident_id': residentId,
      'code': code,
      'bin_type': binType,
      'location': location,
      'created_at': createdAt,
      'is_active': isActive,
    };
  }

  /// Convert to map for updating resident's qr_code field
  Map<String, dynamic> toResidentUpdate() {
    return {
      'qr_code': code,
    };
  }

  /// Convert to JSON-friendly map
  Map<String, dynamic> toJson() => toMap();

  // ============================================
  // HELPER METHODS
  // ============================================

  /// Copy with partial changes
  QrModel copyWith({
    String? id,
    String? residentId,
    String? code,
    String? binType,
    String? location,
    String? createdAt,
    bool? isActive,
  }) {
    return QrModel(
      id: id ?? this.id,
      residentId: residentId ?? this.residentId,
      code: code ?? this.code,
      binType: binType ?? this.binType,
      location: location ?? this.location,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
    );
  }

  /// Check if this QR code is valid
  bool get isValidCode => code.isNotEmpty && (isValidResidentQRCode(code) || isValidBinQRCode(code));

  /// Check if this QR code has the resident format
  bool get isResidentCode => isValidResidentQRCode(code);

  /// Check if this QR code has the bin format
  bool get isBinCode => isValidBinQRCode(code);

  /// Get the creation date as DateTime
  DateTime? get createdAtDate => DateTime.tryParse(createdAt);

  /// Get parsed QR code information
  Map<String, dynamic> get parsedCode => parseQRCode(code);

  @override
  String toString() {
    return 'QrModel(id: $id, residentId: $residentId, code: $code, type: $binType, location: $location, isActive: $isActive)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is QrModel &&
        other.id == id &&
        other.residentId == residentId &&
        other.code == code;
  }

  @override
  int get hashCode => id.hashCode ^ residentId.hashCode ^ code.hashCode;
}