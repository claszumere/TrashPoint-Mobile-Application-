// lib/screens/common/profile/change_password_page.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:trash_point/core/services/supabase_service.dart';
import 'package:trash_point/routes/app_routes.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage>
    with SingleTickerProviderStateMixin {
  // Theme colors
  static const Color primaryGreen = Color(0xFF2E7D5F);
  static const Color softGreen = Color(0xFFE8F5E9);

  // Step tracking
  int _currentStep = 0; // 0 = send OTP, 1 = verify OTP, 2 = set new password
  bool _isLoading = false;
  String? _errorMessage;

  // OTP
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());
  int _resendTimer = 0;
  Timer? _timer;

  // New password
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  // Shake animation for error feedback
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  String get _userEmail => SupabaseService.currentUser?.email ?? '';

  @override
  void initState() {
    super.initState();
    _setupShakeAnimation();
  }

  void _setupShakeAnimation() {
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: 12), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 12, end: -12), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -12, end: 8), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 8, end: 0), weight: 1),
    ]).animate(CurvedAnimation(
      parent: _shakeController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (var c in _otpControllers) c.dispose();
    for (var f in _otpFocusNodes) f.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  // ==================== STEP 0: SEND OTP ====================
  Future<void> _sendOTP() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await SupabaseService.sendPasswordResetOTP(
        email: _userEmail,
      );

      if (!mounted) return;

      if (result['success'] == true) {
        setState(() {
          _currentStep = 1;
          _startResendTimer();
        });
      } else {
        setState(() {
          _errorMessage = result['error'] ?? 'Failed to send code';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'An error occurred. Please try again.';
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // ==================== TIMER & RESEND ====================
  void _startResendTimer() {
    _resendTimer = 30;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        if (_resendTimer > 0) {
          _resendTimer--;
        } else {
          timer.cancel();
        }
      });
    });
  }

  Future<void> _resendOTP() async {
    if (_resendTimer > 0) return;
    setState(() => _isLoading = true);
    try {
      final result = await SupabaseService.sendPasswordResetOTP(email: _userEmail);
      if (!mounted) return;
      if (result['success'] == true) {
        _startResendTimer();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Code resent!'), backgroundColor: primaryGreen),
        );
      } else {
        // If rate-limited, show a softer message
        final error = result['error'] ?? '';
        if (error.toLowerCase().contains('too many') || error.toLowerCase().contains('rate')) {
          setState(() => _errorMessage = 'Please wait before requesting another code.');
        } else {
          setState(() => _errorMessage = error);
        }
      }
    } catch (e) {
      setState(() => _errorMessage = 'Failed to resend. Try again later.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // ==================== OTP INPUT HANDLING ====================
  String get _otpCode => _otpControllers.map((c) => c.text).join();

  void _onOtpDigitChanged(int index, String value) {
    setState(() => _errorMessage = null);
    if (value.length == 1 && index < 5) {
      _otpFocusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _otpFocusNodes[index - 1].requestFocus();
    }
    // Auto‑verify when all 6 digits are filled
    if (_otpCode.length == 6) {
      _verifyOTP();
    }
  }

  // ==================== STEP 1: VERIFY OTP ====================
  Future<void> _verifyOTP() async {
    if (_otpCode.length != 6) {
      setState(() => _errorMessage = 'Please enter the full 6‑digit code');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await SupabaseService.verifyPasswordResetOTP(
        email: _userEmail,
        otpCode: _otpCode,
      );

      if (!mounted) return;

      if (result['success'] == true) {
        setState(() => _currentStep = 2);
      } else {
        setState(() {
          _errorMessage = result['error'] ?? 'Invalid code';
        });
        _shakeFields();
        _clearOtp();
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Verification failed. Please try again.';
      });
      _shakeFields();
      _clearOtp();
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // ==================== STEP 2: UPDATE PASSWORD ====================
  Future<void> _updatePassword() async {
    final newPassword = _newPasswordController.text.trim();
    final confirm = _confirmPasswordController.text.trim();

    if (newPassword.isEmpty || confirm.isEmpty) {
      setState(() => _errorMessage = 'Please fill in both fields');
      return;
    }
    if (newPassword.length < 6) {
      setState(() => _errorMessage = 'Password must be at least 6 characters');
      return;
    }
    if (newPassword != confirm) {
      setState(() => _errorMessage = 'Passwords do not match');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await SupabaseService.updatePasswordAfterReset(
        newPassword: newPassword,
      );

      if (!mounted) return;

      if (result['success'] == true) {
        // Password changed – user is now signed out
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Password updated! Please log in again.'),
            backgroundColor: primaryGreen,
          ),
        );
        // Navigate to login, clearing all previous routes
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.login,
          (route) => false,
        );
      } else {
        setState(() {
          _errorMessage = result['error'] ?? 'Failed to update password';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'An error occurred. Please try again.';
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // ==================== HELPERS ====================
  void _shakeFields() => _shakeController.forward(from: 0);

  void _clearOtp() {
    for (var c in _otpControllers) c.clear();
    _otpFocusNodes[0].requestFocus();
  }

  // ==================== UI BUILD ====================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: primaryGreen,
        elevation: 0,
        title: const Text(
          'Change Password',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Step indicator
                _buildStepIndicator(),
                const SizedBox(height: 32),
                // Step content
                if (_currentStep == 0)
                  _buildSendOtpStep()
                else if (_currentStep == 1)
                  _buildVerifyOtpStep()
                else
                  _buildNewPasswordStep(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepIndicator() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _stepDot(0, 'Send'),
        _stepLine(0),
        _stepDot(1, 'Verify'),
        _stepLine(1),
        _stepDot(2, 'Reset'),
      ],
    );
  }

  Widget _stepDot(int step, String label) {
    final isActive = _currentStep == step;
    final isDone = _currentStep > step;
    return Column(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDone
                ? primaryGreen
                : (isActive ? primaryGreen : Colors.grey.shade300),
          ),
          child: Center(
            child: isDone
                ? const Icon(Icons.check, color: Colors.white, size: 18)
                : Text(
                    '${step + 1}',
                    style: TextStyle(
                      color: isActive ? Colors.white : Colors.grey[600],
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: isActive || isDone ? primaryGreen : Colors.grey,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  Widget _stepLine(int step) {
    return Expanded(
      child: Container(
        height: 2,
        color: _currentStep > step ? primaryGreen : Colors.grey.shade300,
      ),
    );
  }

  // ==================== SEND OTP STEP ====================
  Widget _buildSendOtpStep() {
    return Column(
      children: [
        Icon(Icons.lock_reset, size: 64, color: primaryGreen),
        const SizedBox(height: 24),
        Text(
          'Reset Your Password',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 12),
        Text(
          'We’ll send a 6‑digit code to your email\n$_userEmail',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey[600]),
        ),
        const SizedBox(height: 32),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton.icon(
            onPressed: _isLoading ? null : _sendOTP,
            icon: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(Colors.white),
                    ),
                  )
                : const Icon(Icons.email),
            label: Text(_isLoading ? 'Sending…' : 'Send OTP'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        if (_errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              _errorMessage!,
              style: TextStyle(color: Colors.red.shade700),
            ),
          ),
      ],
    );
  }

  // ==================== VERIFY OTP STEP ====================
  Widget _buildVerifyOtpStep() {
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: softGreen,
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.mark_email_read_outlined,
              size: 40, color: primaryGreen),
        ),
        const SizedBox(height: 24),
        const Text(
          'Verify Code',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Enter the code sent to $_userEmail',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey[600]),
        ),
        const SizedBox(height: 28),
        // OTP input row (responsive, with shake)
        AnimatedBuilder(
          animation: _shakeAnimation,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(_shakeAnimation.value, 0),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final availableWidth = constraints.maxWidth;
                  final boxWidth =
                      ((availableWidth - 30) / 6).clamp(40.0, 52.0);
                  final spacing = (availableWidth - (boxWidth * 6)) / 5;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(6, (index) {
                      return Container(
                        width: boxWidth,
                        margin: EdgeInsets.only(
                          left: index == 0 ? 0 : spacing / 2,
                          right: index == 5 ? 0 : spacing / 2,
                        ),
                        child: _buildOtpBox(index, boxWidth),
                      );
                    }),
                  );
                },
              ),
            );
          },
        ),
        if (_errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              _errorMessage!,
              style: TextStyle(color: Colors.red.shade700),
            ),
          ),
        const SizedBox(height: 24),
        // Resend / timer
        _resendTimer > 0
            ? Text(
                'Resend in $_resendTimer s',
                style: TextStyle(color: Colors.grey),
              )
            : TextButton(
                onPressed: _resendOTP,
                child: const Text('Resend Code'),
              ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed:
                (_otpCode.length == 6 && !_isLoading) ? _verifyOTP : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryGreen,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.grey.shade300,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(Colors.white),
                    ),
                  )
                : const Text(
                    'Verify',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildOtpBox(int index, double size) {
    final isFilled = _otpControllers[index].text.isNotEmpty;
    return TextField(
      controller: _otpControllers[index],
      focusNode: _otpFocusNodes[index],
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      maxLength: 1,
      style: TextStyle(
        fontSize: size * 0.45,
        fontWeight: FontWeight.bold,
        color: const Color(0xFF1B1B1B),
      ),
      decoration: InputDecoration(
        counterText: '',
        filled: true,
        fillColor: isFilled ? softGreen : Colors.grey.shade50,
        contentPadding: EdgeInsets.zero,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(size * 0.3),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(size * 0.3),
          borderSide: const BorderSide(color: primaryGreen, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(size * 0.3),
          borderSide: BorderSide(
            color:
                isFilled ? primaryGreen.withOpacity(0.4) : Colors.grey.shade300,
            width: 1.5,
          ),
        ),
      ),
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      onChanged: (v) => _onOtpDigitChanged(index, v),
    );
  }

  // ==================== NEW PASSWORD STEP ====================
  Widget _buildNewPasswordStep() {
    final password = _newPasswordController.text;
    final strength = _calculatePasswordStrength(password);
    return Column(
      children: [
        Icon(Icons.lock_outline, size: 64, color: primaryGreen),
        const SizedBox(height: 24),
        const Text(
          'Set New Password',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Your identity has been verified.\nNow choose a strong new password.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey[600]),
        ),
        const SizedBox(height: 32),
        // New password field
        TextField(
          controller: _newPasswordController,
          obscureText: _obscureNew,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'New Password',
            hintText: 'Enter your new password',
            prefixIcon: Icon(Icons.lock_outline, color: primaryGreen),
            suffixIcon: IconButton(
              icon: Icon(_obscureNew ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _obscureNew = !_obscureNew),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        // Strength indicator
        if (password.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(
            children: List.generate(4, (index) {
              return Expanded(
                child: Container(
                  height: 4,
                  margin: EdgeInsets.only(right: index < 3 ? 4 : 0),
                  decoration: BoxDecoration(
                    color: index < strength
                        ? _getStrengthColor(strength)
                        : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 6),
          Text(
            'Strength: ${_getStrengthLabel(strength)}',
            style: TextStyle(
              color: _getStrengthColor(strength),
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ],
        const SizedBox(height: 16),
        // Confirm password
        TextField(
          controller: _confirmPasswordController,
          obscureText: _obscureConfirm,
          decoration: InputDecoration(
            labelText: 'Confirm New Password',
            hintText: 'Re-enter your new password',
            prefixIcon: Icon(Icons.lock, color: primaryGreen),
            suffixIcon: IconButton(
              icon: Icon(
                  _obscureConfirm ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        if (_errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              _errorMessage!,
              style: TextStyle(color: Colors.red.shade700),
            ),
          ),
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton.icon(
            onPressed: _isLoading ? null : _updatePassword,
            icon: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(Colors.white),
                    ),
                  )
                : const Icon(Icons.check),
            label: Text(_isLoading ? 'Updating…' : 'Update Password'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Password requirements (kept from original design)
        _buildPasswordRequirements(password),
      ],
    );
  }

  Widget _buildPasswordRequirements(String password) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Password Requirements',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 12),
          _buildRequirementItem('At least 6 characters', password.length >= 6),
          _buildRequirementItem(
              'Contains uppercase letter', RegExp(r'[A-Z]').hasMatch(password)),
          _buildRequirementItem(
              'Contains lowercase letter', RegExp(r'[a-z]').hasMatch(password)),
          _buildRequirementItem(
            'Contains number or special character',
            RegExp(r'[0-9!@#$%^&*(),.?":{}|<>]').hasMatch(password),
          ),
        ],
      ),
    );
  }

  Widget _buildRequirementItem(String text, bool isMet) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            isMet ? Icons.check_circle : Icons.circle_outlined,
            size: 16,
            color: isMet ? Colors.green : Colors.grey,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: isMet ? Colors.green[700] : Colors.grey[600],
                decoration: isMet ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Strength helpers (from original)
  int _calculatePasswordStrength(String password) {
    int strength = 0;
    if (password.length >= 6) strength++;
    if (password.length >= 8) strength++;
    if (RegExp(r'[A-Z]').hasMatch(password) &&
        RegExp(r'[a-z]').hasMatch(password)) strength++;
    if (RegExp(r'[0-9]').hasMatch(password) ||
        RegExp(r'[!@#$%^&*(),.?":{}|<>]').hasMatch(password)) strength++;
    return strength;
  }

  Color _getStrengthColor(int strength) {
    switch (strength) {
      case 1: return Colors.red;
      case 2: return Colors.orange;
      case 3: return Colors.yellow.shade700;
      case 4: return Colors.green;
      default: return Colors.grey;
    }
  }

  String _getStrengthLabel(int strength) {
    switch (strength) {
      case 1: return 'Weak';
      case 2: return 'Fair';
      case 3: return 'Good';
      case 4: return 'Strong';
      default: return 'Very Weak';
    }
  }
}