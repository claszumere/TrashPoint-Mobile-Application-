import 'package:flutter/foundation.dart';
import '../models/chat_message_model.dart';
import '../core/services/chatbot_service.dart';
import '../core/services/supabase_service.dart';

/// Provider class that manages chatbot state using ChangeNotifier
/// This connects the UI to the ChatbotService
class ChatbotProvider extends ChangeNotifier {
  // Private state variables
  List<ChatMessageModel> _messages = [];
  bool _isTyping = false;
  bool _isInitialized = false;
  bool _isInitializing = false;
  UserRole _userRole = UserRole.resident;
  String? _errorMessage;

  // Public getters
  List<ChatMessageModel> get messages => List.unmodifiable(_messages);
  bool get isTyping => _isTyping;
  bool get isInitialized => _isInitialized;
  bool get isInitializing => _isInitializing;
  UserRole get userRole => _userRole;
  String? get errorMessage => _errorMessage;
  bool get hasError => _errorMessage != null;
  bool get isUsingAI => ChatbotService.isUsingAI;

  /// Initialize the chatbot with user role
  /// Call this when the chatbot page is opened
  Future<void> initialize(UserRole role) async {
    // Prevent re-initialization with same role
    if (_isInitialized && _userRole == role) {
      debugPrint('ℹ️ ChatbotProvider already initialized for $role');
      return;
    }

    // Prevent multiple simultaneous initializations
    if (_isInitializing) {
      debugPrint('⏳ ChatbotProvider initialization already in progress');
      return;
    }

    _isInitializing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _userRole = role;

      // Initialize the chatbot service
      await ChatbotService.initialize(role);

      // Clear any previous messages and add welcome message
      _messages = [ChatbotService.getWelcomeMessage(role)];

      _isInitialized = true;
      _isInitializing = false;
      _errorMessage = null;

      debugPrint('✅ ChatbotProvider initialized for $role');
      debugPrint('🤖 Using AI: ${ChatbotService.isUsingAI}');
    } catch (e) {
      debugPrint('❌ ChatbotProvider initialization error: $e');
      _errorMessage = 'Failed to initialize chatbot. Please try again.';
      _isInitializing = false;

      // Still show welcome message even if AI fails
      _messages = [ChatbotService.getWelcomeMessage(role)];
      _isInitialized = true;
    }

    notifyListeners();
  }

  /// Send a message and get a response
  Future<void> sendMessage(String content) async {
    final trimmedContent = content.trim();

    // Validate input
    if (trimmedContent.isEmpty) {
      debugPrint('⚠️ Attempted to send empty message');
      return;
    }

    // Prevent sending while already processing
    if (_isTyping) {
      debugPrint('⚠️ Already processing a message');
      return;
    }

    _errorMessage = null;

    // Add user message to the list
    final userMessage = ChatMessageModel.user(trimmedContent);
    _messages.add(userMessage);
    notifyListeners();

    // Log chatbot interaction
    SupabaseService.logActivity(
    action: 'chatbot_message',
    description: 'Sent message: "${trimmedContent.length > 100 ? '${trimmedContent.substring(0, 100)}...' : trimmedContent}"',
    metadata: {
    'message': trimmedContent,
    'quick_action': false,
    'user_role': _userRole.name,
      },
    );

    // Show typing indicator
    _isTyping = true;
    final loadingMessage = ChatMessageModel.loading();
    _messages.add(loadingMessage);
    notifyListeners();

    try {
      // Get bot response from service
      final botResponse = await ChatbotService.processMessage(
        trimmedContent,
        _userRole,
      );

      // Remove loading indicator
      _messages.removeWhere((m) => m.isLoading);

      // Add bot response
      _messages.add(botResponse);

      debugPrint('✅ Message processed successfully');
    } catch (e) {
      debugPrint('❌ Error sending message: $e');

      // Remove loading indicator
      _messages.removeWhere((m) => m.isLoading);

      // Add error message
      _messages.add(ChatMessageModel.bot(
        '❌ Sorry, I couldn\'t process your message. Please check your internet connection and try again.',
        suggestions: ['Try again', 'Contact support'],
      ));

      _errorMessage = 'Failed to get response. Please try again.';
    } finally {
      _isTyping = false;
      notifyListeners();
    }
  }

  /// Handle quick action button taps
  Future<void> handleQuickAction(String action) async {
    await sendMessage(action);
  }

  /// Handle suggestion chip taps
  Future<void> handleSuggestionTap(String suggestion) async {
    await sendMessage(suggestion);
  }

  /// Clear chat history and start fresh
  void clearChat() {
    ChatbotService.resetChat(_userRole);
    _messages = [ChatbotService.getWelcomeMessage(_userRole)];
    _errorMessage = null;
    debugPrint('🗑️ Chat cleared');
    notifyListeners();
  }

  /// Retry last failed message
  Future<void> retryLastMessage() async {
    // Find the last user message
    ChatMessageModel? lastUserMessage;
    for (int i = _messages.length - 1; i >= 0; i--) {
      if (_messages[i].type == MessageType.user) {
        lastUserMessage = _messages[i];
        break;
      }
    }

    if (lastUserMessage != null) {
      // Remove the last bot error message
      if (_messages.isNotEmpty && _messages.last.type == MessageType.bot) {
        _messages.removeLast();
      }
      // Remove the last user message (will be re-added by sendMessage)
      _messages.removeWhere((m) => m.id == lastUserMessage!.id);
      notifyListeners();

      // Retry sending
      await sendMessage(lastUserMessage.content);
    }
  }

  /// Add a system message (e.g., notifications)
  void addSystemMessage(String content) {
    final systemMessage = ChatMessageModel.system(content);
    _messages.add(systemMessage);
    notifyListeners();
  }

  /// Remove a specific message by ID
  void removeMessage(String messageId) {
    _messages.removeWhere((m) => m.id == messageId);
    notifyListeners();
  }

  /// Get message count
  int get messageCount => _messages.length;

  /// Check if there are any messages
  bool get hasMessages => _messages.isNotEmpty;

  /// Get the last message
  ChatMessageModel? get lastMessage =>
      _messages.isNotEmpty ? _messages.last : null;

  /// Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Reset provider to initial state
  void reset() {
    _messages = [];
    _isTyping = false;
    _isInitialized = false;
    _isInitializing = false;
    _errorMessage = null;
    ChatbotService.dispose();
    debugPrint('🔄 ChatbotProvider reset');
    notifyListeners();
  }

  /// Dispose provider resources
  @override
  void dispose() {
    debugPrint('🗑️ ChatbotProvider disposed');
    super.dispose();
  }
}