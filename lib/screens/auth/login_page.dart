// lib/screens/auth/login_page.dart

import 'dart:math';
import 'package:flutter/material.dart';
import 'package:trash_point/routes/app_routes.dart';
import 'package:trash_point/core/services/supabase_service.dart';
import 'package:provider/provider.dart';
import 'package:trash_point/providers/auth_provider.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  // Tab Controller
  late TabController _tabController;

  // Form Controllers
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _vehicleNumberController = TextEditingController();

  // State
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  late String _role;

  // Green color theme for both roles
  List<Color> get _gradientColors => [
    Colors.green.shade500,
    Colors.green.shade600,
  ];

  Color get _primaryColor => Colors.green.shade600;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    final dynamic args = route?.settings.arguments;

    if (args is Map && args.containsKey('role')) {
      _role = args['role'] as String;
      debugPrint('✅ Role passed: $_role');
    } else {
      _role = 'Resident';
      debugPrint('⚠️ Role argument missing — defaulting to Resident');
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _vehicleNumberController.dispose();
    super.dispose();
  }

  // ============================================
  // ✅ NEW: USER-FRIENDLY ERROR MESSAGE HELPER
  // ============================================
  String _getReadableAuthError(dynamic error) {
    final errorString = error.toString().toLowerCase();
    
    // ===== LOGIN ERRORS =====
    
    // Invalid credentials (wrong email/password)
    if (errorString.contains('invalid_credentials') ||
        errorString.contains('invalid login credentials')) {
      return 'Incorrect email or password. Please try again.';
    }
    
    // User not found
    if (errorString.contains('user_not_found') ||
        errorString.contains('user not found')) {
      return 'No account found with this email. Please register first.';
    }
    
    // Email not confirmed
    if (errorString.contains('email_not_confirmed') ||
        errorString.contains('email not confirmed')) {
      return 'Please verify your email before logging in. Check your inbox.';
    }
    
    // ===== REGISTRATION ERRORS =====
    
    // Email already registered
    if (errorString.contains('user_already_exists') ||
        errorString.contains('already registered') ||
        errorString.contains('already exists') ||
        errorString.contains('duplicate')) {
      return 'This email is already registered. Try logging in instead.';
    }
    
    // Invalid email format
    if (errorString.contains('invalid_email') ||
        errorString.contains('invalid email')) {
      return 'Please enter a valid email address.';
    }
    
    // Weak password
    if (errorString.contains('weak_password') ||
        errorString.contains('password')) {
      return 'Password is too weak. Use at least 6 characters with letters and numbers.';
    }
    
    // ===== RATE LIMITING =====
    
    // Too many requests
    if (errorString.contains('too_many_requests') ||
        errorString.contains('rate limit') ||
        errorString.contains('too many')) {
      return 'Too many attempts. Please wait a few minutes and try again.';
    }
    
    // ===== NETWORK ERRORS =====
    
    // No internet connection
    if (errorString.contains('socketexception') ||
        errorString.contains('connection refused') ||
        errorString.contains('network') ||
        errorString.contains('failed host lookup') ||
        errorString.contains('no internet')) {
      return 'No internet connection. Please check your network and try again.';
    }
    
    // Timeout
    if (errorString.contains('timeout') ||
        errorString.contains('timed out')) {
      return 'Connection timed out. Please try again.';
    }
    
    // ===== SERVER ERRORS =====
    
    // Server error
    if (errorString.contains('500') ||
        errorString.contains('server error') ||
        errorString.contains('internal')) {
      return 'Server error. Please try again later.';
    }
    
    // Service unavailable
    if (errorString.contains('503') ||
        errorString.contains('unavailable')) {
      return 'Service temporarily unavailable. Please try again later.';
    }
    
    // ===== AUTHORIZATION ERRORS =====
    
    // Unauthorized / session expired
    if (errorString.contains('unauthorized') ||
        errorString.contains('401') ||
        errorString.contains('jwt')) {
      return 'Session expired. Please log in again.';
    }
    
    // Forbidden
    if (errorString.contains('forbidden') ||
        errorString.contains('403')) {
      return 'Access denied. Please contact support.';
    }
    
    // ===== ROLE-SPECIFIC ERRORS =====
    
    // Wrong role
    if (errorString.contains('not a resident') ||
        errorString.contains('not a collector') ||
        errorString.contains('wrong role') ||
        errorString.contains('role mismatch')) {
      return 'This account is registered with a different role. Please select the correct role.';
    }
    
    // Account disabled
    if (errorString.contains('disabled') ||
        errorString.contains('banned') ||
        errorString.contains('suspended')) {
      return 'This account has been disabled. Please contact support.';
    }
    
    // ===== GENERIC FALLBACK =====
    
    // Don't expose technical details to users
    debugPrint('⚠️ Unhandled error: $error');
    return 'Something went wrong. Please try again.';
  }

  // ============================================
  // 🆕 QR CODE GENERATION
  // ============================================
  String _generateQRCode() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final randomStr = _generateRandomString(9);
    return 'RESIDENT-$timestamp-$randomStr';
  }

  String _generateRandomString(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random();
    return List.generate(length, (index) => chars[random.nextInt(chars.length)]).join();
  }
  // ============================================

  // ================== LOGIN FUNCTION ==================
  Future<void> _login() async {
  if (!_validateLoginForm()) return;

  setState(() => _isLoading = true);

  try {
    debugPrint('🔄 Starting login for $_role');
    final userType = _role.toLowerCase();

    // ✅ Use AuthProvider so the user data is stored in the provider
    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.loginWithRole(
      email: _emailController.text.trim(),
      password: _passwordController.text.trim(),
      userType: userType,
    );

    if (!mounted) return;

    if (success) {
      final message = authProvider.successMessage ?? 'Welcome back!';
      _showSuccessSnack(message);

      if (authProvider.isResident) {
        Navigator.pushReplacementNamed(context, AppRoutes.residentHome);
      } else if (authProvider.isCollector) {
        Navigator.pushReplacementNamed(context, AppRoutes.collectorHome);
      }
    } else {
      final errorMessage = _getReadableAuthError(
        authProvider.errorMessage ?? 'Login failed',
      );
      _showErrorSnack(errorMessage);
    }
  } catch (e) {
    debugPrint('❌ Login error: $e');
    final errorMessage = _getReadableAuthError(e);
    _showErrorSnack(errorMessage);
  } finally {
    if (mounted) setState(() => _isLoading = false);
  }
}

  // ================== REGISTER FUNCTION (FIXED WITH OTP FLOW) ==================
Future<void> _register() async {
  debugPrint('🔴🔴🔴 CREATE ACCOUNT BUTTON CLICKED 🔴🔴🔴');
  
  if (!_validateRegisterForm()) return;

  setState(() => _isLoading = true);

  try {
    debugPrint('═══════════════════════════════════════════');
    debugPrint('🚀 Starting OTP registration for $_role');
    debugPrint('═══════════════════════════════════════════');

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    // ✅ Step 1: Send OTP (does NOT create profile yet, does NOT auto-login)
    final result = await SupabaseService.registerAndSendOTP(
      email: email,
      password: password,
    );

    debugPrint('📊 OTP send result: $result');

    if (!mounted) return;

    if (result['success'] != true) {
      final errorMessage = _getReadableAuthError(result['error'] ?? 'Registration failed');
      _showErrorSnack(errorMessage);
      return;
    }

    // ✅ Step 2: Prepare data to pass to OTP page
    final qrCode = _role == 'Resident' ? _generateQRCode() : null;
    
    final registrationData = {
      'userId': result['userId'] ?? '',
      'email': email,
      'role': _role,
      'name': _nameController.text.trim(),
      'phone': _phoneController.text.trim(),
      'address': _addressController.text.trim(),
      'vehicleNumber': _vehicleNumberController.text.trim(),
      'qrCode': qrCode,
    };

    debugPrint('✅ OTP sent successfully!');
    debugPrint('📦 Registration data prepared: $registrationData');

    // ✅ Step 3: Show success message
    _showSuccessSnack('Verification code sent to $email');

    // ✅ Step 4: Navigate to OTP verification page
    if (!mounted) return;
    
    debugPrint('🚀 Navigating to OTP verification page...');
    
    Navigator.pushNamed(
      context,
      AppRoutes.otpVerification,
      arguments: registrationData,
    );

  } catch (e) {
    debugPrint('❌ Register error: $e');
    final errorMessage = _getReadableAuthError(e);
    _showErrorSnack(errorMessage);
  } finally {
    if (mounted) setState(() => _isLoading = false);
  }
}

  // ================== VALIDATION ==================
  bool _validateLoginForm() {
    if (_emailController.text.trim().isEmpty) {
      _showErrorSnack('Please enter your email');
      return false;
    }
    if (!_isValidEmail(_emailController.text.trim())) {
      _showErrorSnack('Please enter a valid email');
      return false;
    }
    if (_passwordController.text.trim().isEmpty) {
      _showErrorSnack('Please enter your password');
      return false;
    }
    return true;
  }

  bool _validateRegisterForm() {
    if (_nameController.text.trim().isEmpty) {
      _showErrorSnack('Please enter your full name');
      return false;
    }
    if (_emailController.text.trim().isEmpty) {
      _showErrorSnack('Please enter your email');
      return false;
    }
    if (!_isValidEmail(_emailController.text.trim())) {
      _showErrorSnack('Please enter a valid email');
      return false;
    }
    if (_phoneController.text.trim().isEmpty) {
      _showErrorSnack('Please enter your phone number');
      return false;
    }
    if (_role == 'Resident' && _addressController.text.trim().isEmpty) {
      _showErrorSnack('Please enter your address');
      return false;
    }
    if (_role == 'Collector' && _vehicleNumberController.text.trim().isEmpty) {
      _showErrorSnack('Please enter your vehicle number');
      return false;
    }
    if (_passwordController.text.trim().isEmpty) {
      _showErrorSnack('Please enter a password');
      return false;
    }
    if (_passwordController.text.trim().length < 6) {
      _showErrorSnack('Password must be at least 6 characters');
      return false;
    }
    if (_confirmPasswordController.text.trim() != _passwordController.text.trim()) {
      _showErrorSnack('Passwords do not match');
      return false;
    }
    return true;
  }

  bool _isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  // ================== SNACKBARS ==================
  void _showErrorSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showSuccessSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.green.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isResident = _role == 'Resident';

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _gradientColors[0],
              _gradientColors[1],
              _gradientColors[1].withOpacity(0.9),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Back Button & Header
              _buildHeader(isResident),

              // Main Content
              Expanded(
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 20),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(30),
                      topRight: Radius.circular(30),
                    ),
                  ),
                  child: Column(
                    children: [
                      const SizedBox(height: 20),

                      // Tab Bar
                      _buildTabBar(),

                      // Tab Content
                      Expanded(
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildLoginForm(),
                            _buildRegisterForm(isResident),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isResident) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        children: [
          // Back Button Row
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withOpacity(0.2),
                ),
              ),
              const Spacer(),
              // Role Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isResident ? Icons.home_rounded : Icons.local_shipping_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _role,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Welcome Text
          Text(
            _tabController.index == 0 ? 'Welcome Back!' : 'Create Account',
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _tabController.index == 0
                ? 'Sign in to continue as $_role'
                : 'Register as a new $_role',
            style: TextStyle(
              fontSize: 14,
              color: Colors.white.withOpacity(0.9),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(15),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: _primaryColor,
          borderRadius: BorderRadius.circular(15),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: Colors.white,
        unselectedLabelColor: Colors.grey.shade600,
        labelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
        tabs: const [
          Tab(text: 'Login'),
          Tab(text: 'Register'),
        ],
      ),
    );
  }

  Widget _buildLoginForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),

          // Email Field
          _buildTextField(
            controller: _emailController,
            label: 'Email Address',
            hint: 'Enter your email',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 20),

          // Password Field
          _buildTextField(
            controller: _passwordController,
            label: 'Password',
            hint: 'Enter your password',
            icon: Icons.lock_outline,
            isPassword: true,
            obscureText: _obscurePassword,
            onTogglePassword: () {
              setState(() => _obscurePassword = !_obscurePassword);
            },
          ),
          const SizedBox(height: 12),

          // Forgot Password
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {
                Navigator.pushNamed(context, AppRoutes.forgotPassword);
              },
              child: Text(
                'Forgot Password?',
                style: TextStyle(
                  color: _primaryColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 30),

          // Login Button
          _buildPrimaryButton(
            text: 'Login',
            onPressed: _login,
          ),

          const SizedBox(height: 30),

          // Or divider
          _buildDivider(),

          const SizedBox(height: 20),

          // Switch to Register
          Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  "Don't have an account? ",
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                GestureDetector(
                  onTap: () => _tabController.animateTo(1),
                  child: Text(
                    'Register',
                    style: TextStyle(
                      color: _primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterForm(bool isResident) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 10),

          // Full Name
          _buildTextField(
            controller: _nameController,
            label: 'Full Name',
            hint: 'Enter your full name',
            icon: Icons.person_outline,
          ),
          const SizedBox(height: 16),

          // Email
          _buildTextField(
            controller: _emailController,
            label: 'Email Address',
            hint: 'Enter your email',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 16),

          // Phone
          _buildTextField(
            controller: _phoneController,
            label: 'Phone Number',
            hint: 'Enter your phone number',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 16),

          // Address (Resident) or Vehicle Number (Collector)
          if (isResident)
            _buildTextField(
              controller: _addressController,
              label: 'Home Address',
              hint: 'Enter your address',
              icon: Icons.location_on_outlined,
            )
          else
            _buildTextField(
              controller: _vehicleNumberController,
              label: 'Vehicle Number',
              hint: 'Enter your vehicle plate number',
              icon: Icons.local_shipping_outlined,
            ),
          const SizedBox(height: 16),

          // Password
          _buildTextField(
            controller: _passwordController,
            label: 'Password',
            hint: 'Create a password (min. 6 characters)',
            icon: Icons.lock_outline,
            isPassword: true,
            obscureText: _obscurePassword,
            onTogglePassword: () {
              setState(() => _obscurePassword = !_obscurePassword);
            },
          ),
          const SizedBox(height: 16),

          // Confirm Password
          _buildTextField(
            controller: _confirmPasswordController,
            label: 'Confirm Password',
            hint: 'Re-enter your password',
            icon: Icons.lock_outline,
            isPassword: true,
            obscureText: _obscureConfirmPassword,
            onTogglePassword: () {
              setState(() => _obscureConfirmPassword = !_obscureConfirmPassword);
            },
          ),
          const SizedBox(height: 30),

          // Register Button
          _buildPrimaryButton(
            text: 'Create Account',
            onPressed: _register,
          ),

          const SizedBox(height: 20),

          // Switch to Login
          Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Already have an account? ',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                GestureDetector(
                  onTap: () => _tabController.animateTo(0),
                  child: Text(
                    'Login',
                    style: TextStyle(
                      color: _primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool isPassword = false,
    bool obscureText = false,
    VoidCallback? onTogglePassword,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            obscureText: isPassword ? obscureText : false,
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: Colors.grey.shade400),
              prefixIcon: Icon(icon, color: _primaryColor, size: 22),
              suffixIcon: isPassword
                  ? IconButton(
                      icon: Icon(
                        obscureText
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: Colors.grey.shade500,
                        size: 22,
                      ),
                      onPressed: onTogglePassword,
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPrimaryButton({
    required String text,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: _isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryColor,
          foregroundColor: Colors.white,
          elevation: 4,
          shadowColor: _primaryColor.withOpacity(0.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: _isLoading
            ? const SizedBox(
                height: 24,
                width: 24,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : Text(
                text,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }

  Widget _buildDivider() {
    return Row(
      children: [
        Expanded(child: Divider(color: Colors.grey.shade300)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'OR',
            style: TextStyle(
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(child: Divider(color: Colors.grey.shade300)),
      ],
    );
  }
}