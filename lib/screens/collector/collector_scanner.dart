// lib/screens/collector/collector_scanner.dart

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/offline_storage_service.dart';
import '../../core/services/sync_service.dart';
import '../../models/pending_scan_model.dart';

class CollectorScanner extends StatefulWidget {
  const CollectorScanner({super.key});

  @override
  State<CollectorScanner> createState() => _CollectorScannerState();
}

class _CollectorScannerState extends State<CollectorScanner>
    with SingleTickerProviderStateMixin {
  final MobileScannerController _cameraController = MobileScannerController(
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  bool _hasScanned = false;
  bool _isProcessing = false;
  bool _torchEnabled = false;
  String? _lastScannedCode;

  // Animation
  late AnimationController _animationController;
  late Animation<double> _animation;

  // Offline sync services and state
  final ConnectivityService _connectivityService = ConnectivityService();
  final OfflineStorageService _offlineStorage = OfflineStorageService();
  final SyncService _syncService = SyncService();
  
  bool _isOnline = true;
  int _pendingCount = 0;
  StreamSubscription<bool>? _connectivitySubscription;
  StreamSubscription<int>? _pendingCountSubscription;
  String? _currentCollectorId;

  // ✅ MULTI-SELECT: Define trash type options (individual types only, "All Types" handled separately)
  static const List<Map<String, dynamic>> _individualTrashTypes = [
    {
      'label': 'Biodegradable',
      'icon': Icons.eco,
      'color': Color(0xFF22C55E),
    },
    {
      'label': 'Non-Biodegradable',
      'icon': Icons.delete_outline,
      'color': Color(0xFF3B82F6),
    },
    {
      'label': 'Recyclable',
      'icon': Icons.recycling,
      'color': Color(0xFFF97316),
    },
    {
      'label': 'Hazardous',
      'icon': Icons.warning_amber,
      'color': Color(0xFFEF4444),
    },
  ];

  // ✅ MULTI-SELECT: "All Types" option definition
  static const Map<String, dynamic> _allTypesOption = {
    'label': 'All Types',
    'icon': Icons.all_inclusive,
    'color': Color(0xFF9333EA),
  };

  // ✅ MULTI-SELECT: Get all individual type labels for easy reference
  static List<String> get _allIndividualTypeLabels =>
      _individualTrashTypes.map((e) => e['label'] as String).toList();

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _checkLocationPermission();
    _initializeOfflineServices();
  }

  Future<void> _initializeOfflineServices() async {
    try {
      debugPrint('🔄 Initializing offline services for scanner...');
      
      _currentCollectorId = SupabaseService.currentUser?.id;
      
      if (_currentCollectorId == null) {
        debugPrint('⚠️ No collector logged in!');
        return;
      }
      
      debugPrint('👤 Current collector ID: $_currentCollectorId');
      
      await _connectivityService.initialize();
      await _offlineStorage.initialize();
      
      if (_offlineStorage.currentUserId != _currentCollectorId) {
        debugPrint('🔄 Setting offline storage user to: $_currentCollectorId');
        _offlineStorage.setCurrentUser(_currentCollectorId!);
      }
      
      await _syncService.initialize();
      
      if (_syncService.currentUserId != _currentCollectorId) {
        debugPrint('🔄 Setting sync service user to: $_currentCollectorId');
        _syncService.setCurrentUser(_currentCollectorId!);
      }
      
      _isOnline = _connectivityService.isConnected;
      _pendingCount = await _syncService.getPendingCount();
      
      _connectivitySubscription = _connectivityService.connectionStream.listen(
        (isConnected) {
          setState(() => _isOnline = isConnected);
          if (isConnected) {
            _showSnackBar('Back online! Syncing pending items...', isError: false);
            _autoSyncOnReconnect();
          } else {
            _showSnackBar('You are offline. Data will sync when connected.', isError: true);
          }
        },
      );
      
      _pendingCountSubscription = _syncService.pendingCountStream.listen(
        (count) {
          setState(() => _pendingCount = count);
        },
      );
      
      if (mounted) setState(() {});
      
      debugPrint('✅ Offline services initialized');
      debugPrint('   Online: $_isOnline');
      debugPrint('   Pending items for user $_currentCollectorId: $_pendingCount');
    } catch (e) {
      debugPrint('❌ Error initializing offline services: $e');
    }
  }

  Future<void> _autoSyncOnReconnect() async {
    if (_pendingCount > 0 && _isOnline) {
      debugPrint('🔄 Auto-syncing $_pendingCount pending items...');
      final result = await _syncService.syncAll();
      if (result.totalSynced > 0) {
        _showSnackBar('Synced ${result.totalSynced} items!', isError: false);
      }
    }
  }

  Future<bool> _validateOfflineUser() async {
    final collectorId = SupabaseService.currentUser?.id;
    
    if (collectorId == null) {
      debugPrint('❌ No user logged in');
      return false;
    }
    
    _currentCollectorId = collectorId;
    
    if (_offlineStorage.currentUserId != collectorId) {
      debugPrint('⚠️ Offline storage user mismatch!');
      debugPrint('   Expected: $collectorId');
      debugPrint('   Current: ${_offlineStorage.currentUserId}');
      debugPrint('   Updating offline storage user...');
      _offlineStorage.setCurrentUser(collectorId);
    }
    
    if (_syncService.currentUserId != collectorId) {
      debugPrint('⚠️ Sync service user mismatch, updating...');
      _syncService.setCurrentUser(collectorId);
    }
    
    return true;
  }

  String _getValidatedCollectorId(String providedId) {
    final currentId = SupabaseService.currentUser?.id;
    
    if (currentId == null) {
      debugPrint('⚠️ No current user, using provided ID: $providedId');
      return providedId;
    }
    
    if (currentId != providedId) {
      debugPrint('⚠️ Collector ID mismatch!');
      debugPrint('   Provided: $providedId');
      debugPrint('   Current user: $currentId');
      debugPrint('   Using current user ID to prevent data leakage');
      return currentId;
    }
    
    return providedId;
  }

  @override
  void dispose() {
    _cameraController.dispose();
    _animationController.dispose();
    _connectivitySubscription?.cancel();
    _pendingCountSubscription?.cancel();
    super.dispose();
  }

  Future<void> _checkLocationPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showSnackBar('Location services are disabled', isError: true);
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        _showSnackBar('Location permission denied', isError: true);
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      _showSnackBar('Location permission permanently denied', isError: true);
      return;
    }
  }

  Future<Position?> _getCurrentLocation() async {
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
    } catch (e) {
      debugPrint('❌ Error getting location: $e');
      return null;
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_hasScanned || _isProcessing) return;

    final Barcode? barcode = capture.barcodes.firstOrNull;
    if (barcode != null && barcode.rawValue != null) {
      final String code = barcode.rawValue!;

      if (_lastScannedCode == code) return;

      setState(() {
        _hasScanned = true;
        _lastScannedCode = code;
      });

      _processScannedCode(code);
    }
  }

  Future<void> _processScannedCode(String qrCode) async {
    setState(() => _isProcessing = true);

    try {
      debugPrint('🔍 Processing QR code: $qrCode');
      debugPrint('   Online status: $_isOnline');
      debugPrint('   Current collector: $_currentCollectorId');

      if (!await _validateOfflineUser()) {
        _showSnackBar('Error: Please log in to scan', isError: true);
        _resetScanner();
        return;
      }

      Map<String, dynamic>? qrData = _parseQRCode(qrCode);

      if (qrData == null) {
        debugPrint('📡 QR is plain text, looking up resident...');
        qrData = await _lookupResidentByQRCode(qrCode);
      }

      if (qrData == null) {
        debugPrint('⚠️ Resident not found for QR code: $qrCode');
        qrData = {'qr_code': qrCode};
      } else {
        debugPrint('✅ Resident found: ${qrData['name']} (ID: ${qrData['id']})');
      }

      final position = await _getCurrentLocation();

      if (!mounted) return;

      _showActionSelectionDialog(
        qrCode: qrCode,
        qrData: qrData,
        position: position,
      );
    } catch (e) {
      debugPrint('❌ Error processing QR code: $e');
      _showSnackBar('Error processing QR code', isError: true);
      _resetScanner();
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Map<String, dynamic>? _parseQRCode(String qrCode) {
    try {
      final decoded = json.decode(qrCode);
      if (decoded is Map<String, dynamic>) {
        debugPrint('✅ QR code is valid JSON');
        return decoded;
      }
      return null;
    } catch (e) {
      debugPrint('ℹ️ QR code is plain text (not JSON)');
      return null;
    }
  }

  Future<Map<String, dynamic>?> _lookupResidentByQRCode(String qrCode) async {
    try {
      debugPrint('🔍 Looking up resident with QR code: $qrCode');

      if (!_isOnline) {
        debugPrint('📴 Offline - checking local cache...');
        final cachedResident = await _offlineStorage.getCachedResidentByQRCode(qrCode);
        
        if (cachedResident != null) {
          debugPrint('✅ Found cached resident: ${cachedResident['name']}');
          return {
            'id': cachedResident['id'],
            'resident_id': cachedResident['id'],
            'name': cachedResident['name'],
            'resident_name': cachedResident['name'],
            'email': cachedResident['email'],
            'phone': cachedResident['phone'],
            'address': cachedResident['address'],
            'qr_code': cachedResident['qr_code'],
            'is_cached': true,
          };
        }
        
        debugPrint('⚠️ No cached resident found');
        return null;
      }

      final response = await SupabaseService.getResidentByQRCode(qrCode);

      if (response != null) {
        debugPrint('✅ Found resident: ${response['name']}');
        
        await _offlineStorage.cacheResident(response);
        debugPrint('📦 Resident cached for offline use');
        
        return {
          'id': response['id'],
          'resident_id': response['id'],
          'name': response['name'],
          'resident_name': response['name'],
          'email': response['email'],
          'phone': response['phone'],
          'address': response['address'],
          'qr_code': response['qr_code'],
        };
      }

      debugPrint('⚠️ No resident found with this QR code');
      return null;
    } catch (e) {
      debugPrint('❌ Error looking up resident: $e');
      
      debugPrint('📴 Falling back to cache...');
      final cachedResident = await _offlineStorage.getCachedResidentByQRCode(qrCode);
      if (cachedResident != null) {
        debugPrint('✅ Found cached resident: ${cachedResident['name']}');
        return {
          'id': cachedResident['id'],
          'resident_id': cachedResident['id'],
          'name': cachedResident['name'],
          'resident_name': cachedResident['name'],
          'email': cachedResident['email'],
          'phone': cachedResident['phone'],
          'address': cachedResident['address'],
          'qr_code': cachedResident['qr_code'],
          'is_cached': true,
        };
      }
      
      return null;
    }
  }

  void _showActionSelectionDialog({
    required String qrCode,
    Map<String, dynamic>? qrData,
    Position? position,
  }) {
    final String? residentId = qrData?['id']?.toString() ?? qrData?['resident_id']?.toString();
    final String? residentName = qrData?['name'] ?? qrData?['resident_name'];
    final String? residentAddress = qrData?['address'];
    final bool isCached = qrData?['is_cached'] == true;

    debugPrint('📋 Action Dialog - Resident ID: $residentId, Name: $residentName');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Offline indicator banner
                if (!_isOnline)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade300),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.cloud_off, color: Colors.orange.shade700, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Offline Mode - Data will sync when connected',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.orange.shade800,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.qr_code_scanner_rounded,
                        color: Colors.green.shade700,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'QR Code Scanned!',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            residentName != null 
                                ? (isCached ? 'Resident found (cached)' : 'Resident found')
                                : 'Choose an action',
                            style: TextStyle(
                              fontSize: 14,
                              color: residentName != null ? Colors.green.shade600 : Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: residentName != null ? Colors.green.shade500 : Colors.orange.shade500,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        residentName != null ? Icons.check : Icons.warning_amber,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Resident Info Card
                if (residentName != null || residentAddress != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blue.shade100),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.person_outline,
                                color: Colors.blue.shade700, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'Resident Information',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.blue.shade700,
                              ),
                            ),
                            const Spacer(),
                            if (residentId != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isCached ? Colors.orange.shade100 : Colors.green.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (isCached) ...[
                                      Icon(Icons.cached, size: 12, color: Colors.orange.shade700),
                                      const SizedBox(width: 4),
                                    ],
                                    Text(
                                      isCached ? 'Cached' : 'Verified',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: isCached ? Colors.orange.shade700 : Colors.green.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (residentName != null)
                          _buildInfoRow(Icons.badge_outlined, 'Name', residentName),
                        if (residentAddress != null)
                          _buildInfoRow(Icons.location_on_outlined, 'Address', residentAddress),
                        if (qrData?['phone'] != null)
                          _buildInfoRow(Icons.phone_outlined, 'Phone', qrData!['phone']),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.orange.shade100),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber, color: Colors.orange.shade700),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Resident not found in system. You can still proceed with the action.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.orange.shade800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                Text(
                  'What would you like to do?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade800,
                  ),
                ),
                const SizedBox(height: 16),

                // Option 1: Log Collection
                _buildActionCard(
                  icon: Icons.check_circle_outline,
                  title: 'Log Collection',
                  subtitle: 'Record a successful waste collection',
                  color: Colors.green,
                  onTap: () {
                    Navigator.pop(context);
                    _showCollectionDialog(
                      qrCode: qrCode,
                      qrData: qrData,
                      position: position,
                    );
                  },
                ),
                const SizedBox(height: 12),

                // Option 2: Report Violation
                _buildActionCard(
                  icon: Icons.warning_amber_rounded,
                  title: 'Report Violation',
                  subtitle: 'Report improper waste disposal',
                  color: Colors.red,
                  onTap: () {
                    Navigator.pop(context);
                    _showViolationDialog(
                      qrCode: qrCode,
                      qrData: qrData,
                      position: position,
                    );
                  },
                ),
                const SizedBox(height: 20),

                // Cancel Button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _resetScanner();
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: BorderSide(color: Colors.grey.shade300),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Cancel & Scan Again'),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: color,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // ✅ MULTI-SELECT: Collection Dialog with Multi-Select Trash Types
  // ============================================================
  void _showCollectionDialog({
    required String qrCode,
    Map<String, dynamic>? qrData,
    Position? position,
  }) {
    // ✅ MULTI-SELECT: Changed from String? to Set<String>
    Set<String> selectedTrashTypes = {};
    
    final TextEditingController notesController = TextEditingController();
    final TextEditingController locationController = TextEditingController(
      text: qrData?['address'] ?? 'Current Location',
    );

    final String? residentId = qrData?['id']?.toString() ?? qrData?['resident_id']?.toString();
    final String? residentName = qrData?['name'] ?? qrData?['resident_name'];
    final String? residentAddress = qrData?['address'];

    debugPrint('📝 Collection Dialog - Resident ID: $residentId, Name: $residentName');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            // ✅ MULTI-SELECT: Check if all individual types are selected
            bool allTypesSelected = _allIndividualTypeLabels
                .every((type) => selectedTrashTypes.contains(type));
            
            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Handle bar
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Offline indicator
                    if (!_isOnline)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.orange.shade300),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.cloud_off, color: Colors.orange.shade700, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Offline - Will sync when connected',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.orange.shade800,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.check_circle_outline,
                            color: Colors.green.shade700,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Log Collection',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Confirm collection details',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.green.shade500,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Resident Info
                    if (residentName != null || residentAddress != null)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.blue.shade100),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.person_outline, color: Colors.blue.shade700, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  'Resident Information',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue.shade700,
                                  ),
                                ),
                                const Spacer(),
                                if (residentId != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade100,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Verified',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green.shade700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (residentName != null)
                              _buildInfoRow(Icons.badge_outlined, 'Name', residentName),
                            if (residentAddress != null)
                              _buildInfoRow(Icons.location_on_outlined, 'Address', residentAddress),
                          ],
                        ),
                      ),

                    if (residentName != null || residentAddress != null)
                      const SizedBox(height: 20),

                    // ✅ MULTI-SELECT: Trash Type Selection Label with count
                    Row(
                      children: [
                        Text(
                          'Trash Type *',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (selectedTrashTypes.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.green.shade100,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${selectedTrashTypes.length} selected',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.green.shade700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // ✅ MULTI-SELECT: "All Types" chip first
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        // "All Types" button
                        _buildMultiSelectChip(
                          label: _allTypesOption['label'] as String,
                          icon: _allTypesOption['icon'] as IconData,
                          color: _allTypesOption['color'] as Color,
                          isSelected: allTypesSelected,
                          isAllTypes: true,
                          onTap: () {
                            setModalState(() {
                              if (allTypesSelected) {
                                // Deselect all
                                selectedTrashTypes.clear();
                              } else {
                                // Select all individual types
                                selectedTrashTypes = Set.from(_allIndividualTypeLabels);
                              }
                            });
                          },
                        ),
                        // Individual type chips
                        ..._individualTrashTypes.map((option) {
                          final label = option['label'] as String;
                          final isSelected = selectedTrashTypes.contains(label);
                          return _buildMultiSelectChip(
                            label: label,
                            icon: option['icon'] as IconData,
                            color: option['color'] as Color,
                            isSelected: isSelected,
                            isAllTypes: false,
                            onTap: () {
                              setModalState(() {
                                if (isSelected) {
                                  selectedTrashTypes.remove(label);
                                } else {
                                  selectedTrashTypes.add(label);
                                }
                              });
                            },
                          );
                        }),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Location Field
                    Text(
                      'Location',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: TextField(
                        controller: locationController,
                        decoration: InputDecoration(
                          hintText: 'Enter location',
                          prefixIcon: Icon(Icons.location_on_outlined, color: Colors.green.shade600),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.all(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Notes Field
                    Text(
                      'Notes (Optional)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: TextField(
                        controller: notesController,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: 'Add any notes...',
                          prefixIcon: Padding(
                            padding: const EdgeInsets.only(bottom: 24),
                            child: Icon(Icons.notes_outlined, color: Colors.green.shade600),
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.all(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              _resetScanner();
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              side: BorderSide(color: Colors.grey.shade300),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            // ✅ MULTI-SELECT: Check if set is empty instead of null
                            onPressed: selectedTrashTypes.isEmpty
                                ? null
                                : () async {
                                    Navigator.pop(context);
                                    await _saveCollectionLog(
                                      qrCode: qrCode,
                                      residentId: residentId,
                                      // ✅ MULTI-SELECT: Pass the set of selected types
                                      trashTypes: selectedTrashTypes,
                                      location: locationController.text.trim(),
                                      position: position,
                                      notes: notesController.text.trim(),
                                    );
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green.shade600,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              disabledBackgroundColor: Colors.grey.shade300,
                            ),
                            child: const Text(
                              'Confirm Collection',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ============================================================
  // ✅ MULTI-SELECT: Violation Dialog with Multi-Select Violation Types
  // ============================================================
  void _showViolationDialog({
    required String qrCode,
    Map<String, dynamic>? qrData,
    Position? position,
  }) {
    // ✅ MULTI-SELECT: Changed from String? to Set<String>
    Set<String> selectedViolationTypes = {};
    
    final TextEditingController descriptionController = TextEditingController();
    final TextEditingController locationController = TextEditingController(
      text: qrData?['address'] ?? 'Current Location',
    );
    final TextEditingController binIdController = TextEditingController();

    final String? residentId = qrData?['id']?.toString() ?? qrData?['resident_id']?.toString();
    final String? residentName = qrData?['name'] ?? qrData?['resident_name'];
    final String? residentAddress = qrData?['address'];

    debugPrint('📝 Violation Dialog - Resident ID: $residentId, Name: $residentName');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            // ✅ MULTI-SELECT: Check if all individual types are selected
            bool allTypesSelected = _allIndividualTypeLabels
                .every((type) => selectedViolationTypes.contains(type));
            
            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Handle bar
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Offline indicator
                    if (!_isOnline)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.orange.shade300),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.cloud_off, color: Colors.orange.shade700, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Offline - Will sync when connected',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.orange.shade800,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.warning_amber_rounded,
                            color: Colors.red.shade700,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Report Violation',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Document improper waste disposal',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Resident Info
                    if (residentName != null || residentAddress != null)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.orange.shade100),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.person_outline,
                                    color: Colors.orange.shade700, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  'Violator Information',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.orange.shade700,
                                  ),
                                ),
                                const Spacer(),
                                if (residentId != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.green.shade100,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'ID Linked',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green.shade700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (residentName != null)
                              _buildInfoRow(Icons.badge_outlined, 'Name', residentName),
                            if (residentAddress != null)
                              _buildInfoRow(Icons.location_on_outlined, 'Address', residentAddress),
                          ],
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade100),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, color: Colors.red.shade700),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Resident not identified. Report will be filed without resident link.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.red.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 20),

                    // ✅ MULTI-SELECT: Violation Type Selection Label with count
                    Row(
                      children: [
                        Text(
                          'Violation Type *',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (selectedViolationTypes.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.red.shade100,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${selectedViolationTypes.length} selected',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.red.shade700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // ✅ MULTI-SELECT: Violation type chips
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        // "All Types" button
                        _buildMultiSelectChip(
                          label: _allTypesOption['label'] as String,
                          icon: _allTypesOption['icon'] as IconData,
                          color: _allTypesOption['color'] as Color,
                          isSelected: allTypesSelected,
                          isAllTypes: true,
                          onTap: () {
                            setModalState(() {
                              if (allTypesSelected) {
                                selectedViolationTypes.clear();
                              } else {
                                selectedViolationTypes = Set.from(_allIndividualTypeLabels);
                              }
                            });
                          },
                        ),
                        // Individual type chips
                        ..._individualTrashTypes.map((option) {
                          final label = option['label'] as String;
                          final isSelected = selectedViolationTypes.contains(label);
                          return _buildMultiSelectChip(
                            label: label,
                            icon: option['icon'] as IconData,
                            color: option['color'] as Color,
                            isSelected: isSelected,
                            isAllTypes: false,
                            onTap: () {
                              setModalState(() {
                                if (isSelected) {
                                  selectedViolationTypes.remove(label);
                                } else {
                                  selectedViolationTypes.add(label);
                                }
                              });
                            },
                          );
                        }),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Violation Description
                    Text(
                      'Violation Description *',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText: 'Describe the violation...',
                          hintStyle: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 14,
                          ),
                          prefixIcon: Padding(
                            padding: const EdgeInsets.only(bottom: 48),
                            child: Icon(Icons.description_outlined, color: Colors.red.shade400),
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.all(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Location Field
                    Text(
                      'Location',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: TextField(
                        controller: locationController,
                        decoration: InputDecoration(
                          hintText: 'Enter location',
                          prefixIcon: Icon(Icons.location_on_outlined, color: Colors.red.shade400),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.all(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Bin ID Field
                    Text(
                      'Bin ID (Optional)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: TextField(
                        controller: binIdController,
                        decoration: InputDecoration(
                          hintText: 'Enter bin ID if applicable',
                          prefixIcon: Icon(Icons.delete_outline, color: Colors.red.shade400),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.all(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              _resetScanner();
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              side: BorderSide(color: Colors.grey.shade300),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            // ✅ MULTI-SELECT: Check both conditions
                            onPressed: (selectedViolationTypes.isEmpty || 
                                descriptionController.text.trim().isEmpty)
                                ? null
                                : () async {
                                    Navigator.pop(context);
                                    await _saveViolationReport(
                                      qrCode: qrCode,
                                      residentId: residentId,
                                      // ✅ MULTI-SELECT: Pass the set of selected types
                                      violationTypes: selectedViolationTypes,
                                      description: descriptionController.text.trim(),
                                      location: locationController.text.trim(),
                                      position: position,
                                      binId: binIdController.text.trim(),
                                    );
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red.shade600,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              disabledBackgroundColor: Colors.grey.shade300,
                            ),
                            child: const Text(
                              'Submit Violation Report',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade600,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ✅ MULTI-SELECT: New Multi-Select Chip Widget with Checkmark
  // ============================================================
  Widget _buildMultiSelectChip({
    required String label,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required bool isAllTypes,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.15) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(25),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
          // Special gradient for "All Types" when selected
          gradient: isSelected && isAllTypes
              ? LinearGradient(
                  colors: [
                    // ignore: deprecated_member_use
                    color.withOpacity(0.15),
                    // ignore: deprecated_member_use
                    color.withOpacity(0.25),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ✅ MULTI-SELECT: Show checkmark when selected
            if (isSelected) ...[
              Icon(
                Icons.check_circle,
                size: 16,
                color: color,
              ),
              const SizedBox(width: 6),
            ],
            Icon(
              icon,
              size: 18,
              color: isSelected ? color : Colors.grey.shade600,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                color: isSelected ? color : Colors.grey.shade700,
              ),
            ),
            // Special star indicator for "All Types" when selected
            if (isSelected && isAllTypes) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.star,
                size: 12,
                color: color,
              ),
            ],
          ],
        ),
      ),
    );
  }

    // ============================================================
  // ✅ MULTI-SELECT: Helper to convert Set to JSON string for database
  // ============================================================
  String _trashTypesToJson(Set<String> types) {
    // Convert Set to List and then to JSON string
    return json.encode(types.toList());
  }

  // ✅ MULTI-SELECT: Helper to format types for display
  // ignore: unused_element
  String _formatTypesForDisplay(Set<String> types) {
    if (types.length == _allIndividualTypeLabels.length) {
      return 'All Types';
    }
    return types.join(', ');
  }

  // ============================================================
  // ✅ MULTI-SELECT: Updated Save Collection Log
  // ============================================================
  Future<void> _saveCollectionLog({
    required String qrCode,
    String? residentId,
    required Set<String> trashTypes, // ✅ Changed from String to Set<String>
    required String location,
    Position? position,
    String? notes,
  }) async {
    setState(() => _isProcessing = true);

    try {
      if (!await _validateOfflineUser()) {
        _showSnackBar('Error: User session invalid. Please log in again.', isError: true);
        _resetScanner();
        return;
      }

      var collectorId = SupabaseService.currentUser?.id;

      if (collectorId == null) {
        _showSnackBar('Error: Not logged in', isError: true);
        _resetScanner();
        return;
      }

      collectorId = _getValidatedCollectorId(collectorId);

      final double latitude = position?.latitude ?? 0.0;
      final double longitude = position?.longitude ?? 0.0;
      final String timestamp = DateTime.now().toUtc().toIso8601String();

      // ✅ MULTI-SELECT: Convert Set to JSON string for storage
      final String trashTypesJson = _trashTypesToJson(trashTypes);

      debugPrint('═══════════════════════════════════════');
      debugPrint('📤 SAVING COLLECTION LOG');
      debugPrint('   Online: $_isOnline');
      debugPrint('   Validated Collector ID: $collectorId');
      debugPrint('═══════════════════════════════════════');
      debugPrint('   Resident ID: $residentId');
      debugPrint('   QR Code: $qrCode');
      debugPrint('   Trash Types: $trashTypesJson'); // ✅ Updated log
      debugPrint('   Location: $location');
      debugPrint('   Lat/Lng: $latitude, $longitude');
      debugPrint('═══════════════════════════════════════');

      if (_isOnline) {
        try {
          await SupabaseService.client.from('collection_logs').insert({
            'collector_id': collectorId,
            'resident_id': residentId,
            'qr_code': qrCode,
            'trash_type': trashTypesJson, // ✅ Save as JSON string
            'location': location.isNotEmpty ? location : 'Unknown Location',
            'latitude': latitude,
            'longitude': longitude,
            'status': 'collected',
            'timestamp': timestamp,
            'synced': true,
            'notes': notes?.isNotEmpty == true ? notes : null,
          });

          debugPrint('✅ Collection log saved to Supabase!');

          _showSuccessDialog(savedOffline: false, typesCount: trashTypes.length);
        } catch (e) {
          debugPrint('❌ Failed to save online, saving offline: $e');
          await _saveCollectionOffline(
            collectorId: collectorId,
            residentId: residentId,
            qrCode: qrCode,
            trashTypesJson: trashTypesJson,
            location: location,
            latitude: latitude,
            longitude: longitude,
            notes: notes,
            timestamp: timestamp,
            typesCount: trashTypes.length,
          );
        }
      } else {
        await _saveCollectionOffline(
          collectorId: collectorId,
          residentId: residentId,
          qrCode: qrCode,
          trashTypesJson: trashTypesJson,
          location: location,
          latitude: latitude,
          longitude: longitude,
          notes: notes,
          timestamp: timestamp,
          typesCount: trashTypes.length,
        );
      }
    } catch (e) {
      debugPrint('❌ Error saving collection log: $e');
      _showSnackBar('Failed to save: ${e.toString()}', isError: true);
      _resetScanner();
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // ============================================================
  // ✅ MULTI-SELECT: Updated Save Collection Offline
  // ============================================================
  Future<void> _saveCollectionOffline({
    required String collectorId,
    String? residentId,
    required String qrCode,
    required String trashTypesJson, // ✅ Changed parameter name
    required String location,
    required double latitude,
    required double longitude,
    String? notes,
    required String timestamp,
    required int typesCount, // ✅ Added for success dialog
  }) async {
    try {
      if (!await _validateOfflineUser()) {
        _showSnackBar('Error: User session invalid', isError: true);
        _resetScanner();
        return;
      }

      final validatedCollectorId = _getValidatedCollectorId(collectorId);
      
      if (_offlineStorage.currentUserId != validatedCollectorId) {
        debugPrint('⚠️ Critical: Offline storage user mismatch!');
        debugPrint('   Storage user: ${_offlineStorage.currentUserId}');
        debugPrint('   Collector ID: $validatedCollectorId');
        debugPrint('   Updating offline storage user...');
        _offlineStorage.setCurrentUser(validatedCollectorId);
      }

      final localId = LocalIdGenerator.forCollection();

      await _offlineStorage.savePendingCollection(
        localId: localId,
        collectorId: validatedCollectorId,
        residentId: residentId,
        qrCode: qrCode,
        trashType: trashTypesJson, // ✅ Pass JSON string
        location: location.isNotEmpty ? location : 'Unknown Location',
        latitude: latitude,
        longitude: longitude,
        notes: notes,
        timestamp: timestamp,
      );

      final count = await _syncService.getPendingCount();
      setState(() => _pendingCount = count);

      debugPrint('✅ Collection saved offline (ID: $localId, Collector: $validatedCollectorId)');

      _showSuccessDialog(savedOffline: true, typesCount: typesCount);
    } catch (e) {
      debugPrint('❌ Error saving collection offline: $e');
      _showSnackBar('Failed to save collection offline', isError: true);
      _resetScanner();
    }
  }

  // ============================================================
  // ✅ MULTI-SELECT: Updated Save Violation Report
  // ============================================================
  Future<void> _saveViolationReport({
    required String qrCode,
    String? residentId,
    required Set<String> violationTypes, // ✅ Changed from String to Set<String>
    required String description,
    required String location,
    Position? position,
    String? binId,
  }) async {
    setState(() => _isProcessing = true);

    try {
      if (!await _validateOfflineUser()) {
        _showSnackBar('Error: User session invalid. Please log in again.', isError: true);
        _resetScanner();
        return;
      }

      var collectorId = SupabaseService.currentUser?.id;

      if (collectorId == null) {
        _showSnackBar('Error: Not logged in', isError: true);
        _resetScanner();
        return;
      }

      collectorId = _getValidatedCollectorId(collectorId);

      final double latitude = position?.latitude ?? 0.0;
      final double longitude = position?.longitude ?? 0.0;
      final String timestamp = DateTime.now().toUtc().toIso8601String();

      // ✅ MULTI-SELECT: Convert Set to JSON string for storage
      final String violationTypesJson = _trashTypesToJson(violationTypes);

      debugPrint('═══════════════════════════════════════');
      debugPrint('📤 SAVING VIOLATION REPORT');
      debugPrint('   Online: $_isOnline');
      debugPrint('   Validated Collector ID: $collectorId');
      debugPrint('═══════════════════════════════════════');
      debugPrint('   Resident ID: $residentId');
      debugPrint('   QR Code: $qrCode');
      debugPrint('   Violation Types: $violationTypesJson'); // ✅ Updated log
      debugPrint('   Description: $description');
      debugPrint('   Location: $location');
      debugPrint('   Lat/Lng: $latitude, $longitude');
      debugPrint('   Bin ID: $binId');
      debugPrint('═══════════════════════════════════════');

      if (_isOnline) {
        try {
          final response = await SupabaseService.client.from('reports').insert({
            'collector_id': collectorId,
            'resident_id': residentId,
            'bin_id': binId?.isNotEmpty == true ? binId : null,
            'trash_type': violationTypesJson, // ✅ Save as JSON string
            'location': location.isNotEmpty ? location : 'Unknown Location',
            'latitude': latitude,
            'longitude': longitude,
            'description': description,
            'status': 'reported',
            'timestamp': timestamp,
          }).select().single();

          debugPrint('✅ Violation report saved to Supabase!');
          debugPrint('   Report ID: ${response['id']}');

          _showViolationSuccessDialog(savedOffline: false, typesCount: violationTypes.length);
        } catch (e) {
          debugPrint('❌ Failed to save online, saving offline: $e');
          await _saveViolationOffline(
            collectorId: collectorId,
            residentId: residentId,
            binId: binId,
            violationTypesJson: violationTypesJson,
            location: location,
            latitude: latitude,
            longitude: longitude,
            description: description,
            timestamp: timestamp,
            typesCount: violationTypes.length,
          );
        }
      } else {
        await _saveViolationOffline(
          collectorId: collectorId,
          residentId: residentId,
          binId: binId,
          violationTypesJson: violationTypesJson,
          location: location,
          latitude: latitude,
          longitude: longitude,
          description: description,
          timestamp: timestamp,
          typesCount: violationTypes.length,
        );
      }
    } catch (e) {
      debugPrint('❌ Error saving violation report: $e');
      _showSnackBar('Failed to save violation: ${e.toString()}', isError: true);
      _resetScanner();
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  // ============================================================
  // ✅ MULTI-SELECT: Updated Save Violation Offline
  // ============================================================
  Future<void> _saveViolationOffline({
    required String collectorId,
    String? residentId,
    String? binId,
    required String violationTypesJson, // ✅ Changed parameter name
    required String location,
    required double latitude,
    required double longitude,
    required String description,
    required String timestamp,
    required int typesCount, // ✅ Added for success dialog
  }) async {
    try {
      if (!await _validateOfflineUser()) {
        _showSnackBar('Error: User session invalid', isError: true);
        _resetScanner();
        return;
      }

      final validatedCollectorId = _getValidatedCollectorId(collectorId);
      
      if (_offlineStorage.currentUserId != validatedCollectorId) {
        debugPrint('⚠️ Critical: Offline storage user mismatch!');
        debugPrint('   Storage user: ${_offlineStorage.currentUserId}');
        debugPrint('   Collector ID: $validatedCollectorId');
        debugPrint('   Updating offline storage user...');
        _offlineStorage.setCurrentUser(validatedCollectorId);
      }

      final localId = LocalIdGenerator.forViolation();
      
      await _offlineStorage.savePendingViolation(
        localId: localId,
        collectorId: validatedCollectorId,
        residentId: residentId,
        binId: binId,
        trashType: violationTypesJson, // ✅ Pass JSON string
        location: location.isNotEmpty ? location : 'Unknown Location',
        latitude: latitude,
        longitude: longitude,
        description: description,
        timestamp: timestamp,
      );

      final count = await _syncService.getPendingCount();
      setState(() => _pendingCount = count);

      debugPrint('✅ Violation saved offline (ID: $localId, Collector: $validatedCollectorId)');

      _showViolationSuccessDialog(savedOffline: true, typesCount: typesCount);
    } catch (e) {
      debugPrint('❌ Error saving violation offline: $e');
      _showSnackBar('Failed to save violation offline', isError: true);
      _resetScanner();
    }
  }

  // ============================================================
  // ✅ MULTI-SELECT: Updated Success Dialog with types count
  // ============================================================
  void _showSuccessDialog({bool savedOffline = false, int typesCount = 1}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: savedOffline ? Colors.orange.shade100 : Colors.green.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    savedOffline ? Icons.cloud_off : Icons.check_rounded,
                    size: 48,
                    color: savedOffline ? Colors.orange.shade700 : Colors.green.shade700,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  savedOffline ? 'Saved Offline!' : 'Collection Logged!',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  savedOffline
                      ? 'The collection has been saved locally and will sync when you\'re back online.'
                      : 'The collection has been recorded successfully.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                  ),
                ),
                // ✅ MULTI-SELECT: Show types count
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.category, size: 14, color: Colors.green.shade700),
                      const SizedBox(width: 6),
                      Text(
                        '$typesCount trash type${typesCount > 1 ? 's' : ''} collected',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green.shade800,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                // Show pending count if offline
                if (savedOffline && _pendingCount > 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$_pendingCount item${_pendingCount > 1 ? 's' : ''} pending sync',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.orange.shade800,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.pop(context);
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Done'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _resetScanner();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: savedOffline ? Colors.orange.shade600 : Colors.green.shade600,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Scan More'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // ✅ MULTI-SELECT: Updated Violation Success Dialog with types count
  // ============================================================
  void _showViolationSuccessDialog({bool savedOffline = false, int typesCount = 1}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: savedOffline ? Colors.orange.shade100 : Colors.red.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    savedOffline ? Icons.cloud_off : Icons.report_rounded,
                    size: 48,
                    color: savedOffline ? Colors.orange.shade700 : Colors.red.shade700,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  savedOffline ? 'Saved Offline!' : 'Violation Reported!',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  savedOffline
                      ? 'The violation has been saved locally and will sync when you\'re back online.'
                      : 'The violation has been reported and sent to the admin for review.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                  ),
                ),
                // ✅ MULTI-SELECT: Show types count
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.warning_amber, size: 14, color: Colors.red.shade700),
                      const SizedBox(width: 6),
                      Text(
                        '$typesCount violation type${typesCount > 1 ? 's' : ''} reported',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.red.shade800,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                // Show pending count if offline
                if (savedOffline && _pendingCount > 0) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$_pendingCount item${_pendingCount > 1 ? 's' : ''} pending sync',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.orange.shade800,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.pop(context);
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Done'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _resetScanner();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: savedOffline ? Colors.orange.shade600 : Colors.red.shade600,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Scan More'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _resetScanner() {
    setState(() {
      _hasScanned = false;
      _isProcessing = false;
      _lastScannedCode = null;
    });
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError ? Colors.red.shade600 : Colors.green.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ============================================================
  // Build method (unchanged)
  // ============================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Scan Resident QR'),
        centerTitle: true,
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (_pendingCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: IconButton(
                onPressed: _showPendingSyncDialog,
                icon: Badge(
                  label: Text(
                    _pendingCount.toString(),
                    style: const TextStyle(fontSize: 10),
                  ),
                  backgroundColor: Colors.orange,
                  child: Icon(
                    Icons.cloud_upload_outlined,
                    color: _isOnline ? Colors.white : Colors.orange.shade300,
                  ),
                ),
                tooltip: 'Pending sync',
              ),
            ),
          IconButton(
            onPressed: () {
              setState(() => _torchEnabled = !_torchEnabled);
              _cameraController.toggleTorch();
            },
            icon: Icon(
              _torchEnabled ? Icons.flash_on : Icons.flash_off,
              color: _torchEnabled ? Colors.yellow : Colors.white,
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _cameraController,
            onDetect: _onDetect,
          ),
          _buildScanOverlay(),
          _buildBottomInstructions(),
          if (_isProcessing) _buildProcessingOverlay(),
          if (!_isOnline) _buildOfflineBanner(),
        ],
      ),
    );
  }

  Widget _buildOfflineBanner() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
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
                fontSize: 14,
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
      ),
    );
  }

  void _showPendingSyncDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.cloud_upload_outlined, color: Colors.orange.shade600),
              const SizedBox(width: 12),
              const Text('Pending Sync'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'You have $_pendingCount item${_pendingCount > 1 ? 's' : ''} waiting to sync.',
                style: TextStyle(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.person_outline, color: Colors.blue.shade600, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Collector: ${_currentCollectorId?.substring(0, 8) ?? "Unknown"}...',
                        style: TextStyle(
                          color: Colors.blue.shade700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _isOnline ? Colors.green.shade50 : Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      _isOnline ? Icons.wifi : Icons.wifi_off,
                      color: _isOnline ? Colors.green.shade600 : Colors.orange.shade600,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _isOnline ? 'You are online' : 'You are offline',
                      style: TextStyle(
                        color: _isOnline ? Colors.green.shade700 : Colors.orange.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
            if (_isOnline)
              ElevatedButton.icon(
                onPressed: () async {
                  Navigator.pop(context);
                  _showSnackBar('Syncing...', isError: false);
                  
                  if (!await _validateOfflineUser()) {
                    _showSnackBar('Error: User session invalid', isError: true);
                    return;
                  }
                  
                  final result = await _syncService.manualSync();
                  if (result.totalSynced > 0) {
                    _showSnackBar(
                      'Synced ${result.totalSynced} item${result.totalSynced > 1 ? 's' : ''}!',
                      isError: false,
                    );
                  } else if (result.hasFailures) {
                    _showSnackBar(
                      'Some items failed to sync',
                      isError: true,
                    );
                  } else if (result.noUserSet) {
                    _showSnackBar(
                      'Please log in to sync data',
                      isError: true,
                    );
                  }
                },
                icon: const Icon(Icons.sync, size: 18),
                label: const Text('Sync Now'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade600,
                  foregroundColor: Colors.white,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildScanOverlay() {
    return Center(
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          return Transform.scale(
            scale: _animation.value,
            child: Container(
              height: 250,
              width: 250,
              margin: EdgeInsets.only(top: _isOnline ? 0 : 20),
              decoration: BoxDecoration(
                border: Border.all(
                  color: _hasScanned ? Colors.green.shade400 : Colors.white.withOpacity(0.8),
                  width: 3,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Stack(
                children: [
                  ..._buildCorners(),
                  if (_hasScanned)
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.shade500,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _buildCorners() {
    final cornerColor = _hasScanned ? Colors.green.shade400 : Colors.white.withOpacity(0.8);
    const cornerSize = 30.0;
    const cornerWidth = 4.0;

    return [
      Positioned(
        top: 0,
        left: 0,
        child: Container(
          width: cornerSize,
          height: cornerSize,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: cornerColor, width: cornerWidth),
              left: BorderSide(color: cornerColor, width: cornerWidth),
            ),
          ),
        ),
      ),
      Positioned(
        top: 0,
        right: 0,
        child: Container(
          width: cornerSize,
          height: cornerSize,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: cornerColor, width: cornerWidth),
              right: BorderSide(color: cornerColor, width: cornerWidth),
            ),
          ),
        ),
      ),
      Positioned(
        bottom: 0,
        left: 0,
        child: Container(
          width: cornerSize,
          height: cornerSize,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: cornerColor, width: cornerWidth),
              left: BorderSide(color: cornerColor, width: cornerWidth),
            ),
          ),
        ),
      ),
      Positioned(
        bottom: 0,
        right: 0,
        child: Container(
          width: cornerSize,
          height: cornerSize,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: cornerColor, width: cornerWidth),
              right: BorderSide(color: cornerColor, width: cornerWidth),
            ),
          ),
        ),
      ),
    ];
  }

  Widget _buildBottomInstructions() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.black.withOpacity(0.8),
            ],
          ),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.qr_code_2_rounded,
                  color: Colors.white.withOpacity(0.9),
                  size: 24,
                ),
                const SizedBox(width: 10),
                Text(
                  'Align QR code within the frame',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'The scanner will automatically detect the code',
              style: TextStyle(
                color: Colors.white.withOpacity(0.6),
                fontSize: 13,
              ),
            ),
            if (!_isOnline) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Offline mode - Data will sync automatically',
                  style: TextStyle(
                    color: Colors.orange.shade200,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProcessingOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.7),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                color: Colors.green.shade600,
              ),
              const SizedBox(height: 16),
              Text(
                _isOnline ? 'Processing...' : 'Saving offline...',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}