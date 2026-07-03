import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Widget that displays the chat input field and send button
class ChatInput extends StatefulWidget {
  final Function(String) onSend;
  final bool enabled;
  final String? hintText;

  const ChatInput({
    super.key,
    required this.onSend,
    this.enabled = true,
    this.hintText,
  });

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _hasText = false;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _focusNode = FocusNode();
    
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _isDisposed = true;
    
    // Unfocus before disposing to prevent DOM errors on web
    if (_focusNode.hasFocus) {
      _focusNode.unfocus();
    }
    
    // Remove listener before disposing
    _controller.removeListener(_onTextChanged);
    
    // Delay disposal slightly to allow unfocus to complete
    Future.microtask(() {
      if (!_isDisposed) return;
      _controller.dispose();
      _focusNode.dispose();
    });
    
    super.dispose();
  }

  void _onTextChanged() {
    if (_isDisposed) return;
    
    final hasText = _controller.text.trim().isNotEmpty;
    if (hasText != _hasText) {
      setState(() {
        _hasText = hasText;
      });
    }
  }

  void _handleSend() {
    if (_isDisposed) return;
    
    final text = _controller.text.trim();
    if (text.isEmpty || !widget.enabled) return;

    // Haptic feedback
    HapticFeedback.lightImpact();

    // Send the message
    widget.onSend(text);

    // Clear the input
    _controller.clear();
    
    // Keep focus on mobile, unfocus on web to prevent issues
    // Note: You can adjust this behavior based on your needs
  }

  void _handleSubmitted(String value) {
    _handleSend();
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).primaryColor;
    final bool canSend = _hasText && widget.enabled;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Text input field
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  enabled: widget.enabled,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  keyboardType: TextInputType.text,
                  maxLines: 4,
                  minLines: 1,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.black87,
                  ),
                  decoration: InputDecoration(
                    hintText: widget.enabled
                        ? (widget.hintText ?? 'Type your message...')
                        : 'Please wait...',
                    hintStyle: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: 15,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    isDense: true,
                  ),
                  onSubmitted: _handleSubmitted,
                  onTapOutside: (_) {
                    // Unfocus when tapping outside
                    _focusNode.unfocus();
                  },
                ),
              ),
            ),

            const SizedBox(width: 10),

            // Send button
            GestureDetector(
              onTap: canSend ? _handleSend : null,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: canSend ? primaryColor : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: canSend
                      ? [
                          BoxShadow(
                            color: primaryColor.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Icon(
                  Icons.send_rounded,
                  color: canSend ? Colors.white : Colors.grey.shade500,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}