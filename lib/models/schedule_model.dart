// lib/models/schedule_model.dart

import 'package:flutter/material.dart';

class ScheduleModel {
  final String id;
  final String title;
  final String? description;
  final DateTime? scheduleDate;
  final String? scheduleTime;
  final String? day;
  final String? location;
  final String trashType;
  final String? assignedCollectorId;
  final String targetAudience;
  final String status;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Collector info (from join)
  final String? collectorName;
  final String? collectorVehicle;

  ScheduleModel({
    required this.id,
    required this.title,
    this.description,
    this.scheduleDate,
    this.scheduleTime,
    this.day,
    this.location,
    required this.trashType,
    this.assignedCollectorId,
    required this.targetAudience,
    required this.status,
    this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    this.collectorName,
    this.collectorVehicle,
  });

  /// Create from Supabase Map
  factory ScheduleModel.fromMap(Map<String, dynamic> map) {
    // Handle nested collector data
    final collectorData = map['collectors'] as Map<String, dynamic>?;

    // ✅ FIXED: Check both field names for backward compatibility
    final assignedCollector = map['assigned_collector_id']  // ✅ Primary (from web)
        ?? map['assigned_collector']                         // Fallback (legacy)
        ?? map['collector_id'];                              // Another fallback

    // ✅ NEW: Debug logging
    debugPrint('📋 Parsing schedule: ${map['title']}');
    debugPrint('   - assigned_collector_id: ${map['assigned_collector_id']}');
    debugPrint('   - assigned_collector: ${map['assigned_collector']}');
    debugPrint('   - target_audience: ${map['target_audience']}');
    debugPrint('   - Final assignedCollectorId: $assignedCollector');

    return ScheduleModel(
      id: map['id']?.toString() ?? '',
      title: map['title'] ?? 'Untitled Schedule',
      description: map['description'],
      scheduleDate: map['schedule_date'] != null
          ? DateTime.tryParse(map['schedule_date'].toString())
          : null,
      scheduleTime: map['schedule_time'],
      day: map['day'],
      location: map['location'],
      trashType: map['trash_type'] ?? 'all',
      assignedCollectorId: assignedCollector?.toString(),  // ✅ FIXED
      targetAudience: map['target_audience'] ?? 'all',
      status: map['status'] ?? 'scheduled',
      createdBy: map['created_by'],
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      collectorName: collectorData?['name'],
      collectorVehicle: collectorData?['vehicle_number'],
    );
  }

  /// Convert to Map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'schedule_date': scheduleDate?.toIso8601String().split('T')[0],
      'schedule_time': scheduleTime,
      'day': day,
      'location': location,
      'trash_type': trashType,
      'assigned_collector_id': assignedCollectorId,  // ✅ FIXED: Use correct field name
      'target_audience': targetAudience,
      'status': status,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// ✅ UPDATED: Check if schedule is visible to a collector
  /// Handles: 'all', 'collectors', 'specific', 'residents'
  bool isVisibleToCollector(String collectorId) {
    final audienceLower = targetAudience.toLowerCase().trim();

    debugPrint('🔍 isVisibleToCollector check:');
    debugPrint('   - audience: $audienceLower');
    debugPrint('   - assignedCollectorId: $assignedCollectorId');
    debugPrint('   - current collectorId: $collectorId');

    // 'all' - everyone sees it
    if (audienceLower == 'all') {
      debugPrint('   ✅ Visible: audience is "all"');
      return true;
    }

    // 'collectors' - all collectors see it
    if (audienceLower == 'collectors' || audienceLower == 'collector') {
      debugPrint('   ✅ Visible: audience is "collectors"');
      return true;
    }

    // 'specific' - only assigned collector sees it
    if (audienceLower == 'specific') {
      final isAssigned = assignedCollectorId == collectorId;
      debugPrint('   ${isAssigned ? '✅' : '❌'} Specific: assigned=$assignedCollectorId, current=$collectorId');
      return isAssigned;
    }

    // 'residents' - collectors don't see it
    if (audienceLower == 'residents' || audienceLower == 'resident') {
      debugPrint('   ❌ Not visible: residents only');
      return false;
    }

    // Default: show it
    debugPrint('   ✅ Visible: default');
    return true;
  }

  /// Check if schedule is for a specific user role (legacy method)
  /// Handles: 'all', 'resident', 'residents', 'collector', 'collectors'
  bool isVisibleTo(String userRole) {
    final audienceLower = targetAudience.toLowerCase().trim();
    final roleLower = userRole.toLowerCase().trim();

    // Handle 'all' case
    if (audienceLower == 'all') {
      return true;
    }

    // Handle 'specific' - this method can't check specific assignment
    // Use isVisibleToCollector() for that
    if (audienceLower == 'specific') {
      // If role is collector, we need the ID to check - return true to not filter out
      // The caller should use isVisibleToCollector() instead
      if (roleLower == 'collector' || roleLower == 'collectors') {
        return true; // Will be filtered properly by isVisibleToCollector
      }
      return false;
    }

    // Handle exact match
    if (audienceLower == roleLower) {
      return true;
    }

    // Handle plural forms
    if (audienceLower == '${roleLower}s') {
      return true;
    }

    if ('${audienceLower}s' == roleLower) {
      return true;
    }

    if (audienceLower.endsWith('s')) {
      final audienceWithoutS = audienceLower.substring(0, audienceLower.length - 1);
      if (audienceWithoutS == roleLower) {
        return true;
      }
    }

    if (roleLower.endsWith('s')) {
      final roleWithoutS = roleLower.substring(0, roleLower.length - 1);
      if (roleWithoutS == audienceLower) {
        return true;
      }
    }

    return false;
  }

  /// Check if schedule is for a specific collector
  bool isAssignedTo(String collectorId) {
    // If no specific assignment, it's for all collectors
    if (assignedCollectorId == null || assignedCollectorId!.isEmpty) {
      return true;
    }
    return assignedCollectorId == collectorId;
  }

  /// ✅ NEW: Check if this is a specifically assigned schedule
  bool get isSpecificAssignment => targetAudience.toLowerCase() == 'specific';

  /// Check if schedule is today
  bool get isToday {
    if (scheduleDate == null) return false;
    final now = DateTime.now();
    return scheduleDate!.year == now.year &&
        scheduleDate!.month == now.month &&
        scheduleDate!.day == now.day;
  }

  /// Check if schedule is upcoming (today or future)
  bool get isUpcoming {
    if (scheduleDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final scheduleDay = DateTime(
      scheduleDate!.year,
      scheduleDate!.month,
      scheduleDate!.day,
    );
    return scheduleDay.isAfter(today) || scheduleDay.isAtSameMomentAs(today);
  }

  /// Check if schedule is on a specific date
  bool isOnDate(DateTime date) {
    if (scheduleDate == null) return false;
    return scheduleDate!.year == date.year &&
        scheduleDate!.month == date.month &&
        scheduleDate!.day == date.day;
  }

  /// Get formatted date string
  String get formattedDate {
    if (scheduleDate == null) return 'No date';
    return '${_monthName(scheduleDate!.month)} ${scheduleDate!.day}, ${scheduleDate!.year}';
  }

  /// Get formatted time string
  String get formattedTime {
    if (scheduleTime == null || scheduleTime!.isEmpty) return '';
    try {
      final parts = scheduleTime!.split(':');
      if (parts.isEmpty) return scheduleTime!;
      
      int hour = int.parse(parts[0]);
      final minute = parts.length > 1 ? parts[1] : '00';
      final period = hour >= 12 ? 'PM' : 'AM';
      
      if (hour > 12) hour -= 12;
      if (hour == 0) hour = 12;
      
      return '$hour:$minute $period';
    } catch (e) {
      return scheduleTime!;
    }
  }

  /// Get short formatted date
  String get shortFormattedDate {
    if (scheduleDate == null) return 'No date';
    return '${scheduleDate!.month}/${scheduleDate!.day}/${scheduleDate!.year}';
  }

  String _monthName(int month) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    if (month < 1 || month > 12) return 'Unknown';
    return months[month - 1];
  }

  /// Get color based on trash type
  Color get trashTypeColor {
    switch (trashType.toLowerCase()) {
      case 'biodegradable':
        return Colors.green;
      case 'non-biodegradable':
        return Colors.blue;
      case 'recyclable':
      case 'recyclables':
        return Colors.orange;
      case 'hazardous':
      case 'hazard':
        return Colors.red;
      case 'all':
      case 'all types':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  /// Get light color based on trash type (for backgrounds)
  Color get trashTypeColorLight {
    switch (trashType.toLowerCase()) {
      case 'biodegradable':
        return Colors.green.shade100;
      case 'non-biodegradable':
        return Colors.blue.shade100;
      case 'recyclable':
      case 'recyclables':
        return Colors.orange.shade100;
      case 'hazardous':
      case 'hazard':
        return Colors.red.shade100;
      case 'all':
      case 'all types':
        return Colors.purple.shade100;
      default:
        return Colors.grey.shade100;
    }
  }

  /// Get icon based on trash type
  IconData get trashTypeIcon {
    switch (trashType.toLowerCase()) {
      case 'biodegradable':
        return Icons.eco;
      case 'non-biodegradable':
        return Icons.delete_outline;
      case 'recyclable':
      case 'recyclables':
        return Icons.recycling;
      case 'hazardous':
      case 'hazard':
        return Icons.warning_amber;
      case 'all':
      case 'all types':
        return Icons.all_inclusive;
      default:
        return Icons.delete;
    }
  }

  /// Get status color
  Color get statusColor {
    switch (status.toLowerCase()) {
      case 'completed':
        return Colors.green;
      case 'in_progress':
      case 'in-progress':
      case 'in progress':
        return Colors.blue;
      case 'cancelled':
      case 'canceled':
        return Colors.red;
      case 'scheduled':
      case 'pending':
      default:
        return Colors.orange;
    }
  }

  /// Get status icon
  IconData get statusIcon {
    switch (status.toLowerCase()) {
      case 'completed':
        return Icons.check_circle;
      case 'in_progress':
      case 'in-progress':
      case 'in progress':
        return Icons.pending;
      case 'cancelled':
      case 'canceled':
        return Icons.cancel;
      case 'scheduled':
      case 'pending':
      default:
        return Icons.schedule;
    }
  }

  /// Copy with updated fields
  ScheduleModel copyWith({
    String? id,
    String? title,
    String? description,
    DateTime? scheduleDate,
    String? scheduleTime,
    String? day,
    String? location,
    String? trashType,
    String? assignedCollectorId,
    String? targetAudience,
    String? status,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? collectorName,
    String? collectorVehicle,
  }) {
    return ScheduleModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      scheduleDate: scheduleDate ?? this.scheduleDate,
      scheduleTime: scheduleTime ?? this.scheduleTime,
      day: day ?? this.day,
      location: location ?? this.location,
      trashType: trashType ?? this.trashType,
      assignedCollectorId: assignedCollectorId ?? this.assignedCollectorId,
      targetAudience: targetAudience ?? this.targetAudience,
      status: status ?? this.status,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      collectorName: collectorName ?? this.collectorName,
      collectorVehicle: collectorVehicle ?? this.collectorVehicle,
    );
  }

  @override
  String toString() {
    return 'ScheduleModel(id: $id, title: $title, date: $scheduleDate, '
        'time: $scheduleTime, location: $location, trashType: $trashType, '
        'targetAudience: $targetAudience, assignedCollectorId: $assignedCollectorId, status: $status)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ScheduleModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}