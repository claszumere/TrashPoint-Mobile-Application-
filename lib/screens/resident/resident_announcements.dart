// lib/screens/resident/resident_announcements.dart

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/announcement_read_service.dart'; // ✅ NEW
import '../../models/announcement_model.dart';

class ResidentAnnouncementsPage extends StatefulWidget {
  const ResidentAnnouncementsPage({super.key});

  @override
  State<ResidentAnnouncementsPage> createState() =>
      _ResidentAnnouncementsPageState();
}

class _ResidentAnnouncementsPageState extends State<ResidentAnnouncementsPage> {
  List<AnnouncementModel> _announcements = [];
  bool _isLoading = true;
  String? _error;
  RealtimeChannel? _subscription;
  
  // ✅ NEW: Read service instance
  final AnnouncementReadService _readService = AnnouncementReadService();
  int _unreadCount = 0;

  @override
  void initState() {
    super.initState();
    _loadAnnouncements();
    _subscribeToRealTimeUpdates();
  }

  @override
  void dispose() {
    _subscription?.unsubscribe();
    super.dispose();
  }

  /// Load announcements from Supabase
  Future<void> _loadAnnouncements() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await SupabaseService.fetchAnnouncements(
        targetAudience: 'resident',
      );

      final announcements = response
          .map((map) => AnnouncementModel.fromMap(map))
          .where((a) => a.shouldDisplay && a.isVisibleTo('resident'))
          .toList();

      // Sort by date (newest first)
      announcements.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      // ✅ NEW: Calculate unread count
      final announcementIds = announcements.map((a) => a.id).toList();
      _unreadCount = _readService.getUnreadCount(announcementIds);
      
      // ✅ Clean up old read IDs
      await _readService.cleanupOldIds(announcementIds);

      setState(() {
        _announcements = announcements;
        _isLoading = false;
      });

      debugPrint('✅ Loaded ${announcements.length} announcements, $_unreadCount unread');
    } catch (e) {
      debugPrint('❌ Error loading announcements: $e');
      setState(() {
        _error = 'Failed to load announcements';
        _isLoading = false;
      });
    }
  }

  /// Subscribe to real-time announcement updates
  void _subscribeToRealTimeUpdates() {
    _subscription = SupabaseService.subscribeToAnnouncements((newAnnouncement) {
      final announcement = AnnouncementModel.fromMap(newAnnouncement);

      if (announcement.shouldDisplay && announcement.isVisibleTo('resident')) {
        setState(() {
          // Add to top of list
          _announcements.insert(0, announcement);
          // ✅ NEW: Increment unread count for new announcements
          _unreadCount++;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  // ✅ NEW: Red badge for new announcement
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(Icons.campaign, color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text('New: ${announcement.title}')),
                ],
              ),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
              action: SnackBarAction(
                label: 'View',
                textColor: Colors.white,
                onPressed: () => _showAnnouncementDetails(announcement),
              ),
            ),
          );
        }
      }
    });
  }

  /// ✅ NEW: Mark announcement as read and update count
  Future<void> _markAsRead(AnnouncementModel announcement) async {
    if (_readService.isUnread(announcement.id)) {
      await _readService.markAsRead(announcement.id);
      setState(() {
        _unreadCount = _unreadCount > 0 ? _unreadCount - 1 : 0;
      });
    }
  }

  /// ✅ NEW: Mark all as read
  Future<void> _markAllAsRead() async {
    final unreadIds = _announcements
        .map((a) => a.id)
        .where((id) => _readService.isUnread(id))
        .toList();
    
    if (unreadIds.isNotEmpty) {
      await _readService.markAllAsRead(unreadIds);
      setState(() {
        _unreadCount = 0;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All announcements marked as read'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  /// Get color based on announcement type
  Color _getTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'maintenance':
        return Colors.orange;
      case 'schedule':
        return Colors.blue;
      case 'reminder':
        return Colors.purple;
      case 'warning':
        return Colors.red;
      case 'urgent':
        return Colors.red.shade700;
      case 'holiday':
        return Colors.teal;
      case 'update':
        return Colors.indigo;
      default:
        return Colors.blueAccent;
    }
  }

  /// Get icon based on announcement type
  IconData _getTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'maintenance':
        return Icons.build_outlined;
      case 'schedule':
        return Icons.calendar_today_outlined;
      case 'reminder':
        return Icons.notifications_outlined;
      case 'warning':
        return Icons.warning_amber_outlined;
      case 'urgent':
        return Icons.priority_high;
      case 'holiday':
        return Icons.celebration_outlined;
      case 'update':
        return Icons.update_outlined;
      default:
        return Icons.campaign_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Announcements'),
            // ✅ NEW: Unread badge in title
            if (_unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _unreadCount > 99 ? '99+' : _unreadCount.toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
        centerTitle: true,
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: canPop
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        actions: [
          // ✅ NEW: Mark all as read button
          if (_unreadCount > 0)
            IconButton(
              onPressed: _markAllAsRead,
              icon: const Icon(Icons.done_all),
              tooltip: 'Mark all as read',
            ),
          IconButton(
            onPressed: _loadAnnouncements,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildErrorState()
              : RefreshIndicator(
                  onRefresh: _loadAnnouncements,
                  child: _announcements.isEmpty
                      ? _buildEmptyState(theme)
                      : _buildAnnouncementsList(theme),
                ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 48, color: Colors.red.shade400),
          const SizedBox(height: 16),
          Text(
            _error!,
            style: TextStyle(color: Colors.red.shade700),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadAnnouncements,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade600,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return ListView(
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.campaign_outlined,
                    size: 64,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No Announcements',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'There are no announcements at the moment.\nCheck back later for updates.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnnouncementsList(ThemeData theme) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _announcements.length,
      itemBuilder: (context, index) {
        final announcement = _announcements[index];
        // ✅ NEW: Check if unread
        final isUnread = _readService.isUnread(announcement.id);
        
        return _AnnouncementCard(
          announcement: announcement,
          typeColor: _getTypeColor(announcement.type),
          typeIcon: _getTypeIcon(announcement.type),
          isUnread: isUnread, // ✅ NEW
          onTap: () => _showAnnouncementDetails(announcement),
        );
      },
    );
  }

  void _showAnnouncementDetails(AnnouncementModel announcement) {
    // ✅ NEW: Mark as read when opening
    _markAsRead(announcement);
    
    final theme = Theme.of(context);
    final typeColor = _getTypeColor(announcement.type);
    final typeIcon = _getTypeIcon(announcement.type);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.all(24),
              child: Column(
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

                  // Type badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: typeColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(typeIcon, size: 16, color: typeColor),
                        const SizedBox(width: 6),
                        Text(
                          announcement.type.toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: typeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Title
                  Text(
                    announcement.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Date
                  Row(
                    children: [
                      Icon(Icons.calendar_today,
                          size: 16, color: Colors.grey.shade600),
                      const SizedBox(width: 6),
                      Text(
                        'Posted on ${announcement.formattedDate}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),

                  // Target audience badge
                  if (announcement.targetAudience != 'all') ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.group_outlined,
                            size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'For ${announcement.targetAudience}s',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 20),
                  Divider(color: Colors.grey.shade200),
                  const SizedBox(height: 16),

                  // Message content
                  Text(
                    announcement.message,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      height: 1.6,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Close button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

//
// =================== ANNOUNCEMENT CARD WIDGET (UPDATED) ===================
//
class _AnnouncementCard extends StatelessWidget {
  final AnnouncementModel announcement;
  final Color typeColor;
  final IconData typeIcon;
  final bool isUnread; // ✅ NEW
  final VoidCallback onTap;

  const _AnnouncementCard({
    required this.announcement,
    required this.typeColor,
    required this.typeIcon,
    required this.isUnread, // ✅ NEW
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: isUnread ? 3 : 2, // ✅ Higher elevation for unread
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isUnread 
              ? Colors.red.withOpacity(0.5) // ✅ Red border for unread
              : typeColor.withOpacity(0.3), 
          width: isUnread ? 2 : 1, // ✅ Thicker border for unread
        ),
      ),
      // ✅ Slightly different background for unread
      color: isUnread ? Colors.red.shade50 : Colors.white,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Type icon with unread indicator
              Stack(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: typeColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(typeIcon, color: typeColor, size: 24),
                  ),
                  // ✅ NEW: Red dot for unread
                  if (isUnread)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),

              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title with NEW badge
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            announcement.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: isUnread 
                                  ? FontWeight.bold // ✅ Bold for unread
                                  : FontWeight.w600,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        // ✅ NEW badge
                        if (isUnread) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'NEW',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Message preview
                    Text(
                      announcement.message,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isUnread ? Colors.black87 : Colors.black54, // ✅ Darker for unread
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),

                    // Meta info
                    Row(
                      children: [
                        // Type badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: typeColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            announcement.type.toUpperCase(),
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: typeColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Date
                        Icon(Icons.access_time,
                            size: 12, color: Colors.grey.shade500),
                        const SizedBox(width: 4),
                        Text(
                          announcement.formattedDate,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        
                        const Spacer(),
                        
                        // ✅ "Tap for more" text
                        Text(
                          'Tap for more',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.grey.shade400,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Arrow
              Icon(Icons.chevron_right, color: Colors.grey.shade400, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}