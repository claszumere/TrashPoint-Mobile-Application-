// lib/screens/common/chatbot/widgets/quick_actions.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../models/chat_message_model.dart';

/// Widget that displays quick action buttons for common questions
class QuickActions extends StatelessWidget {
  final UserRole userRole;
  final Function(String) onActionTap;   // receives query, or sentinel for agent
  final bool enabled;

  const QuickActions({
    super.key,
    required this.userRole,
    required this.onActionTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final actions = userRole == UserRole.resident
        ? _residentQuickActions
        : _collectorQuickActions;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(
          top: BorderSide(color: Colors.grey.shade200, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Section title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(
                  Icons.tips_and_updates_outlined,
                  size: 16,
                  color: Colors.grey.shade600,
                ),
                const SizedBox(width: 6),
                Text(
                  'Quick Actions',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 70,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: actions.length,
              itemBuilder: (context, index) {
                final action = actions[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: _QuickActionCard(
                    icon: action['icon'] as IconData,
                    label: action['label'] as String,
                    query: action['query'] as String,
                    color: action['color'] as Color,
                    onTap: enabled ? onActionTap : null,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Quick actions for residents – added "Chat with Agent"
  static final List<Map<String, dynamic>> _residentQuickActions = [
    {
      'icon': Icons.calendar_month_rounded,
      'label': 'Schedule',
      'query': 'When is my next garbage collection schedule?',
      'color': Colors.blue,
    },
    {
      'icon': Icons.recycling_rounded,
      'label': 'Segregate',
      'query': 'How do I properly segregate my waste?',
      'color': Colors.green,
    },
    {
      'icon': Icons.qr_code_rounded,
      'label': 'QR Code',
      'query': 'Where can I find my QR code and how do I use it?',
      'color': Colors.purple,
    },
    {
      'icon': Icons.support_agent_rounded,          // 🆕
      'label': 'Agent',                             // 🆕
      'query': '__AGENT_MODE__',                    // 🆕 sentinel
      'color': Colors.teal,                         // 🆕
    },
    {
      'icon': Icons.warning_amber_rounded,
      'label': 'Violations',
      'query': 'How can I check my violations and submit an appeal?',
      'color': Colors.orange,
    },
    {
      'icon': Icons.report_problem_rounded,
      'label': 'Report',
      'query': 'How do I report a missed collection or app issue?',
      'color': Colors.red,
    },
    {
      'icon': Icons.person_rounded,
      'label': 'Account',
      'query': 'How do I update my profile and account settings?',
      'color': Colors.indigo,
    },
    {
      'icon': Icons.help_outline_rounded,
      'label': 'Help',
      'query': 'What can you help me with?',
      'color': Colors.blueGrey,
    },
  ];

  /// Quick actions for collectors – added "Chat with Agent"
  static final List<Map<String, dynamic>> _collectorQuickActions = [
    {
      'icon': Icons.qr_code_scanner_rounded,
      'label': 'Scanner',
      'query': 'How do I use the QR scanner to log collections?',
      'color': Colors.blue,
    },
    {
      'icon': Icons.route_rounded,
      'label': 'Route',
      'query': 'How can I view my assigned collection route for today?',
      'color': Colors.green,
    },
    {
      'icon': Icons.support_agent_rounded,          // 🆕
      'label': 'Agent',                             // 🆕
      'query': '__AGENT_MODE__',                    // 🆕 sentinel
      'color': Colors.teal,                         // 🆕
    },
    {
      'icon': Icons.history_rounded,
      'label': 'Logs',
      'query': 'Where can I see my collection history and logs?',
      'color': Colors.purple,
    },
    {
      'icon': Icons.calendar_month_rounded,
      'label': 'Schedule',
      'query': 'How do I check my collection schedule?',
      'color': Colors.orange,
    },
    {
      'icon': Icons.report_problem_rounded,
      'label': 'Report',
      'query': 'How do I report an issue during collection?',
      'color': Colors.red,
    },
    {
      'icon': Icons.person_rounded,
      'label': 'Account',
      'query': 'How do I update my profile and account settings?',
      'color': Colors.indigo,
    },
    {
      'icon': Icons.help_outline_rounded,
      'label': 'Help',
      'query': 'What can you help me with?',
      'color': Colors.blueGrey,
    },
  ];
}

/// Individual quick action card widget
class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String query;
  final Color color;
  final Function(String)? onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.query,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isEnabled = onTap != null;

    return GestureDetector(
      onTap: isEnabled
          ? () {
              HapticFeedback.lightImpact();
              onTap!(query);
            }
          : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: isEnabled ? 1.0 : 0.5,
        child: Container(
          width: 65,
          height: 70,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.grey.shade200,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 18,
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// The collapsible version – unchanged except it calls the same QuickActions list
class QuickActionsCollapsible extends StatefulWidget {
  final UserRole userRole;
  final Function(String) onActionTap;
  final bool enabled;
  final bool initiallyExpanded;

  const QuickActionsCollapsible({
    super.key,
    required this.userRole,
    required this.onActionTap,
    this.enabled = true,
    this.initiallyExpanded = true,
  });

  @override
  State<QuickActionsCollapsible> createState() =>
      _QuickActionsCollapsibleState();
}

class _QuickActionsCollapsibleState extends State<QuickActionsCollapsible> {
  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(
          top: BorderSide(color: Colors.grey.shade200, width: 1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _isExpanded = !_isExpanded);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.tips_and_updates_outlined,
                    size: 16,
                    color: Colors.grey.shade600,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Quick Actions',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const Spacer(),
                  AnimatedRotation(
                    turns: _isExpanded ? 0 : 0.5,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.keyboard_arrow_up_rounded,
                      size: 20,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_isExpanded) _buildActionsList(),
        ],
      ),
    );
  }

  Widget _buildActionsList() {
    final actions = widget.userRole == UserRole.resident
        ? QuickActions._residentQuickActions
        : QuickActions._collectorQuickActions;

    return SizedBox(
      height: 70,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(left: 12, right: 12, bottom: 12),
        itemCount: actions.length,
        itemBuilder: (context, index) {
          final action = actions[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: _QuickActionCard(
              icon: action['icon'] as IconData,
              label: action['label'] as String,
              query: action['query'] as String,
              color: action['color'] as Color,
              onTap: widget.enabled ? widget.onActionTap : null,
            ),
          );
        },
      ),
    );
  }
}