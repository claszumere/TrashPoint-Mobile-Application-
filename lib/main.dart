// lib/main.dart

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'app.dart';

// ✅ Import offline storage service
import 'core/services/offline_storage_service.dart';
import 'core/services/announcement_read_service.dart';

// ✅ Import for desktop SQLite support
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// 🔥 Supabase credentials
const supabaseUrl = 'https://cfddlinumiofqrpgspuo.supabase.co';
const supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNmZGRsaW51bWlvZnFycGdzcHVvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjEzODExMDcsImV4cCI6MjA3Njk1NzEwN30.ogXzJCeBMoa6vyNqtIOtTYbpp_fTugQkKFmOvC7tLJI';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ Initialize SQLite for desktop platforms
  _initializeSQLiteForDesktop();

  // ✅ Load environment variables (.env file)
  await _loadEnvironmentVariables();

  // ✅ Initialize Supabase connection - FIXED AUTH OPTIONS
  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
    // ✅ REMOVED PKCE - Use implicit flow for email/password + OTP
    authOptions: const FlutterAuthClientOptions(
      authFlowType: AuthFlowType.implicit, // ✅ Changed from pkce
    ),
    realtimeClientOptions: const RealtimeClientOptions(
      logLevel: RealtimeLogLevel.info,
    ),
  );

  debugPrint('✅ Supabase initialized successfully');
  debugPrint('🔗 Connected to: $supabaseUrl');

  // ✅ Initialize offline storage (SQLite database)
  await _initializeOfflineStorage();

  // ✅ Initialize announcement read service
  await AnnouncementReadService().initialize();

  runApp(const TrashPointApp());
}

/// ✅ Load environment variables from .env file
Future<void> _loadEnvironmentVariables() async {
  try {
    await dotenv.load(fileName: ".env");
    debugPrint('✅ Environment variables loaded successfully');
    
    final geminiKey = dotenv.env['GROQ_API_KEY'];
    if (geminiKey != null && geminiKey.isNotEmpty) {
      debugPrint('🤖 Groq API key found - AI chatbot enabled');
    } else {
      debugPrint('⚠️ Groq API key not found - chatbot will use fallback mode');
    }
  } catch (e) {
    debugPrint('⚠️ Could not load .env file: $e');
    debugPrint('📝 Chatbot will use rule-based responses');
  }
}

/// ✅ Initialize SQLite FFI for desktop platforms
void _initializeSQLiteForDesktop() {
  if (kIsWeb) return;
  
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    debugPrint('🖥️ SQLite FFI initialized for desktop');
  }
}

/// ✅ Initialize offline storage service
Future<void> _initializeOfflineStorage() async {
  try {
    if (kIsWeb) {
      debugPrint('⚠️ Offline storage not available on web platform');
      return;
    }
    
    final offlineStorage = OfflineStorageService();
    final success = await offlineStorage.initialize();
    
    if (success) {
      debugPrint('✅ Offline storage initialized successfully');
      
      final pendingCount = await offlineStorage.getTotalPendingCount();
      if (pendingCount > 0) {
        debugPrint('📦 Found $pendingCount pending items to sync');
      }
    } else {
      debugPrint('⚠️ Offline storage initialization failed: ${offlineStorage.initializationError}');
    }
  } catch (e) {
    debugPrint('❌ Error initializing offline storage: $e');
  }
}

final supabase = Supabase.instance.client;