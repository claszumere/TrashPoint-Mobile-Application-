// lib/providers/collector_provider.dart

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geolocator/geolocator.dart';

// Services
import 'package:trash_point/core/services/supabase_service.dart';
import 'package:trash_point/core/services/connectivity_service.dart';
import 'package:trash_point/core/services/offline_storage_service.dart';
import 'package:trash_point/core/services/sync_service.dart';
import 'package:trash_point/core/services/notification_service.dart';

// Models
import 'package:trash_point/models/collection_log_model.dart';
import 'package:trash_point/models/pending_scan_model.dart';

/// Manages garbage collector logic and data:
/// - Scanning QR codes
/// - Collection logs with location
/// - Violation reporting
/// - Schedule management
/// - Offline storage & sync
/// 
/// ✅ UPDATED: Now supports multiple trash/violation types (multi-select)
class CollectorProvider extends ChangeNotifier {
  // ================= SERVICES =================
  final ConnectivityService _connectivityService = ConnectivityService();
  final OfflineStorageService _offlineStorage = OfflineStorageService();
  final SyncService _syncService = SyncService();

  // ================= LOADING STATES =================
  bool isLoading = false;
  bool isSyncing = false;
  bool isScanning = false;
  bool isSubmittingViolation = false;
  bool isSubmittingCollection = false;

  // ================= CONNECTIVITY STATE =================
  bool _isOnline = true;
  bool get isOnline => _isOnline;

  // ================= PENDING SYNC STATE =================
  int _pendingCollectionsCount = 0;
  int _pendingViolationsCount = 0;
  int get pendingCollectionsCount => _pendingCollectionsCount;
  int get pendingViolationsCount => _pendingViolationsCount;
  int get totalPendingCount => _pendingCollectionsCount + _pendingViolationsCount;

  // ================= USER DATA =================
  String? collectorId;
  Map<String, dynamic>? collectorData;

  // ================= DATA LISTS =================
  List<CollectionLogModel> logs = [];
  List<Map<String, dynamic>> violations = [];
  List<Map<String, dynamic>> schedules = [];
  List<Map<String, dynamic>> announcements = [];
  List<Map<String, dynamic>> notifications = [];

  // ================= COUNTS =================
  int unreadNotificationsCount = 0;

  // ================= STATISTICS =================
  Map<String, dynamic> collectionStats = {};
  Map<String, dynamic> violationStats = {};

  // ================= LOCATION =================
  Position? currentLocation;

  // ================= SUBSCRIPTIONS =================
  StreamSubscription<bool>? _connectivitySubscription;
  StreamSubscription<int>? _pendingCountSubscription;
  StreamSubscription<SyncStatus>? _syncStatusSubscription;

  // ================= REAL-TIME CHANNELS =================
  RealtimeChannel? _schedulesChannel;
  RealtimeChannel? _announcementsChannel;
  RealtimeChannel? _notificationsChannel;
  RealtimeChannel? _reportsChannel;
  RealtimeChannel? _collectionLogsChannel;

  // ============================================================
  // ✅ MULTI-SELECT: Static constants for trash types
  // ============================================================
  static const List<String> allTrashTypeOptions = [
    'Biodegradable',
    'Non-Biodegradable',
    'Recyclable',
    'Hazardous',
  ];

  /// Check if a list contains all types
  static bool isAllTypesSelected(List<String> types) {
    if (types.isEmpty) return false;
    return allTrashTypeOptions.every(
      (type) => types.any((t) => t.toLowerCase() == type.toLowerCase())
    );
  }

  /// Encode types list to JSON string
  static String encodeTrashTypes(List<String> types) {
    if (types.isEmpty) return '[]';
    return jsonEncode(types);
  }

  /// Encode Set<String> to JSON string
  static String encodeTrashTypesFromSet(Set<String> types) {
    return encodeTrashTypes(types.toList());
  }

  /// Parse types from various formats
  static List<String> parseTrashTypes(dynamic value) {
    if (value == null) return [];
    if (value is List) return value.map((e) => e.toString()).toList();
    if (value is Set) return value.map((e) => e.toString()).toList();
    if (value is String) {
      if (value.isEmpty) return [];
      try {
        final decoded = jsonDecode(value);
        if (decoded is List) return decoded.map((e) => e.toString()).toList();
        return [decoded.toString()];
      } catch (_) {
        return [value];
      }
    }
    return [];
  }

  // ================= INITIALIZATION =================

  /// Initialize collector provider with user ID
  Future<void> initialize(String userId) async {
    collectorId = userId;
    debugPrint('✅ Collector provider initialized for: $userId');

    // Load collector profile
    try {
      collectorData = await SupabaseService.getCurrentUserProfile('collector');
      debugPrint('✅ Collector profile loaded: ${collectorData?['name']}');
    } catch (e) {
      debugPrint('⚠️ Failed to load collector profile: $e');
    }

    // Initialize services
    await _initializeServices();

    // Initialize real-time subscriptions after login
    initializeRealtimeSubscriptions();

    notifyListeners();
  }

  /// Initialize all services
  Future<void> _initializeServices() async {
    try {
      debugPrint('🔄 Initializing services...');

      // Initialize connectivity service
      await _connectivityService.initialize();
      _isOnline = _connectivityService.isConnected;

      // Initialize sync service
      await _syncService.initialize();

      // Setup listeners
      _setupConnectivityListener();
      _setupSyncListeners();

      // Update pending counts
      await _updatePendingCounts();

      debugPrint('✅ Services initialized');
      debugPrint('   Online: $_isOnline');
      debugPrint('   Pending items: $totalPendingCount');
    } catch (e) {
      debugPrint('❌ Error initializing services: $e');
    }
  }

  /// Setup connectivity listener
  void _setupConnectivityListener() {
    _connectivitySubscription?.cancel();
    _connectivitySubscription = _connectivityService.connectionStream.listen(
      (isConnected) async {
        final wasOffline = !_isOnline;
        _isOnline = isConnected;
        notifyListeners();

        if (isConnected && wasOffline) {
          debugPrint('🌐 Back online - triggering sync...');
          
          // Show notification
          if (totalPendingCount > 0) {
            await NotificationService.showBackOnlineNotification(
              pendingCount: totalPendingCount,
            );
          }
          
          // Auto-sync
          await syncAllOfflineData();

          // Refresh schedules when back online
          await fetchSchedules();
        } else if (!isConnected) {
          debugPrint('📴 Gone offline');
        }
      },
    );
  }

  /// Setup sync status listeners
  void _setupSyncListeners() {
    // Listen to pending count changes
    _pendingCountSubscription?.cancel();
    _pendingCountSubscription = _syncService.pendingCountStream.listen(
      (count) async {
        await _updatePendingCounts();
        notifyListeners();
      },
    );

    // Listen to sync status
    _syncStatusSubscription?.cancel();
    _syncStatusSubscription = _syncService.syncStatusStream.listen(
      (status) {
        isSyncing = status == SyncStatus.syncing;
        notifyListeners();
      },
    );
  }

  /// Update pending counts from offline storage
  Future<void> _updatePendingCounts() async {
    try {
      _pendingCollectionsCount = await _offlineStorage.getPendingCollectionsCount();
      _pendingViolationsCount = await _offlineStorage.getPendingViolationsCount();
    } catch (e) {
      debugPrint('❌ Error updating pending counts: $e');
    }
  }

  // ================= DASHBOARD LOADING =================

  /// Load all collector dashboard data
  Future<void> loadCollectorDashboard() async {
    if (collectorId == null) {
      debugPrint('⚠️ Collector ID not set');
      return;
    }

    isLoading = true;
    notifyListeners();

    try {
      debugPrint('🔄 Loading collector dashboard...');

      await Future.wait([
        loadLogs(),
        loadViolations(),
        fetchSchedules(),
        fetchAnnouncements(),
        fetchNotifications(),
        loadStatistics(),
        getCurrentLocation(),
        _updatePendingCounts(),
      ]);

      debugPrint('✅ Collector dashboard loaded successfully');
    } catch (e) {
      debugPrint('❌ Error loading collector dashboard: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Load all collection logs (cloud + local offline)
  Future<void> loadLogs() async {
    try {
      debugPrint('🔄 Loading collection logs...');

      if (_isOnline) {
        // Fetch from Supabase
        final data = await SupabaseService.fetchCollectionLogs(
          collectorId: collectorId,
        );
        // ✅ MULTI-SELECT: Model now handles JSON array parsing
        logs = data.map((e) => CollectionLogModel.fromMap(e)).toList();
        debugPrint('✅ Loaded ${logs.length} collection logs from server');
      } else {
        // Load from local cache only
        debugPrint('📴 Offline - showing cached logs');
      }

      // Also load pending (unsynced) logs
      final pendingLogs = await _offlineStorage.getPendingCollections();
      final pendingModels = pendingLogs.map((e) {
        // ✅ MULTI-SELECT: Parse trash_type as list
        final trashTypes = parseTrashTypes(e['trash_type']);
        
        return CollectionLogModel(
          collectorId: e['collector_id'] as String,
          residentId: e['resident_id'] as String?,
          qrData: e['qr_code'] as String,
          trashTypes: trashTypes, // ✅ Changed to List
          location: e['location'] as String? ?? '',
          latitude: (e['latitude'] as num?)?.toDouble() ?? 0.0,
          longitude: (e['longitude'] as num?)?.toDouble() ?? 0.0,
          status: e['status'] as String? ?? 'collected',
          notes: e['notes'] as String?,
          timestamp: e['timestamp'] as String,
          synced: false,
        );
      }).toList();

      // Merge pending logs at the beginning
      if (pendingModels.isNotEmpty) {
        logs = [...pendingModels, ...logs];
        debugPrint('📦 Added ${pendingModels.length} pending logs');
      }
    } catch (e) {
      debugPrint('❌ Error loading logs: $e');
      logs = [];
    }
    notifyListeners();
  }

  /// Load violations reported by this collector
  Future<void> loadViolations() async {
    if (collectorId == null) return;

    try {
      debugPrint('🔄 Loading violations reported by collector...');

      if (_isOnline) {
        final data = await SupabaseService.fetchReportsByCollector(collectorId!);
        violations = List<Map<String, dynamic>>.from(data);
        debugPrint('✅ Loaded ${violations.length} violations');
      }

      // Also load pending violations
      final pendingViolations = await _offlineStorage.getPendingViolations();
      if (pendingViolations.isNotEmpty) {
        violations = [...pendingViolations, ...violations];
        debugPrint('📦 Added ${pendingViolations.length} pending violations');
      }
    } catch (e) {
      debugPrint('❌ Error loading violations: $e');
    }
    notifyListeners();
  }

  /// Load statistics
  Future<void> loadStatistics() async {
    if (collectorId == null || !_isOnline) return;

    try {
      debugPrint('🔄 Loading statistics...');

      final collStats = await SupabaseService.getCollectionStatistics(
        collectorId: collectorId,
      );
      if (collStats['success'] == true) {
        collectionStats = collStats;
      }

      final vioStats = await SupabaseService.getReportStatistics(
        collectorId: collectorId,
      );
      if (vioStats['success'] == true) {
        violationStats = vioStats;
      }

      debugPrint('✅ Statistics loaded');
    } catch (e) {
      debugPrint('❌ Error loading statistics: $e');
    }
    notifyListeners();
  }

  // ================= SCHEDULE FETCHING =================

  /// Fetch schedules for collector
  Future<void> fetchSchedules() async {
    if (collectorId == null) {
      debugPrint('⚠️ Cannot fetch schedules - collector ID not set');
      return;
    }

    if (!_isOnline) {
      debugPrint('📴 Offline - cannot fetch schedules');
      return;
    }

    try {
      debugPrint('🔄 Fetching schedules for collector: $collectorId');

      final response = await SupabaseService.fetchCollectorSchedules(
        collectorId: collectorId!,
        includeCompleted: true,
      );

      schedules = List<Map<String, dynamic>>.from(response);
      debugPrint('✅ Fetched ${schedules.length} schedules for collector');

      // Log schedule details for debugging
      for (var schedule in schedules) {
        debugPrint('   📅 ${schedule['title']} - ${schedule['schedule_date']} - ${schedule['status']}');
        debugPrint('      Target: ${schedule['target_audience']}, Assigned: ${schedule['assigned_collector_id']}');
      }

      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error loading schedules: $e');
    }
  }

  /// Fetch upcoming schedules only
  Future<void> fetchUpcomingSchedules() async {
    if (collectorId == null || !_isOnline) return;

    try {
      debugPrint('🔄 Fetching upcoming schedules...');

      final response = await SupabaseService.fetchUpcomingSchedules(
        collectorId: collectorId!,
        limit: 10,
      );

      // Update schedules list with upcoming ones
      final completedSchedules = schedules.where((s) => 
        s['status'] == 'completed' || s['status'] == 'cancelled'
      ).toList();

      schedules = [...response, ...completedSchedules];
      debugPrint('✅ Fetched ${response.length} upcoming schedules');

      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error fetching upcoming schedules: $e');
    }
  }

  /// Fetch announcements for collectors
  Future<void> fetchAnnouncements() async {
    if (!_isOnline) return;

    try {
      debugPrint('🔄 Fetching announcements for collectors...');

      final response = await SupabaseService.fetchAnnouncements(
        targetAudience: 'collector',
      );

      announcements = List<Map<String, dynamic>>.from(response);
      debugPrint('✅ Fetched ${announcements.length} announcements');
    } catch (e) {
      debugPrint('❌ Error loading announcements: $e');
    }
  }

  /// Fetch notifications for collector
  Future<void> fetchNotifications() async {
    if (collectorId == null || !_isOnline) return;

    try {
      debugPrint('🔄 Fetching notifications for collector...');

      final response = await SupabaseService.fetchNotifications(
        userId: collectorId!,
        userType: 'collector',
      );

      notifications = List<Map<String, dynamic>>.from(response);
      unreadNotificationsCount =
          notifications.where((n) => n['is_read'] == false).length;

      debugPrint(
          '✅ Fetched ${notifications.length} notifications ($unreadNotificationsCount unread)');
    } catch (e) {
      debugPrint('❌ Error loading notifications: $e');
    }
  }

  // ================= LOCATION =================

  /// Get current device location
  Future<Position?> getCurrentLocation() async {
    try {
      debugPrint('🔄 Getting current location...');

      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('❌ Location services are disabled');
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        debugPrint('❌ Location permission denied');
        return null;
      }

      currentLocation = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );

      debugPrint(
          '✅ Location obtained: ${currentLocation?.latitude}, ${currentLocation?.longitude}');
      notifyListeners();
      return currentLocation;
    } catch (e) {
      debugPrint('❌ Error getting location: $e');
      return null;
    }
  }

  // ================= QR CODE SCANNING =================

  /// Scan QR code and decode resident information
  Future<Map<String, dynamic>> scanQRCode(String qrCode) async {
    isScanning = true;
    notifyListeners();

    try {
      debugPrint('🔄 Scanning QR code: $qrCode');

      if (_isOnline) {
        // Try online lookup first
        final result = await SupabaseService.decodeQRCode(qrCode);
        
        // Cache resident for offline use
        if (result['success'] == true) {
          await _offlineStorage.cacheResident({
            'id': result['id'],
            'name': result['name'],
            'email': result['email'],
            'phone': result['phone'],
            'address': result['address'],
            'qr_code': result['qr_code'],
          });
        }
        
        isScanning = false;
        notifyListeners();
        return result;
      } else {
        // Offline - check cache
        final cached = await _offlineStorage.getCachedResidentByQRCode(qrCode);
        
        isScanning = false;
        notifyListeners();
        
        if (cached != null) {
          return {
            'success': true,
            'id': cached['id'],
            'resident_id': cached['id'],
            'name': cached['name'],
            'address': cached['address'],
            'phone': cached['phone'],
            'email': cached['email'],
            'qr_code': cached['qr_code'],
            'is_cached': true,
          };
        } else {
          return {
            'success': false,
            'error': 'Offline - Resident not found in cache',
            'qr_code': qrCode,
          };
        }
      }
    } catch (e) {
      debugPrint('❌ Error scanning QR code: $e');
      isScanning = false;
      notifyListeners();
      return {'success': false, 'error': e.toString()};
    }
  }

  // ============================================================
  // ✅ MULTI-SELECT: COLLECTION LOG METHODS
  // ============================================================

  /// Record a new collection log after scanning QR code
  /// 
  /// ✅ MULTI-SELECT: Now accepts Set<String> or List<String> for trashTypes
  Future<Map<String, dynamic>> addCollectionLog({
    required String qrCode,
    required String? residentId,
    required dynamic trashTypes, // Can be Set<String>, List<String>, or String (backward compat)
    required String location,
    String? notes,
  }) async {
    if (collectorId == null) {
      return {'success': false, 'error': 'Collector ID not set'};
    }

    isSubmittingCollection = true;
    notifyListeners();

    try {
      // ✅ MULTI-SELECT: Normalize trashTypes to List<String>
      final List<String> normalizedTypes = _normalizeTrashTypes(trashTypes);
      final String trashTypesJson = encodeTrashTypes(normalizedTypes);

      // Get current location
      Position? position = currentLocation ?? await getCurrentLocation();
      final double latitude = position?.latitude ?? 0.0;
      final double longitude = position?.longitude ?? 0.0;
      final String timestamp = DateTime.now().toIso8601String();

      debugPrint('🔄 Adding collection log...');
      debugPrint('   Online: $_isOnline');
      debugPrint('   Resident ID: $residentId');
      debugPrint('   Trash Types: $normalizedTypes (${normalizedTypes.length} types)');
      debugPrint('   Trash Types JSON: $trashTypesJson');

      if (_isOnline) {
        // Try to save to Supabase
        try {
          final result = await SupabaseService.insertCollectionLog(
            collectorId: collectorId!,
            residentId: residentId,
            qrCode: qrCode,
            trashType: trashTypesJson, // ✅ Send as JSON string
            location: location,
            latitude: latitude,
            longitude: longitude,
            notes: notes,
            status: 'collected',
          );

          if (result['success'] == true) {
            debugPrint('✅ Collection log saved to server');

            // Add to local list
            final log = CollectionLogModel(
              collectorId: collectorId!,
              residentId: residentId,
              qrData: qrCode,
              trashTypes: normalizedTypes, // ✅ Pass as List
              location: location,
              latitude: latitude,
              longitude: longitude,
              status: 'collected',
              notes: notes,
              timestamp: timestamp,
              synced: true,
            );
            logs.insert(0, log);

            // Update statistics
            await loadStatistics();

            isSubmittingCollection = false;
            notifyListeners();

            return {
              'success': true,
              'message': 'Collection logged successfully',
              'offline': false,
              'typesCount': normalizedTypes.length,
              'isAllTypes': isAllTypesSelected(normalizedTypes),
            };
          } else {
            throw Exception(result['error'] ?? 'Unknown error');
          }
        } catch (e) {
          debugPrint('⚠️ Server save failed, saving offline: $e');
          // Fall through to offline save
        }
      }

      // Save offline
      return await _saveCollectionOffline(
        qrCode: qrCode,
        residentId: residentId,
        trashTypes: normalizedTypes,
        location: location,
        latitude: latitude,
        longitude: longitude,
        notes: notes,
        timestamp: timestamp,
      );
    } catch (e) {
      debugPrint('❌ Error adding collection log: $e');
      isSubmittingCollection = false;
      notifyListeners();
      return {'success': false, 'error': e.toString()};
    }
  }

  /// ✅ MULTI-SELECT: Normalize trash types from various input formats
  List<String> _normalizeTrashTypes(dynamic trashTypes) {
    if (trashTypes == null) return [];
    if (trashTypes is Set<String>) return trashTypes.toList();
    if (trashTypes is List<String>) return trashTypes;
    if (trashTypes is List) return trashTypes.map((e) => e.toString()).toList();
    if (trashTypes is String) {
      // Try to parse as JSON
      try {
        final decoded = jsonDecode(trashTypes);
        if (decoded is List) return decoded.map((e) => e.toString()).toList();
        return [trashTypes];
      } catch (_) {
        return [trashTypes];
      }
    }
    return [];
  }

  /// ✅ MULTI-SELECT: Save collection log offline
  Future<Map<String, dynamic>> _saveCollectionOffline({
    required String qrCode,
    String? residentId,
    required List<String> trashTypes, // ✅ Changed to List<String>
    required String location,
    required double latitude,
    required double longitude,
    String? notes,
    required String timestamp,
  }) async {
    try {
      final localId = LocalIdGenerator.forCollection();
      final trashTypesJson = encodeTrashTypes(trashTypes);

      await _offlineStorage.savePendingCollection(
        localId: localId,
        collectorId: collectorId!,
        residentId: residentId,
        qrCode: qrCode,
        trashType: trashTypesJson, // ✅ Save as JSON string
        location: location.isNotEmpty ? location : 'Unknown Location',
        latitude: latitude,
        longitude: longitude,
        notes: notes,
        timestamp: timestamp,
      );

      // Add to local list
      final log = CollectionLogModel(
        collectorId: collectorId!,
        residentId: residentId,
        qrData: qrCode,
        trashTypes: trashTypes, // ✅ Pass as List
        location: location,
        latitude: latitude,
        longitude: longitude,
        status: 'collected',
        notes: notes,
        timestamp: timestamp,
        synced: false,
      );
      logs.insert(0, log);

      // Update pending count
      await _updatePendingCounts();

      // Show notification
      await NotificationService.showOfflineSaveNotification(
        pendingCount: totalPendingCount,
      );

      debugPrint('✅ Collection log saved offline (ID: $localId)');
      debugPrint('   Types: $trashTypes (${trashTypes.length} types)');

      isSubmittingCollection = false;
      notifyListeners();

      return {
        'success': true,
        'message': 'Collection logged offline (will sync later)',
        'offline': true,
        'localId': localId,
        'typesCount': trashTypes.length,
        'isAllTypes': isAllTypesSelected(trashTypes),
      };
    } catch (e) {
      debugPrint('❌ Error saving collection offline: $e');
      isSubmittingCollection = false;
      notifyListeners();
      return {'success': false, 'error': 'Failed to save collection log'};
    }
  }

  // ============================================================
  // ✅ MULTI-SELECT: VIOLATION REPORTING METHODS
  // ============================================================

  /// Report a violation
  /// 
  /// ✅ MULTI-SELECT: Now accepts Set<String> or List<String> for violationTypes
  Future<Map<String, dynamic>> reportViolation({
    String? residentId,
    required dynamic violationTypes, // Can be Set<String>, List<String>, or String
    required String description,
    required String location,
    String? binId,
    double? latitude,
    double? longitude,
  }) async {
    if (collectorId == null) {
      return {'success': false, 'error': 'Collector ID not set'};
    }

    isSubmittingViolation = true;
    notifyListeners();

    try {
      // ✅ MULTI-SELECT: Normalize violationTypes to List<String>
      final List<String> normalizedTypes = _normalizeTrashTypes(violationTypes);
      final String violationTypesJson = encodeTrashTypes(normalizedTypes);

      // Get location
      double lat = latitude ?? currentLocation?.latitude ?? 0.0;
      double lng = longitude ?? currentLocation?.longitude ?? 0.0;

      if (lat == 0.0 || lng == 0.0) {
        Position? position = await getCurrentLocation();
        if (position != null) {
          lat = position.latitude;
          lng = position.longitude;
        }
      }

      final String timestamp = DateTime.now().toIso8601String();

      debugPrint('🔄 Reporting violation...');
      debugPrint('   Online: $_isOnline');
      debugPrint('   Resident ID: $residentId');
      debugPrint('   Violation Types: $normalizedTypes (${normalizedTypes.length} types)');
      debugPrint('   Violation Types JSON: $violationTypesJson');

      if (_isOnline) {
        // Try to save to Supabase
        try {
          final result = await SupabaseService.saveViolationReport(
            residentId: residentId,
            trashType: violationTypesJson, // ✅ Send as JSON string
            description: description,
            location: location,
            latitude: lat,
            longitude: lng,
            binId: binId,
          );

          if (result['success'] == true) {
            debugPrint('✅ Violation reported to server');

            // Add to local violations list
            if (result['data'] != null) {
              violations.insert(0, result['data']);
            }

            // Update statistics
            await loadStatistics();

            isSubmittingViolation = false;
            notifyListeners();

            return {
              'success': true,
              'message': 'Violation reported successfully',
              'data': result['data'],
              'offline': false,
              'typesCount': normalizedTypes.length,
              'isAllTypes': isAllTypesSelected(normalizedTypes),
            };
          } else {
            throw Exception(result['error'] ?? 'Unknown error');
          }
        } catch (e) {
          debugPrint('⚠️ Server save failed, saving offline: $e');
          // Fall through to offline save
        }
      }

      // Save offline
      return await _saveViolationOffline(
        residentId: residentId,
        violationTypes: normalizedTypes,
        description: description,
        location: location,
        binId: binId,
        latitude: lat,
        longitude: lng,
        timestamp: timestamp,
      );
    } catch (e) {
      debugPrint('❌ Error reporting violation: $e');
      isSubmittingViolation = false;
      notifyListeners();
      return {'success': false, 'error': e.toString()};
    }
  }

  /// ✅ MULTI-SELECT: Save violation offline
  Future<Map<String, dynamic>> _saveViolationOffline({
    String? residentId,
    required List<String> violationTypes, // ✅ Changed to List<String>
    required String description,
    required String location,
    String? binId,
    required double latitude,
    required double longitude,
    required String timestamp,
  }) async {
    try {
      final localId = LocalIdGenerator.forViolation();
      final violationTypesJson = encodeTrashTypes(violationTypes);

      await _offlineStorage.savePendingViolation(
        localId: localId,
        collectorId: collectorId!,
        residentId: residentId,
        binId: binId,
        trashType: violationTypesJson, // ✅ Save as JSON string
        location: location.isNotEmpty ? location : 'Unknown Location',
        latitude: latitude,
        longitude: longitude,
        description: description,
        timestamp: timestamp,
      );

      // Add to local violations list
      violations.insert(0, {
        'local_id': localId,
        'collector_id': collectorId,
        'resident_id': residentId,
        'bin_id': binId,
        'trash_type': violationTypesJson, // ✅ Store as JSON
        'violation_types': violationTypes, // ✅ Also store as list for convenience
        'location': location,
        'latitude': latitude,
        'longitude': longitude,
        'description': description,
        'timestamp': timestamp,
        'status': 'reported',
        'synced': false,
      });

      // Update pending count
      await _updatePendingCounts();

      // Show notification
      await NotificationService.showOfflineSaveNotification(
        pendingCount: totalPendingCount,
      );

      debugPrint('✅ Violation saved offline (ID: $localId)');
      debugPrint('   Types: $violationTypes (${violationTypes.length} types)');

      isSubmittingViolation = false;
      notifyListeners();

      return {
        'success': true,
        'message': 'Violation saved offline (will sync later)',
        'offline': true,
        'localId': localId,
        'typesCount': violationTypes.length,
        'isAllTypes': isAllTypesSelected(violationTypes),
      };
    } catch (e) {
      debugPrint('❌ Error saving violation offline: $e');
      isSubmittingViolation = false;
      notifyListeners();
      return {'success': false, 'error': 'Failed to save violation report'};
    }
  }

  /// Quick report violation (simplified version for scanner)
  /// 
  /// ✅ MULTI-SELECT: Now accepts Set<String> or List<String> for violationTypes
  Future<Map<String, dynamic>> quickReportViolation({
    required String qrCode,
    Map<String, dynamic>? qrData,
    required dynamic violationTypes, // Can be Set<String>, List<String>, or String
    required String description,
    required String location,
    String? binId,
    Position? position,
  }) async {
    final String? residentId =
        qrData?['resident_id']?.toString() ?? qrData?['id']?.toString();

    return reportViolation(
      residentId: residentId,
      violationTypes: violationTypes,
      description: description,
      location: location,
      binId: binId,
      latitude: position?.latitude,
      longitude: position?.longitude,
    );
  }

  // ================= BACKWARD COMPATIBILITY =================

  /// ✅ Backward compatibility: Accept single string trashType
  @Deprecated('Use addCollectionLog with trashTypes (List or Set) instead')
  Future<Map<String, dynamic>> addCollectionLogSingle({
    required String qrCode,
    required String? residentId,
    required String trashType, // Single string
    required String location,
    String? notes,
  }) async {
    return addCollectionLog(
      qrCode: qrCode,
      residentId: residentId,
      trashTypes: [trashType], // Convert to list
      location: location,
      notes: notes,
    );
  }

  /// ✅ Backward compatibility: Accept single string trashType for violation
  @Deprecated('Use reportViolation with violationTypes (List or Set) instead')
  Future<Map<String, dynamic>> reportViolationSingle({
    String? residentId,
    required String trashType, // Single string
    required String description,
    required String location,
    String? binId,
    double? latitude,
    double? longitude,
  }) async {
    return reportViolation(
      residentId: residentId,
      violationTypes: [trashType], // Convert to list
      description: description,
      location: location,
      binId: binId,
      latitude: latitude,
      longitude: longitude,
    );
  }

  // ================= SYNC OPERATIONS =================

  /// Sync all offline data with Supabase
  Future<Map<String, dynamic>> syncAllOfflineData() async {
    if (!_isOnline) {
      return {
        'success': false,
        'error': 'No internet connection',
      };
    }

    isSyncing = true;
    notifyListeners();

    try {
      debugPrint('🔄 Syncing all offline data...');

      final result = await _syncService.syncAll();

      // Show notification
      if (result.totalSynced > 0) {
        await NotificationService.showSyncCompleteNotification(
          syncedCount: result.totalSynced,
          failedCount: result.totalFailed,
        );
      }

      // Reload data
      await Future.wait([
        loadLogs(),
        loadViolations(),
        loadStatistics(),
        _updatePendingCounts(),
      ]);

      debugPrint('✅ Sync completed');
      debugPrint('   Collections: ${result.collectionsSync} synced');
      debugPrint('   Violations: ${result.violationsSynced} synced');
      debugPrint('   Failed: ${result.totalFailed}');

      isSyncing = false;
      notifyListeners();

      return {
        'success': !result.hasFailures,
        'logsSynced': result.collectionsSync,
        'violationsSynced': result.violationsSynced,
        'failed': result.totalFailed,
        'error': result.error,
      };
    } catch (e) {
      debugPrint('❌ Sync failed: $e');
      isSyncing = false;
      notifyListeners();
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Manual sync trigger
  Future<Map<String, dynamic>> manualSync() async {
    debugPrint('👆 Manual sync triggered');
    return await syncAllOfflineData();
  }

  // ================= SCHEDULE MANAGEMENT =================

  /// Update schedule status
  Future<bool> updateScheduleStatus(String scheduleId, String status) async {
    if (!_isOnline) {
      debugPrint('⚠️ Cannot update schedule status while offline');
      return false;
    }

    try {
      debugPrint('🔄 Updating schedule status to: $status');

      final success =
          await SupabaseService.updateScheduleStatus(scheduleId, status);

      if (success) {
        final index = schedules.indexWhere((s) => s['id'] == scheduleId);
        if (index != -1) {
          schedules[index]['status'] = status;
          notifyListeners();
        }
        debugPrint('✅ Schedule status updated');
      }

      return success;
    } catch (e) {
      debugPrint('❌ Error updating schedule status: $e');
      return false;
    }
  }

  /// Get today's schedules
  List<Map<String, dynamic>> getTodaySchedules() {
    final today = DateTime.now().toIso8601String().split('T')[0];
    return schedules.where((s) => s['schedule_date'] == today).toList();
  }

  /// Get pending schedules (scheduled or in-progress)
  List<Map<String, dynamic>> getPendingSchedules() {
    return schedules.where((s) => 
      s['status'] == 'scheduled' || s['status'] == 'in-progress'
    ).toList();
  }

  /// Get upcoming schedules (future dates)
  List<Map<String, dynamic>> getUpcomingSchedules() {
    final today = DateTime.now().toIso8601String().split('T')[0];
    return schedules.where((s) => 
      s['schedule_date'] != null && 
      s['schedule_date'].compareTo(today) >= 0 &&
      s['status'] != 'completed' &&
      s['status'] != 'cancelled'
    ).toList();
  }

  /// Get completed schedules
  List<Map<String, dynamic>> getCompletedSchedules() {
    return schedules.where((s) => s['status'] == 'completed').toList();
  }

  // ================= HELPER GETTERS =================

  /// Get recent violations (last 7 days)
  List<Map<String, dynamic>> getRecentViolations() {
    final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));
    return violations.where((v) {
      final timestamp = DateTime.tryParse(v['timestamp'] ?? '');
      return timestamp != null && timestamp.isAfter(sevenDaysAgo);
    }).toList();
  }

  /// Get unsynced logs count
  int get unsyncedLogsCount => logs.where((log) => !log.synced).length;

  /// Get today's collection count
  int get todayCollectionCount {
    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    return logs.where((log) {
      final logDate = DateTime.tryParse(log.timestamp);
      return logDate != null && logDate.isAfter(todayStart);
    }).length;
  }

  /// Get today's violation count
  int get todayViolationCount {
    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);
    return violations.where((v) {
      final timestamp = DateTime.tryParse(v['timestamp'] ?? '');
      return timestamp != null && timestamp.isAfter(todayStart);
    }).length;
  }

  /// Get collector name
  String get collectorName => collectorData?['name'] ?? 'Collector';

  /// Get collector email
  String get collectorEmail => collectorData?['email'] ?? '';

  /// Check if there's unsynced data
  bool get hasUnsyncedData => totalPendingCount > 0;

  // ============================================================
  // ✅ MULTI-SELECT: Statistics Helpers
  // ============================================================

  /// Get collection counts by trash type
  Map<String, int> getCollectionCountsByType() {
    final Map<String, int> counts = {};
    
    for (final log in logs) {
      for (final type in log.trashTypes) {
        counts[type] = (counts[type] ?? 0) + 1;
      }
    }
    
    return counts;
  }

  /// Get violation counts by type
  Map<String, int> getViolationCountsByType() {
    final Map<String, int> counts = {};
    
    for (final violation in violations) {
      final types = parseTrashTypes(violation['trash_type']);
      for (final type in types) {
        counts[type] = (counts[type] ?? 0) + 1;
      }
    }
    
    return counts;
  }

  /// Get collections with "All Types"
  List<CollectionLogModel> getAllTypesCollections() {
    return logs.where((log) => log.isAllTypes).toList();
  }

  /// Get violations with "All Types"
  List<Map<String, dynamic>> getAllTypesViolations() {
    return violations.where((v) {
      final types = parseTrashTypes(v['trash_type']);
      return isAllTypesSelected(types);
    }).toList();
  }

  // ================= REAL-TIME SUBSCRIPTIONS =================

  /// Subscribe to real-time schedules with proper payload handling
  void subscribeToSchedules() {
    if (collectorId == null) {
      debugPrint('⚠️ Cannot subscribe to schedules - collector ID not set');
      return;
    }

    _schedulesChannel?.unsubscribe();

    debugPrint('📡 Subscribing to schedules for collector: $collectorId');

    _schedulesChannel = SupabaseService.subscribeToCollectorSchedules(
      collectorId!,
      (payload) {
        debugPrint('🔔 Schedule event received!');
        debugPrint('   Event: ${payload['event']}');

        final event = payload['event'];
        final newData = payload['new'] as Map<String, dynamic>?;
        final oldData = payload['old'] as Map<String, dynamic>?;

        if (event == 'INSERT' && newData != null) {
          debugPrint('📅 New schedule: ${newData['title']}');
          
          final exists = schedules.any((s) => s['id'] == newData['id']);
          if (!exists) {
            schedules.insert(0, newData);
            _showNewScheduleNotification(newData);
          }
        } else if (event == 'UPDATE' && newData != null) {
          debugPrint('📅 Schedule updated: ${newData['title']}');
          
          final index = schedules.indexWhere((s) => s['id'] == newData['id']);
          if (index != -1) {
            schedules[index] = newData;
          } else {
            schedules.insert(0, newData);
          }
        } else if (event == 'DELETE' && oldData != null) {
          debugPrint('📅 Schedule deleted: ${oldData['id']}');
          schedules.removeWhere((s) => s['id'] == oldData['id']);
        }

        notifyListeners();
      },
    );
  }

  /// Show notification for new schedule
  Future<void> _showNewScheduleNotification(Map<String, dynamic> schedule) async {
    try {
      final title = schedule['title'] ?? 'New Schedule';
      final date = schedule['schedule_date'] ?? '';
      final time = schedule['schedule_time'] ?? '';
      final location = schedule['location'] ?? '';

      await NotificationService.showScheduleNotification(
        title: '📅 New Schedule Assigned',
        body: '$title\n$date at $time${location.isNotEmpty ? '\n📍 $location' : ''}',
        scheduleId: schedule['id']?.toString(),
      );
    } catch (e) {
      debugPrint('❌ Error showing schedule notification: $e');
    }
  }

  /// Subscribe to real-time announcements
  void subscribeToAnnouncements() {
    _announcementsChannel?.unsubscribe();

    debugPrint('📡 Subscribing to announcements...');

    _announcementsChannel = SupabaseService.subscribeToAnnouncements(
      (newAnnouncement) {
        debugPrint('🔔 New announcement received: ${newAnnouncement['title']}');

        final targetAudience = newAnnouncement['target_audience']?.toString().toLowerCase() ?? 'all';
        
        if (targetAudience == 'all' || 
            targetAudience == 'collectors' || 
            targetAudience == 'collector') {
          
          final exists = announcements.any((a) => a['id'] == newAnnouncement['id']);
          if (!exists) {
            announcements.insert(0, newAnnouncement);
            notifyListeners();

            NotificationService.showAnnouncementNotification(
              title: '📢 ${newAnnouncement['title'] ?? 'New Announcement'}',
              body: newAnnouncement['message']?.toString() ?? 
                    newAnnouncement['content']?.toString() ?? '',
              announcementId: newAnnouncement['id']?.toString(),
            );
          }
        }
      },
    );
  }

  /// Subscribe to real-time notifications
  void subscribeToNotifications() {
    if (collectorId == null) return;

    _notificationsChannel?.unsubscribe();

    debugPrint('📡 Subscribing to notifications for: $collectorId');

    _notificationsChannel = SupabaseService.subscribeToNotifications(
      collectorId!,
      (newNotification) {
        debugPrint('🔔 New notification received: ${newNotification['title']}');

        final exists = notifications.any((n) => n['id'] == newNotification['id']);
        if (!exists) {
          notifications.insert(0, newNotification);
          unreadNotificationsCount++;
          notifyListeners();

          final notificationType = newNotification['type']?.toString().toLowerCase() ?? 'general';
          
          switch (notificationType) {
            case 'schedule':
              NotificationService.showScheduleNotification(
                title: newNotification['title']?.toString() ?? 'New Schedule',
                body: newNotification['message']?.toString() ?? '',
                scheduleId: newNotification['reference_id']?.toString(),
              );
              break;
            case 'violation':
              NotificationService.showViolationNotification(
                title: newNotification['title']?.toString() ?? 'Violation Alert',
                body: newNotification['message']?.toString() ?? '',
                violationId: newNotification['reference_id']?.toString(),
              );
              break;
            case 'announcement':
              NotificationService.showAnnouncementNotification(
                title: newNotification['title']?.toString() ?? 'Announcement',
                body: newNotification['message']?.toString() ?? '',
                announcementId: newNotification['reference_id']?.toString(),
              );
              break;
            case 'collection':
              NotificationService.showCollectionReminder(
                title: newNotification['title']?.toString() ?? 'Collection Reminder',
                body: newNotification['message']?.toString() ?? '',
                scheduleId: newNotification['reference_id']?.toString(),
              );
              break;
            default:
              NotificationService.showNotification(
                title: newNotification['title']?.toString() ?? 'New Notification',
                body: newNotification['message']?.toString() ?? '',
              );
          }
        }
      },
    );
  }

  /// Subscribe to real-time reports/violations
  void subscribeToReports() {
    _reportsChannel?.unsubscribe();

    debugPrint('📡 Subscribing to reports...');

    _reportsChannel = SupabaseService.subscribeToReports(
      (payload) {
        debugPrint('🔔 Report change received: ${payload['event']}');

        final event = payload['event'];
        final newData = payload['new'] as Map<String, dynamic>?;
        final oldData = payload['old'] as Map<String, dynamic>?;

        if (newData != null && newData['collector_id'] == collectorId) {
          if (event == 'INSERT') {
            final exists = violations.any((v) => v['id'] == newData['id']);
            if (!exists) {
              violations.insert(0, newData);
            }
          } else if (event == 'UPDATE') {
            final index = violations.indexWhere((v) => v['id'] == newData['id']);
            if (index != -1) {
              violations[index] = newData;
            }
          }
          notifyListeners();
        }
        
        if (event == 'DELETE' && oldData != null) {
          violations.removeWhere((v) => v['id'] == oldData['id']);
          notifyListeners();
        }
      },
    );
  }

  /// Subscribe to real-time collection logs
  void subscribeToCollectionLogs() {
    _collectionLogsChannel?.unsubscribe();

    debugPrint('📡 Subscribing to collection logs...');

    _collectionLogsChannel = SupabaseService.subscribeToCollectionLogs(
      (payload) {
        debugPrint('🔔 Collection log change received: ${payload['event']}');
        loadLogs();
      },
    );
  }

  /// Initialize real-time subscriptions
  void initializeRealtimeSubscriptions() {
    debugPrint('🔄 Initializing real-time subscriptions for collector...');
    subscribeToSchedules();
    subscribeToAnnouncements();
    subscribeToNotifications();
    subscribeToReports();
    subscribeToCollectionLogs();
    debugPrint('✅ Real-time subscriptions initialized');
  }

  /// Unsubscribe from all channels
  Future<void> unsubscribeAll() async {
    debugPrint('🔄 Unsubscribing from all real-time channels...');

    if (_schedulesChannel != null) {
      await SupabaseService.unsubscribe(_schedulesChannel!);
    }
    if (_announcementsChannel != null) {
      await SupabaseService.unsubscribe(_announcementsChannel!);
    }
    if (_notificationsChannel != null) {
      await SupabaseService.unsubscribe(_notificationsChannel!);
    }
    if (_reportsChannel != null) {
      await SupabaseService.unsubscribe(_reportsChannel!);
    }
    if (_collectionLogsChannel != null) {
      await SupabaseService.unsubscribe(_collectionLogsChannel!);
    }

    _schedulesChannel = null;
    _announcementsChannel = null;
    _notificationsChannel = null;
    _reportsChannel = null;
    _collectionLogsChannel = null;

    debugPrint('✅ All channels unsubscribed');
  }

  // ================= NOTIFICATION MANAGEMENT =================

  /// Mark notification as read
  Future<void> markNotificationAsRead(String notificationId) async {
    try {
      await SupabaseService.markNotificationAsRead(notificationId);

      final index =
          notifications.indexWhere((n) => n['id'] == notificationId);
      if (index != -1) {
        notifications[index]['is_read'] = true;
        unreadNotificationsCount =
            notifications.where((n) => n['is_read'] == false).length;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('❌ Error marking notification as read: $e');
    }
  }

  /// Mark all notifications as read
  Future<void> markAllNotificationsAsRead() async {
    if (collectorId == null) return;

    try {
      await SupabaseService.markAllNotificationsAsRead(
          collectorId!, 'collector');

      for (var notification in notifications) {
        notification['is_read'] = true;
      }
      unreadNotificationsCount = 0;
      notifyListeners();

      debugPrint('✅ All notifications marked as read');
    } catch (e) {
      debugPrint('❌ Error marking all notifications as read: $e');
    }
  }

  // ================= DATA MANAGEMENT =================

  /// Refresh all collector data
  Future<void> refreshData() async {
    debugPrint('🔄 Refreshing collector data...');
    await loadCollectorDashboard();
  }

  /// Clear all local data (for logout)
  Future<void> clearData() async {
    collectorId = null;
    collectorData = null;
    logs = [];
    violations = [];
    schedules = [];
    announcements = [];
    notifications = [];
    unreadNotificationsCount = 0;
    currentLocation = null;
    collectionStats = {};
    violationStats = {};
    _pendingCollectionsCount = 0;
    _pendingViolationsCount = 0;

    // Cancel subscriptions
    _connectivitySubscription?.cancel();
    _pendingCountSubscription?.cancel();
    _syncStatusSubscription?.cancel();

    await unsubscribeAll();
    notifyListeners();
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _pendingCountSubscription?.cancel();
    _syncStatusSubscription?.cancel();
    unsubscribeAll();
    super.dispose();
  }
}