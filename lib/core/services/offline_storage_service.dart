// lib/core/services/offline_storage_service.dart

import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

/// Service for storing pending scans offline using SQLite
/// ✅ MODIFIED: Added user-specific data isolation
class OfflineStorageService {
  static final OfflineStorageService _instance = OfflineStorageService._internal();
  factory OfflineStorageService() => _instance;
  OfflineStorageService._internal();

  Database? _database;
  bool _isInitialized = false;
  bool _initializationFailed = false;
  String? _initializationError;
  
  // ✅ NEW: Store current user ID for data isolation
  String? _currentUserId;
  
  // Table names
  static const String _pendingCollectionsTable = 'pending_collections';
  static const String _pendingViolationsTable = 'pending_violations';
  static const String _cachedResidentsTable = 'cached_residents';

  /// Check if offline storage is available
  bool get isAvailable => _isInitialized && !_initializationFailed;
  
  /// Get initialization error message
  String? get initializationError => _initializationError;
  
  // ✅ NEW: Get current user ID
  String? get currentUserId => _currentUserId;

  // ✅ NEW: Set current user ID - MUST be called after login
  void setCurrentUser(String? userId) {
    if (_currentUserId != userId) {
      debugPrint('👤 Offline storage: User changed from $_currentUserId to $userId');
    }
    _currentUserId = userId;
  }
  
  // ✅ NEW: Clear current user (call on logout)
  void clearCurrentUser() {
    debugPrint('👤 Offline storage: Clearing current user ($_currentUserId)');
    _currentUserId = null;
  }
  
  // ✅ NEW: Validate that a user is set before operations
  void _validateCurrentUser() {
    if (_currentUserId == null || _currentUserId!.isEmpty) {
      throw StateError(
        'No user is currently set. Call setCurrentUser() after login.'
      );
    }
  }

  /// Explicit initialization method - call this in main.dart
  Future<bool> initialize() async {
    if (_isInitialized) return !_initializationFailed;
    
    try {
      debugPrint('🔄 Initializing offline storage...');
      
      // Platform-specific initialization
      await _initializeDatabaseFactory();
      
      // Initialize the database
      _database = await _initDatabase();
      _isInitialized = true;
      _initializationFailed = false;
      
      debugPrint('✅ Offline storage initialized successfully');
      return true;
    } catch (e, stackTrace) {
      debugPrint('❌ Failed to initialize offline storage: $e');
      debugPrint('Stack trace: $stackTrace');
      
      _isInitialized = true;
      _initializationFailed = true;
      _initializationError = e.toString();
      
      return false;
    }
  }

  /// Initialize database factory based on platform
  Future<void> _initializeDatabaseFactory() async {
    if (kIsWeb) {
      throw UnsupportedError(
        'SQLite is not supported on web. Use a different storage solution.'
      );
    }
    
    if (Platform.isAndroid || Platform.isIOS) {
      debugPrint('📱 Using native sqflite for mobile');
    }
  }

  /// Get database instance
  Future<Database> get database async {
    if (_initializationFailed) {
      throw StateError(
        'Offline storage is not available: ${_initializationError ?? "Unknown error"}'
      );
    }
    
    if (!_isInitialized) {
      final success = await initialize();
      if (!success) {
        throw StateError(
          'Failed to initialize offline storage: ${_initializationError ?? "Unknown error"}'
        );
      }
    }
    
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// Initialize the database
  Future<Database> _initDatabase() async {
    try {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, 'trashpoint_offline.db');

      debugPrint('📂 Database path: $path');

      return await openDatabase(
        path,
        version: 3, // ✅ MODIFIED: Bumped version for new index
        onCreate: _createTables,
        onUpgrade: _onUpgrade,
      );
    } catch (e) {
      debugPrint('❌ Error initializing database: $e');
      rethrow;
    }
  }

  /// Create database tables
  Future<void> _createTables(Database db, int version) async {
    debugPrint('🔨 Creating offline database tables...');

    // Pending Collections Table
    await db.execute('''
      CREATE TABLE $_pendingCollectionsTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        local_id TEXT UNIQUE NOT NULL,
        collector_id TEXT NOT NULL,
        resident_id TEXT,
        qr_code TEXT NOT NULL,
        trash_type TEXT NOT NULL,
        location TEXT,
        latitude REAL,
        longitude REAL,
        status TEXT DEFAULT 'collected',
        notes TEXT,
        timestamp TEXT NOT NULL,
        created_at TEXT NOT NULL,
        sync_attempts INTEGER DEFAULT 0,
        last_sync_attempt TEXT,
        sync_error TEXT
      )
    ''');

    // Pending Violations Table
    await db.execute('''
      CREATE TABLE $_pendingViolationsTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        local_id TEXT UNIQUE NOT NULL,
        collector_id TEXT NOT NULL,
        resident_id TEXT,
        bin_id TEXT,
        trash_type TEXT NOT NULL,
        location TEXT,
        latitude REAL,
        longitude REAL,
        description TEXT NOT NULL,
        status TEXT DEFAULT 'reported',
        timestamp TEXT NOT NULL,
        created_at TEXT NOT NULL,
        sync_attempts INTEGER DEFAULT 0,
        last_sync_attempt TEXT,
        sync_error TEXT
      )
    ''');

    // Cached Residents Table (for offline lookup)
    await db.execute('''
      CREATE TABLE $_cachedResidentsTable (
        id TEXT PRIMARY KEY,
        name TEXT,
        email TEXT,
        phone TEXT,
        address TEXT,
        qr_code TEXT UNIQUE,
        cached_at TEXT NOT NULL
      )
    ''');

    // Create indexes for faster lookups
    await db.execute('''
      CREATE INDEX idx_pending_collections_local_id 
      ON $_pendingCollectionsTable (local_id)
    ''');
    
    // ✅ NEW: Index for collector_id for faster user-specific queries
    await db.execute('''
      CREATE INDEX idx_pending_collections_collector_id 
      ON $_pendingCollectionsTable (collector_id)
    ''');
    
    await db.execute('''
      CREATE INDEX idx_pending_violations_local_id 
      ON $_pendingViolationsTable (local_id)
    ''');
    
    // ✅ NEW: Index for collector_id for faster user-specific queries
    await db.execute('''
      CREATE INDEX idx_pending_violations_collector_id 
      ON $_pendingViolationsTable (collector_id)
    ''');
    
    await db.execute('''
      CREATE INDEX idx_cached_residents_qr_code 
      ON $_cachedResidentsTable (qr_code)
    ''');

    debugPrint('✅ Offline database tables created successfully');
  }

  /// Handle database upgrades
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    debugPrint('📦 Upgrading database from v$oldVersion to v$newVersion');
    
    if (oldVersion < 3) {
      // ✅ NEW: Add collector_id indexes for existing databases
      try {
        await db.execute('''
          CREATE INDEX IF NOT EXISTS idx_pending_collections_collector_id 
          ON $_pendingCollectionsTable (collector_id)
        ''');
        await db.execute('''
          CREATE INDEX IF NOT EXISTS idx_pending_violations_collector_id 
          ON $_pendingViolationsTable (collector_id)
        ''');
        debugPrint('✅ Added collector_id indexes');
      } catch (e) {
        debugPrint('⚠️ Index might already exist: $e');
      }
    }
  }

  // ============================================================
  // PENDING COLLECTIONS OPERATIONS
  // ============================================================

  /// Save a pending collection log
  /// ✅ MODIFIED: Validates current user matches collector_id
  Future<int> savePendingCollection({
    required String localId,
    required String collectorId,
    String? residentId,
    required String qrCode,
    required String trashType,
    String? location,
    double? latitude,
    double? longitude,
    String? notes,
    required String timestamp,
  }) async {
    if (!isAvailable && !await initialize()) {
      debugPrint('⚠️ Offline storage not available, cannot save collection');
      throw StateError('Offline storage is not available');
    }
    
    // ✅ NEW: Validate current user
    _validateCurrentUser();
    
    // ✅ NEW: Ensure collector_id matches current user
    if (collectorId != _currentUserId) {
      debugPrint('⚠️ Warning: collector_id ($collectorId) does not match current user ($_currentUserId)');
      debugPrint('   Using current user ID instead to prevent data leakage');
      collectorId = _currentUserId!;
    }
    
    final db = await database;
    
    try {
      final double? validLatitude = _validateCoordinate(latitude);
      final double? validLongitude = _validateCoordinate(longitude);
      
      if (validLatitude == null || validLongitude == null) {
        debugPrint('⚠️ Warning: Saving collection without valid GPS coordinates');
        debugPrint('   Original lat: $latitude, lng: $longitude');
        debugPrint('   This record may not appear on the map until coordinates are added');
      } else {
        debugPrint('📍 Saving with coordinates: $validLatitude, $validLongitude');
      }
      
      final result = await db.insert(
        _pendingCollectionsTable,
        {
          'local_id': localId,
          'collector_id': collectorId,
          'resident_id': residentId,
          'qr_code': qrCode,
          'trash_type': trashType,
          'location': location ?? 'Unknown Location',
          'latitude': validLatitude,
          'longitude': validLongitude,
          'notes': notes,
          'timestamp': timestamp,
          'created_at': DateTime.now().toIso8601String(),
          'sync_attempts': 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      
      debugPrint('✅ Pending collection saved locally (ID: $localId, User: $collectorId)');
      return result;
    } catch (e) {
      debugPrint('❌ Error saving pending collection: $e');
      rethrow;
    }
  }

  double? _validateCoordinate(double? value) {
    if (value == null) return null;
    if (value == 0.0) return null;
    if (value.isNaN) return null;
    if (value.isInfinite) return null;
    return value;
  }

  /// Get all pending collections for the CURRENT USER ONLY
  /// ✅ MODIFIED: Now filters by collector_id
  Future<List<Map<String, dynamic>>> getPendingCollections() async {
    if (!isAvailable) {
      if (!await initialize()) {
        debugPrint('⚠️ Offline storage not available, returning empty list');
        return [];
      }
    }
    
    // ✅ NEW: Validate current user
    _validateCurrentUser();
    
    try {
      final db = await database;
      
      // ✅ MODIFIED: Filter by current user's collector_id
      final results = await db.query(
        _pendingCollectionsTable,
        where: 'collector_id = ?',
        whereArgs: [_currentUserId],
        orderBy: 'created_at ASC',
      );
      
      debugPrint('📋 Found ${results.length} pending collections for user $_currentUserId');
      
      for (final result in results) {
        final hasCoords = result['latitude'] != null && result['longitude'] != null;
        debugPrint('   - ${result['local_id']}: coords=${hasCoords ? "yes" : "NO"}');
      }
      
      return results;
    } catch (e) {
      debugPrint('❌ Error getting pending collections: $e');
      return [];
    }
  }

  /// Get pending collections count for CURRENT USER ONLY
  /// ✅ MODIFIED: Now filters by collector_id
  Future<int> getPendingCollectionsCount() async {
    if (!isAvailable) {
      if (!await initialize()) {
        return 0;
      }
    }
    
    // ✅ NEW: Return 0 if no user is set
    if (_currentUserId == null || _currentUserId!.isEmpty) {
      debugPrint('⚠️ No current user set, returning 0 pending collections');
      return 0;
    }
    
    try {
      final db = await database;
      
      // ✅ MODIFIED: Filter by current user
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM $_pendingCollectionsTable WHERE collector_id = ?',
        [_currentUserId],
      );
      return Sqflite.firstIntValue(result) ?? 0;
    } catch (e) {
      debugPrint('❌ Error getting pending collections count: $e');
      return 0;
    }
  }

  /// Delete a synced collection by local ID
  /// ✅ MODIFIED: Now validates ownership
  Future<int> deletePendingCollection(String localId) async {
    if (!isAvailable) return 0;
    
    // ✅ NEW: Validate current user
    _validateCurrentUser();
    
    try {
      final db = await database;
      
      // ✅ MODIFIED: Only delete if it belongs to current user
      final result = await db.delete(
        _pendingCollectionsTable,
        where: 'local_id = ? AND collector_id = ?',
        whereArgs: [localId, _currentUserId],
      );
      
      if (result > 0) {
        debugPrint('🗑️ Deleted pending collection (ID: $localId)');
      } else {
        debugPrint('⚠️ Collection not found or does not belong to current user');
      }
      
      return result;
    } catch (e) {
      debugPrint('❌ Error deleting pending collection: $e');
      return 0;
    }
  }

  /// Update sync attempt info for a collection
  /// ✅ MODIFIED: Now validates ownership
  Future<void> updateCollectionSyncAttempt(
    String localId, {
    String? error,
  }) async {
    if (!isAvailable) return;
    
    // ✅ NEW: Validate current user
    if (_currentUserId == null || _currentUserId!.isEmpty) return;
    
    try {
      final db = await database;
      
      // ✅ MODIFIED: Only update if it belongs to current user
      await db.rawUpdate('''
        UPDATE $_pendingCollectionsTable 
        SET sync_attempts = sync_attempts + 1,
            last_sync_attempt = ?,
            sync_error = ?
        WHERE local_id = ? AND collector_id = ?
      ''', [DateTime.now().toIso8601String(), error, localId, _currentUserId]);
    } catch (e) {
      debugPrint('❌ Error updating sync attempt: $e');
    }
  }

  // ============================================================
  // PENDING VIOLATIONS OPERATIONS
  // ============================================================

  /// Save a pending violation report
  /// ✅ MODIFIED: Validates current user matches collector_id
  Future<int> savePendingViolation({
    required String localId,
    required String collectorId,
    String? residentId,
    String? binId,
    required String trashType,
    String? location,
    double? latitude,
    double? longitude,
    required String description,
    required String timestamp,
  }) async {
    if (!isAvailable && !await initialize()) {
      throw StateError('Offline storage is not available');
    }
    
    // ✅ NEW: Validate current user
    _validateCurrentUser();
    
    // ✅ NEW: Ensure collector_id matches current user
    if (collectorId != _currentUserId) {
      debugPrint('⚠️ Warning: collector_id ($collectorId) does not match current user ($_currentUserId)');
      debugPrint('   Using current user ID instead to prevent data leakage');
      collectorId = _currentUserId!;
    }
    
    final db = await database;
    
    try {
      final double? validLatitude = _validateCoordinate(latitude);
      final double? validLongitude = _validateCoordinate(longitude);
      
      if (validLatitude == null || validLongitude == null) {
        debugPrint('⚠️ Warning: Saving violation without valid GPS coordinates');
        debugPrint('   Original lat: $latitude, lng: $longitude');
      } else {
        debugPrint('📍 Saving violation with coordinates: $validLatitude, $validLongitude');
      }
      
      final result = await db.insert(
        _pendingViolationsTable,
        {
          'local_id': localId,
          'collector_id': collectorId,
          'resident_id': residentId,
          'bin_id': binId,
          'trash_type': trashType,
          'location': location ?? 'Unknown Location',
          'latitude': validLatitude,
          'longitude': validLongitude,
          'description': description,
          'timestamp': timestamp,
          'created_at': DateTime.now().toIso8601String(),
          'sync_attempts': 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      
      debugPrint('✅ Pending violation saved locally (ID: $localId, User: $collectorId)');
      return result;
    } catch (e) {
      debugPrint('❌ Error saving pending violation: $e');
      rethrow;
    }
  }

  /// Get all pending violations for CURRENT USER ONLY
  /// ✅ MODIFIED: Now filters by collector_id
  Future<List<Map<String, dynamic>>> getPendingViolations() async {
    if (!isAvailable) {
      if (!await initialize()) {
        return [];
      }
    }
    
    // ✅ NEW: Validate current user
    _validateCurrentUser();
    
    try {
      final db = await database;
      
      // ✅ MODIFIED: Filter by current user's collector_id
      final results = await db.query(
        _pendingViolationsTable,
        where: 'collector_id = ?',
        whereArgs: [_currentUserId],
        orderBy: 'created_at ASC',
      );
      
      debugPrint('📋 Found ${results.length} pending violations for user $_currentUserId');
      
      for (final result in results) {
        final hasCoords = result['latitude'] != null && result['longitude'] != null;
        debugPrint('   - ${result['local_id']}: coords=${hasCoords ? "yes" : "NO"}');
      }
      
      return results;
    } catch (e) {
      debugPrint('❌ Error getting pending violations: $e');
      return [];
    }
  }

  /// Get pending violations count for CURRENT USER ONLY
  /// ✅ MODIFIED: Now filters by collector_id
  Future<int> getPendingViolationsCount() async {
    if (!isAvailable) {
      if (!await initialize()) {
        return 0;
      }
    }
    
    // ✅ NEW: Return 0 if no user is set
    if (_currentUserId == null || _currentUserId!.isEmpty) {
      debugPrint('⚠️ No current user set, returning 0 pending violations');
      return 0;
    }
    
    try {
      final db = await database;
      
      // ✅ MODIFIED: Filter by current user
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM $_pendingViolationsTable WHERE collector_id = ?',
        [_currentUserId],
      );
      return Sqflite.firstIntValue(result) ?? 0;
    } catch (e) {
      debugPrint('❌ Error getting pending violations count: $e');
      return 0;
    }
  }

  /// Delete a synced violation by local ID
  /// ✅ MODIFIED: Now validates ownership
  Future<int> deletePendingViolation(String localId) async {
    if (!isAvailable) return 0;
    
    // ✅ NEW: Validate current user
    _validateCurrentUser();
    
    try {
      final db = await database;
      
      // ✅ MODIFIED: Only delete if it belongs to current user
      final result = await db.delete(
        _pendingViolationsTable,
        where: 'local_id = ? AND collector_id = ?',
        whereArgs: [localId, _currentUserId],
      );
      
      if (result > 0) {
        debugPrint('🗑️ Deleted pending violation (ID: $localId)');
      } else {
        debugPrint('⚠️ Violation not found or does not belong to current user');
      }
      
      return result;
    } catch (e) {
      debugPrint('❌ Error deleting pending violation: $e');
      return 0;
    }
  }

  /// Update sync attempt info for a violation
  /// ✅ MODIFIED: Now validates ownership
  Future<void> updateViolationSyncAttempt(
    String localId, {
    String? error,
  }) async {
    if (!isAvailable) return;
    
    // ✅ NEW: Validate current user
    if (_currentUserId == null || _currentUserId!.isEmpty) return;
    
    try {
      final db = await database;
      
      // ✅ MODIFIED: Only update if it belongs to current user
      await db.rawUpdate('''
        UPDATE $_pendingViolationsTable 
        SET sync_attempts = sync_attempts + 1,
            last_sync_attempt = ?,
            sync_error = ?
        WHERE local_id = ? AND collector_id = ?
      ''', [DateTime.now().toIso8601String(), error, localId, _currentUserId]);
    } catch (e) {
      debugPrint('❌ Error updating sync attempt: $e');
    }
  }

  // ============================================================
  // CACHED RESIDENTS OPERATIONS (for offline lookup)
  // ============================================================

  /// Cache a resident for offline lookup
  Future<void> cacheResident(Map<String, dynamic> resident) async {
    if (!isAvailable) return;
    
    try {
      final db = await database;
      await db.insert(
        _cachedResidentsTable,
        {
          'id': resident['id'],
          'name': resident['name'],
          'email': resident['email'],
          'phone': resident['phone'],
          'address': resident['address'],
          'qr_code': resident['qr_code'],
          'cached_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      
      debugPrint('📦 Cached resident: ${resident['name']}');
    } catch (e) {
      debugPrint('❌ Error caching resident: $e');
    }
  }

  /// Get cached resident by QR code
  Future<Map<String, dynamic>?> getCachedResidentByQRCode(String qrCode) async {
    if (!isAvailable) return null;
    
    try {
      final db = await database;
      final results = await db.query(
        _cachedResidentsTable,
        where: 'qr_code = ?',
        whereArgs: [qrCode],
        limit: 1,
      );
      
      if (results.isNotEmpty) {
        debugPrint('✅ Found cached resident for QR: $qrCode');
        return results.first;
      }
      
      debugPrint('⚠️ No cached resident found for QR: $qrCode');
      return null;
    } catch (e) {
      debugPrint('❌ Error getting cached resident: $e');
      return null;
    }
  }

  /// Clear old cached residents (older than 7 days)
  Future<void> clearOldCache() async {
    if (!isAvailable) return;
    
    try {
      final db = await database;
      final cutoffDate = DateTime.now()
          .subtract(const Duration(days: 7))
          .toIso8601String();
      
      final deleted = await db.delete(
        _cachedResidentsTable,
        where: 'cached_at < ?',
        whereArgs: [cutoffDate],
      );
      
      if (deleted > 0) {
        debugPrint('🧹 Cleared $deleted old cached residents');
      }
    } catch (e) {
      debugPrint('❌ Error clearing old cache: $e');
    }
  }

  // ============================================================
  // UTILITY METHODS
  // ============================================================

  /// Get total pending items count for CURRENT USER
  Future<int> getTotalPendingCount() async {
    final collections = await getPendingCollectionsCount();
    final violations = await getPendingViolationsCount();
    return collections + violations;
  }

  /// Check if there are any pending items for CURRENT USER
  Future<bool> hasPendingItems() async {
    final count = await getTotalPendingCount();
    return count > 0;
  }

  /// Clear all pending data for CURRENT USER ONLY
  /// ✅ MODIFIED: Now only clears current user's data
  Future<void> clearAllPendingData() async {
    if (!isAvailable) return;
    
    // ✅ NEW: Validate current user
    _validateCurrentUser();
    
    try {
      final db = await database;
      
      // ✅ MODIFIED: Only delete current user's data
      final collectionsDeleted = await db.delete(
        _pendingCollectionsTable,
        where: 'collector_id = ?',
        whereArgs: [_currentUserId],
      );
      
      final violationsDeleted = await db.delete(
        _pendingViolationsTable,
        where: 'collector_id = ?',
        whereArgs: [_currentUserId],
      );
      
      debugPrint('🗑️ Cleared pending data for user $_currentUserId:');
      debugPrint('   - Collections: $collectionsDeleted');
      debugPrint('   - Violations: $violationsDeleted');
    } catch (e) {
      debugPrint('❌ Error clearing pending data: $e');
    }
  }
  
  // ✅ NEW: Clear ALL data (admin/debug use only)
  Future<void> clearAllPendingDataForAllUsers() async {
    if (!isAvailable) return;
    
    try {
      final db = await database;
      await db.delete(_pendingCollectionsTable);
      await db.delete(_pendingViolationsTable);
      debugPrint('🗑️ Cleared ALL pending data for ALL users');
    } catch (e) {
      debugPrint('❌ Error clearing all pending data: $e');
    }
  }
  
  // ✅ NEW: Handle user logout - clear user reference but keep data
  Future<void> onUserLogout() async {
    debugPrint('👋 User logging out: $_currentUserId');
    
    // Option 1: Just clear the current user reference (data persists)
    // This allows data to sync when user logs back in
    clearCurrentUser();
    
    // Option 2: If you want to clear unsynced data on logout (uncomment below)
    // await clearAllPendingData();
    // clearCurrentUser();
  }

  /// Get pending items with coordinate status for CURRENT USER
  Future<Map<String, dynamic>> getPendingItemsStatus() async {
    final collections = await getPendingCollections();
    final violations = await getPendingViolations();
    
    int collectionsWithCoords = 0;
    int collectionsWithoutCoords = 0;
    int violationsWithCoords = 0;
    int violationsWithoutCoords = 0;
    
    for (final c in collections) {
      if (c['latitude'] != null && c['longitude'] != null) {
        collectionsWithCoords++;
      } else {
        collectionsWithoutCoords++;
      }
    }
    
    for (final v in violations) {
      if (v['latitude'] != null && v['longitude'] != null) {
        violationsWithCoords++;
      } else {
        violationsWithoutCoords++;
      }
    }
    
    return {
      'userId': _currentUserId,
      'collections': {
        'total': collections.length,
        'withCoords': collectionsWithCoords,
        'withoutCoords': collectionsWithoutCoords,
      },
      'violations': {
        'total': violations.length,
        'withCoords': violationsWithCoords,
        'withoutCoords': violationsWithoutCoords,
      },
    };
  }

  // ✅ NEW: Debug method to check data isolation
  Future<void> debugPrintAllData() async {
    if (!isAvailable) return;
    
    try {
      final db = await database;
      
      debugPrint('═══════════════════════════════════════════');
      debugPrint('📊 DEBUG: All offline data (all users)');
      debugPrint('═══════════════════════════════════════════');
      debugPrint('Current user: $_currentUserId');
      debugPrint('');
      
      final allCollections = await db.query(_pendingCollectionsTable);
      debugPrint('📦 All Collections (${allCollections.length}):');
      for (final c in allCollections) {
        debugPrint('   - ${c['local_id']} | User: ${c['collector_id']} | QR: ${c['qr_code']}');
      }
      
      debugPrint('');
      
      final allViolations = await db.query(_pendingViolationsTable);
      debugPrint('⚠️ All Violations (${allViolations.length}):');
      for (final v in allViolations) {
        debugPrint('   - ${v['local_id']} | User: ${v['collector_id']}');
      }
      
      debugPrint('═══════════════════════════════════════════');
    } catch (e) {
      debugPrint('❌ Error in debugPrintAllData: $e');
    }
  }

  /// Close database connection
  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
      _isInitialized = false;
      debugPrint('🔴 Database connection closed');
    }
  }
  
  /// Reset service (for testing or re-initialization)
  Future<void> reset() async {
    await close();
    _initializationFailed = false;
    _initializationError = null;
    _currentUserId = null;
  }
}