import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../../models/chat_message_model.dart';

/// Service class that handles communication with Groq AI
class GroqService {
  static const String _baseUrl = 'https://api.groq.com/openai/v1/chat/completions';
  
  // Available Groq models (free tier)
  // ignore: unused_field
  static const String _defaultModel = 'llama-3.1-70b-versatile';
  static const List<String> _fallbackModels = [
    'llama-3.1-70b-versatile',
    'llama-3.1-8b-instant',
    'llama3-groq-70b-8192-tool-use-preview',
    'llama3-70b-8192',
    'llama3-8b-8192',
    'mixtral-8x7b-32768',
    'gemma2-9b-it',
  ];

  static String? _apiKey;
  static String? _activeModel;
  static List<Map<String, String>> _conversationHistory = [];
  static String? _systemPrompt;
  static bool _isInitialized = false;
  static String? _initError;

  /// Check if service is initialized
  static bool get isInitialized => _isInitialized;

  /// Get initialization error
  static String? get initializationError => _initError;

  /// Get active model name
  static String? get activeModel => _activeModel;

  /// Initialize the service
  static Future<bool> initialize(UserRole userRole) async {
    _isInitialized = false;
    _initError = null;
    _activeModel = null;
    _conversationHistory = [];

    try {
      // Load .env if not loaded
      if (!dotenv.isInitialized) {
        try {
          await dotenv.load(fileName: ".env");
          debugPrint('✅ .env loaded');
        } catch (e) {
          debugPrint('⚠️ Could not load .env: $e');
        }
      }

      // Get API key
      _apiKey = dotenv.env['GROQ_API_KEY'];

      if (_apiKey == null || _apiKey!.isEmpty) {
        _initError = 'GROQ_API_KEY not found in .env file';
        debugPrint('❌ $_initError');
        return false;
      }

      if (!_apiKey!.startsWith('gsk_')) {
        _initError = 'Invalid Groq API key format (should start with gsk_)';
        debugPrint('❌ $_initError');
        return false;
      }

      debugPrint('🔑 Groq API Key found: ${_apiKey!.substring(0, 10)}...');

      // Set system prompt
      _systemPrompt = _getSystemPrompt(userRole);

      // Test connection with available models
      for (final model in _fallbackModels) {
        debugPrint('🔄 Testing model: $model');
        
        try {
          final testResponse = await _sendRequest(
            'Hello, respond with just "OK" to confirm.',
            model,
            isTest: true,
          );

          if (testResponse != null && testResponse.isNotEmpty) {
            _activeModel = model;
            _isInitialized = true;
            debugPrint('✅ Groq initialized with model: $model');
            return true;
          }
        } catch (e) {
          debugPrint('⚠️ Model $model failed: $e');
          continue;
        }
      }

      _initError = 'No working Groq model found';
      debugPrint('❌ $_initError');
      return false;

    } catch (e) {
      _initError = 'Initialization error: $e';
      debugPrint('❌ $_initError');
      return false;
    }
  }

  /// Send a message and get response
  static Future<String> sendMessage(String userMessage) async {
    if (!_isInitialized || _apiKey == null || _activeModel == null) {
      throw Exception('GroqService not initialized');
    }

    // Add user message to history
    _conversationHistory.add({
      'role': 'user',
      'content': userMessage,
    });

    // Keep history manageable (last 20 messages)
    if (_conversationHistory.length > 20) {
      _conversationHistory = _conversationHistory.sublist(_conversationHistory.length - 20);
    }

    try {
      final response = await _sendRequest(userMessage, _activeModel!);

      if (response != null && response.isNotEmpty) {
        // Add assistant response to history
        _conversationHistory.add({
          'role': 'assistant',
          'content': response,
        });
        return response;
      }

      return "I couldn't generate a response. Please try again.";

    } catch (e) {
      debugPrint('❌ Error sending message: $e');
      
      // Remove the failed user message from history
      if (_conversationHistory.isNotEmpty) {
        _conversationHistory.removeLast();
      }

      if (e.toString().contains('rate_limit')) {
        return "⚠️ Too many requests. Please wait a moment and try again.";
      }
      if (e.toString().contains('SocketException')) {
        return "📶 No internet connection. Please check your network.";
      }

      rethrow;
    }
  }

  /// Internal method to send request to Groq API
  static Future<String?> _sendRequest(
    String message, 
    String model, {
    bool isTest = false,
  }) async {
    final messages = <Map<String, String>>[];

    // Add system prompt
    if (_systemPrompt != null) {
      messages.add({
        'role': 'system',
        'content': _systemPrompt!,
      });
    }

    // Add conversation history (not for test)
    if (!isTest) {
      messages.addAll(_conversationHistory);
    } else {
      messages.add({
        'role': 'user',
        'content': message,
      });
    }

    final body = jsonEncode({
      'model': model,
      'messages': messages,
      'max_tokens': isTest ? 10 : 1024,
      'temperature': 0.7,
    });

    debugPrint('📤 Sending request to Groq...');

    final response = await http.post(
      Uri.parse(_baseUrl),
      headers: {
        'Authorization': 'Bearer $_apiKey',
        'Content-Type': 'application/json',
      },
      body: body,
    ).timeout(
      Duration(seconds: isTest ? 10 : 30),
      onTimeout: () {
        throw Exception('Request timed out');
      },
    );

    debugPrint('📥 Response status: ${response.statusCode}');

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final content = data['choices']?[0]?['message']?['content'];
      return content?.toString().trim();
    } else if (response.statusCode == 429) {
      throw Exception('rate_limit');
    } else {
      final error = jsonDecode(response.body);
      throw Exception('API error: ${error['error']?['message'] ?? response.statusCode}');
    }
  }

  /// Get system prompt based on user role
  static String _getSystemPrompt(UserRole userRole) {
    final roleContext = userRole == UserRole.resident
        ? '''You are helping a RESIDENT who uses TrashPoint to:
- View garbage collection schedules in Calendar
- Show QR code to collectors during pickup
- Check violations and submit appeals
- Read announcements'''
        : '''You are helping a COLLECTOR who uses TrashPoint to:
- Scan resident QR codes during collection
- View assigned routes and schedules
- Log completed collections
- Report issues during collection''';

    return '''You are TrashPoint Assistant, a friendly chatbot for the TrashPoint garbage collection app in the Philippines.

$roleContext

WASTE SEGREGATION (Philippine Standard):
🟢 BIODEGRADABLE (Green Bin): Food scraps, vegetable peels, garden waste, paper
🔵 RECYCLABLE (Blue Bin): Plastic bottles, glass, metals, cardboard, newspapers
⚫ RESIDUAL (Black Bin): Diapers, sanitary items, styrofoam, soiled packaging
⚠️ HAZARDOUS: Batteries, electronics, medicines (special collection)

GUIDELINES:
1. Be friendly and helpful, use emojis 😊
2. Keep responses concise (under 100 words)
3. Use bullet points for lists
4. Direct users to specific app sections for their data
5. You cannot access actual user data (schedules, violations, etc.)
6. For technical issues, suggest contacting support

Always be encouraging about proper waste management!''';
  }

  /// Reset conversation history
  static void resetChat(UserRole userRole) {
    _conversationHistory = [];
    _systemPrompt = _getSystemPrompt(userRole);
    debugPrint('🔄 Chat history reset');
  }

  /// Dispose resources
  static void dispose() {
    _apiKey = null;
    _activeModel = null;
    _conversationHistory = [];
    _systemPrompt = null;
    _isInitialized = false;
    _initError = null;
  }
}