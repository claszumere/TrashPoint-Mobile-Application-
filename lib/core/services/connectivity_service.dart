// lib/core/services/connectivity_service.dart

import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

/// Service to monitor network connectivity status
class ConnectivityService {
  static final ConnectivityService _instance = ConnectivityService._internal();
  factory ConnectivityService() => _instance;
  ConnectivityService._internal();

  final Connectivity _connectivity = Connectivity();
  
  // Stream controller for connectivity status
  final StreamController<bool> _connectionStatusController = 
      StreamController<bool>.broadcast();
  
  Stream<bool> get connectionStream => _connectionStatusController.stream;
  
  bool _isConnected = false; // ✅ FIXED: Default to false, not true
  bool get isConnected => _isConnected;
  
  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  
  // ✅ NEW: Debounce timer to prevent rapid status changes
  Timer? _debounceTimer;

  /// Initialize the connectivity service
  Future<void> initialize() async {
    if (_isInitialized) return;
    
    debugPrint('🔄 Initializing ConnectivityService...');
    
    // Check initial connectivity
    await checkConnection();
    
    // Listen for connectivity changes
    _subscription = _connectivity.onConnectivityChanged.listen(
      (List<ConnectivityResult> results) async {
        debugPrint('📡 Connectivity change detected: $results');
        
        // ✅ FIXED: Debounce rapid changes
        _debounceTimer?.cancel();
        _debounceTimer = Timer(const Duration(milliseconds: 500), () async {
          await _updateConnectionStatus(results);
        });
      },
    );
    
    _isInitialized = true;
    debugPrint('✅ ConnectivityService initialized (connected: $_isConnected)');
  }

  /// ✅ NEW: Public method to force check connection
  /// This is what SyncService calls before syncing
  Future<bool> checkConnection() async {
    debugPrint('🔍 Checking connection...');
    
    try {
      final results = await _connectivity.checkConnectivity();
      debugPrint('📡 Connectivity results: $results');
      
      bool hasNetworkConnection = false;
      
      // Check if any connection type is available
      for (var result in results) {
        if (result != ConnectivityResult.none) {
          hasNetworkConnection = true;
          break;
        }
      }
      
      if (!hasNetworkConnection) {
        debugPrint('📴 No network connection available');
        _updateStatus(false);
        return false;
      }
      
      // Verify actual internet access
      final hasInternet = await _hasInternetAccess();
      _updateStatus(hasInternet);
      
      return hasInternet;
    } catch (e) {
      debugPrint('❌ Error checking connection: $e');
      _updateStatus(false);
      return false;
    }
  }

  /// ✅ RENAMED: Keep old method name for backward compatibility
  Future<bool> checkConnectivity() async {
    return await checkConnection();
  }

  /// Update connection status based on connectivity results
  Future<void> _updateConnectionStatus(List<ConnectivityResult> results) async {
    debugPrint('🔄 Updating connection status...');
    
    bool hasNetworkConnection = false;
    
    // Check if any connection type is available
    for (var result in results) {
      if (result != ConnectivityResult.none) {
        hasNetworkConnection = true;
        debugPrint('📶 Network type: $result');
        break;
      }
    }
    
    if (!hasNetworkConnection) {
      debugPrint('📴 No network connection');
      _updateStatus(false);
      return;
    }
    
    // Verify actual internet access
    final hasInternet = await _hasInternetAccess();
    _updateStatus(hasInternet);
  }

  /// ✅ NEW: Centralized status update method
  void _updateStatus(bool connected) {
    final statusChanged = _isConnected != connected;
    _isConnected = connected;
    
    // ✅ FIXED: Always notify on status change
    if (statusChanged) {
      debugPrint(connected 
          ? '🌐 Status changed: CONNECTED' 
          : '📴 Status changed: DISCONNECTED');
      
      if (!_connectionStatusController.isClosed) {
        _connectionStatusController.add(_isConnected);
      }
    } else {
      debugPrint('📡 Status unchanged: ${connected ? "CONNECTED" : "DISCONNECTED"}');
    }
  }

  /// Verify actual internet access by pinging reliable servers
  Future<bool> _hasInternetAccess() async {
    debugPrint('🌐 Verifying internet access...');
    
    // ✅ IMPROVED: Try multiple servers for reliability
    final servers = ['google.com', 'cloudflare.com', '8.8.8.8'];
    
    for (final server in servers) {
      try {
        final result = await InternetAddress.lookup(server)
            .timeout(const Duration(seconds: 3));
        
        if (result.isNotEmpty && result[0].rawAddress.isNotEmpty) {
          debugPrint('✅ Internet access verified via $server');
          return true;
        }
      } on SocketException catch (_) {
        debugPrint('⚠️ Failed to reach $server (SocketException)');
        continue;
      } on TimeoutException catch (_) {
        debugPrint('⚠️ Failed to reach $server (Timeout)');
        continue;
      } catch (e) {
        debugPrint('⚠️ Failed to reach $server: $e');
        continue;
      }
    }
    
    debugPrint('❌ No internet access - all servers unreachable');
    return false;
  }

  /// ✅ NEW: Force refresh and get current status
  Future<bool> refresh() async {
    debugPrint('🔄 Force refreshing connectivity...');
    return await checkConnection();
  }

  /// Check if connected and return status with callback
  Future<void> checkAndNotify({
    required Function() onConnected,
    required Function() onDisconnected,
  }) async {
    final connected = await checkConnection();
    if (connected) {
      onConnected();
    } else {
      onDisconnected();
    }
  }

  /// ✅ NEW: Wait for connection (useful for sync retry)
  Future<bool> waitForConnection({
    Duration timeout = const Duration(seconds: 30),
    Duration checkInterval = const Duration(seconds: 2),
  }) async {
    debugPrint('⏳ Waiting for connection (timeout: ${timeout.inSeconds}s)...');
    
    final stopwatch = Stopwatch()..start();
    
    while (stopwatch.elapsed < timeout) {
      if (await checkConnection()) {
        debugPrint('✅ Connection established after ${stopwatch.elapsed.inSeconds}s');
        return true;
      }
      await Future.delayed(checkInterval);
    }
    
    debugPrint('❌ Connection timeout after ${timeout.inSeconds}s');
    return false;
  }

  /// Dispose the service
  void dispose() {
    _debounceTimer?.cancel();
    _subscription?.cancel();
    if (!_connectionStatusController.isClosed) {
      _connectionStatusController.close();
    }
    _isInitialized = false;
    debugPrint('🔴 ConnectivityService disposed');
  }
}