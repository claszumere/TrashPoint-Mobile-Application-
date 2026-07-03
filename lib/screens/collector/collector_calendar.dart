// lib/screens/collector/collector_calendar.dart

import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/supabase_service.dart';
import '../../models/schedule_model.dart';

class CollectorCalendar extends StatefulWidget {
  const CollectorCalendar({super.key});

  @override
  State<CollectorCalendar> createState() => _CollectorCalendarState();
}

class _CollectorCalendarState extends State<CollectorCalendar> {
  late DateTime _focusedDay;
  DateTime? _selectedDay;

  List<ScheduleModel> _allSchedules = [];
  List<ScheduleModel> _selectedDaySchedules = [];
  bool _isLoading = true;
  String? _error;
  RealtimeChannel? _subscription;
  
  String? _collectorId;

  @override
  void initState() {
    super.initState();
    _focusedDay = DateTime.now();
    _selectedDay = _focusedDay;
    _collectorId = SupabaseService.currentUser?.id;
    _loadSchedules();
    _subscribeToRealTimeUpdates();
  }

  @override
  void dispose() {
    _unsubscribe();
    super.dispose();
  }

  Future<void> _unsubscribe() async {
    if (_subscription != null) {
      await SupabaseService.unsubscribe(_subscription!);
      _subscription = null;
    }
  }

  Future<void> _loadSchedules() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final collectorId = _collectorId;
      
      if (collectorId == null) {
        setState(() {
          _error = 'User not logged in';
          _isLoading = false;
        });
        return;
      }

      debugPrint('📅 Loading schedules for collector: $collectorId');

      final response = await SupabaseService.fetchCollectorSchedules(
        collectorId: collectorId,
        includeCompleted: true,
      );

      debugPrint('📅 Received ${response.length} schedules from API');

      final schedules = response.map((map) {
        return ScheduleModel.fromMap(map);
      }).toList();

      final filteredSchedules = schedules.where((schedule) {
        return _isScheduleVisibleToCollector(schedule, collectorId);
      }).toList();

      debugPrint('📅 After filtering: ${filteredSchedules.length} schedules');

      filteredSchedules.sort((a, b) {
        if (a.scheduleDate == null && b.scheduleDate == null) return 0;
        if (a.scheduleDate == null) return 1;
        if (b.scheduleDate == null) return -1;
        return a.scheduleDate!.compareTo(b.scheduleDate!);
      });

      if (!mounted) return;
      
      setState(() {
        _allSchedules = filteredSchedules;
        _updateSelectedDaySchedules();
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('❌ Error loading schedules: $e');
      if (!mounted) return;
      
      setState(() {
        _error = 'Failed to load schedules: $e';
        _isLoading = false;
      });
    }
  }

  bool _isScheduleVisibleToCollector(ScheduleModel schedule, String collectorId) {
    final targetAudience = schedule.targetAudience.toLowerCase();
    final assignedCollectorId = schedule.assignedCollectorId;

    if (targetAudience == 'all') return true;
    if (targetAudience == 'collectors' || targetAudience == 'collector') return true;
    if (targetAudience == 'specific') {
      return assignedCollectorId == collectorId;
    }
    if (targetAudience == 'residents' || targetAudience == 'resident') return false;

    return true;
  }

  void _updateSelectedDaySchedules() {
    if (_selectedDay == null) {
      _selectedDaySchedules = [];
      return;
    }

    _selectedDaySchedules = _allSchedules
        .where((schedule) => schedule.isOnDate(_selectedDay!))
        .toList();
  }

  List<ScheduleModel> _getSchedulesForDay(DateTime day) {
    return _allSchedules.where((schedule) => schedule.isOnDate(day)).toList();
  }

  void _subscribeToRealTimeUpdates() {
    final collectorId = _collectorId;
    
    if (collectorId == null) {
      debugPrint('⚠️ Cannot subscribe to schedules: No collector ID');
      return;
    }

    debugPrint('📡 Subscribing to schedule updates for collector: $collectorId');

    _subscription = SupabaseService.subscribeToSchedules((payload) {
      debugPrint('📡 Realtime schedule event received');
      _handleRealtimeScheduleUpdate(payload, collectorId);
    });
  }

  void _handleRealtimeScheduleUpdate(Map<String, dynamic> payload, String collectorId) {
    if (!mounted) return;
    
    try {
      final eventType = payload['event']?.toString().toLowerCase() ?? 'insert';
      final newRecord = payload['new'] as Map<String, dynamic>?;
      final oldRecord = payload['old'] as Map<String, dynamic>?;

      if (eventType == 'delete' && oldRecord != null) {
        final deletedId = oldRecord['id']?.toString();
        if (deletedId != null) {
          setState(() {
            _allSchedules.removeWhere((s) => s.id == deletedId);
            _updateSelectedDaySchedules();
          });
        }
        return;
      }

      if (newRecord == null) return;

      final schedule = ScheduleModel.fromMap(newRecord);

      if (!_isScheduleVisibleToCollector(schedule, collectorId)) {
        setState(() {
          _allSchedules.removeWhere((s) => s.id == schedule.id);
          _updateSelectedDaySchedules();
        });
        return;
      }

      setState(() {
        final existingIndex = _allSchedules.indexWhere((s) => s.id == schedule.id);
        
        if (existingIndex != -1) {
          _allSchedules[existingIndex] = schedule;
        } else {
          _allSchedules.add(schedule);
        }

        _allSchedules.sort((a, b) {
          if (a.scheduleDate == null && b.scheduleDate == null) return 0;
          if (a.scheduleDate == null) return 1;
          if (b.scheduleDate == null) return -1;
          return a.scheduleDate!.compareTo(b.scheduleDate!);
        });

        _updateSelectedDaySchedules();
      });

      if (eventType == 'insert' && mounted) {
        _showNewScheduleNotification(schedule);
      }
    } catch (e) {
      debugPrint('❌ Error handling realtime update: $e');
    }
  }

  void _showNewScheduleNotification(ScheduleModel schedule) {
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.calendar_today, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('New Schedule', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                    schedule.title,
                    style: const TextStyle(fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: Colors.green.shade600,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'View',
          textColor: Colors.white,
          onPressed: () {
            if (schedule.scheduleDate != null) {
              setState(() {
                _selectedDay = schedule.scheduleDate;
                _focusedDay = schedule.scheduleDate!;
                _updateSelectedDaySchedules();
              });
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // ✅ FIX: Wrap entire widget in Material to prevent "No Material widget found" error
    return Material(
      color: Colors.white,
      child: _buildContent(theme),
    );
  }

  Widget _buildContent(ThemeData theme) {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Loading schedules...'),
          ],
        ),
      );
    }

    if (_error != null) {
      return _buildErrorState();
    }

    return Column(
      children: [
        // Header with refresh button
        _buildHeader(theme),

        // Calendar and list
        Expanded(
          child: Column(
            children: [
              _buildCalendar(theme),
              Expanded(
                child: _buildSchedulesList(theme),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Collection Schedule',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade700,
                ),
              ),
              Text(
                '${_allSchedules.length} schedules',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
          Row(
            children: [
              // Connection indicator
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _subscription != null ? Colors.green : Colors.orange,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _subscription != null ? 'Live' : 'Offline',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.green.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // ✅ FIX: Use Material-wrapped IconButton
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _loadSchedules,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      Icons.refresh,
                      color: Colors.green.shade700,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ],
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
            Icon(Icons.error_outline, size: 64, color: Colors.red.shade300),
            const SizedBox(height: 16),
            Text(
              'Failed to Load Schedules',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.red.shade700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? 'Unknown error',
              style: TextStyle(color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadSchedules,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade600,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendar(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: TableCalendar<ScheduleModel>(
        firstDay: DateTime.utc(2022, 1, 1),
        lastDay: DateTime.utc(2035, 12, 31),
        focusedDay: _focusedDay,
        selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
        eventLoader: _getSchedulesForDay,
        onDaySelected: (selectedDay, focusedDay) {
          setState(() {
            _selectedDay = selectedDay;
            _focusedDay = focusedDay;
            _updateSelectedDaySchedules();
          });
        },
        rowHeight: 40,
        daysOfWeekHeight: 20,
        headerStyle: HeaderStyle(
          formatButtonVisible: false,
          titleCentered: true,
          headerPadding: const EdgeInsets.symmetric(vertical: 8),
          titleTextStyle: theme.textTheme.titleSmall!.copyWith(
            color: Colors.black87,
            fontWeight: FontWeight.w600,
          ),
          // ✅ FIX: Use simple Icon instead of IconButton for chevrons
          leftChevronIcon: Container(
            padding: const EdgeInsets.all(4),
            child: const Icon(Icons.chevron_left, color: Colors.black87, size: 20),
          ),
          rightChevronIcon: Container(
            padding: const EdgeInsets.all(4),
            child: const Icon(Icons.chevron_right, color: Colors.black87, size: 20),
          ),
        ),
        calendarStyle: CalendarStyle(
          isTodayHighlighted: true,
          cellMargin: const EdgeInsets.all(2),
          selectedDecoration: BoxDecoration(
            color: Colors.green.shade700,
            shape: BoxShape.circle,
          ),
          todayDecoration: BoxDecoration(
            color: Colors.green.shade200,
            shape: BoxShape.circle,
          ),
          markerDecoration: BoxDecoration(
            color: Colors.orange.shade400,
            shape: BoxShape.circle,
          ),
          markersMaxCount: 3,
          weekendTextStyle: const TextStyle(color: Colors.black87, fontSize: 13),
          defaultTextStyle: const TextStyle(color: Colors.black87, fontSize: 13),
          outsideDaysVisible: false,
        ),
        daysOfWeekStyle: DaysOfWeekStyle(
          weekdayStyle: TextStyle(
            color: Colors.green.shade700,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
          weekendStyle: TextStyle(
            color: Colors.green.shade700,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
        calendarBuilders: CalendarBuilders(
          markerBuilder: (context, date, events) {
            if (events.isEmpty) return null;
            return Positioned(
              bottom: 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: events.take(3).map((event) {
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 0.5),
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: event.trashTypeColor,
                      shape: BoxShape.circle,
                    ),
                  );
                }).toList(),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSchedulesList(ThemeData theme) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _selectedDay != null && isSameDay(_selectedDay, DateTime.now())
                        ? "Today's Schedules"
                        : 'Schedules for ${_selectedDay?.day ?? ''}/${_selectedDay?.month ?? ''}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.green.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_allSchedules.where((s) => s.isUpcoming).length} Upcoming',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Schedules List
          Expanded(
            child: _selectedDaySchedules.isEmpty
                ? _buildEmptyState(theme)
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _selectedDaySchedules.length,
                    itemBuilder: (context, index) {
                      final schedule = _selectedDaySchedules[index];
                      return _ScheduleCard(
                        schedule: schedule,
                        onTap: () => _showScheduleDetails(schedule),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.event_available,
              size: 36,
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 8),
            Text(
              'No Schedules',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'No collection scheduled for this day',
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.grey.shade500,
                fontSize: 11,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _showScheduleDetails(ScheduleModel schedule) {
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.5,
          minChildSize: 0.3,
          maxChildSize: 0.8,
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

                  // Trash type badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: schedule.trashTypeColorLight,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(schedule.trashTypeIcon, size: 16, color: schedule.trashTypeColor),
                        const SizedBox(width: 6),
                        Text(
                          schedule.trashType.toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: schedule.trashTypeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Title
                  Text(
                    schedule.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Description
                  if (schedule.description != null && schedule.description!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(
                        schedule.description!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),

                  Divider(color: Colors.grey.shade200),
                  const SizedBox(height: 16),

                  // Schedule Details
                  _DetailRow(
                    icon: Icons.calendar_today,
                    label: 'Date',
                    value: schedule.formattedDate,
                  ),
                  if (schedule.scheduleTime != null) ...[
                    const SizedBox(height: 12),
                    _DetailRow(
                      icon: Icons.access_time,
                      label: 'Time',
                      value: schedule.formattedTime,
                    ),
                  ],
                  if (schedule.location != null && schedule.location!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _DetailRow(
                      icon: Icons.location_on,
                      label: 'Location',
                      value: schedule.location!,
                    ),
                  ],
                  const SizedBox(height: 12),
                  _DetailRow(
                    icon: Icons.info_outline,
                    label: 'Status',
                    value: schedule.status.toUpperCase().replaceAll('_', ' '),
                    valueColor: schedule.statusColor,
                  ),
                  
                  if (schedule.targetAudience == 'specific') ...[
                    const SizedBox(height: 12),
                    _DetailRow(
                      icon: Icons.person,
                      label: 'Assignment',
                      value: 'Assigned to you',
                      valueColor: Colors.green.shade700,
                    ),
                  ],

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
// =================== SCHEDULE CARD WIDGET ===================
//
class _ScheduleCard extends StatelessWidget {
  final ScheduleModel schedule;
  final VoidCallback onTap;

  const _ScheduleCard({
    required this.schedule,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: schedule.trashTypeColorLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: schedule.trashTypeColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      // ✅ FIX: Wrap InkWell with Material
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Icon
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    schedule.trashTypeIcon,
                    color: schedule.trashTypeColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),

                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              schedule.title,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (schedule.targetAudience == 'specific')
                            Container(
                              margin: const EdgeInsets.only(left: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.green.shade100,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Assigned',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green.shade700,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.delete_outline, size: 14, color: Colors.grey.shade600),
                          const SizedBox(width: 4),
                          Text(
                            schedule.trashType,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.grey.shade700,
                            ),
                          ),
                          if (schedule.scheduleTime != null) ...[
                            const SizedBox(width: 12),
                            Icon(Icons.access_time, size: 14, color: Colors.grey.shade600),
                            const SizedBox(width: 4),
                            Text(
                              schedule.formattedTime,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (schedule.location != null && schedule.location!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.location_on_outlined, size: 14, color: Colors.grey.shade600),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                schedule.location!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.grey.shade600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                // Status badge & Arrow
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: schedule.statusColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        schedule.status.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: schedule.statusColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Icon(Icons.chevron_right, color: Colors.grey.shade400, size: 20),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

//
// =================== DETAIL ROW WIDGET ===================
//
class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.grey.shade600),
        const SizedBox(width: 12),
        Text(
          '$label:',
          style: TextStyle(
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: valueColor ?? Colors.black87,
            ),
          ),
        ),
      ],
    );
  }
}