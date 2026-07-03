// lib/screens/resident/resident_violations.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import '../../core/services/supabase_service.dart';
import '../../models/violation_model.dart';

class ResidentViolationsPage extends StatefulWidget {
  const ResidentViolationsPage({super.key});

  @override
  State<ResidentViolationsPage> createState() => _ResidentViolationsPageState();
}

class _ResidentViolationsPageState extends State<ResidentViolationsPage>
    with SingleTickerProviderStateMixin {
  List<ViolationModel> _violations = [];
  bool _isLoading = true;
  String? _error;
  RealtimeChannel? _subscription;

  // Tab controller for filters
  late TabController _tabController;
  final List<String> _tabs = ['All', 'Reported', 'Reviewing', 'Resolved'];

  // Track expanded cards
  final Set<String> _expandedCards = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _loadViolations();
    _subscribeToRealTimeUpdates();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _subscription?.unsubscribe();
    super.dispose();
  }

  /// Load violations from Supabase
  Future<void> _loadViolations() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final user = SupabaseService.currentUser;
      if (user == null) {
        setState(() {
          _isLoading = false;
          _error = 'Please log in to view violations';
          _violations = [];
        });
        return;
      }

      final data = await SupabaseService.fetchViolations(user.id);

      // Convert to ViolationModel list
      final violations = data.map((map) => ViolationModel.fromMap(map)).toList();

      // Sort by date (newest first)
      violations.sort((a, b) {
        final dateA = a.timestampDate ?? DateTime(2000);
        final dateB = b.timestampDate ?? DateTime(2000);
        return dateB.compareTo(dateA);
      });

      setState(() {
        _violations = violations;
        _isLoading = false;
      });

      debugPrint('✅ Loaded ${violations.length} violations');
    } catch (e) {
      debugPrint('❌ Error loading violations: $e');
      setState(() {
        _error = 'Failed to load violations';
        _isLoading = false;
      });
    }
  }

  /// Subscribe to real-time violation updates
  void _subscribeToRealTimeUpdates() {
    final userId = SupabaseService.currentUser?.id;
    if (userId == null) return;

    _subscription = SupabaseService.subscribeToResidentViolations(
      userId,
      (payload) {
        final event = payload['event'];
        final newRecord = payload['new'];

        if (event == 'INSERT' && newRecord != null) {
          final newViolation = ViolationModel.fromMap(newRecord);
          setState(() {
            _violations.insert(0, newViolation);
          });

          if (mounted) {
            _showNotificationSnackbar(
              'New violation reported',
              Icons.warning_amber,
              Colors.orange,
              onAction: () => _showViolationDetails(newViolation),
            );
          }
        } else if (event == 'UPDATE' && newRecord != null) {
          final updatedViolation = ViolationModel.fromMap(newRecord);
          setState(() {
            final index = _violations.indexWhere((v) => v.id == updatedViolation.id);
            if (index != -1) {
              _violations[index] = updatedViolation;
            }
          });

          if (mounted) {
            _showNotificationSnackbar(
              'Violation status updated',
              Icons.update,
              Colors.blue,
            );
          }
        }
      },
    );
  }

  void _showNotificationSnackbar(String message, IconData icon, Color color,
      {VoidCallback? onAction}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        action: onAction != null
            ? SnackBarAction(
                label: 'View',
                textColor: Colors.white,
                onPressed: onAction,
              )
            : null,
      ),
    );
  }

  /// Get filtered violations based on selected tab
  List<ViolationModel> get _filteredViolations {
    final filter = _tabs[_tabController.index].toLowerCase();
    if (filter == 'all') return _violations;
    return _violations.where((v) => v.status.toLowerCase() == filter).toList();
  }

  /// Get statistics
  Map<String, int> get _statistics {
    return {
      'total': _violations.length,
      'reported': _violations.where((v) => v.isNew).length,
      'reviewing': _violations.where((v) => v.isReviewing).length,
      'resolved': _violations.where((v) => v.isResolved).length,
    };
  }

  /// Get severity level based on violation types (1-3, 3 being most severe)
  /// Uses the MOST SEVERE type in the list
  int _getSeverityLevel(ViolationModel violation) {
    if (violation.hasHazardous) return 3;
    if (violation.hasNonBiodegradable) return 2;
    return 1; // Biodegradable or Recyclable
  }

  /// Get severity color
  Color _getSeverityColor(int level) {
    switch (level) {
      case 3:
        return const Color(0xFFDC2626); // Red - Hazardous
      case 2:
        return const Color(0xFFF59E0B); // Orange - Non-biodegradable
      case 1:
      default:
        return const Color(0xFF10B981); // Green - Biodegradable/Recyclable
    }
  }

  /// Get severity label
  String _getSeverityLabel(int level) {
    switch (level) {
      case 3:
        return 'High';
      case 2:
        return 'Medium';
      case 1:
      default:
        return 'Low';
    }
  }

  /// Get status color
  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'resolved':
        return const Color(0xFF10B981);
      case 'reviewing':
        return const Color(0xFFF59E0B);
      case 'reported':
        return const Color(0xFFEF4444);
      default:
        return Colors.grey;
    }
  }

  /// Get status icon
  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'resolved':
        return Icons.check_circle_rounded;
      case 'reviewing':
        return Icons.hourglass_top_rounded;
      case 'reported':
        return Icons.error_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  /// Get trash type color
  Color _getTrashTypeColor(String trashType) {
    switch (trashType.toLowerCase()) {
      case 'biodegradable':
        return const Color(0xFF22C55E);
      case 'non-biodegradable':
        return const Color(0xFF3B82F6);
      case 'recyclable':
        return const Color(0xFFF59E0B);
      case 'hazardous':
        return const Color(0xFFEF4444);
      default:
        return Colors.grey;
    }
  }

  /// Get trash type icon
  IconData _getTrashTypeIcon(String trashType) {
    switch (trashType.toLowerCase()) {
      case 'biodegradable':
        return Icons.eco_rounded;
      case 'non-biodegradable':
        return Icons.delete_rounded;
      case 'recyclable':
        return Icons.recycling_rounded;
      case 'hazardous':
        return Icons.warning_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  /// Get primary icon for violation (based on most severe type)
  IconData _getPrimaryIcon(ViolationModel violation) {
    if (violation.hasHazardous) return Icons.warning_rounded;
    if (violation.hasNonBiodegradable) return Icons.delete_rounded;
    if (violation.hasRecyclable) return Icons.recycling_rounded;
    if (violation.hasBiodegradable) return Icons.eco_rounded;
    return Icons.help_outline_rounded;
  }

  /// Format date
  String _formatDate(ViolationModel violation) {
    final date = violation.timestampDate ?? violation.createdAtDate;
    if (date == null) return 'Unknown date';
    return DateFormat('MMM d, yyyy • h:mm a').format(date.toLocal());
  }

  /// Format relative time
  String _formatRelativeTime(ViolationModel violation) {
    return violation.timeAgo;
  }

  /// Toggle card expansion
  void _toggleCardExpansion(String id) {
    HapticFeedback.lightImpact();
    setState(() {
      if (_expandedCards.contains(id)) {
        _expandedCards.remove(id);
      } else {
        _expandedCards.add(id);
      }
    });
  }

  /// Handle appeal action
  void _handleAppeal(ViolationModel violation) {
    HapticFeedback.mediumImpact();
    _showAppealDialog(violation);
  }

  /// Handle acknowledge action
  void _handleAcknowledge(ViolationModel violation) {
    HapticFeedback.mediumImpact();
    _showAcknowledgeDialog(violation);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            _buildSliverAppBar(theme, canPop),
          ];
        },
        body: Column(
          children: [
            _buildTabBar(theme),
            Expanded(
              child: _isLoading
                  ? _buildLoadingState()
                  : _error != null
                      ? _buildErrorState()
                      : TabBarView(
                          controller: _tabController,
                          children: _tabs.map((tab) {
                            return RefreshIndicator(
                              onRefresh: _loadViolations,
                              color: theme.colorScheme.primary,
                              child: _buildViolationsList(theme),
                            );
                          }).toList(),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  /// Build sliver app bar with stats - Ultra Compact
Widget _buildSliverAppBar(ThemeData theme, bool canPop) {
  final stats = _statistics;

  return SliverAppBar(
    expandedHeight: 180, // Compact height
    pinned: true,
    backgroundColor: const Color(0xFFEA580C),
    foregroundColor: Colors.white,
    elevation: 0,
    leading: canPop
        ? IconButton(
            icon: const Icon(Icons.arrow_back_ios_rounded),
            onPressed: () => Navigator.pop(context),
          )
        : null,
    actions: [
      IconButton(
        onPressed: _loadViolations,
        icon: const Icon(Icons.refresh_rounded),
        tooltip: 'Refresh',
      ),
      IconButton(
        onPressed: _showHelpDialog,
        icon: const Icon(Icons.help_outline_rounded),
        tooltip: 'Help',
      ),
    ],
    flexibleSpace: FlexibleSpaceBar(
      background: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFEA580C),
              Color(0xFFC2410C),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 45, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title Row - Compact
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Your Violations',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Track and manage reports',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                
                const Spacer(),

                // Stats Row - Horizontal Scroll for safety
                SizedBox(
                  height: 70,
                  child: Row(
                    children: [
                      _buildStatCardCompact('Total', stats['total']!, Colors.white),
                      const SizedBox(width: 8),
                      _buildStatCardCompact('Reported', stats['reported']!, const Color(0xFFFECACA)),
                      const SizedBox(width: 8),
                      _buildStatCardCompact('Reviewing', stats['reviewing']!, const Color(0xFFFEF3C7)),
                      const SizedBox(width: 8),
                      _buildStatCardCompact('Resolved', stats['resolved']!, const Color(0xFFD1FAE5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Ultra compact stat card
Widget _buildStatCardCompact(String label, int value, Color color) {
  return Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value.toString(),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w600,
                color: Color(0xFFEA580C),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

  Widget _buildTabBar(ThemeData theme) {
    return Container(
      color: Colors.white,
      child: TabBar(
        controller: _tabController,
        onTap: (_) => setState(() {}),
        labelColor: const Color(0xFFEA580C),
        unselectedLabelColor: Colors.grey.shade600,
        indicatorColor: const Color(0xFFEA580C),
        indicatorWeight: 3,
        labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal),
        tabs: _tabs.map((tab) {
          final count = _getTabCount(tab.toLowerCase());
          return Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tab),
                if (count > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: _tabController.index == _tabs.indexOf(tab)
                          ? const Color(0xFFEA580C)
                          : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      count.toString(),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: _tabController.index == _tabs.indexOf(tab)
                            ? Colors.white
                            : Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  int _getTabCount(String tab) {
    if (tab == 'all') return _violations.length;
    return _violations.where((v) => v.status.toLowerCase() == tab).length;
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFEA580C)),
          ),
          const SizedBox(height: 16),
          Text(
            'Loading violations...',
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: Colors.red.shade400,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Oops! Something went wrong',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadViolations,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEA580C),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViolationsList(ThemeData theme) {
    final violations = _filteredViolations;

    if (violations.isEmpty) {
      return _buildEmptyState(theme);
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: violations.length,
      itemBuilder: (context, index) {
        final violation = violations[index];
        final id = violation.id ?? index.toString();
        final isExpanded = _expandedCards.contains(id);
        final severityLevel = _getSeverityLevel(violation);

        return _ViolationCard(
          key: ValueKey(id),
          violation: violation,
          isExpanded: isExpanded,
          severityLevel: severityLevel,
          severityColor: _getSeverityColor(severityLevel),
          severityLabel: _getSeverityLabel(severityLevel),
          statusColor: _getStatusColor(violation.status),
          statusIcon: _getStatusIcon(violation.status),
          primaryIcon: _getPrimaryIcon(violation),
          formattedDate: _formatDate(violation),
          relativeTime: _formatRelativeTime(violation),
          getTrashTypeColor: _getTrashTypeColor,
          getTrashTypeIcon: _getTrashTypeIcon,
          onTap: () => _toggleCardExpansion(id),
          onViewDetails: () => _showViolationDetails(violation),
          onAppeal: () => _handleAppeal(violation),
          onAcknowledge: () => _handleAcknowledge(violation),
        );
      },
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    final isFiltered = _tabController.index != 0;

    return ListView(
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.5,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: isFiltered ? Colors.grey.shade100 : const Color(0xFFD1FAE5),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isFiltered ? Icons.filter_alt_off_rounded : Icons.celebration_rounded,
                      size: 48,
                      color: isFiltered ? Colors.grey.shade400 : const Color(0xFF10B981),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    isFiltered
                        ? 'No ${_tabs[_tabController.index]} Violations'
                        : 'All Clear! 🎉',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: isFiltered ? Colors.grey.shade600 : const Color(0xFF059669),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isFiltered
                        ? 'No violations match this filter.\nTry selecting a different category.'
                        : 'Great job! You have no reported violations.\nKeep following waste disposal guidelines.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade500,
                      height: 1.5,
                    ),
                  ),
                  if (isFiltered) ...[
                    const SizedBox(height: 20),
                    TextButton.icon(
                      onPressed: () {
                        _tabController.animateTo(0);
                        setState(() {});
                      },
                      icon: const Icon(Icons.clear_all_rounded),
                      label: const Text('View All Violations'),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFEA580C),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Show violation details bottom sheet
  void _showViolationDetails(ViolationModel violation) {
    final theme = Theme.of(context);
    final severityLevel = _getSeverityLevel(violation);
    final severityColor = _getSeverityColor(severityLevel);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SingleChildScrollView(
                controller: scrollController,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Handle bar
                    Center(
                      child: Container(
                        margin: const EdgeInsets.only(top: 12),
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),

                    // Header with severity indicator
                    Container(
                      margin: const EdgeInsets.all(20),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            severityColor.withOpacity(0.1),
                            severityColor.withOpacity(0.05),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: severityColor.withOpacity(0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Badges row - All violation types
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _buildBadge(
                                '${_getSeverityLabel(severityLevel)} Severity',
                                severityColor,
                                icon: Icons.flag_rounded,
                              ),
                              _buildBadge(
                                violation.status.toUpperCase(),
                                _getStatusColor(violation.status),
                                icon: _getStatusIcon(violation.status),
                              ),
                              // Show all violation types
                              ...violation.violationTypes.map((type) => _buildBadge(
                                type,
                                _getTrashTypeColor(type),
                                icon: _getTrashTypeIcon(type),
                              )),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Violation Report',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.calendar_today_rounded, size: 14, color: Colors.grey.shade600),
                              const SizedBox(width: 6),
                              Text(
                                _formatDate(violation),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Violation Types Section (for multi-select)
                          if (violation.hasMultipleTypes) ...[
                            _buildDetailSection(
                              'Violation Types',
                              Icons.category_rounded,
                              violation.violationTypesDisplay,
                            ),
                            const SizedBox(height: 20),
                          ],

                          // Description
                          _buildDetailSection(
                            'Description',
                            Icons.description_rounded,
                            violation.description.isNotEmpty
                                ? violation.description
                                : 'No description provided.',
                          ),
                          const SizedBox(height: 20),

                          // Location
                          if (violation.location.isNotEmpty)
                            _buildDetailSection(
                              'Location',
                              Icons.location_on_rounded,
                              violation.location,
                            ),
                          const SizedBox(height: 20),

                          // Reported by
                          if (violation.collector != null)
                            _buildCollectorSection(violation.collector!),
                          const SizedBox(height: 20),

                          // Status info box
                          _buildStatusInfoBox(violation.status),
                          const SizedBox(height: 24),

                          // Action buttons
                          if (!violation.isResolved) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      Navigator.pop(context);
                                      _handleAcknowledge(violation);
                                    },
                                    icon: const Icon(Icons.check_rounded),
                                    label: const Text('Acknowledge'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFF10B981),
                                      side: const BorderSide(color: Color(0xFF10B981)),
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                      Navigator.pop(context);
                                      _handleAppeal(violation);
                                    },
                                    icon: const Icon(Icons.gavel_rounded),
                                    label: const Text('Appeal'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFEA580C),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],

                          // Close button
                          SizedBox(
                            width: double.infinity,
                            child: TextButton(
                              onPressed: () => Navigator.pop(context),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                              child: const Text('Close'),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildBadge(String text, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailSection(String title, IconData icon, String content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: Colors.grey.shade600),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            content,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCollectorSection(CollectorInfo collector) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.person_rounded, size: 18, color: Colors.grey.shade600),
            const SizedBox(width: 8),
            Text(
              'Reported By',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.blue.shade100),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: Colors.blue.shade100,
                child: Icon(Icons.person_rounded, color: Colors.blue.shade700),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      collector.name ?? 'Unknown Collector',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Garbage Collector',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.blue.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Verified',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.blue.shade700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusInfoBox(String status) {
    String message;
    Color color;
    IconData icon;

    switch (status.toLowerCase()) {
      case 'reported':
        message = 'This violation has been reported and is awaiting review. You can appeal if you believe this is a mistake.';
        color = const Color(0xFFEF4444);
        icon = Icons.info_outline_rounded;
        break;
      case 'reviewing':
        message = 'Your case is under review by our team. You may be contacted for additional information.';
        color = const Color(0xFFF59E0B);
        icon = Icons.hourglass_top_rounded;
        break;
      case 'resolved':
        message = 'This violation has been resolved. Thank you for your cooperation in maintaining proper waste disposal.';
        color = const Color(0xFF10B981);
        icon = Icons.check_circle_outline_rounded;
        break;
      default:
        message = 'Status information unavailable.';
        color = Colors.grey;
        icon = Icons.help_outline_rounded;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Status Information',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Show appeal dialog
  void _showAppealDialog(ViolationModel violation) {
    final TextEditingController reasonController = TextEditingController();
    String? selectedReason;

    final reasons = [
      'Misidentification of waste type',
      'Waste was properly sorted',
      'Not my garbage',
      'Technical error',
      'Other',
    ];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEA580C).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.gavel_rounded,
                      color: Color(0xFFEA580C),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text('Appeal Violation'),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Show what's being appealed
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _getPrimaryIcon(violation),
                            size: 20,
                            color: _getSeverityColor(_getSeverityLevel(violation)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              violation.violationTypesShort,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    Text(
                      'Select a reason for your appeal:',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Reason chips
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: reasons.map((reason) {
                        final isSelected = selectedReason == reason;
                        return FilterChip(
                          selected: isSelected,
                          label: Text(
                            reason,
                            style: TextStyle(
                              fontSize: 12,
                              color: isSelected ? Colors.white : Colors.grey.shade700,
                            ),
                          ),
                          backgroundColor: Colors.grey.shade100,
                          selectedColor: const Color(0xFFEA580C),
                          checkmarkColor: Colors.white,
                          onSelected: (selected) {
                            setDialogState(() {
                              selectedReason = selected ? reason : null;
                            });
                          },
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 16),

                    // Additional details
                    TextField(
                      controller: reasonController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Additional details (optional)',
                        hintStyle: TextStyle(color: Colors.grey.shade400),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade200),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFEA580C)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Cancel',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ),
                ElevatedButton(
                  onPressed: selectedReason != null
                      ? () {
                          Navigator.pop(context);
                          _submitAppeal(violation, selectedReason!, reasonController.text);
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEA580C),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade300,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Submit Appeal'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Submit appeal
  void _submitAppeal(ViolationModel violation, String reason, String details) {
    // TODO: Implement actual appeal submission to Supabase
    debugPrint('📝 Appeal submitted for violation ${violation.id}: $reason - $details');

    _showNotificationSnackbar(
      'Appeal submitted successfully',
      Icons.check_circle_rounded,
      const Color(0xFF10B981),
    );
  }

  /// Show acknowledge dialog
  void _showAcknowledgeDialog(ViolationModel violation) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF10B981),
                ),
              ),
              const SizedBox(width: 12),
              const Text('Acknowledge Violation'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Show what's being acknowledged
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      _getPrimaryIcon(violation),
                      size: 20,
                      color: _getSeverityColor(_getSeverityLevel(violation)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        violation.violationTypesDisplay,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'By acknowledging this violation, you confirm that you understand the issue and will take steps to prevent it in the future.\n\nThis will not remove the violation from your record.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _submitAcknowledge(violation);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Acknowledge'),
            ),
          ],
        );
      },
    );
  }

  /// Submit acknowledge
  void _submitAcknowledge(ViolationModel violation) {
    // TODO: Implement actual acknowledge submission to Supabase
    debugPrint('✅ Violation ${violation.id} acknowledged');

    _showNotificationSnackbar(
      'Violation acknowledged',
      Icons.check_circle_rounded,
      const Color(0xFF10B981),
    );
  }

  /// Show help dialog
  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.help_outline_rounded, color: Colors.blue.shade600),
              ),
              const SizedBox(width: 12),
              const Text('Understanding Violations'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHelpItem(
                  'Violation Types',
                  '• Biodegradable: Organic waste\n'
                      '• Non-Biodegradable: Plastics, etc.\n'
                      '• Recyclable: Paper, glass, metal\n'
                      '• Hazardous: Batteries, chemicals',
                  Icons.category_rounded,
                ),
                const SizedBox(height: 16),
                _buildHelpItem(
                  'Severity Levels',
                  '• High (Red): Hazardous waste violations\n'
                      '• Medium (Orange): Non-biodegradable issues\n'
                      '• Low (Green): Minor sorting errors',
                  Icons.flag_rounded,
                ),
                const SizedBox(height: 16),
                _buildHelpItem(
                  'Status Types',
                  '• Reported: Awaiting review\n'
                      '• Reviewing: Under investigation\n'
                      '• Resolved: Case closed',
                  Icons.info_rounded,
                ),
                const SizedBox(height: 16),
                _buildHelpItem(
                  'Swipe Actions',
                  '• Swipe left: Appeal the violation\n'
                      '• Swipe right: Acknowledge the violation',
                  Icons.swipe_rounded,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Got it'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHelpItem(String title, String content, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.grey.shade600),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                content,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// =================== REDESIGNED VIOLATION CARD WIDGET ===================

class _ViolationCard extends StatelessWidget {
  final ViolationModel violation;
  final bool isExpanded;
  final int severityLevel;
  final Color severityColor;
  final String severityLabel;
  final Color statusColor;
  final IconData statusIcon;
  final IconData primaryIcon;
  final String formattedDate;
  final String relativeTime;
  final Color Function(String) getTrashTypeColor;
  final IconData Function(String) getTrashTypeIcon;
  final VoidCallback onTap;
  final VoidCallback onViewDetails;
  final VoidCallback onAppeal;
  final VoidCallback onAcknowledge;

  const _ViolationCard({
    super.key,
    required this.violation,
    required this.isExpanded,
    required this.severityLevel,
    required this.severityColor,
    required this.severityLabel,
    required this.statusColor,
    required this.statusIcon,
    required this.primaryIcon,
    required this.formattedDate,
    required this.relativeTime,
    required this.getTrashTypeColor,
    required this.getTrashTypeIcon,
    required this.onTap,
    required this.onViewDetails,
    required this.onAppeal,
    required this.onAcknowledge,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key(violation.id ?? UniqueKey().toString()),
      direction: violation.isResolved ? DismissDirection.none : DismissDirection.horizontal,
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.endToStart) {
          onAppeal();
        } else if (direction == DismissDirection.startToEnd) {
          onAcknowledge();
        }
        return false;
      },
      background: _buildSwipeBackground(
        alignment: Alignment.centerLeft,
        color: const Color(0xFF10B981),
        icon: Icons.check_circle_rounded,
        label: 'Acknowledge',
      ),
      secondaryBackground: _buildSwipeBackground(
        alignment: Alignment.centerRight,
        color: const Color(0xFFEA580C),
        icon: Icons.gavel_rounded,
        label: 'Appeal',
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: severityColor.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Column(
              children: [
                // Severity indicator bar
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: severityColor,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                  ),
                ),

                // Main content
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Icon container
                          _buildIconContainer(),
                          const SizedBox(width: 12),

                          // Content
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Tags row - Show all violation types
                                _buildTagsRow(),
                                const SizedBox(height: 8),

                                // Description
                                Text(
                                  violation.description.isNotEmpty
                                      ? violation.description
                                      : 'No description provided',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1F2937),
                                    height: 1.3,
                                  ),
                                  maxLines: isExpanded ? 10 : 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),

                          // Time and expand
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                relativeTime,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade500,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 8),
                              AnimatedRotation(
                                turns: isExpanded ? 0.5 : 0,
                                duration: const Duration(milliseconds: 200),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 18,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Footer row
                      _buildFooterRow(),
                    ],
                  ),
                ),

                // Expanded content
                _buildExpandedContent(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSwipeBackground({
    required Alignment alignment,
    required Color color,
    required IconData icon,
    required String label,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: alignment,
      padding: EdgeInsets.only(
        left: alignment == Alignment.centerLeft ? 24 : 0,
        right: alignment == Alignment.centerRight ? 24 : 0,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: alignment == Alignment.centerLeft
            ? [
                Icon(icon, color: Colors.white, size: 22),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ]
            : [
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(icon, color: Colors.white, size: 22),
              ],
      ),
    );
  }

  Widget _buildIconContainer() {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            severityColor.withOpacity(0.2),
            severityColor.withOpacity(0.1),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: severityColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Stack(
        children: [
          Center(
            child: Icon(
              primaryIcon,
              color: severityColor,
              size: 24,
            ),
          ),
          // Multi-type indicator
          if (violation.hasMultipleTypes)
            Positioned(
              top: 2,
              right: 2,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 2,
                    ),
                  ],
                ),
                child: Text(
                  '+${violation.violationTypeCount - 1}',
                  style: TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    color: severityColor,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTagsRow() {
    // Show up to 2 types, then "+X more"
    final typesToShow = violation.violationTypes.take(2).toList();
    final remaining = violation.violationTypes.length - 2;

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        // Show violation types
        ...typesToShow.map((type) => _buildTag(
              label: type,
              color: getTrashTypeColor(type),
            )),
        // Show "+X more" if needed
        if (remaining > 0)
          _buildTag(
            label: '+$remaining more',
            color: Colors.grey,
          ),
        // Severity tag
        _buildTag(
          label: severityLabel,
          color: severityColor,
          icon: Icons.flag_rounded,
        ),
      ],
    );
  }

  Widget _buildTag({
    required String label,
    required Color color,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterRow() {
    return Row(
      children: [
        // Location
        if (violation.location.isNotEmpty) ...[
          Icon(
            Icons.location_on_rounded,
            size: 14,
            color: Colors.grey.shade500,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              violation.location,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ] else
          const Spacer(),

        // Status badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: statusColor.withOpacity(0.3),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
                            Icon(statusIcon, size: 12, color: statusColor),
              const SizedBox(width: 4),
              Text(
                violation.status.toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: statusColor,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildExpandedContent() {
    return AnimatedCrossFade(
      duration: const Duration(milliseconds: 250),
      crossFadeState: isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
      firstChild: const SizedBox.shrink(),
      secondChild: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Divider
            Container(
              height: 1,
              color: Colors.grey.shade200,
            ),
            const SizedBox(height: 14),

            // All violation types (if multiple)
            if (violation.hasMultipleTypes) ...[
              _buildExpandedDetailRow(
                icon: Icons.category_rounded,
                label: 'Violation Types',
                value: violation.violationTypesDisplay,
              ),
              const SizedBox(height: 10),
            ],

            // Date
            _buildExpandedDetailRow(
              icon: Icons.calendar_today_rounded,
              label: 'Date Reported',
              value: formattedDate,
            ),

            // Collector info
            if (violation.collector != null) ...[
              const SizedBox(height: 10),
              _buildExpandedDetailRow(
                icon: Icons.person_rounded,
                label: 'Reported By',
                value: violation.collectorName,
              ),
            ],

            const SizedBox(height: 16),

            // Action buttons
            Row(
              children: [
                // View Details button
                Expanded(
                  child: _buildActionButton(
                    label: 'View Details',
                    icon: Icons.visibility_rounded,
                    onTap: onViewDetails,
                    isPrimary: false,
                  ),
                ),

                if (!violation.isResolved) ...[
                  const SizedBox(width: 10),
                  // Appeal button
                  Expanded(
                    child: _buildActionButton(
                      label: 'Appeal',
                      icon: Icons.gavel_rounded,
                      onTap: onAppeal,
                      isPrimary: true,
                    ),
                  ),
                ],
              ],
            ),

            // Tip text
            if (!violation.isResolved) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.blue.shade100),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 16,
                      color: Colors.blue.shade600,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Swipe left to appeal or right to acknowledge',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.blue.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildExpandedDetailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 14, color: Colors.grey.shade600),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey.shade500,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF374151),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    required bool isPrimary,
  }) {
    return Material(
      color: isPrimary ? const Color(0xFFEA580C) : Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: isPrimary
                ? null
                : Border.all(color: Colors.grey.shade300, width: 1),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isPrimary ? Colors.white : Colors.grey.shade700,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isPrimary ? Colors.white : Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}