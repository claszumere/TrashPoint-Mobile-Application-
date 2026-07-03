import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:trash_point/models/chat_message_model.dart';
import 'package:trash_point/routes/app_routes.dart';

/// A floating action button that opens the chatbot
/// Can be used in any screen with customizable appearance
class ChatbotFAB extends StatefulWidget {
  final UserRole userRole;
  final bool extended;
  final bool showLabel;
  final Color? backgroundColor;
  final Color? iconColor;

  const ChatbotFAB({
    super.key,
    required this.userRole,
    this.extended = false,
    this.showLabel = false,
    this.backgroundColor,
    this.iconColor,
  });

  @override
  State<ChatbotFAB> createState() => _ChatbotFABState();
}

class _ChatbotFABState extends State<ChatbotFAB>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _rotateAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.9).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeInOut,
      ),
    );

    _rotateAnimation = Tween<double>(begin: 0, end: 0.1).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeInOut,
      ),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _onTap() {
    HapticFeedback.mediumImpact();

    // Animate button press
    _animationController.forward().then((_) {
      _animationController.reverse();
    });

    // Navigate to chatbot
    if (widget.userRole == UserRole.resident) {
      AppRoutes.goToChatbotAsResident(context);
    } else {
      AppRoutes.goToChatbotAsCollector(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.backgroundColor ?? Theme.of(context).primaryColor;
    final fgColor = widget.iconColor ?? Colors.white;

    // Extended FAB with label
    if (widget.extended || widget.showLabel) {
      return AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnimation.value,
            child: FloatingActionButton.extended(
              onPressed: _onTap,
              backgroundColor: bgColor,
              elevation: 6,
              highlightElevation: 8,
              icon: Icon(
                Icons.smart_toy_rounded,
                color: fgColor,
              ),
              label: Text(
                'Ask Assistant',
                style: TextStyle(
                  color: fgColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        },
      );
    }

    // Standard circular FAB
    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Transform.rotate(
            angle: _rotateAnimation.value,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: bgColor.withOpacity(0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: FloatingActionButton(
                onPressed: _onTap,
                backgroundColor: bgColor,
                elevation: 4,
                highlightElevation: 8,
                child: Icon(
                  Icons.chat_rounded,
                  color: fgColor,
                  size: 26,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A more elaborate FAB with a pulsing animation to draw attention
class ChatbotFABAnimated extends StatefulWidget {
  final UserRole userRole;

  const ChatbotFABAnimated({
    super.key,
    required this.userRole,
  });

  @override
  State<ChatbotFABAnimated> createState() => _ChatbotFABAnimatedState();
}

class _ChatbotFABAnimatedState extends State<ChatbotFABAnimated>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(
        parent: _pulseController,
        curve: Curves.easeInOut,
      ),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _onTap() {
    HapticFeedback.mediumImpact();

    if (widget.userRole == UserRole.resident) {
      AppRoutes.goToChatbotAsResident(context);
    } else {
      AppRoutes.goToChatbotAsCollector(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).primaryColor;

    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _pulseAnimation.value,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withOpacity(0.3),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: FloatingActionButton(
              onPressed: _onTap,
              backgroundColor: primaryColor,
              elevation: 6,
              child: const Icon(
                Icons.chat_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A FAB with a badge showing "AI" or notification count
class ChatbotFABWithBadge extends StatelessWidget {
  final UserRole userRole;
  final String? badgeText;
  final bool showBadge;

  const ChatbotFABWithBadge({
    super.key,
    required this.userRole,
    this.badgeText = 'AI',
    this.showBadge = true,
  });

  void _onTap(BuildContext context) {
    HapticFeedback.mediumImpact();

    if (userRole == UserRole.resident) {
      AppRoutes.goToChatbotAsResident(context);
    } else {
      AppRoutes.goToChatbotAsCollector(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).primaryColor;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Main FAB
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: primaryColor.withOpacity(0.4),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: FloatingActionButton(
            onPressed: () => _onTap(context),
            backgroundColor: primaryColor,
            elevation: 4,
            child: const Icon(
              Icons.chat_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
        ),

        // Badge
        if (showBadge && badgeText != null)
          Positioned(
            top: -4,
            right: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.green,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Text(
                badgeText!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }
}