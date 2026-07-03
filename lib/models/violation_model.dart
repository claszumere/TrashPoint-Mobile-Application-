// lib/models/violation_model.dart

import 'dart:convert';

/// Represents a violation/report record.
/// Mirrors the Supabase 'reports' table structure.
/// 
/// ✅ UPDATED: Now supports multiple violation/trash types (multi-select)
class ViolationModel {
  // Primary identifiers
  final String? id; // Supabase UUID
  final int? localId; // Local SQLite ID (for offline storage)

  // Foreign keys
  final String? residentId;
  final String? collectorId;

  // Violation details
  final String? binId;
  
  // ✅ MULTI-SELECT: Changed from String to List<String>
  final List<String> violationTypes;
  
  final String description;
  final String location;
  final double latitude;
  final double longitude;

  // Status
  final String status; // 'reported', 'reviewing', 'resolved'

  // Timestamps
  final String? timestamp;
  final String? createdAt;

  // Sync status (for offline support)
  final bool synced;
  final String? syncError;

  // Nested data (from Supabase joins)
  final ResidentInfo? resident;
  final CollectorInfo? collector;

  // ✅ MULTI-SELECT: All individual violation type options
  static const List<String> allViolationTypeOptions = [
    'Biodegradable',
    'Non-Biodegradable',
    'Recyclable',
    'Hazardous',
  ];

  ViolationModel({
    this.id,
    this.localId,
    this.residentId,
    this.collectorId,
    this.binId,
    required this.violationTypes, // ✅ Changed parameter
    required this.description,
    required this.location,
    this.latitude = 0.0,
    this.longitude = 0.0,
    this.status = 'reported',
    this.timestamp,
    this.createdAt,
    this.synced = false,
    this.syncError,
    this.resident,
    this.collector,
  });

  // ============================================================
  // ✅ MULTI-SELECT: Helper Getters
  // ============================================================

  /// Check if all violation types are selected
  bool get isAllTypes {
    if (violationTypes.isEmpty) return false;
    return allViolationTypeOptions.every(
      (type) => violationTypes.any(
        (t) => t.toLowerCase() == type.toLowerCase()
      )
    );
  }

  /// Get count of selected types
  int get violationTypeCount => violationTypes.length;

  /// Check if multiple types are selected
  bool get hasMultipleTypes => violationTypes.length > 1;

  /// Get display string for violation types (full)
  String get violationTypesDisplay {
    if (violationTypes.isEmpty) return 'Unknown';
    if (isAllTypes) return 'All Types (${violationTypes.length})';
    if (violationTypes.length == 1) return violationTypes.first;
    if (violationTypes.length == 2) return violationTypes.join(', ');
    return '${violationTypes.take(2).join(', ')} +${violationTypes.length - 2} more';
  }

  /// Get short display (for compact views)
  String get violationTypesShort {
    if (violationTypes.isEmpty) return 'Unknown';
    if (isAllTypes) return 'All Types';
    if (violationTypes.length == 1) return violationTypes.first;
    return '${violationTypes.length} Types';
  }

  /// Backward compatibility getter - returns JSON string
  /// Use this if any code still expects a String
  String get trashType => _encodeViolationTypes(violationTypes);

  /// Backward compatibility - same as violationTypesDisplay
  String get trashTypeDisplay => violationTypesDisplay;

  // ============================================================
  // ✅ MULTI-SELECT: Parsing Helpers (Static)
  // ============================================================

  /// Parse trash_type/violation_type from database (can be JSON array or single string)
  static List<String> parseViolationTypes(dynamic value) {
    if (value == null) return [];
    
    // Already a list
    if (value is List) {
      return value.map((e) => e.toString()).toList();
    }
    
    // String - could be JSON or plain text
    if (value is String) {
      if (value.isEmpty) return [];
      
      // Try to parse as JSON array
      try {
        final decoded = jsonDecode(value);
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
        // JSON but not a list - treat as single value
        return [decoded.toString()];
      } catch (_) {
        // Not valid JSON - treat as single string value
        return [value];
      }
    }
    
    // Unknown type - return empty
    return [];
  }

  /// Encode violation types list to JSON string for storage
  static String _encodeViolationTypes(List<String> types) {
    if (types.isEmpty) return '[]';
    return jsonEncode(types);
  }

  // ============================================================
  // Factory Constructors
  // ============================================================

  /// Create instance from Supabase map (with nested data)
  factory ViolationModel.fromMap(Map<String, dynamic> map) {
    return ViolationModel(
      id: map['id']?.toString(),
      localId: map['local_id'] as int?,
      residentId: map['resident_id']?.toString(),
      collectorId: map['collector_id']?.toString(),
      binId: map['bin_id']?.toString(),
      // ✅ MULTI-SELECT: Parse trash_type as List
      violationTypes: parseViolationTypes(map['trash_type'] ?? map['violation_type']),
      description: map['description']?.toString() ?? '',
      location: map['location']?.toString() ?? 'Unknown Location',
      latitude: _parseDouble(map['latitude']),
      longitude: _parseDouble(map['longitude']),
      status: map['status']?.toString() ?? 'reported',
      timestamp: map['timestamp']?.toString(),
      createdAt: map['created_at']?.toString(),
      synced: map['synced'] == 1 || map['synced'] == true,
      syncError: map['sync_error']?.toString(),
      resident: map['residents'] != null
          ? ResidentInfo.fromMap(map['residents'])
          : null,
      collector: map['collectors'] != null
          ? CollectorInfo.fromMap(map['collectors'])
          : null,
    );
  }

  /// Create instance from local SQLite map
  factory ViolationModel.fromLocalMap(Map<String, dynamic> map) {
    return ViolationModel(
      id: map['supabase_id']?.toString(),
      localId: map['id'] as int?,
      residentId: map['resident_id']?.toString(),
      collectorId: map['collector_id']?.toString(),
      binId: map['bin_id']?.toString(),
      // ✅ MULTI-SELECT: Parse trash_type as List
      violationTypes: parseViolationTypes(map['trash_type'] ?? map['violation_type']),
      description: map['description']?.toString() ?? '',
      location: map['location']?.toString() ?? 'Unknown Location',
      latitude: _parseDouble(map['latitude']),
      longitude: _parseDouble(map['longitude']),
      status: map['status']?.toString() ?? 'reported',
      timestamp: map['timestamp']?.toString(),
      createdAt: map['created_at']?.toString(),
      synced: map['synced'] == 1,
      syncError: map['sync_error']?.toString(),
    );
  }

  /// Create from Supabase response (alias)
  factory ViolationModel.fromSupabase(Map<String, dynamic> map) {
    return ViolationModel.fromMap(map);
  }

  // ============================================================
  // Conversion Methods
  // ============================================================

  /// Convert to map for Supabase inserts/updates
  Map<String, dynamic> toSupabaseMap() {
    return {
      if (id != null) 'id': id,
      'resident_id': residentId,
      'collector_id': collectorId,
      'bin_id': binId,
      // ✅ MULTI-SELECT: Store as JSON string
      'trash_type': _encodeViolationTypes(violationTypes),
      'description': description,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'status': status,
      'timestamp': timestamp ?? DateTime.now().toIso8601String(),
      'created_at': createdAt ?? DateTime.now().toIso8601String(),
    };
  }

  /// Convert to map for local SQLite inserts
  Map<String, dynamic> toLocalMap() {
    return {
      if (localId != null) 'id': localId,
      'supabase_id': id,
      'resident_id': residentId,
      'collector_id': collectorId,
      'bin_id': binId,
      // ✅ MULTI-SELECT: Store as JSON string
      'trash_type': _encodeViolationTypes(violationTypes),
      'description': description,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'status': status,
      'timestamp': timestamp ?? DateTime.now().toIso8601String(),
      'created_at': createdAt ?? DateTime.now().toIso8601String(),
      'synced': synced ? 1 : 0,
      'sync_error': syncError,
    };
  }

  /// Convert to generic map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'local_id': localId,
      'resident_id': residentId,
      'collector_id': collectorId,
      'bin_id': binId,
      // ✅ MULTI-SELECT: Store as JSON string
      'trash_type': _encodeViolationTypes(violationTypes),
      'violation_types': violationTypes, // Also include as list for convenience
      'description': description,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'status': status,
      'timestamp': timestamp,
      'created_at': createdAt,
      'synced': synced,
      'sync_error': syncError,
      'resident': resident?.toMap(),
      'collector': collector?.toMap(),
    };
  }

  // ============================================================
  // Copy With
  // ============================================================

  /// Clone with updates
  ViolationModel copyWith({
    String? id,
    int? localId,
    String? residentId,
    String? collectorId,
    String? binId,
    List<String>? violationTypes, // ✅ Changed to List<String>
    String? description,
    String? location,
    double? latitude,
    double? longitude,
    String? status,
    String? timestamp,
    String? createdAt,
    bool? synced,
    String? syncError,
    ResidentInfo? resident,
    CollectorInfo? collector,
  }) {
    return ViolationModel(
      id: id ?? this.id,
      localId: localId ?? this.localId,
      residentId: residentId ?? this.residentId,
      collectorId: collectorId ?? this.collectorId,
      binId: binId ?? this.binId,
      violationTypes: violationTypes ?? this.violationTypes,
      description: description ?? this.description,
      location: location ?? this.location,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      status: status ?? this.status,
      timestamp: timestamp ?? this.timestamp,
      createdAt: createdAt ?? this.createdAt,
      synced: synced ?? this.synced,
      syncError: syncError ?? this.syncError,
      resident: resident ?? this.resident,
      collector: collector ?? this.collector,
    );
  }

  // ============================================================
  // ✅ MULTI-SELECT: Type Checking Helpers
  // ============================================================

  /// Check if a specific violation type is included
  bool hasViolationType(String type) {
    return violationTypes.any(
      (t) => t.toLowerCase() == type.toLowerCase()
    );
  }

  /// Check if contains biodegradable
  bool get hasBiodegradable => hasViolationType('Biodegradable');
  
  /// Check if contains non-biodegradable
  bool get hasNonBiodegradable => hasViolationType('Non-Biodegradable');
  
  /// Check if contains recyclable
  bool get hasRecyclable => hasViolationType('Recyclable');
  
  /// Check if contains hazardous
  bool get hasHazardous => hasViolationType('Hazardous');

  /// Get list of violation type display names
  List<String> get violationTypeDisplayList {
    return violationTypes.map((type) {
      switch (type.toLowerCase()) {
        case 'biodegradable':
          return 'Biodegradable';
        case 'non-biodegradable':
          return 'Non-Biodegradable';
        case 'recyclable':
          return 'Recyclable';
        case 'hazardous':
        case 'hazard':
          return 'Hazardous';
        default:
          return type;
      }
    }).toList();
  }

  // ================= EXISTING HELPER METHODS =================

  /// Get resident name (from nested data or fallback)
  String get residentName => resident?.name ?? 'Unknown Resident';

  /// Get resident email
  String get residentEmail => resident?.email ?? '';

  /// Get resident phone
  String get residentPhone => resident?.phone ?? '';

  /// Get resident address
  String get residentAddress => resident?.address ?? location;

  /// Get collector name (from nested data or fallback)
  String get collectorName => collector?.name ?? 'Unknown Collector';

  /// Get collector email
  String get collectorEmail => collector?.email ?? '';

  /// Check if violation is new (reported)
  bool get isNew => status.toLowerCase() == 'reported';

  /// Check if violation is being reviewed
  bool get isReviewing => status.toLowerCase() == 'reviewing';

  /// Check if violation is resolved
  bool get isResolved => status.toLowerCase() == 'resolved';

  /// Check if violation has valid coordinates
  bool get hasValidCoordinates => latitude != 0.0 && longitude != 0.0;

  // ============================================
  // DATETIME GETTERS
  // ============================================

  /// Get timestamp as DateTime object (returns null if parsing fails)
  DateTime? get timestampDate {
    if (timestamp == null || timestamp!.isEmpty) return null;
    return DateTime.tryParse(timestamp!);
  }

  /// Get createdAt as DateTime object (returns null if parsing fails)
  DateTime? get createdAtDate {
    if (createdAt == null || createdAt!.isEmpty) return null;
    return DateTime.tryParse(createdAt!);
  }

  /// Check if violation is within the last N days
  bool isWithinDays(int days) {
    final date = timestampDate;
    if (date == null) return false;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    return date.isAfter(cutoff);
  }

  /// Check if violation is from today
  bool get isFromToday {
    final date = timestampDate;
    if (date == null) return false;
    final now = DateTime.now();
    return date.year == now.year && 
           date.month == now.month && 
           date.day == now.day;
  }

  /// Check if violation is from this week
  bool get isFromThisWeek {
    return isWithinDays(7);
  }

  /// Check if violation is from this month
  bool get isFromThisMonth {
    final date = timestampDate;
    if (date == null) return false;
    final now = DateTime.now();
    return date.year == now.year && date.month == now.month;
  }

  // ============================================
  // FORMATTING HELPERS
  // ============================================

  /// Get formatted timestamp
  String get formattedTimestamp {
    if (timestamp == null) return 'N/A';
    try {
      final dateTime = DateTime.parse(timestamp!);
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return timestamp!;
    }
  }

  /// Get formatted date only
  String get formattedDate {
    if (timestamp == null) return 'N/A';
    try {
      final dateTime = DateTime.parse(timestamp!);
      return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
    } catch (e) {
      return timestamp!;
    }
  }

  /// Get time ago string
  String get timeAgo {
    if (timestamp == null) return 'Unknown';
    try {
      final dateTime = DateTime.parse(timestamp!);
      final now = DateTime.now();
      final difference = now.difference(dateTime);

      if (difference.inDays > 365) {
        return '${(difference.inDays / 365).floor()} year(s) ago';
      } else if (difference.inDays > 30) {
        return '${(difference.inDays / 30).floor()} month(s) ago';
      } else if (difference.inDays > 0) {
        return '${difference.inDays} day(s) ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours} hour(s) ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes} minute(s) ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      return 'Unknown';
    }
  }

  /// Get status display name
  String get statusDisplay {
    switch (status.toLowerCase()) {
      case 'reported':
        return 'Reported';
      case 'reviewing':
        return 'Under Review';
      case 'resolved':
        return 'Resolved';
      default:
        return status;
    }
  }

  /// Get Google Maps URL
  String get googleMapsUrl {
    if (!hasValidCoordinates) return '';
    return 'https://www.google.com/maps?q=$latitude,$longitude';
  }

  /// Parse double safely
  static double _parseDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  @override
  String toString() {
    return 'ViolationModel('
        'id: $id, '
        'residentId: $residentId, '
        'collectorId: $collectorId, '
        'violationTypes: $violationTypes, ' // ✅ Updated
        'violationTypesDisplay: $violationTypesDisplay, ' // ✅ Added
        'status: $status, '
        'location: $location, '
        'synced: $synced'
        ')';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ViolationModel &&
        other.id == id &&
        other.localId == localId;
  }

  @override
  int get hashCode => id.hashCode ^ localId.hashCode;
}

// ================= NESTED MODELS =================

/// Resident information (from Supabase join)
class ResidentInfo {
  final String? id;
  final String? name;
  final String? email;
  final String? phone;
  final String? address;

  ResidentInfo({
    this.id,
    this.name,
    this.email,
    this.phone,
    this.address,
  });

  factory ResidentInfo.fromMap(Map<String, dynamic> map) {
    return ResidentInfo(
      id: map['id']?.toString(),
      name: map['name']?.toString(),
      email: map['email']?.toString(),
      phone: map['phone']?.toString(),
      address: map['address']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'address': address,
    };
  }

  @override
  String toString() => 'ResidentInfo(id: $id, name: $name)';
}

/// Collector information (from Supabase join)
class CollectorInfo {
  final String? id;
  final String? name;
  final String? email;
  final String? phone;
  final String? vehicleNumber;

  CollectorInfo({
    this.id,
    this.name,
    this.email,
    this.phone,
    this.vehicleNumber,
  });

  factory CollectorInfo.fromMap(Map<String, dynamic> map) {
    return CollectorInfo(
      id: map['id']?.toString(),
      name: map['name']?.toString(),
      email: map['email']?.toString(),
      phone: map['phone']?.toString(),
      vehicleNumber: map['vehicle_number']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'vehicle_number': vehicleNumber,
    };
  }

  @override
  String toString() => 'CollectorInfo(id: $id, name: $name)';
}

// ================= ENUMS =================

/// Violation status enum
enum ViolationStatus {
  reported,
  reviewing,
  resolved,
}

extension ViolationStatusExtension on ViolationStatus {
  String get value {
    switch (this) {
      case ViolationStatus.reported:
        return 'reported';
      case ViolationStatus.reviewing:
        return 'reviewing';
      case ViolationStatus.resolved:
        return 'resolved';
    }
  }

  String get displayName {
    switch (this) {
      case ViolationStatus.reported:
        return 'Reported';
      case ViolationStatus.reviewing:
        return 'Under Review';
      case ViolationStatus.resolved:
        return 'Resolved';
    }
  }

  static ViolationStatus fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'reported':
        return ViolationStatus.reported;
      case 'reviewing':
        return ViolationStatus.reviewing;
      case 'resolved':
        return ViolationStatus.resolved;
      default:
        return ViolationStatus.reported;
    }
  }
}

/// Trash/Violation type enum
enum TrashType {
  biodegradable,
  nonBiodegradable,
  recyclable,
  hazardous,
  allTypes, // ✅ Added for multi-select
}

extension TrashTypeExtension on TrashType {
  String get value {
    switch (this) {
      case TrashType.biodegradable:
        return 'Biodegradable';
      case TrashType.nonBiodegradable:
        return 'Non-Biodegradable';
      case TrashType.recyclable:
        return 'Recyclable';
      case TrashType.hazardous:
        return 'Hazardous';
      case TrashType.allTypes:
        return 'All Types';
    }
  }

  String get displayName => value;

  /// ✅ NEW: Get icon for each type
  String get icon {
    switch (this) {
      case TrashType.biodegradable:
        return '🌿';
      case TrashType.nonBiodegradable:
        return '📦';
      case TrashType.recyclable:
        return '♻️';
      case TrashType.hazardous:
        return '☢️';
      case TrashType.allTypes:
        return '⭐';
    }
  }

  static TrashType fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'biodegradable':
        return TrashType.biodegradable;
      case 'non-biodegradable':
        return TrashType.nonBiodegradable;
      case 'recyclable':
        return TrashType.recyclable;
      case 'hazardous':
      case 'hazard':
        return TrashType.hazardous;
      case 'all types':
        return TrashType.allTypes;
      default:
        return TrashType.biodegradable;
    }
  }

  /// ✅ NEW: Get all individual types (excluding "All Types")
  static List<TrashType> get individualTypes => [
    TrashType.biodegradable,
    TrashType.nonBiodegradable,
    TrashType.recyclable,
    TrashType.hazardous,
  ];

  /// ✅ NEW: Get all type values as strings
  static List<String> get allTypeValues => individualTypes.map((t) => t.value).toList();
}