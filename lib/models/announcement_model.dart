// lib/models/announcement_model.dart

class AnnouncementModel {
  final String id;
  final String title;
  final String message;
  final String type;
  final String targetAudience;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final bool isActive;

  AnnouncementModel({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.targetAudience,
    this.createdBy,
    required this.createdAt,
    this.expiresAt,
    required this.isActive,
  });

  /// Create from Supabase Map
  factory AnnouncementModel.fromMap(Map<String, dynamic> map) {
    return AnnouncementModel(
      id: map['id']?.toString() ?? '',
      title: map['title'] ?? 'No Title',
      message: map['message'] ?? '',
      type: map['type'] ?? 'general',
      targetAudience: map['target_audience'] ?? 'all',
      createdBy: map['created_by'],
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      expiresAt: map['expires_at'] != null
          ? DateTime.tryParse(map['expires_at'].toString())
          : null,
      isActive: map['is_active'] ?? true,
    );
  }

  /// Convert to Map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'message': message,
      'type': type,
      'target_audience': targetAudience,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'expires_at': expiresAt?.toIso8601String(),
      'is_active': isActive,
    };
  }

  /// Check if announcement is visible to a specific user role
  /// Handles: 'all', 'resident', 'residents', 'Residents', 'collector', 'collectors', 'Collectors'
  bool isVisibleTo(String userRole) {
    final audienceLower = targetAudience.toLowerCase().trim();
    final roleLower = userRole.toLowerCase().trim();

    print('🔍 Announcement visibility: audience="$audienceLower" vs role="$roleLower"'); // Debug

    // Handle 'all' case
    if (audienceLower == 'all') {
      print('✅ Visible: audience is "all"');
      return true;
    }

    // Handle exact match
    if (audienceLower == roleLower) {
      print('✅ Visible: exact match');
      return true;
    }

    // Handle plural forms (residents vs resident, collectors vs collector)
    // Case: audience="residents", role="resident"
    if (audienceLower == '${roleLower}s') {
      print('✅ Visible: plural match (${roleLower}s)');
      return true;
    }

    // Case: audience="resident", role="residents"
    if ('${audienceLower}s' == roleLower) {
      print('✅ Visible: singular to plural match');
      return true;
    }

    // Handle removing trailing 's' from audience
    if (audienceLower.endsWith('s')) {
      final audienceWithoutS = audienceLower.substring(0, audienceLower.length - 1);
      if (audienceWithoutS == roleLower) {
        print('✅ Visible: audience without s matches role');
        return true;
      }
    }

    // Handle removing trailing 's' from role
    if (roleLower.endsWith('s')) {
      final roleWithoutS = roleLower.substring(0, roleLower.length - 1);
      if (roleWithoutS == audienceLower) {
        print('✅ Visible: role without s matches audience');
        return true;
      }
    }

    print('❌ Not visible: no match found');
    return false;
  }

  /// Check if announcement has expired
  bool get isExpired {
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }

  /// Check if announcement should be displayed
  bool get shouldDisplay => isActive && !isExpired;

  /// Get formatted date
  String get formattedDate {
    return '${createdAt.month}/${createdAt.day}/${createdAt.year}';
  }

  /// Get icon based on type
  String get typeIcon {
    switch (type.toLowerCase()) {
      case 'maintenance':
        return '🔧';
      case 'schedule':
        return '📅';
      case 'reminder':
        return '⏰';
      case 'warning':
        return '⚠️';
      case 'urgent':
        return '🚨';
      default:
        return '📢';
    }
  }

  @override
  String toString() {
    return 'AnnouncementModel(id: $id, title: $title, targetAudience: $targetAudience, isActive: $isActive)';
  }
}