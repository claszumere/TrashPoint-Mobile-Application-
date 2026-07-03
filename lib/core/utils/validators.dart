/// Common form validators used across TrashPoint.
/// These can be used in TextFormField validators or custom validation logic.
class Validators {
  /// Validate email format
  static String? validateEmail(String? value) {
    if (value == null || value.isEmpty) {
      return 'Email is required.';
    }
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(value)) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  /// Validate password (min 6 chars)
  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required.';
    }
    if (value.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    return null;
  }

  /// Validate non-empty text field (e.g., name, description)
  static String? validateRequired(String? value, [String fieldName = 'Field']) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required.';
    }
    return null;
  }

  /// Validate role selection dropdown
  static String? validateRole(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please select a user role.';
    }
    return null;
  }

  /// Validate QR code scan results
  static String? validateQrData(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Invalid or empty QR code.';
    }
    return null;
  }

  /// Validate matching password fields during registration
  static String? validatePasswordConfirm(String? password, String? confirm) {
    if (confirm == null || confirm.isEmpty) {
      return 'Please confirm your password.';
    }
    if (password != confirm) {
      return 'Passwords do not match.';
    }
    return null;
  }
}