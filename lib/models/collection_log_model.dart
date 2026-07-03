// lib/models/collection_log_model.dart

import 'dart:convert';

/// Data model representing a single trash collection log.
/// Used for both local SQLite storage and cloud (Supabase) sync.
/// 
/// ✅ UPDATED: Now supports multiple trash types (multi-select)
class CollectionLogModel {
  final int? id; // Local SQLite ID (optional)
  final String qrData;
  final String status;
  final String timestamp;
  final bool synced;
  final String collectorId;
  final String? residentId;
  
  // ✅ MULTI-SELECT: Changed from String to List<String>
  final List<String> trashTypes;
  
  final String location;
  final double? latitude;  // Nullable - may not always have GPS data
  final double? longitude; // Nullable - may not always have GPS data
  final String? notes;

  // ✅ MULTI-SELECT: All individual trash type options
  static const List<String> allTrashTypeOptions = [
    'Biodegradable',
    'Non-Biodegradable',
    'Recyclable',
    'Hazardous',
  ];

  CollectionLogModel({
    this.id,
    required this.qrData,
    required this.status,
    required this.timestamp,
    this.synced = false,
    required this.collectorId,
    this.residentId,
    required this.trashTypes, // ✅ Changed parameter
    required this.location,
    this.latitude,
    this.longitude,
    this.notes,
  });

  // ============================================================
  // ✅ MULTI-SELECT: Helper Getters
  // ============================================================

  /// Check if all trash types are selected
  bool get isAllTypes {
    if (trashTypes.isEmpty) return false;
    return allTrashTypeOptions.every(
      (type) => trashTypes.any(
        (t) => t.toLowerCase() == type.toLowerCase()
      )
    );
  }

  /// Get count of selected types
  int get trashTypeCount => trashTypes.length;

  /// Check if multiple types are selected
  bool get hasMultipleTypes => trashTypes.length > 1;

  /// Get display string for trash types
  String get trashTypesDisplay {
    if (trashTypes.isEmpty) return 'Unknown';
    if (isAllTypes) return 'All Types (${trashTypes.length})';
    if (trashTypes.length == 1) return trashTypes.first;
    if (trashTypes.length == 2) return trashTypes.join(', ');
    return '${trashTypes.take(2).join(', ')} +${trashTypes.length - 2} more';
  }

  /// Get short display (for compact views)
  String get trashTypesShort {
    if (trashTypes.isEmpty) return 'Unknown';
    if (isAllTypes) return 'All Types';
    if (trashTypes.length == 1) return trashTypes.first;
    return '${trashTypes.length} Types';
  }

  /// Backward compatibility getter - returns JSON string
  /// Use this if any code still expects a String
  String get trashType => _encodeTrashTypes(trashTypes);

  // ============================================================
  // ✅ MULTI-SELECT: Parsing Helpers (Static)
  // ============================================================

  /// Parse trash_type from database (can be JSON array or single string)
  static List<String> parseTrashTypes(dynamic value) {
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

  /// Encode trash types list to JSON string for storage
  static String _encodeTrashTypes(List<String> types) {
    if (types.isEmpty) return '[]';
    return jsonEncode(types);
  }

  // ============================================================
  // Factory Constructors
  // ============================================================

  // Convert DB row (Map) to Dart object
  factory CollectionLogModel.fromMap(Map<String, dynamic> map) {
    return CollectionLogModel(
      id: map['id'],
      qrData: map['qr_data'] ?? map['qrData'] ?? '',
      status: map['status'] ?? '',
      timestamp: map['timestamp'] ?? '',
      synced: map['synced'] == 1 || map['synced'] == true,
      collectorId: map['collector_id'] ?? map['collectorId'] ?? '',
      residentId: map['resident_id'] ?? map['residentId'],
      // ✅ MULTI-SELECT: Parse trash_type as List
      trashTypes: parseTrashTypes(map['trash_type'] ?? map['trashType']),
      location: map['location'] ?? '',
      latitude: map['latitude'] != null ? (map['latitude'] as num).toDouble() : null,
      longitude: map['longitude'] != null ? (map['longitude'] as num).toDouble() : null,
      notes: map['notes'],
    );
  }

  /// Create from Supabase response
  factory CollectionLogModel.fromSupabase(Map<String, dynamic> map) {
    return CollectionLogModel.fromMap(map);
  }

  // ============================================================
  // Conversion Methods
  // ============================================================

  // Convert Dart object to Map for SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'qr_data': qrData,
      'status': status,
      'timestamp': timestamp,
      'synced': synced ? 1 : 0,
      'collector_id': collectorId,
      'resident_id': residentId,
      // ✅ MULTI-SELECT: Store as JSON string
      'trash_type': _encodeTrashTypes(trashTypes),
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'notes': notes,
    };
  }

  // Convert to Supabase-friendly Map
  Map<String, dynamic> toSupabaseMap() {
    return {
      'qr_data': qrData,
      'status': status,
      'timestamp': timestamp,
      'synced': synced,
      'collector_id': collectorId,
      'resident_id': residentId,
      // ✅ MULTI-SELECT: Store as JSON string for Supabase
      'trash_type': _encodeTrashTypes(trashTypes),
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'notes': notes,
    };
  }

  // ============================================================
  // Copy With
  // ============================================================

  // Copy updated instance
  CollectionLogModel copyWith({
    int? id,
    String? qrData,
    String? status,
    String? timestamp,
    bool? synced,
    String? collectorId,
    String? residentId,
    List<String>? trashTypes, // ✅ Changed to List<String>
    String? location,
    double? latitude,
    double? longitude,
    String? notes,
  }) {
    return CollectionLogModel(
      id: id ?? this.id,
      qrData: qrData ?? this.qrData,
      status: status ?? this.status,
      timestamp: timestamp ?? this.timestamp,
      synced: synced ?? this.synced,
      collectorId: collectorId ?? this.collectorId,
      residentId: residentId ?? this.residentId,
      trashTypes: trashTypes ?? this.trashTypes,
      location: location ?? this.location,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      notes: notes ?? this.notes,
    );
  }

  // ============================================================
  // Utility Methods
  // ============================================================

  /// Check if a specific type is included
  bool hasTrashType(String type) {
    return trashTypes.any(
      (t) => t.toLowerCase() == type.toLowerCase()
    );
  }

  /// Check if contains biodegradable
  bool get hasBiodegradable => hasTrashType('Biodegradable');
  
  /// Check if contains non-biodegradable
  bool get hasNonBiodegradable => hasTrashType('Non-Biodegradable');
  
  /// Check if contains recyclable
  bool get hasRecyclable => hasTrashType('Recyclable');
  
  /// Check if contains hazardous
  bool get hasHazardous => hasTrashType('Hazardous');

  @override
  String toString() {
    return 'CollectionLogModel('
        'id: $id, '
        'qrData: $qrData, '
        'status: $status, '
        'timestamp: $timestamp, '
        'synced: $synced, '
        'collectorId: $collectorId, '
        'residentId: $residentId, '
        'trashTypes: $trashTypes, '  // ✅ Updated
        'trashTypesDisplay: $trashTypesDisplay, '  // ✅ Added
        'location: $location, '
        'latitude: $latitude, '
        'longitude: $longitude, '
        'notes: $notes)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CollectionLogModel &&
        other.id == id &&
        other.qrData == qrData &&
        other.collectorId == collectorId &&
        other.timestamp == timestamp;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        qrData.hashCode ^
        collectorId.hashCode ^
        timestamp.hashCode;
  }
}