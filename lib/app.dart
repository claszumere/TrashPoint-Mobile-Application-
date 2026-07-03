// lib/app.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:trash_point/core/theme/app_theme.dart';
import 'package:trash_point/providers/auth_provider.dart';
import 'package:trash_point/providers/chatbot_provider.dart';
import 'package:trash_point/routes/app_routes.dart';

class TrashPointApp extends StatelessWidget {
  const TrashPointApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // ✅ Auth Provider - handles user authentication
        ChangeNotifierProvider(
          create: (context) => AuthProvider(),
        ),

        // ✅ Chatbot Provider - handles AI chatbot state
        ChangeNotifierProvider(
          create: (context) => ChatbotProvider(),
        ),
      ],
      child: MaterialApp(
        title: 'TrashPoint',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        navigatorKey: AppRoutes.navigatorKey, // ✅ Added for global navigation
        initialRoute: AppRoutes.splash,
        onGenerateRoute: AppRoutes.generateRoute,
        // ⚠️ DO NOT add 'home:' or 'routes:' here - conflicts with initialRoute + onGenerateRoute
      ),
    );
  }
}