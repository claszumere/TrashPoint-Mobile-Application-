// ignore: unused_import
import 'package:flutter/foundation.dart';

/// Enum to identify the type of message
enum MessageType { 
  user,    // Message sent by the user
  bot,     // Message from the chatbot
  system   // System notifications (e.g., "Chat cleared")
}

/// Enum to identify the user's role in the app
enum UserRole { 
  resident,   // Regular users who have garbage collected
  collector   // Workers who collect garbage
}

/// Model class representing a single chat message
class ChatMessageModel {
  final String id;
  final String content;
  final MessageType type;
  final DateTime timestamp;
  final bool isLoading;
  final List<String>? suggestions;

  ChatMessageModel({
    required this.id,
    required this.content,
    required this.type,
    required this.timestamp,
    this.isLoading = false,
    this.suggestions,
  });

  /// Factory constructor for user messages
  factory ChatMessageModel.user(String content) {
    return ChatMessageModel(
      id: 'user_${DateTime.now().millisecondsSinceEpoch}',
      content: content,
      type: MessageType.user,
      timestamp: DateTime.now(),
    );
  }

  /// Factory constructor for bot messages
  factory ChatMessageModel.bot(String content, {List<String>? suggestions}) {
    return ChatMessageModel(
      id: 'bot_${DateTime.now().millisecondsSinceEpoch}',
      content: content,
      type: MessageType.bot,
      timestamp: DateTime.now(),
      suggestions: suggestions,
    );
  }

  /// Factory constructor for loading indicator
  factory ChatMessageModel.loading() {
    return ChatMessageModel(
      id: 'loading_${DateTime.now().millisecondsSinceEpoch}',
      content: '',
      type: MessageType.bot,
      timestamp: DateTime.now(),
      isLoading: true,
    );
  }

  /// Factory constructor for system messages
  factory ChatMessageModel.system(String content) {
    return ChatMessageModel(
      id: 'system_${DateTime.now().millisecondsSinceEpoch}',
      content: content,
      type: MessageType.system,
      timestamp: DateTime.now(),
    );
  }

  /// Create a copy of this message with updated fields
  ChatMessageModel copyWith({
    String? id,
    String? content,
    MessageType? type,
    DateTime? timestamp,
    bool? isLoading,
    List<String>? suggestions,
  }) {
    return ChatMessageModel(
      id: id ?? this.id,
      content: content ?? this.content,
      type: type ?? this.type,
      timestamp: timestamp ?? this.timestamp,
      isLoading: isLoading ?? this.isLoading,
      suggestions: suggestions ?? this.suggestions,
    );
  }

  /// Convert message to JSON (useful for local storage)
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'content': content,
      'type': type.name,
      'timestamp': timestamp.toIso8601String(),
      'isLoading': isLoading,
      'suggestions': suggestions,
    };
  }

  /// Create message from JSON
  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageModel(
      id: json['id'] as String,
      content: json['content'] as String,
      type: MessageType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => MessageType.bot,
      ),
      timestamp: DateTime.parse(json['timestamp'] as String),
      isLoading: json['isLoading'] as bool? ?? false,
      suggestions: json['suggestions'] != null
          ? List<String>.from(json['suggestions'] as List)
          : null,
    );
  }

  @override
  String toString() {
    return 'ChatMessageModel(id: $id, type: $type, content: ${content.substring(0, content.length > 50 ? 50 : content.length)}...)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChatMessageModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}