// lib/screens/common/chatbot/chatbot_page.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../models/chat_message_model.dart';
import '../../../providers/chatbot_provider.dart';
import '../../../core/services/supabase_service.dart';
import 'widgets/chat_bubble.dart';
import 'widgets/chat_input.dart';
import 'widgets/quick_actions.dart';

class ChatbotPage extends StatefulWidget {
  final UserRole userRole;
  const ChatbotPage({super.key, required this.userRole});

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  final ScrollController _scrollController = ScrollController();
  bool _isDisposed = false;

  // ---- Mode toggle ----
  bool _isAgentMode = false;
  late String _conversationId;
  RealtimeChannel? _liveChatSubscription;
  List<ChatMessageModel> _agentMessages = [];   // Agent messages kept permanently

  @override
  void initState() {
    super.initState();
    _conversationId = '${widget.userRole.name}_${SupabaseService.currentUser?.id ?? 'unknown'}_${DateTime.now().millisecondsSinceEpoch}';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isDisposed) _initializeChatbot();
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    _scrollController.dispose();
    _liveChatSubscription?.unsubscribe();
    super.dispose();
  }

  Future<void> _initializeChatbot() async {
    if (_isDisposed || !mounted) return;
    try {
      await context.read<ChatbotProvider>().initialize(widget.userRole);
    } catch (e) {
      debugPrint('Error initializing chatbot: $e');
    }
  }

  void _scrollToBottom() {
    if (_isDisposed || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed || !mounted) return;
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  // ---- Toggle mode ----
  void _setAgentMode(bool agentMode) {
    setState(() {
      _isAgentMode = agentMode;
      if (agentMode) {
        // Start live chat subscription
        _liveChatSubscription?.unsubscribe();
        _liveChatSubscription = SupabaseService.subscribeToLiveChat(
          _conversationId,
          (message) {
            if (!mounted || _isDisposed) return;
            // Only show admin messages (user messages already shown locally)
            if (message['sender_type'] == 'admin') {
              setState(() {
                _agentMessages.add(
                  ChatMessageModel.bot(message['message']),
                );
                _scrollToBottom();
              });
            }
          },
        );

        // 🆕 Log agent chat started
        SupabaseService.logActivity(
          action: 'CHATBOT_AGENT_STARTED',
          description: 'Started live agent chat',
          metadata: {
            'user_role': widget.userRole.name,
            'conversation_id': _conversationId,
          },
        );
      } else {
        _liveChatSubscription?.unsubscribe();
      }
    });
  }

  // ---- Send message ----
  void _handleSendMessage(String message) {
    if (_isDisposed || !mounted) return;
    if (_isAgentMode) {
      _sendAgentMessage(message);
    } else {
      context.read<ChatbotProvider>().sendMessage(message);
      _scrollToBottom();
    }
  }

  void _sendAgentMessage(String message) async {
    final user = SupabaseService.currentUser;
    if (user == null) return;

    // Add user message to agent list immediately
    final userMsg = ChatMessageModel.user(message);
    setState(() => _agentMessages.add(userMsg));
    _scrollToBottom();

    // Send to server
    try {
      await SupabaseService.sendLiveMessage(
        conversationId: _conversationId,
        senderId: user.id,
        message: message,
      );

      // 🆕 Log user message in agent chat
      SupabaseService.logActivity(
        action: 'CHATBOT_AGENT_MESSAGE',
        description: 'Sent message to live agent: "${message.length > 50 ? '${message.substring(0, 50)}...' : message}"',
        metadata: {
          'message': message,
          'conversation_id': _conversationId,
          'user_role': widget.userRole.name,
        },
      );
    } catch (e) {
      debugPrint('Live message send error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send message: $e')),
        );
      }
    }
  }

  void _handleQuickAction(String query) {
    // Agent mode special sentinel
    if (query == '__AGENT_MODE__') {
      _setAgentMode(true);
      return;
    }
    _handleSendMessage(query);
  }

  void _handleSuggestionTap(String suggestion) {
    _handleSendMessage(suggestion);
  }

  void _clearChat() {
    if (_isDisposed || !mounted) return;
    setState(() {
      _agentMessages.clear();
    });
    context.read<ChatbotProvider>().clearChat();
  }

  // ---- Build UI ----
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: Colors.grey.shade100,
        appBar: AppBar(
          elevation: 2,
          backgroundColor: theme.colorScheme.primary,
          foregroundColor: Colors.white,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
            onPressed: () {
              FocusScope.of(context).unfocus();
              Navigator.pop(context);
            },
          ),
          title: Row(
            children: [
              Container(
                width: 38, height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.2),
                  border: Border.all(color: Colors.white.withOpacity(0.3), width: 2),
                ),
                child: Icon(
                  _isAgentMode ? Icons.headset_mic_rounded : Icons.smart_toy_rounded,
                  color: Colors.white, size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isAgentMode ? 'Live Agent' : 'TrashPoint Assistant',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Consumer<ChatbotProvider>(
                      builder: (context, provider, child) {
                        if (_isAgentMode) {
                          return const Text(
                            'Connected to support',
                            style: TextStyle(fontSize: 12, color: Colors.white70),
                          );
                        }
                        return Row(
                          children: [
                            Container(
                              width: 8, height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: provider.isTyping
                                    ? Colors.orange.shade300
                                    : provider.isUsingAI
                                        ? Colors.greenAccent
                                        : Colors.lightBlueAccent,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              provider.isTyping
                                  ? 'Typing...'
                                  : provider.isUsingAI
                                      ? 'AI Online'
                                      : 'Quick Help',
                              style: const TextStyle(fontSize: 12, color: Colors.white70),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              offset: const Offset(0, 45),
              onSelected: (value) {
                FocusScope.of(context).unfocus();
                switch (value) {
                  case 'clear':
                    _showClearDialog();
                    break;
                  case 'help':
                    _handleSendMessage('What can you help me with?');
                    break;
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem<String>(
                  value: 'help',
                  child: Row(children: [
                    Icon(Icons.help_outline_rounded, size: 20),
                    SizedBox(width: 12),
                    Text('Help'),
                  ]),
                ),
                PopupMenuItem<String>(
                  value: 'clear',
                  child: Row(children: [
                    Icon(Icons.delete_outline_rounded, size: 20, color: Colors.red),
                    SizedBox(width: 12),
                    Text('Clear Chat', style: TextStyle(color: Colors.red)),
                  ]),
                ),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            // ---- MODE TOGGLE ----
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _setAgentMode(false),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: !_isAgentMode ? theme.colorScheme.primary : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Center(
                          child: Text(
                            '🤖 AI Assistant',
                            style: TextStyle(
                              color: !_isAgentMode ? Colors.white : Colors.black54,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () => _setAgentMode(true),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _isAgentMode ? theme.colorScheme.primary : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Center(
                          child: Text(
                            '🎧 Chat with Agent',
                            style: TextStyle(
                              color: _isAgentMode ? Colors.white : Colors.black54,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            // ---- Messages ----
            Expanded(child: _buildMessages()),
            // ---- Quick actions & Input ----
            if (!_isAgentMode)
              Consumer<ChatbotProvider>(
                builder: (context, provider, child) {
                  return QuickActionsCollapsible(
                    userRole: widget.userRole,
                    onActionTap: _handleQuickAction,
                    enabled: !provider.isTyping,
                    initiallyExpanded: true,
                  );
                },
              ),
            Consumer<ChatbotProvider>(
              builder: (context, provider, child) {
                return ChatInput(
                  onSend: _handleSendMessage,
                  enabled: !provider.isTyping,
                  hintText: _isAgentMode
                      ? 'Type your message to support...'
                      : (provider.isTyping ? 'Assistant is typing...' : 'Type your message...'),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ---- Messages list (only current mode) ----
  Widget _buildMessages() {
    // ---- Agent Mode ----
    if (_isAgentMode) {
      if (_agentMessages.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.headset_mic_rounded, size: 64, color: Colors.teal.shade300),
              const SizedBox(height: 16),
              Text(
                'Connected to a support agent.\nStart typing your question below.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ],
          ),
        );
      }

      _scrollToBottom();

      return ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.symmetric(vertical: 16),
        itemCount: _agentMessages.length,
        itemBuilder: (context, index) {
          return ChatBubble(
            message: _agentMessages[index],
            onSuggestionTap: _handleSuggestionTap,
          );
        },
      );
    }

    // ---- AI Mode ----
    final provider = context.watch<ChatbotProvider>();

    if (provider.isInitializing) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
            ),
            const SizedBox(height: 16),
            Text('Starting assistant...', style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      );
    }

    if (provider.messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.chat_bubble_outline, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text('No messages yet', style: TextStyle(color: Colors.grey.shade500)),
          ],
        ),
      );
    }

    _scrollToBottom();

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: 16),
      itemCount: provider.messages.length,
      itemBuilder: (context, index) {
        return ChatBubble(
          message: provider.messages[index],
          onSuggestionTap: _handleSuggestionTap,
        );
      },
    );
  }

  void _showClearDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(children: [
          Icon(Icons.delete_outline_rounded, color: Colors.red),
          SizedBox(width: 10),
          Text('Clear Chat'),
        ]),
        content: const Text('Are you sure? This will clear all messages.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _clearChat();
            },
            child: const Text('Clear', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}