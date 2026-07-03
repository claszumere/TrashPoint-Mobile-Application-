// lib/screens/resident/resident_calendar.dart

import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/supabase_service.dart';
import '../../models/schedule_model.dart';

class ResidentCalendarPage extends StatefulWidget {
  const ResidentCalendarPage({super.key});

  @override
  State<ResidentCalendarPage> createState() => _ResidentCalendarPageState();
}

class _ResidentCalendarPageState extends State<ResidentCalendarPage> {
  late DateTime _focusedDay;
  DateTime? _selectedDay;

  List<ScheduleModel> _allSchedules = [];
  List<ScheduleModel> _selectedDaySchedules = [];
  bool _isLoading = true;
  String? _error;
  RealtimeChannel? _subscription;

  @override
  void initState() {
    super.initState();
    _focusedDay = DateTime.now();
    _selectedDay = _focusedDay;
    _loadSchedules();
    _subscribeToRealTimeUpdates();
  }

  @override
  void dispose() {
    _subscription?.unsubscribe();
    super.dispose();
  }

  /// Fetch schedules from Supabase for residents
  Future<void> _loadSchedules() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Fetch schedules visible to residents
      final response = await SupabaseService.fetchSchedules(
        targetAudience: 'resident',
      );

      final schedules = response
          .map((map) => ScheduleModel.fromMap(map))
          .where((s) => s.isVisibleTo('resident'))
          .toList();

      // Sort by date
      schedules.sort((a, b) {
        if (a.scheduleDate == null && b.scheduleDate == null) return 0;
        if (a.scheduleDate == null) return 1;
        if (b.scheduleDate == null) return -1;
        return a.scheduleDate!.compareTo(b.scheduleDate!);
      });

      if (!mounted) return;

      setState(() {
        _allSchedules = schedules;
        _updateSelectedDaySchedules();
        _isLoading = false;
      });

      debugPrint('✅ Loaded ${schedules.length} schedules for resident');
    } catch (e) {
      debugPrint('❌ Error loading schedules: $e');
      if (!mounted) return;

      setState(() {
        _error = 'Failed to load schedules';
        _isLoading = false;
      });
    }
  }

  /// Update schedules for selected day
  void _updateSelectedDaySchedules() {
    if (_selectedDay == null) {
      _selectedDaySchedules = [];
      return;
    }

    _selectedDaySchedules = _allSchedules
        .where((schedule) => schedule.isOnDate(_selectedDay!))
        .toList();
  }

  /// Get schedules for a specific day (for calendar markers)
  List<ScheduleModel> _getSchedulesForDay(DateTime day) {
    return _allSchedules.where((schedule) => schedule.isOnDate(day)).toList();
  }

  /// Subscribe to real-time schedule updates
  void _subscribeToRealTimeUpdates() {
    _subscription = SupabaseService.subscribeToSchedules((payload) {
      if (!mounted) return;

      final newRecord = payload['new'];
      if (newRecord == null) return;

      final schedule = ScheduleModel.fromMap(newRecord);

      // Check if the schedule is relevant to residents
      if (schedule.isVisibleTo('resident')) {
        setState(() {
          // Check if schedule already exists (update) or is new
          final existingIndex =
              _allSchedules.indexWhere((s) => s.id == schedule.id);
          if (existingIndex != -1) {
            _allSchedules[existingIndex] = schedule;
          } else {
            _allSchedules.add(schedule);
          }

          // Re-sort
          _allSchedules.sort((a, b) {
            if (a.scheduleDate == null && b.scheduleDate == null) return 0;
            if (a.scheduleDate == null) return 1;
            if (b.scheduleDate == null) return -1;
            return a.scheduleDate!.compareTo(b.scheduleDate!);
          });

          _updateSelectedDaySchedules();
        });

        // Show notification for new schedules
        if (mounted && payload['event'] == 'INSERT') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('📅 New Schedule: ${schedule.title}'),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Check if opened from drawer (has back navigation) or bottom nav
    final bool canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: canPop
          ? AppBar(
              title: const Text('Collection Calendar'),
              centerTitle: true,
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.pop(context),
              ),
              actions: [
                IconButton(
                  onPressed: _loadSchedules,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                ),
              ],
            )
          : null,
      body: SafeArea(
        // ✅ FIX: Wrap body content in Material widget
        child: Material(
          color: Colors.white,
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? _buildErrorState()
                  : Column(
                      children: [
                        // Header with refresh (when no AppBar)
                        if (!canPop) _buildHeader(theme),

                        // Calendar
                        _buildCalendar(theme),

                        // Schedules List
                        Expanded(
                          child: _buildSchedulesList(theme),
                        ),
                      ],
                    ),
        ),
      ),
    );
  }

  /// Header with refresh button (when no AppBar)
  Widget _buildHeader(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Collection Schedule',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Colors.green.shade700,
            ),
          ),
          // ✅ FIX: Wrap IconButton with Material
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
            onPressed: _loadSchedules,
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
          // ✅ FIX: Wrap chevron icons in Container
          leftChevronIcon: Container(
            padding: const EdgeInsets.all(4),
            child: const Icon(
              Icons.chevron_left,
              color: Colors.black87,
              size: 20,
            ),
          ),
          rightChevronIcon: Container(
            padding: const EdgeInsets.all(4),
            child: const Icon(
              Icons.chevron_right,
              color: Colors.black87,
              size: 20,
            ),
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
          weekendTextStyle:
              const TextStyle(color: Colors.black87, fontSize: 13),
          defaultTextStyle:
              const TextStyle(color: Colors.black87, fontSize: 13),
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
                    _selectedDay != null &&
                            isSameDay(_selectedDay, DateTime.now())
                        ? "Today's Collections"
                        : 'Collections for ${_selectedDay?.day ?? ''}/${_selectedDay?.month ?? ''}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
              'No Collections Scheduled',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'No trash collection scheduled for this day',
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: schedule.trashTypeColorLight,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(schedule.trashTypeIcon,
                            size: 16, color: schedule.trashTypeColor),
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
                  if (schedule.description != null &&
                      schedule.description!.isNotEmpty)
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
                  if (schedule.location != null &&
                      schedule.location!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _DetailRow(
                      icon: Icons.location_on,
                      label: 'Area',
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

                  const SizedBox(height: 24),

                  // Reminder text
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blue.shade100),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.lightbulb_outline,
                            color: Colors.blue.shade600, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Remember to prepare your ${schedule.trashType.toLowerCase()} waste before the collection time.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.blue.shade700,
                            ),
                          ),
                        ),
                      ],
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
      // ✅ FIX: InkWell is already wrapped with Material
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
                      Text(
                        schedule.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 14,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            schedule.trashType,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.grey.shade700,
                            ),
                          ),
                          if (schedule.scheduleTime != null) ...[
                            const SizedBox(width: 12),
                            Icon(
                              Icons.access_time,
                              size: 14,
                              color: Colors.grey.shade600,
                            ),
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
                      if (schedule.location != null &&
                          schedule.location!.isNotEmpty) ...[
                        const SizedBox(height: 4),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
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
                    Icon(
                      Icons.chevron_right,
                      color: Colors.grey.shade400,
                      size: 20,
                    ),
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