import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

/// Common utility functions used across TrashPoint.
class Helpers {
  /// Show an in-app snackbar with custom color and message
  static void showSnackBar(
    BuildContext context, {
    required String message,
    Color backgroundColor = Colors.black87,
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        duration: duration,
      ),
    );
  }

  /// Format a timestamp or DateTime string into a human-readable format
  static String formatDate(String dateTime) {
    try {
      final date = DateTime.parse(dateTime);
      return DateFormat('MMM dd, yyyy – hh:mm a').format(date);
    } catch (_) {
      return dateTime;
    }
  }

  /// Simple alert dialog for confirmation messages
  static Future<void> showAlertDialog(
    BuildContext context, {
    required String title,
    required String message,
    String confirmText = 'OK',
  }) async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              confirmText,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  /// Check active Internet connectivity status (WiFi or Mobile)
  static Future<bool> checkInternetConnection() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    return connectivityResult == ConnectivityResult.mobile ||
        connectivityResult == ConnectivityResult.wifi;
  }

  /// Convert boolean synced flag into readable text
  static String syncedText(bool synced) =>
      synced ? 'Synced' : 'Pending Sync';
}