// lib/models/pending_scan_model.dart

import 'package:uuid/uuid.dart';

/// Generates unique local IDs for offline records
class LocalIdGenerator {
  static const Uuid _uuid = Uuid();
  
  /// Generate a unique local ID with prefix
  static String generate({String prefix = 'local'}) {
    return '${prefix}_${_uuid.v4()}';
  }
  
  /// Generate ID for collection
  static String forCollection() => generate(prefix: 'col');
  
  /// Generate ID for violation
  static String forViolation() => generate(prefix: 'vio');
}

/// Enum for pending item type
enum PendingType {
  collection,
  violation,
}

/// Enum for sync state
enum PendingSyncState {
  pending,
  syncing,
  synced,
  failed,
}

// ============================================================
// PENDING COLLECTION MODEL
// ============================================================

/// Model for pending collection logs stored offline
class PendingCollection {
  final int? id; // Local SQLite ID
  final String localId; // Unique identifier for sync
  final String collectorId;
  final String? residentId;
  final String qrCode;
  final String trashType;
  final String location;
  final double latitude;
  final double longitude;
  final String status;
  final String? notes;
  final DateTime timestamp;
  final DateTime createdAt;
  final int syncAttempts;
  final DateTime? lastSyncAttempt;
  final String? syncError;

  PendingCollection({
    this.id,
    String? localId,
    required this.collectorId,
    this.residentId,
    required this.qrCode,
    required this.trashType,
    this.location = 'Unknown Location',
    this.latitude = 0.0,
    this.longitude = 0.0,
    this.status = 'collected',
    this.notes,
    DateTime? timestamp,
    DateTime? createdAt,
    this.syncAttempts = 0,
    this.lastSyncAttempt,
    this.syncError,
  })  : localId = localId ?? LocalIdGenerator.forCollection(),
        timestamp = timestamp ?? DateTime.now(),
        createdAt = createdAt ?? DateTime.now();

  /// Create from SQLite Map
  factory PendingCollection.fromMap(Map<String, dynamic> map) {
    return PendingCollection(
      id: map['id'] as int?,
      localId: map['local_id'] as String,
      collectorId: map['collector_id'] as String,
      residentId: map['resident_id'] as String?,
      qrCode: map['qr_code'] as String,
      trashType: map['trash_type'] as String,
      location: map['location'] as String? ?? 'Unknown Location',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      status: map['status'] as String? ?? 'collected',
      notes: map['notes'] as String?,
      timestamp: DateTime.parse(map['timestamp'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      syncAttempts: map['sync_attempts'] as int? ?? 0,
      lastSyncAttempt: map['last_sync_attempt'] != null
          ? DateTime.parse(map['last_sync_attempt'] as String)
          : null,
      syncError: map['sync_error'] as String?,
    );
  }

  /// Convert to SQLite Map (for local storage)
  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'local_id': localId,
      'collector_id': collectorId,
      'resident_id': residentId,
      'qr_code': qrCode,
      'trash_type': trashType,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'status': status,
      'notes': notes,
      'timestamp': timestamp.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'sync_attempts': syncAttempts,
      'last_sync_attempt': lastSyncAttempt?.toIso8601String(),
      'sync_error': syncError,
    };
  }

  /// Convert to Supabase Map (for remote storage)
  Map<String, dynamic> toSupabaseMap() {
    return {
      'collector_id': collectorId,
      'resident_id': residentId,
      'qr_code': qrCode,
      'trash_type': trashType,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'status': status,
      'notes': notes,
      'timestamp': timestamp.toIso8601String(),
      'synced': true,
    };
  }

  /// Create a copy with updated fields
  PendingCollection copyWith({
    int? id,
    String? localId,
    String? collectorId,
    String? residentId,
    String? qrCode,
    String? trashType,
    String? location,
    double? latitude,
    double? longitude,
    String? status,
    String? notes,
    DateTime? timestamp,
    DateTime? createdAt,
    int? syncAttempts,
    DateTime? lastSyncAttempt,
    String? syncError,
  }) {
    return PendingCollection(
      id: id ?? this.id,
      localId: localId ?? this.localId,
      collectorId: collectorId ?? this.collectorId,
      residentId: residentId ?? this.residentId,
      qrCode: qrCode ?? this.qrCode,
      trashType: trashType ?? this.trashType,
      location: location ?? this.location,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      timestamp: timestamp ?? this.timestamp,
      createdAt: createdAt ?? this.createdAt,
      syncAttempts: syncAttempts ?? this.syncAttempts,
      lastSyncAttempt: lastSyncAttempt ?? this.lastSyncAttempt,
      syncError: syncError ?? this.syncError,
    );
  }

  /// Check if max sync attempts reached
  bool get hasExceededMaxAttempts => syncAttempts >= 5;

  /// Get sync state
  PendingSyncState get syncState {
    if (syncError != null && hasExceededMaxAttempts) {
      return PendingSyncState.failed;
    }
    return PendingSyncState.pending;
  }

  /// Get formatted timestamp
  String get formattedTimestamp {
    return '${timestamp.day}/${timestamp.month}/${timestamp.year} '
        '${timestamp.hour.toString().padLeft(2, '0')}:'
        '${timestamp.minute.toString().padLeft(2, '0')}';
  }

  @override
  String toString() {
    return 'PendingCollection(localId: $localId, qrCode: $qrCode, '
        'trashType: $trashType, syncAttempts: $syncAttempts)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PendingCollection && other.localId == localId;
  }

  @override
  int get hashCode => localId.hashCode;
}

// ============================================================
// PENDING VIOLATION MODEL
// ============================================================

/// Model for pending violation reports stored offline
class PendingViolation {
  final int? id; // Local SQLite ID
  final String localId; // Unique identifier for sync
  final String collectorId;
  final String? residentId;
  final String? binId;
  final String trashType;
  final String location;
  final double latitude;
  final double longitude;
  final String description;
  final String status;
  final DateTime timestamp;
  final DateTime createdAt;
  final int syncAttempts;
  final DateTime? lastSyncAttempt;
  final String? syncError;

  PendingViolation({
    this.id,
    String? localId,
    required this.collectorId,
    this.residentId,
    this.binId,
    required this.trashType,
    this.location = 'Unknown Location',
    this.latitude = 0.0,
    this.longitude = 0.0,
    required this.description,
    this.status = 'reported',
    DateTime? timestamp,
    DateTime? createdAt,
    this.syncAttempts = 0,
    this.lastSyncAttempt,
    this.syncError,
  })  : localId = localId ?? LocalIdGenerator.forViolation(),
        timestamp = timestamp ?? DateTime.now(),
        createdAt = createdAt ?? DateTime.now();

  /// Create from SQLite Map
  factory PendingViolation.fromMap(Map<String, dynamic> map) {
    return PendingViolation(
      id: map['id'] as int?,
      localId: map['local_id'] as String,
      collectorId: map['collector_id'] as String,
      residentId: map['resident_id'] as String?,
      binId: map['bin_id'] as String?,
      trashType: map['trash_type'] as String,
      location: map['location'] as String? ?? 'Unknown Location',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      description: map['description'] as String,
      status: map['status'] as String? ?? 'reported',
      timestamp: DateTime.parse(map['timestamp'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      syncAttempts: map['sync_attempts'] as int? ?? 0,
      lastSyncAttempt: map['last_sync_attempt'] != null
          ? DateTime.parse(map['last_sync_attempt'] as String)
          : null,
      syncError: map['sync_error'] as String?,
    );
  }

  /// Convert to SQLite Map (for local storage)
  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'local_id': localId,
      'collector_id': collectorId,
      'resident_id': residentId,
      'bin_id': binId,
      'trash_type': trashType,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'description': description,
      'status': status,
      'timestamp': timestamp.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'sync_attempts': syncAttempts,
      'last_sync_attempt': lastSyncAttempt?.toIso8601String(),
      'sync_error': syncError,
    };
  }

  /// Convert to Supabase Map (for remote storage)
  Map<String, dynamic> toSupabaseMap() {
    return {
      'collector_id': collectorId,
      'resident_id': residentId,
      'bin_id': binId,
      'trash_type': trashType,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'description': description,
      'status': status,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  /// Create a copy with updated fields
  PendingViolation copyWith({
    int? id,
    String? localId,
    String? collectorId,
    String? residentId,
    String? binId,
    String? trashType,
    String? location,
    double? latitude,
    double? longitude,
    String? description,
    String? status,
    DateTime? timestamp,
    DateTime? createdAt,
    int? syncAttempts,
    DateTime? lastSyncAttempt,
    String? syncError,
  }) {
    return PendingViolation(
      id: id ?? this.id,
      localId: localId ?? this.localId,
      collectorId: collectorId ?? this.collectorId,
      residentId: residentId ?? this.residentId,
      binId: binId ?? this.binId,
      trashType: trashType ?? this.trashType,
      location: location ?? this.location,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      description: description ?? this.description,
      status: status ?? this.status,
      timestamp: timestamp ?? this.timestamp,
      createdAt: createdAt ?? this.createdAt,
      syncAttempts: syncAttempts ?? this.syncAttempts,
      lastSyncAttempt: lastSyncAttempt ?? this.lastSyncAttempt,
      syncError: syncError ?? this.syncError,
    );
  }

  /// Check if max sync attempts reached
  bool get hasExceededMaxAttempts => syncAttempts >= 5;

  /// Get sync state
  PendingSyncState get syncState {
    if (syncError != null && hasExceededMaxAttempts) {
      return PendingSyncState.failed;
    }
    return PendingSyncState.pending;
  }

  /// Get formatted timestamp
  String get formattedTimestamp {
    return '${timestamp.day}/${timestamp.month}/${timestamp.year} '
        '${timestamp.hour.toString().padLeft(2, '0')}:'
        '${timestamp.minute.toString().padLeft(2, '0')}';
  }

  /// Get short description (first 50 chars)
  String get shortDescription {
    if (description.length <= 50) return description;
    return '${description.substring(0, 50)}...';
  }

  @override
  String toString() {
    return 'PendingViolation(localId: $localId, trashType: $trashType, '
        'description: $shortDescription, syncAttempts: $syncAttempts)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PendingViolation && other.localId == localId;
  }

  @override
  int get hashCode => localId.hashCode;
}

// ============================================================
// CACHED RESIDENT MODEL
// ============================================================

/// Model for cached residents (for offline QR lookup)
class CachedResident {
  final String id;
  final String? name;
  final String? email;
  final String? phone;
  final String? address;
  final String qrCode;
  final DateTime cachedAt;

  CachedResident({
    required this.id,
    this.name,
    this.email,
    this.phone,
    this.address,
    required this.qrCode,
    DateTime? cachedAt,
  }) : cachedAt = cachedAt ?? DateTime.now();

  /// Create from SQLite/Supabase Map
  factory CachedResident.fromMap(Map<String, dynamic> map) {
    return CachedResident(
      id: map['id'] as String,
      name: map['name'] as String?,
      email: map['email'] as String?,
      phone: map['phone'] as String?,
      address: map['address'] as String?,
      qrCode: map['qr_code'] as String,
      cachedAt: map['cached_at'] != null
          ? DateTime.parse(map['cached_at'] as String)
          : DateTime.now(),
    );
  }

  /// Convert to Map for storage
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'address': address,
      'qr_code': qrCode,
      'cached_at': cachedAt.toIso8601String(),
    };
  }

  /// Convert to QR data format (compatible with existing code)
  Map<String, dynamic> toQrData() {
    return {
      'id': id,
      'resident_id': id,
      'name': name,
      'resident_name': name,
      'email': email,
      'phone': phone,
      'address': address,
      'qr_code': qrCode,
    };
  }

  /// Check if cache is stale (older than 7 days)
  bool get isStale {
    final difference = DateTime.now().difference(cachedAt);
    return difference.inDays > 7;
  }

  @override
  String toString() {
    return 'CachedResident(id: $id, name: $name, qrCode: $qrCode)';
  }
}

// ============================================================
// PENDING ITEMS SUMMARY
// ============================================================

/// Summary of all pending items
class PendingSummary {
  final int collectionsCount;
  final int violationsCount;
  final List<PendingCollection> collections;
  final List<PendingViolation> violations;

  PendingSummary({
    required this.collectionsCount,
    required this.violationsCount,
    this.collections = const [],
    this.violations = const [],
  });

  int get totalCount => collectionsCount + violationsCount;
  bool get hasPending => totalCount > 0;
  bool get isEmpty => totalCount == 0;

  @override
  String toString() {
    return 'PendingSummary(collections: $collectionsCount, '
        'violations: $violationsCount, total: $totalCount)';
  }
}