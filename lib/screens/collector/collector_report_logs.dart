// lib/screens/collector/collector_report_logs.dart

import 'dart:async';
import 'package:flutter/material.dart';
// ignore: unused_import
import 'package:supabase_flutter/supabase_flutter.dart';

// Services
import 'package:trash_point/core/services/supabase_service.dart';
import 'package:trash_point/core/services/connectivity_service.dart';
import 'package:trash_point/core/services/offline_storage_service.dart';
import 'package:trash_point/core/services/sync_service.dart';

class CollectorReportLogs extends StatefulWidget {
  const CollectorReportLogs({super.key});

  @override
  State<CollectorReportLogs> createState() => _CollectorReportLogsState();
}

class _CollectorReportLogsState extends State<CollectorReportLogs> {
  // Services
  final ConnectivityService _connectivityService = ConnectivityService();
  final OfflineStorageService _offlineStorage = OfflineStorageService();
  final SyncService _syncService = SyncService();

  // State
  List<Map<String, dynamic>> _logs = [];
  List<Map<String, dynamic>> _pendingCollections = [];
  List<Map<String, dynamic>> _pendingViolations = [];
  List<Map<String, dynamic>> _allPendingLogs = [];
  bool _loading = true;
  bool _syncing = false;
  bool _isOnline = true;
  int _pendingCount = 0;
  String? _errorMessage;
  
  // Track current user
  String? _currentCollectorId;

  // Subscriptions
  StreamSubscription<bool>? _connectivitySubscription;
  StreamSubscription<SyncStatus>? _syncStatusSubscription;

  @override
  void initState() {
    super.initState();
    _initializeServices();
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _syncStatusSubscription?.cancel();
    super.dispose();
  }

  /// Convert technical errors to user-friendly messages
  String _getReadableErrorMessage(dynamic error) {
    final errorString = error.toString().toLowerCase();
    
    if (errorString.contains('no user is currently set')) {
      return 'Please log in to view your collection logs.';
    }
    
    if (errorString.contains('databasefactory') || 
        errorString.contains('sqflite') ||
        errorString.contains('database')) {
      return 'Unable to access local storage. Please restart the app and try again.';
    }
    
    if (errorString.contains('socketexception') ||
        errorString.contains('connection refused') ||
        errorString.contains('network')) {
      return 'Network error. Please check your internet connection.';
    }
    
    if (errorString.contains('timeout') ||
        errorString.contains('timed out')) {
      return 'Request timed out. Please try again.';
    }
    
    if (errorString.contains('unauthorized') ||
        errorString.contains('authentication') ||
        errorString.contains('401')) {
      return 'Session expired. Please log in again.';
    }
    
    if (errorString.contains('500') ||
        errorString.contains('server error') ||
        errorString.contains('internal')) {
      return 'Server error. Please try again later.';
    }
    
    if (errorString.contains('permission') ||
        errorString.contains('denied')) {
      return 'Permission denied. Please check app permissions.';
    }
    
    return 'Something went wrong. Please try again.';
  }

  // ============================================================
  // Validate and setup current user
  // ============================================================
  Future<bool> _validateAndSetupUser() async {
    _currentCollectorId = SupabaseService.currentUser?.id;
    
    if (_currentCollectorId == null) {
      debugPrint('⚠️ No collector ID found');
      return false;
    }
    
    debugPrint('👤 Current collector ID: $_currentCollectorId');
    
    // Ensure offline storage has the correct user set
    if (_offlineStorage.currentUserId != _currentCollectorId) {
      debugPrint('🔄 Setting offline storage user to: $_currentCollectorId');
      _offlineStorage.setCurrentUser(_currentCollectorId!);
    }
    
    // Ensure sync service has the correct user set
    if (_syncService.currentUserId != _currentCollectorId) {
      debugPrint('🔄 Setting sync service user to: $_currentCollectorId');
      _syncService.setCurrentUser(_currentCollectorId!);
    }
    
    return true;
  }

  /// Initialize services and load data
  Future<void> _initializeServices() async {
    try {
      // Initialize connectivity
      await _connectivityService.initialize();
      _isOnline = _connectivityService.isConnected;

      // Initialize offline storage
      await _offlineStorage.initialize();
      
      // Initialize sync service
      await _syncService.initialize();

      // Validate and setup user
      if (!await _validateAndSetupUser()) {
        setState(() {
          _loading = false;
          _errorMessage = 'Please log in to view your collection logs.';
        });
        return;
      }

      // Setup listeners
      _setupListeners();

      // Load data
      await _fetchLogs();
    } catch (e) {
      debugPrint('❌ Error initializing services: $e');
      setState(() {
        _loading = false;
        _errorMessage = _getReadableErrorMessage(e);
      });
    }
  }

  /// Setup connectivity and sync listeners
  void _setupListeners() {
    // Listen to connectivity changes
    _connectivitySubscription = _connectivityService.connectionStream.listen(
      (isConnected) {
        setState(() => _isOnline = isConnected);
        
        if (isConnected && _pendingCount > 0) {
          _showSnackBar(
            'Back online! Tap sync to upload $_pendingCount pending item${_pendingCount > 1 ? 's' : ''}.',
            isError: false,
            icon: Icons.wifi,
          );
        }
      },
    );

    // Listen to sync status
    _syncStatusSubscription = _syncService.syncStatusStream.listen(
      (status) {
        setState(() {
          _syncing = status == SyncStatus.syncing;
        });
        
        // Refresh data when sync completes
        if (status == SyncStatus.success || status == SyncStatus.partialSuccess) {
          _fetchLogs();
        }
      },
    );
  }

  // ============================================================
  // ✅ FIXED: Fetch logs - Now properly combines collections AND violations
  // ============================================================
  Future<void> _fetchLogs() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      // Validate user before fetching
      if (!await _validateAndSetupUser()) {
        setState(() {
          _loading = false;
          _errorMessage = 'Please log in to view your collection logs.';
        });
        return;
      }

      debugPrint('═══════════════════════════════════════');
      debugPrint('📊 FETCHING LOGS FOR USER: $_currentCollectorId');
      debugPrint('═══════════════════════════════════════');

      // ============================================================
      // ✅ FIXED: Properly fetch and combine both pending types
      // ============================================================
      try {
        // Fetch pending collections
        _pendingCollections = await _offlineStorage.getPendingCollections();
        debugPrint('📦 Found ${_pendingCollections.length} pending collections');
        
        // Fetch pending violations
        _pendingViolations = await _offlineStorage.getPendingViolations();
        debugPrint('⚠️ Found ${_pendingViolations.length} pending violations');
        
        // ✅ FIX: Explicitly type the Map to avoid Set interpretation
        // Convert pending collections with type identifier
        final List<Map<String, dynamic>> mappedCollections = _pendingCollections.map((log) {
          return <String, dynamic>{
            ...log,
            'log_type': 'collection',
          };
        }).toList();
        
        // Convert pending violations with type identifier
        final List<Map<String, dynamic>> mappedViolations = _pendingViolations.map((log) {
          return <String, dynamic>{
            ...log,
            'log_type': 'violation',
          };
        }).toList();
        
        // Combine both lists
        _allPendingLogs = [...mappedCollections, ...mappedViolations];
        
        // Sort by timestamp (newest first)
        _allPendingLogs.sort((a, b) {
          final aTime = DateTime.tryParse(a['timestamp']?.toString() ?? '') ?? DateTime.now();
          final bTime = DateTime.tryParse(b['timestamp']?.toString() ?? '') ?? DateTime.now();
          return bTime.compareTo(aTime);
        });
        
        // Update total pending count
        _pendingCount = _allPendingLogs.length;
        
        debugPrint('📊 Total pending items: $_pendingCount');
        debugPrint('   - Collections: ${_pendingCollections.length}');
        debugPrint('   - Violations: ${_pendingViolations.length}');
        
      } catch (storageError) {
        debugPrint('⚠️ Could not load pending logs: $storageError');
        _pendingCollections = [];
        _pendingViolations = [];
        _allPendingLogs = [];
        _pendingCount = 0;
      }

      if (_isOnline) {
        // Fetch from Supabase
        final response = await SupabaseService.fetchCollectionLogs(
          collectorId: _currentCollectorId!,
        );

        setState(() {
          _logs = List<Map<String, dynamic>>.from(response);
          _loading = false;
        });

        debugPrint('✅ Loaded ${_logs.length} synced logs from server');
      } else {
        debugPrint('📴 Offline - showing only pending logs');
        setState(() {
          _logs = [];
          _loading = false;
        });
        
        if (_allPendingLogs.isEmpty) {
          _showSnackBar(
            'You\'re offline. Connect to the internet to view your logs.',
            isError: false,
            icon: Icons.cloud_off,
          );
        }
      }
      
      debugPrint('═══════════════════════════════════════');
      
    } catch (e) {
      debugPrint('❌ Error fetching logs: $e');
      
      final friendlyMessage = _getReadableErrorMessage(e);
      
      setState(() {
        _loading = false;
        _errorMessage = friendlyMessage;
      });
      
      if (mounted) {
        _showSnackBar(friendlyMessage, isError: true, icon: Icons.error_outline);
      }
    }
  }

  /// Sync pending logs with server
  Future<void> _syncLogs() async {
    if (!_isOnline) {
      _showSnackBar(
        'No internet connection. Please try again when online.',
        isError: true,
        icon: Icons.wifi_off,
      );
      return;
    }

    if (_pendingCount == 0) {
      _showSnackBar(
        'No pending items to sync.',
        isError: false,
        icon: Icons.check_circle_outline,
      );
      return;
    }

    // Validate user before syncing
    if (!await _validateAndSetupUser()) {
      _showSnackBar(
        'Please log in to sync your data.',
        isError: true,
        icon: Icons.person_off,
      );
      return;
    }

    setState(() => _syncing = true);

    _showSnackBar(
      'Syncing $_pendingCount item${_pendingCount > 1 ? 's' : ''}...',
      isError: false,
      icon: Icons.sync,
      duration: const Duration(seconds: 1),
    );

    try {
      // Use SyncService to sync all pending data
      final result = await _syncService.syncAll();

      if (!mounted) return;

      if (result.totalSynced > 0) {
        _showSnackBar(
          'Successfully synced ${result.totalSynced} item${result.totalSynced > 1 ? 's' : ''}! ✅',
          isError: false,
          icon: Icons.cloud_done,
        );
      }

      if (result.hasFailures) {
        _showSnackBar(
          '${result.totalFailed} item${result.totalFailed > 1 ? 's' : ''} failed to sync. Will retry later.',
          isError: true,
          icon: Icons.error_outline,
        );
      }
      
      // Handle no user set error
      if (result.noUserSet) {
        _showSnackBar(
          'Please log in to sync your data.',
          isError: true,
          icon: Icons.person_off,
        );
      }

      // Refresh the data after sync
      await _fetchLogs();
    } catch (e) {
      debugPrint('❌ Sync error: $e');
      
      if (mounted) {
        _showSnackBar(
          _getReadableErrorMessage(e),
          isError: true,
          icon: Icons.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _syncing = false);
      }
    }
  }

  /// Show snackbar helper
  void _showSnackBar(
    String message, {
    bool isError = false,
    IconData? icon,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 10),
            ],
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError ? Colors.red.shade600 : Colors.green.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: duration,
      ),
    );
  }

  /// Get resident name from log
  String _getResidentName(Map<String, dynamic> log) {
    try {
      final qrCodes = log['qr_codes'];
      if (qrCodes != null && qrCodes is Map) {
        final residents = qrCodes['residents'];
        if (residents != null && residents is Map) {
          return residents['name']?.toString() ?? 'Unknown Resident';
        }
      }
      
      final residents = log['residents'];
      if (residents != null && residents is Map) {
        return residents['name']?.toString() ?? 'Unknown Resident';
      }
      
      if (log['resident_name'] != null) {
        return log['resident_name'].toString();
      }
      
      return 'Unknown Resident';
    } catch (e) {
      return 'Unknown Resident';
    }
  }

  /// Get trash type from log
  String _getTrashType(Map<String, dynamic> log) {
    try {
      final qrCodes = log['qr_codes'];
      if (qrCodes != null && qrCodes is Map) {
        return qrCodes['trash_type']?.toString() ?? log['trash_type']?.toString() ?? 'Unknown Type';
      }
      
      if (log['trash_type'] != null) {
        return log['trash_type'].toString();
      }
      
      return 'Unknown Type';
    } catch (e) {
      return 'Unknown Type';
    }
  }

  /// Get color based on trash type
  Color _getTrashTypeColor(String trashType) {
    switch (trashType.toLowerCase()) {
      case 'biodegradable':
        return Colors.green;
      case 'non-biodegradable':
        return Colors.blue;
      case 'recyclable':
        return Colors.orange;
      case 'hazardous':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  /// Get icon based on trash type
  IconData _getTrashTypeIcon(String trashType) {
    switch (trashType.toLowerCase()) {
      case 'biodegradable':
        return Icons.eco;
      case 'non-biodegradable':
        return Icons.delete_outline;
      case 'recyclable':
        return Icons.recycling;
      case 'hazardous':
        return Icons.warning_amber;
      default:
        return Icons.help_outline;
    }
  }

  /// Format timestamp
  String _formatTimestamp(String timestamp) {
    try {
      final dt = DateTime.parse(timestamp).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);

      if (diff.inMinutes < 1) {
        return 'Just now';
      } else if (diff.inMinutes < 60) {
        return '${diff.inMinutes}m ago';
      } else if (diff.inHours < 24) {
        return '${diff.inHours}h ago';
      } else if (diff.inDays < 7) {
        return '${diff.inDays}d ago';
      } else {
        return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      }
    } catch (e) {
      return timestamp;
    }
  }

  // ============================================================
  // Build pending log card - Handles both types
  // ============================================================
  Widget _buildPendingLogCard(Map<String, dynamic> log) {
    final trashType = log['trash_type']?.toString() ?? 'Unknown';
    final trashColor = _getTrashTypeColor(trashType);
    final trashIcon = _getTrashTypeIcon(trashType);
    final location = log['location']?.toString() ?? 'Unknown Location';
    final timestamp = log['timestamp']?.toString() ?? DateTime.now().toIso8601String();
    
    // Determine log type
    final logType = log['log_type']?.toString() ?? 'collection';
    final isViolation = logType == 'violation';
    
    // Get description for violations
    final description = log['description']?.toString() ?? '';

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isViolation ? Colors.red.shade200 : Colors.orange.shade200, 
          width: 1,
        ),
      ),
      color: isViolation ? Colors.red.shade50 : Colors.orange.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            // Trash type icon
            CircleAvatar(
              backgroundColor: trashColor.withOpacity(0.15),
              radius: 24,
              child: Icon(trashIcon, color: trashColor, size: 24),
            ),
            const SizedBox(width: 12),
            
            // Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Pending badge with type indicator
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.cloud_off,
                              size: 12,
                              color: Colors.orange.shade700,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Pending Sync',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.orange.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Type badge (Collection or Violation)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isViolation ? Colors.red.shade100 : Colors.green.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isViolation ? 'Violation' : 'Collection',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isViolation ? Colors.red.shade700 : Colors.green.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  
                  // Trash type
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: trashColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: trashColor.withOpacity(0.3)),
                    ),
                    child: Text(
                      trashType,
                      style: TextStyle(
                        color: trashColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  
                  // Show description for violations
                  if (isViolation && description.isNotEmpty) ...[
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                  ],
                  
                  // Location
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: Colors.grey.shade600,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          location,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  
                  // Timestamp
                  Text(
                    _formatTimestamp(timestamp),
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
            ),
            
            // Sync waiting icon
            Column(
              children: [
                Icon(
                  Icons.cloud_upload_outlined,
                  color: isViolation ? Colors.red.shade400 : Colors.orange.shade400,
                  size: 28,
                ),
                const SizedBox(height: 4),
                Text(
                  'Waiting',
                  style: TextStyle(
                    fontSize: 10,
                    color: isViolation ? Colors.red.shade600 : Colors.orange.shade600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Build synced log card
  Widget _buildSyncedLogCard(Map<String, dynamic> log, ThemeData theme) {
    final residentName = _getResidentName(log);
    final trashType = _getTrashType(log);
    final trashColor = _getTrashTypeColor(trashType);
    final trashIcon = _getTrashTypeIcon(trashType);
    final timestamp = log['timestamp']?.toString() ?? DateTime.now().toIso8601String();
    final status = log['status']?.toString() ?? 'collected';

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            // Trash type icon
            CircleAvatar(
              backgroundColor: trashColor.withOpacity(0.15),
              radius: 24,
              child: Icon(trashIcon, color: trashColor, size: 24),
            ),
            const SizedBox(width: 12),
            
            // Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Resident Name
                  Text(
                    residentName,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  
                  // Trash Type Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: trashColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: trashColor.withOpacity(0.3)),
                    ),
                    child: Text(
                      trashType,
                      style: TextStyle(
                        color: trashColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  
                  // Timestamp
                  Text(
                    _formatTimestamp(timestamp),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            
            // Status and sync indicator
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Status Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: status == 'collected'
                        ? Colors.green.withOpacity(0.1)
                        : Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status.isNotEmpty 
                        ? status.substring(0, 1).toUpperCase() + status.substring(1)
                        : 'Unknown',
                    style: TextStyle(
                      color: status == 'collected'
                          ? Colors.green
                          : Colors.orange,
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                
                // Synced indicator
                const Icon(
                  Icons.cloud_done_outlined,
                  color: Colors.green,
                  size: 20,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Build empty state with error handling
  Widget _buildEmptyState(ThemeData theme) {
    final bool hasError = _errorMessage != null;
    
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            hasError ? Icons.error_outline : Icons.inbox_outlined,
            size: 64,
            color: hasError ? Colors.red.shade300 : Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            hasError ? 'Oops! Something went wrong' : 'No collection logs found.',
            style: theme.textTheme.titleMedium?.copyWith(
              color: hasError ? Colors.red.shade600 : Colors.grey.shade600,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              hasError 
                  ? _errorMessage! 
                  : 'Start scanning QR codes to see logs here.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: hasError ? Colors.red.shade400 : Colors.grey.shade500,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _fetchLogs,
            icon: const Icon(Icons.refresh),
            label: Text(hasError ? 'Try Again' : 'Refresh'),
            style: ElevatedButton.styleFrom(
              backgroundColor: hasError ? Colors.red.shade600 : Colors.green.shade600,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
          
          if (hasError) ...[
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Row(
                      children: [
                        Icon(Icons.help_outline, color: Colors.blue),
                        SizedBox(width: 8),
                        Text('Need Help?'),
                      ],
                    ),
                    content: const Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Try these steps:'),
                        SizedBox(height: 12),
                        Text('1. Check your internet connection'),
                        Text('2. Close and reopen the app'),
                        Text('3. Make sure you\'re logged in'),
                        Text('4. Contact support if the issue persists'),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                );
              },
              icon: Icon(Icons.help_outline, size: 18, color: Colors.grey.shade600),
              label: Text(
                'Need help?',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Build connection status banner
  Widget _buildConnectionBanner() {
    if (_isOnline) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      color: Colors.orange.shade600,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.cloud_off, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          const Text(
            'Offline Mode',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (_pendingCount > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.3),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$_pendingCount pending',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // Build pending section header with counts
  // ============================================================
  Widget _buildPendingSectionHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.cloud_upload_outlined,
              color: Colors.orange.shade700,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              'Pending Sync ($_pendingCount)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.orange.shade700,
              ),
            ),
          ],
        ),
        // Show breakdown of collections vs violations
        if (_pendingCollections.isNotEmpty || _pendingViolations.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 28, top: 4),
            child: Row(
              children: [
                if (_pendingCollections.isNotEmpty)
                  _buildCountChip(
                    '${_pendingCollections.length} Collection${_pendingCollections.length > 1 ? 's' : ''}',
                    Colors.green,
                  ),
                if (_pendingCollections.isNotEmpty && _pendingViolations.isNotEmpty)
                  const SizedBox(width: 8),
                if (_pendingViolations.isNotEmpty)
                  _buildCountChip(
                    '${_pendingViolations.length} Violation${_pendingViolations.length > 1 ? 's' : ''}',
                    Colors.red,
                  ),
              ],
            ),
          ),
      ],
    );
  }

  // Helper widget for count chips
  Widget _buildCountChip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasData = _logs.isNotEmpty || _allPendingLogs.isNotEmpty;

    return Scaffold(
      body: Column(
        children: [
          // Offline banner
          _buildConnectionBanner(),
          
          // Main content
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _fetchLogs,
                    child: !hasData
                        ? ListView(
                            children: [
                              SizedBox(
                                height: MediaQuery.of(context).size.height * 0.7,
                                child: _buildEmptyState(theme),
                              ),
                            ],
                          )
                        : ListView(
                            padding: const EdgeInsets.all(16.0),
                            children: [
                              // Pending logs section - now shows all pending
                              if (_allPendingLogs.isNotEmpty) ...[
                                _buildPendingSectionHeader(),
                                const SizedBox(height: 8),
                                // Use _allPendingLogs instead of _pendingLogs
                                ..._allPendingLogs.map((log) => _buildPendingLogCard(log)),
                                const SizedBox(height: 16),
                                const Divider(),
                                const SizedBox(height: 8),
                              ],
                              
                              // Synced logs section
                              if (_logs.isNotEmpty) ...[
                                Row(
                                  children: [
                                    Icon(
                                      Icons.cloud_done_outlined,
                                      color: Colors.green.shade700,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Synced Logs (${_logs.length})',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ..._logs.map((log) => _buildSyncedLogCard(log, theme)),
                              ],
                              
                              // Bottom padding
                              const SizedBox(height: 80),
                            ],
                          ),
                  ),
          ),
        ],
      ),
      
      // Floating action button for sync
      floatingActionButton: _pendingCount > 0
          ? FloatingActionButton.extended(
              onPressed: _syncing ? null : _syncLogs,
              backgroundColor: _syncing
                  ? Colors.grey
                  : (_isOnline ? Colors.green.shade600 : Colors.orange.shade600),
              icon: _syncing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Icon(_isOnline ? Icons.sync : Icons.cloud_off),
              label: Text(
                _syncing
                    ? 'Syncing...'
                    : (_isOnline ? 'Sync $_pendingCount Item${_pendingCount > 1 ? 's' : ''}' : 'Offline'),
              ),
            )
          : null,
    );
  }
}