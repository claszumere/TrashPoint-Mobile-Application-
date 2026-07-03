import 'package:flutter/foundation.dart';
import '../../models/chat_message_model.dart';
import 'groq_service.dart';

/// Main chatbot service with Groq AI and fallback support
class ChatbotService {
  static bool _useAI = false;
  static bool _isInitialized = false;

  static bool get isUsingAI => _useAI;
  static bool get isInitialized => _isInitialized;

  /// Initialize the chatbot
  static Future<void> initialize(UserRole userRole) async {
    _isInitialized = false;
    _useAI = false;

    try {
      debugPrint('🚀 Initializing ChatbotService...');
      
      final success = await GroqService.initialize(userRole);

      if (success && GroqService.isInitialized) {
        _useAI = true;
        debugPrint('✅ ChatbotService: AI mode (${GroqService.activeModel})');
      } else {
        _useAI = false;
        debugPrint('⚠️ ChatbotService: Fallback mode');
        debugPrint('   Reason: ${GroqService.initializationError}');
      }
    } catch (e) {
      _useAI = false;
      debugPrint('⚠️ ChatbotService: Fallback mode (Error: $e)');
    }

    _isInitialized = true;
  }

  /// Get welcome message
  static ChatMessageModel getWelcomeMessage(UserRole role) {
    final roleText = role == UserRole.resident ? 'Resident' : 'Collector';
    final modeText = _useAI 
        ? '🤖 AI-Powered (${GroqService.activeModel ?? "Groq"})' 
        : '📚 Quick Help';

    return ChatMessageModel.bot(
'''👋 **Hello, $roleText!**

I'm your TrashPoint Assistant ($modeText).

${role == UserRole.resident ? '''
**I can help with:**
• 📅 Collection schedules
• ♻️ Waste segregation tips
• 📱 QR code questions
• ⚠️ Violations & appeals
• 📢 Announcements''' : '''
**I can help with:**
• 📷 Scanner & QR scanning
• 🗺️ Route information
• 📊 Collection logs
• 📅 Schedule questions
• 📢 Announcements'''}

**Type your question or tap a suggestion!** 💬''',
      suggestions: role == UserRole.resident
          ? ['Collection schedule', 'How to segregate?', 'My QR code']
          : ['How to scan?', 'My route today', 'Report issue'],
    );
  }

  /// Process a user message
  static Future<ChatMessageModel> processMessage(
    String message,
    UserRole userRole,
  ) async {
    try {
      String response;

      if (_useAI && GroqService.isInitialized) {
        try {
          response = await GroqService.sendMessage(message);
        } catch (e) {
          debugPrint('⚠️ AI failed, using fallback: $e');
          response = _getFallbackResponse(message, userRole);
        }
      } else {
        // Small delay to feel natural
        await Future.delayed(const Duration(milliseconds: 400));
        response = _getFallbackResponse(message, userRole);
      }

      return ChatMessageModel.bot(
        response,
        suggestions: _getSuggestions(message, userRole),
      );
    } catch (e) {
      debugPrint('❌ Error processing message: $e');
      return ChatMessageModel.bot(
        '❌ Sorry, something went wrong. Please try again.',
        suggestions: ['Try again', 'Help'],
      );
    }
  }

  /// Handle quick action tap
  static Future<ChatMessageModel> handleQuickAction(
    String action,
    UserRole userRole,
  ) async {
    return processMessage(action, userRole);
  }

  /// Get contextual suggestions based on message
  static List<String> _getSuggestions(String message, UserRole role) {
    final lower = message.toLowerCase();

    if (lower.contains('schedule') || lower.contains('when') || lower.contains('collection')) {
      return ['Set reminder', 'Missed pickup?', 'View calendar'];
    }
    if (lower.contains('segregat') || lower.contains('waste') || lower.contains('trash')) {
      return ['Biodegradable', 'Recyclable', 'Residual waste'];
    }
    if (lower.contains('qr') || lower.contains('scan') || lower.contains('code')) {
      return ['QR not working?', 'Where is my QR?', 'Scanner help'];
    }
    if (lower.contains('violation') || lower.contains('fine') || lower.contains('penalty')) {
      return ['How to appeal?', 'View violations', 'Contact admin'];
    }
    if (lower.contains('announce') || lower.contains('news') || lower.contains('update')) {
      return ['Latest news', 'Notifications', 'Help'];
    }

    // Default suggestions based on role
    return role == UserRole.resident
        ? ['Schedule', 'Segregation tips', 'Report issue']
        : ['Scanner help', 'My route', 'Report issue'];
  }

  /// Fallback responses when AI is unavailable
  static String _getFallbackResponse(String message, UserRole role) {
    final lower = message.toLowerCase();

    // Greetings
    if (_contains(lower, ['hello', 'hi', 'hey', 'good morning', 'good afternoon'])) {
      return '''👋 **Hello!**

Welcome to TrashPoint Assistant! I'm here to help you with garbage collection questions.

What would you like to know?''';
    }

    // Thanks
    if (_contains(lower, ['thank', 'thanks', 'salamat', 'appreciate'])) {
      return '''😊 **You're welcome!**

Happy to help! Feel free to ask if you have more questions.

Keep up the great work with proper waste disposal! ♻️🌍''';
    }

    // Schedule
    if (_contains(lower, ['schedule', 'when', 'collection', 'pickup', 'calendar', 'date'])) {
      return '''📅 **Collection Schedule**

To view your schedule:
1. Open the **Calendar** tab
2. Look for highlighted dates
3. Tap a date for details

**Color Guide:**
🟢 Green = Biodegradable
🔵 Blue = Recyclable
⚫ Black = Residual

Your schedule depends on your registered address!''';
    }

    // Segregation
    if (_contains(lower, ['segregat', 'separate', 'sort', 'biodegradable', 'recyclable', 'residual', 'waste', 'trash', 'garbage'])) {
      return '''♻️ **Waste Segregation Guide**

**🟢 BIODEGRADABLE (Green Bin):**
• Food scraps & leftovers
• Fruit/vegetable peels
• Garden waste & leaves
• Paper (non-coated)

**🔵 RECYCLABLE (Blue Bin):**
• Plastic bottles (cleaned)
• Glass & metal cans
• Cardboard & newspapers

**⚫ RESIDUAL (Black Bin):**
• Diapers & sanitary items
• Styrofoam & ceramics
• Soiled packaging

Proper segregation = cleaner community! 🌍''';
    }

    // QR Code
    if (_contains(lower, ['qr', 'code', 'scan', 'barcode'])) {
      if (role == UserRole.resident) {
        return '''📱 **Your QR Code**

Your QR code is in your **Profile** section.

**How to use:**
1. Go to Profile
2. Show QR to collector during pickup
3. They scan it to log your collection

**Not showing?** Try refreshing or contact support.''';
      } else {
        return '''📷 **Scanner Guide**

**To scan resident QR codes:**
1. Tap **Scanner** on home screen
2. Point camera at QR code
3. Hold steady for 2-3 seconds
4. Wait for confirmation

**Tips:**
• Ensure good lighting
• Clean camera lens
• Hold 6-12 inches away''';
      }
    }

    // Violations
    if (_contains(lower, ['violation', 'fine', 'penalty', 'warning', 'offense'])) {
      return '''⚠️ **Violations**

**To view violations:**
Profile → Violations History

**To appeal:**
1. Open violation details
2. Tap "Appeal" button
3. Explain your situation
4. Submit and wait for review

**Common violations:**
• Improper segregation
• Wrong disposal timing
• Overflowing bins''';
    }

    // Announcements
    if (_contains(lower, ['announce', 'news', 'update', 'notice', 'info'])) {
      return '''📢 **Announcements**

Check the **Home** screen for latest announcements.

**You'll find:**
• Schedule changes
• Holiday adjustments
• Special collection events
• Important reminders

**Tip:** Enable notifications to stay updated!''';
    }

    // Account/Profile
    if (_contains(lower, ['account', 'profile', 'password', 'setting', 'edit'])) {
      return '''👤 **Account Settings**

**To update profile:**
Profile → Edit Profile

**You can change:**
• Display name
• Contact number
• Address
• Profile picture

**To change password:**
Profile → Change Password''';
    }

    // Report/Issue
    if (_contains(lower, ['report', 'issue', 'problem', 'complaint', 'feedback', 'bug'])) {
      return '''📝 **Report an Issue**

**To submit feedback:**
Profile → Feedback

**You can report:**
• Missed collection
• App problems
• Violation disputes
• Suggestions

We typically respond within 24-48 hours!''';
    }

    // Help
    if (_contains(lower, ['help', 'support', 'assist', 'what can', 'how do'])) {
      return '''🤝 **How Can I Help?**

I can assist with:

• 📅 **Schedules** - Collection dates & times
• ♻️ **Segregation** - Waste sorting guide
• 📱 **QR Codes** - Using your code
• ⚠️ **Violations** - Checking & appealing
• 👤 **Account** - Profile settings
• 📢 **Announcements** - Latest updates

Just type your question!''';
    }

    // Default response
    return '''🤔 **I'm not sure about that.**

Here's what I can help with:
• Collection schedules
• Waste segregation
• QR codes & scanning
• Violations & appeals
• Announcements

Try asking about one of these topics, or tap a suggestion below!''';
  }

  /// Helper to check if message contains any keyword
  static bool _contains(String message, List<String> keywords) {
    return keywords.any((keyword) => message.contains(keyword));
  }

  /// Reset chat history
  static void resetChat(UserRole userRole) {
    if (_useAI) {
      GroqService.resetChat(userRole);
    }
    debugPrint('🔄 Chat reset');
  }

  /// Dispose resources
  static void dispose() {
    GroqService.dispose();
    _isInitialized = false;
    _useAI = false;
  }
}