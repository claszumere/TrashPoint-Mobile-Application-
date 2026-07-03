// lib/screens/common/widgets/custom_text_field.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A customizable text input field widget with consistent TrashPoint styling.
/// Enhanced with validation, error states, and profile-specific features.
class CustomTextField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool isPassword;
  final TextInputType keyboardType;
  final IconData? prefixIcon;
  final IconData? suffixIcon;
  final Widget? suffixWidget; // 🆕 Custom suffix widget
  final VoidCallback? onSuffixTap;
  final int maxLines;
  final int? minLines; // 🆕 For expandable text areas
  final int? maxLength; // 🆕 Character limit
  final bool readOnly;
  final bool enabled; // 🆕 Enable/disable field
  final bool autofocus; // 🆕 Auto focus on load
  final bool showLabel; // 🆕 Option to hide label
  final Function(String)? onChanged;
  final String? Function(String?)? validator; // 🆕 Validation function
  final String? errorText; // 🆕 External error message
  final String? helperText; // 🆕 Helper text below field
  final TextCapitalization textCapitalization; // 🆕 Text capitalization
  final List<TextInputFormatter>? inputFormatters; // 🆕 Input formatters
  final FocusNode? focusNode; // 🆕 Focus control
  final VoidCallback? onTap; // 🆕 Tap callback (for date pickers, etc.)
  final Function(String)? onSubmitted; // 🆕 Submit callback
  final TextInputAction? textInputAction; // 🆕 Keyboard action button
  final bool isDense; // 🆕 Compact mode
  final EdgeInsetsGeometry? contentPadding; // 🆕 Custom padding
  final Color? fillColor; // 🆕 Custom fill color
  final Color? borderColor; // 🆕 Custom border color
  final double borderRadius; // 🆕 Custom border radius
  final bool showClearButton; // 🆕 Show clear button when has text
  final bool isRequired; // 🆕 Show required indicator

  const CustomTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.isPassword = false,
    this.keyboardType = TextInputType.text,
    this.prefixIcon,
    this.suffixIcon,
    this.suffixWidget,
    this.onSuffixTap,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.readOnly = false,
    this.enabled = true,
    this.autofocus = false,
    this.showLabel = true,
    this.onChanged,
    this.validator,
    this.errorText,
    this.helperText,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.focusNode,
    this.onTap,
    this.onSubmitted,
    this.textInputAction,
    this.isDense = false,
    this.contentPadding,
    this.fillColor,
    this.borderColor,
    this.borderRadius = 12.0,
    this.showClearButton = false,
    this.isRequired = false,
  });

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  late bool _obscureText;
  bool _hasError = false;
  String? _errorMessage;
  late FocusNode _focusNode;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _obscureText = widget.isPassword;
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocusChange);

    // Add listener for clear button visibility
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    widget.controller.removeListener(_onTextChanged);
    if (widget.focusNode == null) {
      _focusNode.dispose();
    }
    super.dispose();
  }

  void _onFocusChange() {
    setState(() {
      _isFocused = _focusNode.hasFocus;
    });

    // Validate on focus lost
    if (!_focusNode.hasFocus && widget.validator != null) {
      _validate();
    }
  }

  void _onTextChanged() {
    setState(() {});

    // Clear error when user starts typing
    if (_hasError && widget.controller.text.isNotEmpty) {
      setState(() {
        _hasError = false;
        _errorMessage = null;
      });
    }
  }

  void _validate() {
    if (widget.validator != null) {
      final error = widget.validator!(widget.controller.text);
      setState(() {
        _hasError = error != null;
        _errorMessage = error;
      });
    }
  }

  void _togglePasswordVisibility() {
    setState(() {
      _obscureText = !_obscureText;
    });
  }

  void _clearText() {
    widget.controller.clear();
    widget.onChanged?.call('');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Determine error state
    final hasError = _hasError || widget.errorText != null;
    final displayError = widget.errorText ?? _errorMessage;

    // Build suffix widget
    Widget? suffixWidget = _buildSuffixWidget(hasError);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Label
        if (widget.showLabel) ...[
          _buildLabel(theme),
          const SizedBox(height: 6),
        ],

        // Text Field
        TextFormField(
          controller: widget.controller,
          obscureText: _obscureText,
          readOnly: widget.readOnly,
          enabled: widget.enabled,
          autofocus: widget.autofocus,
          keyboardType: widget.keyboardType,
          maxLines: widget.isPassword ? 1 : widget.maxLines,
          minLines: widget.minLines,
          maxLength: widget.maxLength,
          focusNode: _focusNode,
          textCapitalization: widget.textCapitalization,
          inputFormatters: widget.inputFormatters,
          textInputAction: widget.textInputAction,
          onChanged: (value) {
            widget.onChanged?.call(value);
            // Real-time validation if enabled
            if (widget.validator != null && _hasError) {
              _validate();
            }
          },
          onTap: widget.onTap,
          onFieldSubmitted: widget.onSubmitted,
          validator: widget.validator,
          style: TextStyle(
            color: widget.enabled ? Colors.black87 : Colors.grey[600],
            fontSize: 16,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: _getFillColor(hasError),
            hintText: widget.hint,
            hintStyle: TextStyle(
              color: Colors.grey[500],
              fontSize: 15,
            ),
            prefixIcon: widget.prefixIcon != null
                ? Icon(
                    widget.prefixIcon,
                    color: _getIconColor(hasError),
                    size: 22,
                  )
                : null,
            suffixIcon: suffixWidget,
            counterText: '', // Hide character counter
            isDense: widget.isDense,
            contentPadding: widget.contentPadding ??
                EdgeInsets.symmetric(
                  vertical: widget.isDense ? 12 : 14,
                  horizontal: 16,
                ),
            errorText: null, // We handle error display ourselves
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              borderSide: BorderSide(
                color: hasError
                    ? colorScheme.error
                    : widget.borderColor ?? Colors.grey.shade300,
                width: hasError ? 1.5 : 1.0,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              borderSide: BorderSide(
                color: hasError ? colorScheme.error : colorScheme.primary,
                width: 2.0,
              ),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              borderSide: BorderSide(
                color: Colors.grey.shade200,
                width: 1.0,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              borderSide: BorderSide(
                color: colorScheme.error,
                width: 1.5,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              borderSide: BorderSide(
                color: colorScheme.error,
                width: 2.0,
              ),
            ),
          ),
        ),

        // Error or Helper Text
        if (hasError && displayError != null) ...[
          const SizedBox(height: 6),
          _buildErrorText(displayError, theme),
        ] else if (widget.helperText != null && !hasError) ...[
          const SizedBox(height: 6),
          _buildHelperText(theme),
        ],

        SizedBox(height: widget.isDense ? 12 : 16),
      ],
    );
  }

  /// Build the label widget
  Widget _buildLabel(ThemeData theme) {
    return Row(
      children: [
        Text(
          widget.label,
          style: theme.textTheme.titleMedium?.copyWith(
            color: widget.enabled ? Colors.black87 : Colors.grey[600],
            fontWeight: FontWeight.w500,
            fontSize: 14,
          ),
        ),
        if (widget.isRequired) ...[
          const SizedBox(width: 4),
          Text(
            '*',
            style: TextStyle(
              color: theme.colorScheme.error,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ],
    );
  }

  /// Build the suffix widget based on field state
  Widget? _buildSuffixWidget(bool hasError) {
    // Custom suffix widget takes priority
    if (widget.suffixWidget != null) {
      return widget.suffixWidget;
    }

    // Build list of suffix icons
    List<Widget> suffixWidgets = [];

    // Clear button
    if (widget.showClearButton &&
        widget.controller.text.isNotEmpty &&
        widget.enabled &&
        !widget.readOnly) {
      suffixWidgets.add(
        GestureDetector(
          onTap: _clearText,
          child: Icon(
            Icons.clear_rounded,
            color: Colors.grey[500],
            size: 20,
          ),
        ),
      );
    }

    // Password toggle
    if (widget.isPassword) {
      suffixWidgets.add(
        GestureDetector(
          onTap: _togglePasswordVisibility,
          child: Icon(
            _obscureText
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            color: Colors.grey[600],
            size: 22,
          ),
        ),
      );
    }
    // Custom suffix icon
    else if (widget.suffixIcon != null) {
      suffixWidgets.add(
        GestureDetector(
          onTap: widget.onSuffixTap,
          child: Icon(
            widget.suffixIcon,
            color: _getIconColor(hasError),
            size: 22,
          ),
        ),
      );
    }

    // Error indicator
    if (hasError && suffixWidgets.isEmpty) {
      suffixWidgets.add(
        Icon(
          Icons.error_outline,
          color: Theme.of(context).colorScheme.error,
          size: 22,
        ),
      );
    }

    if (suffixWidgets.isEmpty) {
      return null;
    }

    if (suffixWidgets.length == 1) {
      return Padding(
        padding: const EdgeInsets.only(right: 12),
        child: suffixWidgets.first,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: suffixWidgets
            .map((w) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: w,
                ))
            .toList(),
      ),
    );
  }

  /// Build error text widget
  Widget _buildErrorText(String error, ThemeData theme) {
    return Row(
      children: [
        Icon(
          Icons.error_outline,
          size: 14,
          color: theme.colorScheme.error,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            error,
            style: TextStyle(
              color: theme.colorScheme.error,
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }

  /// Build helper text widget
  Widget _buildHelperText(ThemeData theme) {
    return Row(
      children: [
        Icon(
          Icons.info_outline,
          size: 14,
          color: Colors.grey[600],
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            widget.helperText!,
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  /// Get fill color based on state
  Color _getFillColor(bool hasError) {
    if (!widget.enabled) {
      return Colors.grey.shade100;
    }
    if (hasError) {
      return Colors.red.shade50;
    }
    if (_isFocused) {
      return Colors.white;
    }
    return widget.fillColor ?? Colors.grey.shade50;
  }

  /// Get icon color based on state
  Color _getIconColor(bool hasError) {
    if (!widget.enabled) {
      return Colors.grey.shade400;
    }
    if (hasError) {
      return Theme.of(context).colorScheme.error;
    }
    if (_isFocused) {
      return Theme.of(context).colorScheme.primary;
    }
    return Colors.grey.shade600;
  }
}

// ============================================
// 🆕 SPECIALIZED TEXT FIELD VARIANTS
// ============================================

/// Email text field with built-in validation
class EmailTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? errorText;
  final Function(String)? onChanged;
  final bool isRequired;
  final bool enabled;

  const EmailTextField({
    super.key,
    required this.controller,
    this.label = 'Email',
    this.hint = 'Enter your email address',
    this.errorText,
    this.onChanged,
    this.isRequired = true,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return CustomTextField(
      controller: controller,
      label: label,
      hint: hint,
      prefixIcon: Icons.email_outlined,
      keyboardType: TextInputType.emailAddress,
      textCapitalization: TextCapitalization.none,
      isRequired: isRequired,
      enabled: enabled,
      errorText: errorText,
      onChanged: onChanged,
      validator: (value) {
        if (value == null || value.isEmpty) {
          return isRequired ? 'Email is required' : null;
        }
        final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
        if (!emailRegex.hasMatch(value)) {
          return 'Please enter a valid email';
        }
        return null;
      },
    );
  }
}

/// Phone text field with built-in formatting
class PhoneTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? errorText;
  final Function(String)? onChanged;
  final bool isRequired;
  final bool enabled;

  const PhoneTextField({
    super.key,
    required this.controller,
    this.label = 'Phone Number',
    this.hint = 'Enter your phone number',
    this.errorText,
    this.onChanged,
    this.isRequired = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return CustomTextField(
      controller: controller,
      label: label,
      hint: hint,
      prefixIcon: Icons.phone_outlined,
      keyboardType: TextInputType.phone,
      isRequired: isRequired,
      enabled: enabled,
      errorText: errorText,
      onChanged: onChanged,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[\d\s\-\+\(\)]')),
        LengthLimitingTextInputFormatter(15),
      ],
      validator: (value) {
        if (value == null || value.isEmpty) {
          return isRequired ? 'Phone number is required' : null;
        }
        final digitsOnly = value.replaceAll(RegExp(r'[^\d]'), '');
        if (digitsOnly.length < 10) {
          return 'Please enter a valid phone number';
        }
        return null;
      },
    );
  }
}

/// Password text field with strength indicator
class PasswordTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? errorText;
  final Function(String)? onChanged;
  final bool showStrengthIndicator;
  final bool isRequired;

  const PasswordTextField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.hint = 'Enter your password',
    this.errorText,
    this.onChanged,
    this.showStrengthIndicator = false,
    this.isRequired = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextField(
          controller: controller,
          label: label,
          hint: hint,
          prefixIcon: Icons.lock_outlined,
          isPassword: true,
          isRequired: isRequired,
          errorText: errorText,
          onChanged: onChanged,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return isRequired ? 'Password is required' : null;
            }
            if (value.length < 6) {
              return 'Password must be at least 6 characters';
            }
            return null;
          },
        ),
        if (showStrengthIndicator && controller.text.isNotEmpty)
          _PasswordStrengthIndicator(password: controller.text),
      ],
    );
  }
}

/// Password strength indicator widget
class _PasswordStrengthIndicator extends StatelessWidget {
  final String password;

  const _PasswordStrengthIndicator({required this.password});

  @override
  Widget build(BuildContext context) {
    final strength = _calculateStrength(password);
    final color = _getStrengthColor(strength);
    final label = _getStrengthLabel(strength);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: List.generate(4, (index) {
              return Expanded(
                child: Container(
                  height: 4,
                  margin: EdgeInsets.only(right: index < 3 ? 4 : 0),
                  decoration: BoxDecoration(
                    color: index < strength ? color : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  int _calculateStrength(String password) {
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
      case 1:
        return Colors.red;
      case 2:
        return Colors.orange;
      case 3:
        return Colors.yellow.shade700;
      case 4:
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _getStrengthLabel(int strength) {
    switch (strength) {
      case 1:
        return 'Weak';
      case 2:
        return 'Fair';
      case 3:
        return 'Good';
      case 4:
        return 'Strong';
      default:
        return '';
    }
  }
}

/// Address/multiline text field
class AddressTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? errorText;
  final Function(String)? onChanged;
  final bool isRequired;
  final bool enabled;

  const AddressTextField({
    super.key,
    required this.controller,
    this.label = 'Address',
    this.hint = 'Enter your complete address',
    this.errorText,
    this.onChanged,
    this.isRequired = true,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return CustomTextField(
      controller: controller,
      label: label,
      hint: hint,
      prefixIcon: Icons.location_on_outlined,
      keyboardType: TextInputType.streetAddress,
      textCapitalization: TextCapitalization.words,
      maxLines: 3,
      minLines: 2,
      isRequired: isRequired,
      enabled: enabled,
      errorText: errorText,
      onChanged: onChanged,
      validator: (value) {
        if (value == null || value.isEmpty) {
          return isRequired ? 'Address is required' : null;
        }
        if (value.length < 10) {
          return 'Please enter a complete address';
        }
        return null;
      },
    );
  }
}

/// Search text field
class SearchTextField extends StatelessWidget {
  final TextEditingController controller;
  final String? hint;
  final Function(String)? onChanged;
  final VoidCallback? onClear;
  final VoidCallback? onSearch;

  const SearchTextField({
    super.key,
    required this.controller,
    this.hint = 'Search...',
    this.onChanged,
    this.onClear,
    this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    return CustomTextField(
      controller: controller,
      label: '',
      showLabel: false,
      hint: hint,
      prefixIcon: Icons.search,
      showClearButton: true,
      isDense: true,
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      onSubmitted: (_) => onSearch?.call(),
      borderRadius: 24,
      fillColor: Colors.grey.shade100,
    );
  }
}