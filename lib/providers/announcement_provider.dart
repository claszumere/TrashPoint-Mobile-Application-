// lib/providers/announcement_provider.dart

import 'package:flutter/material.dart';
import '../core/services/supabase_service.dart';
import '../core/services/announcement_read_service.dart';
import '../models/announcement_model.dart';

class AnnouncementProvider extends ChangeNotifier {
  final AnnouncementReadService _readService = AnnouncementReadService();
  
  List<AnnouncementModel> _announcements = [];
  int _unreadCount = 0;
  bool _isLoading = false;

  List<AnnouncementModel> get announcements => _announcements;
  int get unreadCount => _unreadCount;
  bool get isLoading => _isLoading;

  /// Load announcements and calculate unread count
  Future<void> loadAnnouncements({String? targetAudience}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await SupabaseService.fetchAnnouncements(
        targetAudience: targetAudience,
      );

      _announcements = response
          .map((map) => AnnouncementModel.fromMap(map))
          .where((a) => a.shouldDisplay && 
              (targetAudience == null || a.isVisibleTo(targetAudience)))
          .toList();

      // Sort by date (newest first)
      _announcements.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      // Calculate unread count
      final announcementIds = _announcements.map((a) => a.id).toList();
      _unreadCount = _readService.getUnreadCount(announcementIds);

      debugPrint('📬 Announcements: ${_announcements.length}, Unread: $_unreadCount');
    } catch (e) {
      debugPrint('❌ Error loading announcements: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Mark an announcement as read
  Future<void> markAsRead(String announcementId) async {
    if (_readService.isUnread(announcementId)) {
      await _readService.markAsRead(announcementId);
      _unreadCount = _unreadCount > 0 ? _unreadCount - 1 : 0;
      notifyListeners();
    }
  }

  /// Mark all as read
  Future<void> markAllAsRead() async {
    final unreadIds = _announcements
        .map((a) => a.id)
        .where((id) => _readService.isUnread(id))
        .toList();
    
    if (unreadIds.isNotEmpty) {
      await _readService.markAllAsRead(unreadIds);
      _unreadCount = 0;
      notifyListeners();
    }
  }

  /// Check if announcement is unread
  bool isUnread(String announcementId) {
    return _readService.isUnread(announcementId);
  }

  /// Increment unread count (for new announcements)
  void incrementUnreadCount() {
    _unreadCount++;
    notifyListeners();
  }
}