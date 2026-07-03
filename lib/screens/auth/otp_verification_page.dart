// lib/screens/auth/otp_verification_page.dart

// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:trash_point/routes/app_routes.dart';
import 'package:trash_point/core/services/supabase_service.dart';

class OTPVerificationPage extends StatefulWidget {
  const OTPVerificationPage({super.key});

  @override
  State<OTPVerificationPage> createState() => _OTPVerificationPageState();
}

class _OTPVerificationPageState extends State<OTPVerificationPage>
    with SingleTickerProviderStateMixin {
  // Theme colors
  static const Color primaryGreen = Color(0xFF2E7D5F);
  static const Color softGreen = Color(0xFFE8F5E9);

  final List<TextEditingController> _controllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());

  bool _isVerifying = false;
  bool _isResending = false;
  int _resendTimer = 30;
  Timer? _timer;

  Map<String, dynamic>? _data;
  String? _email;
  String? _role;

  // Shake animation
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _startTimer();
    _setupPasteDetection();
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
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map<String, dynamic>) {
      _data = args;
      _email = args['email'];
      _role = args['role'];
      debugPrint('📧 OTP Page loaded for: $_email ($_role)');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (var c in _controllers) {
      c.dispose();
    }
    for (var f in _focusNodes) {
      f.dispose();
    }
    _shakeController.dispose();
    super.dispose();
  }

  // ==================== PASTE DETECTION ====================

  void _setupPasteDetection() {
    for (int i = 0; i < _controllers.length; i++) {
      _controllers[i].addListener(() {
        final text = _controllers[i].text;
        if (text.length > 1) _handlePaste(text);
      });
    }
  }

  void _handlePaste(String pastedText) {
    final digits = pastedText.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 6) {
      debugPrint('📋 Pasted OTP detected: $digits');
      for (int i = 0; i < 6; i++) {
        _controllers[i].text = digits[i];
      }
      _focusNodes[5].requestFocus();
      _showMessage('Code pasted!', isError: false);
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _verifyOTP();
      });
    }
  }

  Future<void> _pasteFromClipboard() async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      final pastedText = clipboardData?.text ?? '';
      if (pastedText.isEmpty) {
        _showMessage('Clipboard is empty', isError: true);
        return;
      }
      final digits = pastedText.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.length >= 6) {
        _handlePaste(digits);
      } else if (digits.isNotEmpty) {
        _showMessage('Code must be 6 digits (found ${digits.length})',
            isError: true);
      } else {
        _showMessage('No valid code in clipboard', isError: true);
      }
    } catch (e) {
      debugPrint('❌ Paste error: $e');
      _showMessage('Failed to paste', isError: true);
    }
  }

  // ==================== TIMER ====================

  void _startTimer() {
    _resendTimer = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          if (_resendTimer > 0) {
            _resendTimer--;
          } else {
            timer.cancel();
          }
        });
      }
    });
  }

  // ==================== OTP INPUT HANDLING ====================

  String get _otpCode => _controllers.map((c) => c.text).join();

  void _onDigitChanged(int index, String value) {
    if (value.length == 1 && index < 5) {
      _focusNodes[index + 1].requestFocus();
    }
    if (_otpCode.length == 6) _verifyOTP();
  }

  void _onKeyDown(int index, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace &&
        _controllers[index].text.isEmpty &&
        index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
  }

  // ==================== VERIFICATION ====================

  Future<void> _verifyOTP() async {
    final code = _otpCode;
    if (code.length != 6) {
      _showMessage('Please enter all 6 digits', isError: true);
      return;
    }
    if (_email == null || _data == null) {
      _showMessage('Missing data. Please go back and try again.',
          isError: true);
      return;
    }

    setState(() => _isVerifying = true);

    try {
      debugPrint('🔐 Verifying OTP for $_email');
      final verifyResult = await SupabaseService.verifyEmailOTP(
        email: _email!,
        otpCode: code,
      );

      if (!mounted) return;

      if (verifyResult['success'] != true) {
        _showMessage(verifyResult['error'] ?? 'Invalid code', isError: true);
        _shakeFields();
        _clearCode();
        return;
      }

      debugPrint('✅ OTP verified! Creating profile...');
      final profileResult = await SupabaseService.createProfileAfterVerification(
        userId: _data!['userId'],
        userType: _role!.toLowerCase(),
        name: _data!['name'],
        email: _data!['email'],
        phone: _data!['phone'],
        address: _data!['address'],
        vehicleNumber: _data!['vehicleNumber'],
        assignedArea: _data!['address'],
        qrCode: _data!['qrCode'],
        visibleRegion: '',
      );

      if (!mounted) return;

      if (profileResult['success'] == true) {
        _showMessage('Registration complete! Please login.', isError: false);
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.login,
          (route) => false,
          arguments: {'role': _role},
        );
      } else {
        _showMessage(profileResult['error'] ?? 'Failed to create profile',
            isError: true);
      }
    } catch (e) {
      debugPrint('❌ Error: $e');
      _showMessage('Verification failed. Please try again.', isError: true);
      _shakeFields();
      _clearCode();
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  // ==================== RESEND OTP ====================

  Future<void> _resendOTP() async {
    if (_resendTimer > 0 || _email == null) return;
    setState(() => _isResending = true);
    try {
      final result = await SupabaseService.resendOTP(email: _email!);
      if (mounted) {
        if (result['success'] == true) {
          _showMessage('New code sent!', isError: false);
          _startTimer();
          _clearCode();
        } else {
          _showMessage(result['error'] ?? 'Failed to resend', isError: true);
        }
      }
    } catch (e) {
      _showMessage('Failed to resend code', isError: true);
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  // ==================== HELPERS ====================

  void _shakeFields() => _shakeController.forward(from: 0);

  void _clearCode() {
    for (var c in _controllers) {
      c.clear();
    }
    _focusNodes[0].requestFocus();
  }

  void _showMessage(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError ? Colors.red : primaryGreen,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: Duration(seconds: isError ? 3 : 2),
      ),
    );
  }

  // ==================== BUILD UI ====================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: primaryGreen,
        title: const Text(''),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => _showExitDialog(),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // ========== ILLUSTRATION ==========
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    color: softGreen,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.mark_email_read_outlined,
                    size: 48,
                    color: primaryGreen,
                  ),
                ),
                const SizedBox(height: 24),

                // ========== TITLE ==========
                const Text(
                  'Verify Email',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1B1B1B),
                  ),
                ),
                const SizedBox(height: 10),

                // ========== SUBTITLE ==========
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.grey[700],
                      height: 1.5,
                    ),
                    children: [
                      const TextSpan(text: 'We sent a 6-digit code to\n'),
                      TextSpan(
                        text: _email ?? '',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1B1B1B),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 36),

                // ========== OTP INPUT BOXES (shake + responsive) ==========
              AnimatedBuilder(
              animation: _shakeAnimation,
            builder: (context, child) {
            return Transform.translate(
              offset: Offset(_shakeAnimation.value, 0),
             child: LayoutBuilder(   // 👈 adapt to available space
               builder: (context, constraints) {
                  final availableWidth = constraints.maxWidth;
                  // 6 boxes + 5 spacings + 2 side margins = total
                  final boxWidth = ((availableWidth - 30) / 6).clamp(40.0, 52.0);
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
                       child: _buildOTPField(index, boxWidth),
                     );
                    }),
                  );
                },
              ),
           );
         },
        ),

                const SizedBox(height: 20),

                // ========== PASTE BUTTON ==========
                TextButton.icon(
                  onPressed: _pasteFromClipboard,
                  icon: Icon(
                    Icons.content_paste_rounded,
                    size: 18,
                    color: Colors.grey[600],
                  ),
                  label: Text(
                    'Paste Code',
                    style: TextStyle(
                      color: Colors.grey[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // ========== VERIFY BUTTON ==========
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed:
                        (_otpCode.length == 6 && !_isVerifying)
                            ? _verifyOTP
                            : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryGreen,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade300,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 2,
                    ),
                    child: _isVerifying
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text(
                            'Verify Email',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),

                const SizedBox(height: 28),

                // ========== RESEND SECTION ==========
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Didn't receive code? ",
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    if (_resendTimer > 0)
                      Text(
                        'Resend in ${_resendTimer}s',
                        style: TextStyle(color: Colors.grey[500]),
                      )
                    else
                      TextButton(
                        onPressed: _isResending ? null : _resendOTP,
                        child: _isResending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation(primaryGreen)),
                              )
                            : Text(
                                'Resend',
                                style: TextStyle(
                                  color: primaryGreen,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                  ],
                ),

                const SizedBox(height: 40),

                // ========== INFO BOX ==========
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: softGreen,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: primaryGreen.withOpacity(0.2)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline, color: primaryGreen),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Check your spam folder if you don\'t see the email.',
                              style: TextStyle(
                                color: primaryGreen,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.timer_outlined, color: primaryGreen),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Code expires in 1 hour.',
                              style: TextStyle(
                                color: primaryGreen,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.content_paste, color: primaryGreen),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Tip: Copy the code and tap "Paste Code" above.',
                              style: TextStyle(
                                color: primaryGreen,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOTPField(int index, double width) {
  final isFilled = _controllers[index].text.isNotEmpty;
  return KeyboardListener(
    focusNode: FocusNode(),
    onKeyEvent: (event) => _onKeyDown(index, event),
    child: TextField(
      controller: _controllers[index],
      focusNode: _focusNodes[index],
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      maxLength: 1,
      style: TextStyle(
        fontSize: width * 0.5,                // scales with box
        fontWeight: FontWeight.bold,
        color: const Color(0xFF1B1B1B),
      ),
      decoration: InputDecoration(
        counterText: '',
        filled: true,
        fillColor: isFilled ? softGreen : Colors.grey.shade50,
        contentPadding: EdgeInsets.zero,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(width * 0.3),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(width * 0.3),
          borderSide: const BorderSide(color: primaryGreen, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(width * 0.3),
          borderSide: BorderSide(
            color: isFilled ? primaryGreen.withOpacity(0.4) : Colors.grey.shade300,
            width: 1.5,
          ),
        ),
      ),
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      onChanged: (v) => _onDigitChanged(index, v),
    ),
  );
}

  // ========== EXIT DIALOG (unchanged from original) ==========
  void _showExitDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700),
            const SizedBox(width: 12),
            const Text('Cancel Verification?'),
          ],
        ),
        content: const Text(
          'Your registration is not complete. You\'ll need to register again if you go back.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Stay'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushNamedAndRemoveUntil(
                context,
                AppRoutes.roleSelection,
                (route) => false,
              );
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Go Back'),
          ),
        ],
      ),
    );
  }
}