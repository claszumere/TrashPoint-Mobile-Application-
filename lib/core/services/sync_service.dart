// lib/core/services/sync_service.dart

// ============================================================
// COMPLETE FIXED VERSION - v3.0
// ✅ Added user validation and data isolation
// ============================================================

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'connectivity_service.dart';
import 'offline_storage_service.dart';
import 'supabase_service.dart';

/// Sync status for UI updates
enum SyncStatus {
  idle,
  checking,
  syncing,
  success,
  failed,
  offline,
  partialSuccess,
  noUser,  // ✅ NEW: No user logged in
}

/// Model for sync result
class SyncResult {
  final int collectionsSync;
  final int collectionsFailed;
  final int violationsSynced;
  final int violationsFailed;
  final String? error;
  final List<String> errors;
  final bool wasOffline;
  final bool noUserSet;

  SyncResult({
    this.collectionsSync = 0,
    this.collectionsFailed = 0,
    this.violationsSynced = 0,
    this.violationsFailed = 0,
    this.error,
    this.errors = const [],
    this.wasOffline = false,
    this.noUserSet = false,
  });

  // ✅ Computed getters
  int get totalSynced => collectionsSync + violationsSynced;
  int get totalFailed => collectionsFailed + violationsFailed;
  
  // ✅ FIXED: Now returns actual synced count instead of null
  int get syncedCount => totalSynced;
  
  // Status checks
  bool get hasFailures => totalFailed > 0;
  bool get isSuccess => error == null && totalFailed == 0 && !wasOffline && !noUserSet;
  bool get isPartialSuccess => totalSynced > 0 && totalFailed > 0;
  bool get nothingToSync => totalSynced == 0 && totalFailed == 0 && error == null && !wasOffline && !noUserSet;

  // ✅ Human-readable message
  String get message {
    if (noUserSet) return 'Please log in to sync data';
    if (wasOffline) return 'No internet connection';
    if (nothingToSync) return 'Nothing to sync';
    if (isSuccess) return 'Successfully synced $totalSynced items';
    if (isPartialSuccess) return 'Synced $totalSynced items, $totalFailed failed';
    if (hasFailures) return 'Sync failed: $totalFailed items could not be synced';
    return error ?? 'Sync completed';
  }

  // ✅ Detailed message with breakdown
  String get detailedMessage {
    if (noUserSet) return 'Please log in to sync data';
    if (wasOffline) return 'No internet connection';
    if (nothingToSync) return 'All data is already synced';
    
    final parts = <String>[];
    
    if (collectionsSync > 0) {
      parts.add('$collectionsSync collection${collectionsSync > 1 ? 's' : ''}');
    }
    if (violationsSynced > 0) {
      parts.add('$violationsSynced report${violationsSynced > 1 ? 's' : ''}');
    }
    
    if (parts.isEmpty && hasFailures) {
      return 'Failed to sync $totalFailed item${totalFailed > 1 ? 's' : ''}';
    }
    
    if (parts.isEmpty) {
      return 'Sync completed';
    }
    
    String result = 'Synced ${parts.join(' and ')}';
    
    if (hasFailures) {
      result += ' ($totalFailed failed)';
    }
    
    return result;
  }

  @override
  String toString() {
    return 'SyncResult(synced: $totalSynced, failed: $totalFailed, offline: $wasOffline, noUser: $noUserSet)';
  }
}

/// Service to handle syncing offline data to Supabase
/// ✅ MODIFIED: Added user validation and data isolation
class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final ConnectivityService _connectivity = ConnectivityService();
  final OfflineStorageService _storage = OfflineStorageService();

  // Stream controllers for status updates
  final StreamController<SyncStatus> _syncStatusController =
      StreamController<SyncStatus>.broadcast();
  final StreamController<int> _pendingCountController =
      StreamController<int>.broadcast();

  Stream<SyncStatus> get syncStatusStream => _syncStatusController.stream;
  Stream<int> get pendingCountStream => _pendingCountController.stream;

  SyncStatus _currentStatus = SyncStatus.idle;
  SyncStatus get currentStatus => _currentStatus;

  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;
  
  bool _isInitialized = false;

  StreamSubscription<bool>? _connectivitySubscription;
  
  // ✅ NEW: Track current user for sync operations
  String? _currentUserId;

  // ============================================================
  // ✅ NEW: USER MANAGEMENT
  // ============================================================

  /// Set the current user for sync operations
  /// This should be called from AuthProvider after login
  void setCurrentUser(String? userId) {
    if (_currentUserId != userId) {
      debugPrint('👤 SyncService: User changed from $_currentUserId to $userId');
    }
    _currentUserId = userId;
    
    // Also update offline storage (in case it wasn't set)
    if (userId != null && userId.isNotEmpty) {
      _storage.setCurrentUser(userId);
    }
    
    // Update pending count for new user
    _updatePendingCount();
  }

  /// Clear current user (call on logout)
  void clearCurrentUser() {
    debugPrint('👤 SyncService: Clearing current user ($_currentUserId)');
    _currentUserId = null;
    _updateStatus(SyncStatus.idle);
    
    // Update pending count (will be 0 since no user)
    if (!_pendingCountController.isClosed) {
      _pendingCountController.add(0);
    }
  }

  /// Get current user ID
  String? get currentUserId => _currentUserId;

  /// Check if a user is set for sync operations
  bool get hasUser => _currentUserId != null && _currentUserId!.isNotEmpty;

  /// ✅ NEW: Validate that user is set and matches offline storage
  bool _validateUser() {
    // Check sync service has user
    if (_currentUserId == null || _currentUserId!.isEmpty) {
      debugPrint('❌ SyncService: No user set');
      return false;
    }
    
    // Check offline storage has user
    if (_storage.currentUserId == null || _storage.currentUserId!.isEmpty) {
      debugPrint('⚠️ SyncService: Offline storage has no user, setting now...');
      _storage.setCurrentUser(_currentUserId!);
    }
    
    // Verify they match
    if (_storage.currentUserId != _currentUserId) {
      debugPrint('⚠️ SyncService: User mismatch! Sync: $_currentUserId, Storage: ${_storage.currentUserId}');
      debugPrint('   Updating storage to match sync service...');
      _storage.setCurrentUser(_currentUserId!);
    }
    
    return true;
  }

  // ============================================================
  // INITIALIZATION
  // ============================================================

  /// Initialize the sync service
  Future<void> initialize() async {
    if (_isInitialized) return;

    debugPrint('🔄 Initializing SyncService...');

    try {
      // Initialize storage first
      await _storage.initialize();
      
      // Initialize connectivity service
      await _connectivity.initialize();

      // Listen for connectivity changes
      _connectivitySubscription = _connectivity.connectionStream.listen(
        (isConnected) {
          debugPrint('🌐 SyncService received connectivity update: $isConnected');
          
          if (isConnected) {
            // ✅ MODIFIED: Only update status if user is set
            if (hasUser) {
              _updateStatus(SyncStatus.idle);
              _updatePendingCount();
            }
          } else {
            _updateStatus(SyncStatus.offline);
          }
        },
      );

      // Update initial pending count (only if user is set)
      if (hasUser) {
        await _updatePendingCount();
      }

      // Set initial status
      final isConnected = await _connectivity.checkConnection();
      if (!hasUser) {
        _updateStatus(SyncStatus.noUser);
      } else if (isConnected) {
        _updateStatus(SyncStatus.idle);
      } else {
        _updateStatus(SyncStatus.offline);
      }

      _isInitialized = true;
      debugPrint('✅ SyncService initialized');
    } catch (e) {
      debugPrint('⚠️ SyncService initialization warning: $e');
      _isInitialized = true;
    }
  }

  /// Update sync status
  void _updateStatus(SyncStatus status) {
    if (_currentStatus == status) return;
    
    _currentStatus = status;
    debugPrint('📊 Sync status: $status');
    
    if (!_syncStatusController.isClosed) {
      _syncStatusController.add(status);
    }
  }

  /// Update pending items count
  /// ✅ MODIFIED: Only counts if user is set
  Future<void> _updatePendingCount() async {
    try {
      // ✅ NEW: Return 0 if no user is set
      if (!hasUser) {
        debugPrint('📝 No user set, pending count: 0');
        if (!_pendingCountController.isClosed) {
          _pendingCountController.add(0);
        }
        return;
      }
      
      final count = await _storage.getTotalPendingCount();
      debugPrint('📝 Pending count for user $_currentUserId: $count');
      
      if (!_pendingCountController.isClosed) {
        _pendingCountController.add(count);
      }
    } catch (e) {
      debugPrint('⚠️ Error updating pending count: $e');
      // ✅ NEW: Handle user not set error gracefully
      if (e.toString().contains('No user is currently set')) {
        if (!_pendingCountController.isClosed) {
          _pendingCountController.add(0);
        }
      }
    }
  }

  /// Check connectivity status
  Future<bool> checkConnectivity() async {
    return await _connectivity.checkConnection();
  }

  /// Get connectivity status synchronously (may be stale)
  bool get isConnected => _connectivity.isConnected;

  // ============================================================
  // SYNC OPERATIONS
  // ============================================================

  /// Sync all pending data
  /// ✅ MODIFIED: Added user validation
  Future<SyncResult> syncAll() async {
    // Prevent concurrent syncs
    if (_isSyncing) {
      debugPrint('⚠️ Sync already in progress');
      return SyncResult(error: 'Sync already in progress');
    }

    _isSyncing = true;
    
    debugPrint('═══════════════════════════════════════');
    debugPrint('🔄 STARTING SYNC PROCESS');
    debugPrint('═══════════════════════════════════════');

    // ✅ NEW STEP 0: Validate user is set
    if (!_validateUser()) {
      debugPrint('❌ No user logged in, cannot sync');
      _isSyncing = false;
      _updateStatus(SyncStatus.noUser);
      return SyncResult(
        noUserSet: true,
        error: 'Please log in to sync your data.',
      );
    }
    
    debugPrint('👤 Syncing data for user: $_currentUserId');

    // STEP 1: Check connectivity
    _updateStatus(SyncStatus.checking);
    
    final isConnected = await _connectivity.checkConnection();
    
    if (!isConnected) {
      debugPrint('📴 No internet connection');
      _isSyncing = false;
      _updateStatus(SyncStatus.offline);
      return SyncResult(
        wasOffline: true,
        error: 'No internet connection. Please check your network and try again.',
      );
    }

    // STEP 2: Start syncing
    _updateStatus(SyncStatus.syncing);

    int collectionsSync = 0;
    int collectionsFailed = 0;
    int violationsSynced = 0;
    int violationsFailed = 0;
    List<String> allErrors = [];

    try {
      // Get pending counts
      final pendingCollections = await _storage.getPendingCollectionsCount();
      final pendingViolations = await _storage.getPendingViolationsCount();
      
      debugPrint('📊 Pending for user $_currentUserId: $pendingCollections collections, $pendingViolations violations');

      if (pendingCollections == 0 && pendingViolations == 0) {
        debugPrint('✅ Nothing to sync for user $_currentUserId');
        _isSyncing = false;
        _updateStatus(SyncStatus.idle);
        return SyncResult();
      }

      // STEP 3: Sync collections
      if (pendingCollections > 0) {
        debugPrint('📤 Syncing collections for user $_currentUserId...');
        final result = await _syncPendingCollections();
        collectionsSync = result['synced'] ?? 0;
        collectionsFailed = result['failed'] ?? 0;
        if (result['errors'] != null) {
          allErrors.addAll(List<String>.from(result['errors']));
        }
      }

      // STEP 4: Sync violations
      if (pendingViolations > 0) {
        debugPrint('📤 Syncing violations for user $_currentUserId...');
        final result = await _syncPendingViolations();
        violationsSynced = result['synced'] ?? 0;
        violationsFailed = result['failed'] ?? 0;
        if (result['errors'] != null) {
          allErrors.addAll(List<String>.from(result['errors']));
        }
      }

      // STEP 5: Update counts and status
      await _updatePendingCount();

      final totalSynced = collectionsSync + violationsSynced;
      final totalFailed = collectionsFailed + violationsFailed;

      // Determine final status
      SyncStatus finalStatus;
      if (totalFailed > 0 && totalSynced == 0) {
        finalStatus = SyncStatus.failed;
      } else if (totalFailed > 0 && totalSynced > 0) {
        finalStatus = SyncStatus.partialSuccess;
      } else if (totalSynced > 0) {
        finalStatus = SyncStatus.success;
      } else {
        finalStatus = SyncStatus.idle;
      }

      _updateStatus(finalStatus);

      // Reset status after delay
      if (finalStatus == SyncStatus.success || finalStatus == SyncStatus.partialSuccess) {
        Future.delayed(const Duration(seconds: 3), () {
          if (_currentStatus == finalStatus) {
            _updateStatus(SyncStatus.idle);
          }
        });
      }

      debugPrint('═══════════════════════════════════════');
      debugPrint('✅ SYNC COMPLETE for user $_currentUserId');
      debugPrint('   Collections: $collectionsSync synced, $collectionsFailed failed');
      debugPrint('   Violations: $violationsSynced synced, $violationsFailed failed');
      debugPrint('═══════════════════════════════════════');

      return SyncResult(
        collectionsSync: collectionsSync,
        collectionsFailed: collectionsFailed,
        violationsSynced: violationsSynced,
        violationsFailed: violationsFailed,
        errors: allErrors,
        error: totalFailed > 0 ? 'Some items failed to sync' : null,
      );

    } catch (e) {
      debugPrint('❌ Sync error: $e');
      
      // ✅ NEW: Handle user not set error specifically
      if (e.toString().contains('No user is currently set')) {
        _updateStatus(SyncStatus.noUser);
        return SyncResult(
          noUserSet: true,
          error: 'User session expired. Please log in again.',
        );
      }
      
      _updateStatus(SyncStatus.failed);
      return SyncResult(
        collectionsSync: collectionsSync,
        collectionsFailed: collectionsFailed,
        violationsSynced: violationsSynced,
        violationsFailed: violationsFailed,
        error: e.toString(),
        errors: [e.toString()],
      );
    } finally {
      _isSyncing = false;
    }
  }

  /// Sync pending collections
  /// ✅ MODIFIED: Added user validation and verification
  Future<Map<String, dynamic>> _syncPendingCollections() async {
    try {
      // ✅ NEW: Validate user before getting data
      if (!hasUser) {
        throw StateError('No user is currently set for sync');
      }
      
      final pendingCollections = await _storage.getPendingCollections();

      if (pendingCollections.isEmpty) {
        return {'synced': 0, 'failed': 0, 'errors': []};
      }

      debugPrint('📦 Found ${pendingCollections.length} pending collections for user $_currentUserId');

      // ✅ NEW: Verify all items belong to current user
      final validCollections = pendingCollections.where((c) {
        final collectorId = c['collector_id']?.toString();
        if (collectorId != _currentUserId) {
          debugPrint('⚠️ Skipping collection ${c['local_id']} - belongs to different user: $collectorId');
          return false;
        }
        return true;
      }).toList();

      if (validCollections.isEmpty) {
        debugPrint('⚠️ No valid collections for current user');
        return {'synced': 0, 'failed': 0, 'errors': []};
      }

      debugPrint('✅ ${validCollections.length} collections validated for user $_currentUserId');

      // Map data for Supabase
      final logsToSync = validCollections.map((c) => {
        'local_id': c['local_id'],
        'collector_id': c['collector_id'],
        'resident_id': c['resident_id'],
        'qr_code': c['qr_code'],
        'trash_type': c['trash_type'] ?? 'unknown',
        'location': c['location'] ?? 'Unknown Location',
        'latitude': c['latitude'],
        'longitude': c['longitude'],
        'timestamp': c['timestamp'],
        'status': c['status'] ?? 'collected',
        'notes': c['notes'],
        'created_at': c['created_at'],
      }).toList();

      // Sync to Supabase
      final result = await SupabaseService.syncOfflineLogs(logsToSync);

      // Delete synced items
      final syncedIds = result['syncedLocalIds'] as List<dynamic>? ?? [];
      for (final id in syncedIds) {
        await _storage.deletePendingCollection(id.toString());
        debugPrint('🗑️ Deleted synced collection: $id');
      }

      return {
        'synced': result['synced'] ?? 0,
        'failed': result['failed'] ?? 0,
        'errors': result['errors'] ?? [],
      };
    } catch (e) {
      debugPrint('❌ Collection sync error: $e');
      return {'synced': 0, 'failed': 0, 'errors': [e.toString()]};
    }
  }

  /// Sync pending violations
  /// ✅ MODIFIED: Added user validation and verification
  Future<Map<String, dynamic>> _syncPendingViolations() async {
    try {
      // ✅ NEW: Validate user before getting data
      if (!hasUser) {
        throw StateError('No user is currently set for sync');
      }
      
      final pendingViolations = await _storage.getPendingViolations();

      if (pendingViolations.isEmpty) {
        return {'synced': 0, 'failed': 0, 'errors': []};
      }

      debugPrint('📋 Found ${pendingViolations.length} pending violations for user $_currentUserId');

      // ✅ NEW: Verify all items belong to current user
      final validViolations = pendingViolations.where((v) {
        final collectorId = v['collector_id']?.toString();
        if (collectorId != _currentUserId) {
          debugPrint('⚠️ Skipping violation ${v['local_id']} - belongs to different user: $collectorId');
          return false;
        }
        return true;
      }).toList();

      if (validViolations.isEmpty) {
        debugPrint('⚠️ No valid violations for current user');
        return {'synced': 0, 'failed': 0, 'errors': []};
      }

      debugPrint('✅ ${validViolations.length} violations validated for user $_currentUserId');

      // Map data for Supabase
      final reportsToSync = validViolations.map((v) => {
        'local_id': v['local_id'],
        'collector_id': v['collector_id'],
        'resident_id': v['resident_id'],
        'bin_id': v['bin_id'],
        'trash_type': v['trash_type'] ?? 'unknown',
        'location': v['location'] ?? 'Unknown Location',
        'latitude': v['latitude'],
        'longitude': v['longitude'],
        'description': v['description'] ?? '',
        'status': v['status'] ?? 'reported',
        'timestamp': v['timestamp'],
        'created_at': v['created_at'],
      }).toList();

      // Sync to Supabase
      final result = await SupabaseService.syncOfflineReports(reportsToSync);

      // Delete synced items
      final syncedIds = result['syncedLocalIds'] as List<dynamic>? ?? [];
      for (final id in syncedIds) {
        await _storage.deletePendingViolation(id.toString());
        debugPrint('🗑️ Deleted synced violation: $id');
      }

      return {
        'synced': result['synced'] ?? 0,
        'failed': result['failed'] ?? 0,
        'errors': result['errors'] ?? [],
      };
    } catch (e) {
      debugPrint('❌ Violation sync error: $e');
      return {'synced': 0, 'failed': 0, 'errors': [e.toString()]};
    }
  }

  // ============================================================
  // PUBLIC METHODS
  // ============================================================

  /// Manual sync trigger
  Future<SyncResult> manualSync() async {
    debugPrint('👆 Manual sync triggered by user $_currentUserId');
    return await syncAll();
  }

  /// Get pending count for current user
  /// ✅ MODIFIED: Returns 0 if no user is set
  Future<int> getPendingCount() async {
    if (!hasUser) {
      return 0;
    }
    try {
      return await _storage.getTotalPendingCount();
    } catch (e) {
      debugPrint('⚠️ Error getting pending count: $e');
      return 0;
    }
  }

  /// Check if there are pending items for current user
  /// ✅ MODIFIED: Returns false if no user is set
  Future<bool> hasPendingItems() async {
    if (!hasUser) {
      return false;
    }
    try {
      return await _storage.hasPendingItems();
    } catch (e) {
      debugPrint('⚠️ Error checking pending items: $e');
      return false;
    }
  }

  /// Get detailed pending counts for current user
  /// ✅ MODIFIED: Returns zeros if no user is set
  Future<Map<String, int>> getPendingDetails() async {
    if (!hasUser) {
      return {
        'collections': 0,
        'violations': 0,
        'total': 0,
      };
    }
    
    try {
      final collections = await _storage.getPendingCollectionsCount();
      final violations = await _storage.getPendingViolationsCount();
      return {
        'collections': collections,
        'violations': violations,
        'total': collections + violations,
      };
    } catch (e) {
      debugPrint('⚠️ Error getting pending details: $e');
      return {
        'collections': 0,
        'violations': 0,
        'total': 0,
      };
    }
  }

  /// Retry failed syncs
  Future<SyncResult> retryFailedSyncs() async {
    debugPrint('🔄 Retrying sync for user $_currentUserId...');
    return await syncAll();
  }

  /// Clear all pending data for current user
  /// ✅ MODIFIED: Now only clears current user's data
  Future<void> clearPendingData() async {
    if (!hasUser) {
      debugPrint('⚠️ No user set, nothing to clear');
      return;
    }
    
    await _storage.clearAllPendingData();
    await _updatePendingCount();
    debugPrint('🗑️ All pending data cleared for user $_currentUserId');
  }

  // ============================================================
  // ✅ NEW: DEBUG METHODS
  // ============================================================

  /// Debug: Print all offline data (for troubleshooting)
  Future<void> debugPrintOfflineData() async {
    debugPrint('═══════════════════════════════════════');
    debugPrint('🔍 DEBUG: Sync Service Status');
    debugPrint('═══════════════════════════════════════');
    debugPrint('Sync Service User: $_currentUserId');
    debugPrint('Offline Storage User: ${_storage.currentUserId}');
    debugPrint('Has User: $hasUser');
    debugPrint('Is Syncing: $_isSyncing');
    debugPrint('Current Status: $_currentStatus');
    debugPrint('Is Connected: $isConnected');
    debugPrint('');
    
    // Print all offline data for debugging
    await _storage.debugPrintAllData();
  }

  /// Debug: Get sync service state
  Map<String, dynamic> getDebugState() {
    return {
      'syncServiceUserId': _currentUserId,
      'offlineStorageUserId': _storage.currentUserId,
      'hasUser': hasUser,
      'isSyncing': _isSyncing,
      'currentStatus': _currentStatus.toString(),
      'isConnected': isConnected,
      'isInitialized': _isInitialized,
    };
  }

  // ============================================================
  // CLEANUP
  // ============================================================

  /// Dispose
  void dispose() {
    _connectivitySubscription?.cancel();
    if (!_syncStatusController.isClosed) {
      _syncStatusController.close();
    }
    if (!_pendingCountController.isClosed) {
      _pendingCountController.close();
    }
    _currentUserId = null;
    debugPrint('🔴 SyncService disposed');
  }
}