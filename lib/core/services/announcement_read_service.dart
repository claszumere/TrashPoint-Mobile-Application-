// lib/core/services/announcement_read_service.dart

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service to track read/unread status of announcements
/// Uses local storage (SharedPreferences) to persist read status
class AnnouncementReadService {
  static const String _readAnnouncementsKey = 'read_announcements';
  static final AnnouncementReadService _instance = AnnouncementReadService._internal();
  
  factory AnnouncementReadService() => _instance;
  AnnouncementReadService._internal();

  Set<String> _readAnnouncementIds = {};
  bool _isInitialized = false;

  /// Initialize the service - call this on app start
  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      final prefs = await SharedPreferences.getInstance();
      final readIds = prefs.getStringList(_readAnnouncementsKey) ?? [];
      _readAnnouncementIds = readIds.toSet();
      _isInitialized = true;
      debugPrint('📬 Loaded ${_readAnnouncementIds.length} read announcements');
    } catch (e) {
      debugPrint('❌ Error loading read announcements: $e');
      _readAnnouncementIds = {};
    }
  }

  /// Check if an announcement has been read
  bool isRead(String announcementId) {
    return _readAnnouncementIds.contains(announcementId);
  }

  /// Check if an announcement is unread
  bool isUnread(String announcementId) {
    return !isRead(announcementId);
  }

  /// Mark an announcement as read
  Future<void> markAsRead(String announcementId) async {
    if (_readAnnouncementIds.contains(announcementId)) return;
    
    _readAnnouncementIds.add(announcementId);
    await _saveToStorage();
    debugPrint('✅ Marked announcement as read: $announcementId');
  }

  /// Mark multiple announcements as read
  Future<void> markAllAsRead(List<String> announcementIds) async {
    _readAnnouncementIds.addAll(announcementIds);
    await _saveToStorage();
    debugPrint('✅ Marked ${announcementIds.length} announcements as read');
  }

  /// Mark an announcement as unread
  Future<void> markAsUnread(String announcementId) async {
    _readAnnouncementIds.remove(announcementId);
    await _saveToStorage();
  }

  /// Get count of unread announcements from a list
  int getUnreadCount(List<String> announcementIds) {
    return announcementIds.where((id) => isUnread(id)).length;
  }

  /// Get list of unread announcement IDs from a list
  List<String> getUnreadIds(List<String> announcementIds) {
    return announcementIds.where((id) => isUnread(id)).toList();
  }

  /// Clear all read status (for testing/reset)
  Future<void> clearAll() async {
    _readAnnouncementIds.clear();
    await _saveToStorage();
    debugPrint('🗑️ Cleared all read announcements');
  }

  /// Save to persistent storage
  Future<void> _saveToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _readAnnouncementsKey, 
        _readAnnouncementIds.toList(),
      );
    } catch (e) {
      debugPrint('❌ Error saving read announcements: $e');
    }
  }

  /// Clean up old read IDs that no longer exist
  Future<void> cleanupOldIds(List<String> currentAnnouncementIds) async {
    final currentSet = currentAnnouncementIds.toSet();
    final oldIds = _readAnnouncementIds.difference(currentSet);
    
    if (oldIds.isNotEmpty) {
      _readAnnouncementIds.removeAll(oldIds);
      await _saveToStorage();
      debugPrint('🧹 Cleaned up ${oldIds.length} old announcement IDs');
    }
  }
}