// lib/screens/auth/register_page.dart

import 'dart:math';
import 'package:flutter/material.dart';
import 'package:trash_point/routes/app_routes.dart';
import 'package:trash_point/core/services/supabase_service.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  // Controllers
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _vehicleController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String _role = 'Resident';

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _vehicleController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map && args.containsKey('role')) {
      _role = args['role'] as String;
    }
  }

  String _generateQRCode() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = List.generate(8, (_) => 
      'abcdefghijklmnopqrstuvwxyz0123456789'[Random().nextInt(36)]).join();
    return 'TP-$timestamp-$random';
  }

  Future<void> _handleRegister() async {
  debugPrint('');
  debugPrint('╔════════════════════════════════════════════════════════════╗');
  debugPrint('║           🚀 REGISTRATION STARTED                          ║');
  debugPrint('╚════════════════════════════════════════════════════════════╝');

  // Step 1: Validate form
  if (!_formKey.currentState!.validate()) {
    debugPrint('❌ Form validation FAILED');
    return;
  }
  debugPrint('✅ Step 1: Form validation PASSED');

  // Step 2: Set loading state
  setState(() => _isLoading = true);
  debugPrint('✅ Step 2: Loading state = true');

  try {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    
    debugPrint('✅ Step 3: Credentials prepared');
    debugPrint('   📧 Email: $email');
    debugPrint('   👤 Role: $_role');
    debugPrint('   🔑 Password length: ${password.length}');

    // Step 4: Call Supabase
    debugPrint('🔄 Step 4: Calling SupabaseService.registerAndSendOTP()...');
    
    Map<String, dynamic> result;
    
    try {
      result = await SupabaseService.registerAndSendOTP(
        email: email,
        password: password,
      );
      debugPrint('✅ Step 5: Supabase call completed');
      debugPrint('   📊 Result: $result');
    } catch (supabaseError) {
      debugPrint('❌ Step 5: Supabase call FAILED with exception:');
      debugPrint('   Error: $supabaseError');
      _showError('Registration failed: $supabaseError');
      return;
    }

    // Step 6: Check if widget is still mounted
    if (!mounted) {
      debugPrint('⚠️ Step 6: Widget unmounted, aborting');
      return;
    }
    debugPrint('✅ Step 6: Widget still mounted');

    // Step 7: Check result
    debugPrint('🔍 Step 7: Checking result...');
    debugPrint('   success: ${result['success']}');
    debugPrint('   userId: ${result['userId']}');
    debugPrint('   error: ${result['error']}');

    if (result['success'] != true) {
      debugPrint('❌ Step 7: Registration FAILED');
      final errorMsg = result['error']?.toString() ?? 'Registration failed';
      _showError(errorMsg);
      return;
    }
    
    debugPrint('✅ Step 7: Registration SUCCESS');

    // Step 8: Prepare data for OTP page
    final registrationData = {
      'userId': result['userId'] ?? '',
      'email': email,
      'role': _role,
      'name': _nameController.text.trim(),
      'phone': _phoneController.text.trim(),
      'address': _addressController.text.trim(),
      'vehicleNumber': _vehicleController.text.trim(),
      'qrCode': _role == 'Resident' ? _generateQRCode() : null,
    };
    
    debugPrint('✅ Step 8: Registration data prepared');
    debugPrint('   📦 Data: $registrationData');

    // Step 9: Show success snackbar
    debugPrint('✅ Step 9: Showing success message');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.email, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(child: Text('Verification code sent to $email')),
            ],
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }

    // Step 10: Navigate to OTP page
    debugPrint('🚀 Step 10: Navigating to OTP page...');
    debugPrint('   Route: ${AppRoutes.otpVerification}');
    
    if (!mounted) {
      debugPrint('⚠️ Widget unmounted before navigation');
      return;
    }

    // Use Future.microtask to ensure navigation happens after build
    Future.microtask(() {
      if (mounted) {
        debugPrint('🚀 Step 11: Executing navigation...');
        Navigator.pushNamed(
          context,
          AppRoutes.otpVerification,
          arguments: registrationData,
        ).then((_) {
          debugPrint('✅ Step 12: Navigation completed');
        }).catchError((navError) {
          debugPrint('❌ Step 12: Navigation FAILED: $navError');
        });
      }
    });

  } catch (e, stackTrace) {
    debugPrint('');
    debugPrint('╔════════════════════════════════════════════════════════════╗');
    debugPrint('║           ❌ EXCEPTION CAUGHT                              ║');
    debugPrint('╚════════════════════════════════════════════════════════════╝');
    debugPrint('Error: $e');
    debugPrint('Stack trace:');
    debugPrint('$stackTrace');
    
    if (mounted) {
      _showError('An error occurred. Please try again.');
    }
  } finally {
    if (mounted) {
      setState(() => _isLoading = false);
      debugPrint('✅ Finally: Loading state = false');
    }
  }
}

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isResident = _role == 'Resident';
    final color = isResident ? Colors.blue.shade700 : Colors.green.shade700;

    return Scaffold(
      appBar: AppBar(
        title: Text('$_role Registration'),
        backgroundColor: color,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Icon(
                  isResident ? Icons.person_add : Icons.badge,
                  size: 60,
                  color: color,
                ),
                const SizedBox(height: 16),
                Text(
                  'Create $_role Account',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Enter your details to get started',
                  style: TextStyle(color: Colors.grey[600]),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),

                // Full Name
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: const Icon(Icons.person_outline),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (v) => v?.trim().isEmpty ?? true ? 'Required' : null,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 16),

                // Email
                TextFormField(
                  controller: _emailController,
                  decoration: InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: const Icon(Icons.email_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    helperText: 'We\'ll send a verification code here',
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) {
                    if (v?.trim().isEmpty ?? true) return 'Required';
                    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v!)) {
                      return 'Enter a valid email';
                    }
                    return null;
                  },
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 16),

                // Password
                TextFormField(
                  controller: _passwordController,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePassword 
                        ? Icons.visibility_off 
                        : Icons.visibility),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    helperText: 'At least 6 characters',
                  ),
                  obscureText: _obscurePassword,
                  validator: (v) {
                    if (v?.isEmpty ?? true) return 'Required';
                    if (v!.length < 6) return 'Minimum 6 characters';
                    return null;
                  },
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 16),

                // Phone
                TextFormField(
                  controller: _phoneController,
                  decoration: InputDecoration(
                    labelText: 'Phone Number',
                    prefixIcon: const Icon(Icons.phone_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  keyboardType: TextInputType.phone,
                  validator: (v) => v?.trim().isEmpty ?? true ? 'Required' : null,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 16),

                // Role-specific fields
                if (isResident) ...[
                  TextFormField(
                    controller: _addressController,
                    decoration: InputDecoration(
                      labelText: 'Address',
                      prefixIcon: const Icon(Icons.home_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (v) => v?.trim().isEmpty ?? true ? 'Required' : null,
                    maxLines: 2,
                  ),
                ] else ...[
                  TextFormField(
                    controller: _vehicleController,
                    decoration: InputDecoration(
                      labelText: 'Vehicle Number',
                      prefixIcon: const Icon(Icons.local_shipping_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (v) => v?.trim().isEmpty ?? true ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _addressController,
                    decoration: InputDecoration(
                      labelText: 'Assigned Area (Optional)',
                      prefixIcon: const Icon(Icons.location_on_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 32),

                // Register Button
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                     onPressed: _isLoading ? null : () {
                        debugPrint('🔴🔴🔴 CREATE ACCOUNT BUTTON CLICKED 🔴🔴🔴');
                        _handleRegister();
                      },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Create Account',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 20),

                // Login link
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Already have an account? '),
                    TextButton(
                      onPressed: () {
                        Navigator.pushReplacementNamed(
                          context,
                          AppRoutes.login,
                          arguments: {'role': _role},
                        );
                      },
                      child: Text(
                        'Login',
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}