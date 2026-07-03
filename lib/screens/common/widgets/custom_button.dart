// lib/screens/common/widgets/custom_button.dart

import 'package:flutter/material.dart';

/// Button style variants
enum ButtonVariant {
  primary,
  secondary,
  outlined,
  text,
  danger,
  success,
}

/// Button size variants
enum ButtonSize {
  small,
  medium,
  large,
}

/// A modern reusable button with support for multiple styles and sizes.
/// Helps keep UI consistent across different screens.
class CustomButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final ButtonVariant variant;
  final ButtonSize size;
  final bool isLoading;
  final bool isDisabled;
  final IconData? icon;
  final IconData? trailingIcon; // 🆕 Icon on the right
  final bool fullWidth; // 🆕 Expand to full width
  final double? width; // 🆕 Custom width
  final double? height; // 🆕 Custom height
  final double borderRadius; // 🆕 Custom border radius
  final Color? backgroundColor; // 🆕 Custom background color
  final Color? textColor; // 🆕 Custom text color
  final Color? borderColor; // 🆕 Custom border color
  final EdgeInsetsGeometry? padding; // 🆕 Custom padding
  final TextStyle? textStyle; // 🆕 Custom text style
  final double? elevation; // 🆕 Custom elevation
  final Widget? child; // 🆕 Custom child widget

  const CustomButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = ButtonVariant.primary,
    this.size = ButtonSize.medium,
    this.isLoading = false,
    this.isDisabled = false,
    this.icon,
    this.trailingIcon,
    this.fullWidth = true,
    this.width,
    this.height,
    this.borderRadius = 30.0,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.padding,
    this.textStyle,
    this.elevation,
    this.child,
  });

  // 🆕 Convenience constructors
  const CustomButton.primary({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.icon,
    this.trailingIcon,
    this.fullWidth = true,
    this.width,
    this.height,
    this.borderRadius = 30.0,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.padding,
    this.textStyle,
    this.elevation,
    this.child,
  })  : variant = ButtonVariant.primary,
        size = ButtonSize.medium;

  const CustomButton.secondary({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.icon,
    this.trailingIcon,
    this.fullWidth = true,
    this.width,
    this.height,
    this.borderRadius = 30.0,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.padding,
    this.textStyle,
    this.elevation,
    this.child,
  })  : variant = ButtonVariant.secondary,
        size = ButtonSize.medium;

  const CustomButton.outlined({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.icon,
    this.trailingIcon,
    this.fullWidth = true,
    this.width,
    this.height,
    this.borderRadius = 30.0,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.padding,
    this.textStyle,
    this.elevation,
    this.child,
  })  : variant = ButtonVariant.outlined,
        size = ButtonSize.medium;

  const CustomButton.text({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.icon,
    this.trailingIcon,
    this.fullWidth = false,
    this.width,
    this.height,
    this.borderRadius = 30.0,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.padding,
    this.textStyle,
    this.elevation,
    this.child,
  })  : variant = ButtonVariant.text,
        size = ButtonSize.medium;

  const CustomButton.danger({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.icon,
    this.trailingIcon,
    this.fullWidth = true,
    this.width,
    this.height,
    this.borderRadius = 30.0,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.padding,
    this.textStyle,
    this.elevation,
    this.child,
  })  : variant = ButtonVariant.danger,
        size = ButtonSize.medium;

  const CustomButton.success({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.isDisabled = false,
    this.icon,
    this.trailingIcon,
    this.fullWidth = true,
    this.width,
    this.height,
    this.borderRadius = 30.0,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.padding,
    this.textStyle,
    this.elevation,
    this.child,
  })  : variant = ButtonVariant.success,
        size = ButtonSize.medium;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Get size-based values
    final sizeConfig = _getSizeConfig();

    // Get variant-based colors
    final variantColors = _getVariantColors(colorScheme);

    // Determine if button is interactive
    final isInteractive = !isLoading && !isDisabled && onPressed != null;

    // Build button content
    final Widget buttonContent = _buildContent(
      variantColors['text']!,
      sizeConfig['fontSize']!,
      sizeConfig['iconSize']!,
    );

    // Build loading indicator
    final Widget loadingIndicator = _buildLoadingIndicator(
      variantColors['text']!,
      sizeConfig['loaderSize']!,
    );

    // Calculate dimensions
    final buttonWidth = width ?? (fullWidth ? double.infinity : null);
    final buttonHeight = height ?? sizeConfig['height'];
    final buttonPadding = padding ?? sizeConfig['padding'] as EdgeInsetsGeometry;

    // Build the button based on variant
    Widget button;

    switch (variant) {
      case ButtonVariant.primary:
      case ButtonVariant.danger:
      case ButtonVariant.success:
        button = ElevatedButton(
          onPressed: isInteractive ? onPressed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: backgroundColor ?? variantColors['background'],
            foregroundColor: textColor ?? variantColors['text'],
            disabledBackgroundColor: variantColors['disabled'],
            disabledForegroundColor: Colors.white70,
            padding: buttonPadding,
            elevation: elevation ?? 2,
            shadowColor: variantColors['background']?.withOpacity(0.3),
            minimumSize: Size(buttonWidth ?? 0, buttonHeight!),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(borderRadius),
            ),
          ),
          child: isLoading ? loadingIndicator : (child ?? buttonContent),
        );
        break;

      case ButtonVariant.secondary:
        button = ElevatedButton(
          onPressed: isInteractive ? onPressed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: backgroundColor ?? variantColors['background'],
            foregroundColor: textColor ?? variantColors['text'],
            disabledBackgroundColor: Colors.grey.shade200,
            disabledForegroundColor: Colors.grey,
            padding: buttonPadding,
            elevation: elevation ?? 0,
            minimumSize: Size(buttonWidth ?? 0, buttonHeight!),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(borderRadius),
            ),
          ),
          child: isLoading ? loadingIndicator : (child ?? buttonContent),
        );
        break;

      case ButtonVariant.outlined:
        button = OutlinedButton(
          onPressed: isInteractive ? onPressed : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: textColor ?? variantColors['text'],
            side: BorderSide(
              color: isInteractive
                  ? (borderColor ?? variantColors['border']!)
                  : Colors.grey.shade300,
              width: 1.5,
            ),
            padding: buttonPadding,
            minimumSize: Size(buttonWidth ?? 0, buttonHeight!),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(borderRadius),
            ),
          ),
          child: isLoading
              ? _buildLoadingIndicator(
                  variantColors['text']!,
                  sizeConfig['loaderSize']!,
                )
              : (child ?? buttonContent),
        );
        break;

      case ButtonVariant.text:
        button = TextButton(
          onPressed: isInteractive ? onPressed : null,
          style: TextButton.styleFrom(
            foregroundColor: textColor ?? variantColors['text'],
            padding: buttonPadding,
            minimumSize: Size(buttonWidth ?? 0, buttonHeight!),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(borderRadius),
            ),
          ),
          child: isLoading
              ? _buildLoadingIndicator(
                  variantColors['text']!,
                  sizeConfig['loaderSize']!,
                )
              : (child ?? buttonContent),
        );
        break;
    }

    // Apply width constraint if specified
    if (buttonWidth != null && buttonWidth != double.infinity) {
      return SizedBox(width: buttonWidth, child: button);
    }

    return button;
  }

  /// Build button content with label and icons
  Widget _buildContent(Color textColor, double fontSize, double iconSize) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, color: textColor, size: iconSize),
          const SizedBox(width: 10),
        ],
        Flexible(
          child: Text(
            label,
            style: textStyle ??
                TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w600,
                  fontSize: fontSize,
                ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (trailingIcon != null) ...[
          const SizedBox(width: 10),
          Icon(trailingIcon, color: textColor, size: iconSize),
        ],
      ],
    );
  }

  /// Build loading indicator
  Widget _buildLoadingIndicator(Color color, double size) {
    return SizedBox(
      height: size,
      width: size,
      child: CircularProgressIndicator(
        color: color,
        strokeWidth: 2.5,
      ),
    );
  }

  /// Get size configuration
  Map<String, dynamic> _getSizeConfig() {
    switch (size) {
      case ButtonSize.small:
        return {
          'height': 36.0,
          'fontSize': 14.0,
          'iconSize': 18.0,
          'loaderSize': 16.0,
          'padding': const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        };
      case ButtonSize.medium:
        return {
          'height': 48.0,
          'fontSize': 16.0,
          'iconSize': 20.0,
          'loaderSize': 20.0,
          'padding': const EdgeInsets.symmetric(vertical: 14, horizontal: 26),
        };
      case ButtonSize.large:
        return {
          'height': 56.0,
          'fontSize': 18.0,
          'iconSize': 24.0,
          'loaderSize': 24.0,
          'padding': const EdgeInsets.symmetric(vertical: 16, horizontal: 32),
        };
    }
  }

  /// Get variant-based colors
  Map<String, Color?> _getVariantColors(ColorScheme colorScheme) {
    switch (variant) {
      case ButtonVariant.primary:
        return {
          'background': colorScheme.primary,
          'text': Colors.white,
          'border': colorScheme.primary,
          'disabled': colorScheme.primary.withOpacity(0.5),
        };
      case ButtonVariant.secondary:
        return {
          'background': colorScheme.primary.withOpacity(0.1),
          'text': colorScheme.primary,
          'border': colorScheme.primary,
          'disabled': Colors.grey.shade200,
        };
      case ButtonVariant.outlined:
        return {
          'background': Colors.transparent,
          'text': colorScheme.primary,
          'border': colorScheme.primary,
          'disabled': Colors.grey.shade300,
        };
      case ButtonVariant.text:
        return {
          'background': Colors.transparent,
          'text': colorScheme.primary,
          'border': Colors.transparent,
          'disabled': Colors.grey,
        };
      case ButtonVariant.danger:
        return {
          'background': Colors.red.shade600,
          'text': Colors.white,
          'border': Colors.red.shade600,
          'disabled': Colors.red.shade300,
        };
      case ButtonVariant.success:
        return {
          'background': Colors.green.shade600,
          'text': Colors.white,
          'border': Colors.green.shade600,
          'disabled': Colors.green.shade300,
        };
    }
  }
}

// ============================================
// 🆕 SPECIALIZED BUTTON VARIANTS
// ============================================

/// Icon button with circular shape
class CustomIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color? iconColor;
  final double size;
  final double iconSize;
  final bool isLoading;
  final String? tooltip;
  final double? elevation;
  final bool hasBorder;
  final Color? borderColor;

  const CustomIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.backgroundColor,
    this.iconColor,
    this.size = 48,
    this.iconSize = 24,
    this.isLoading = false,
    this.tooltip,
    this.elevation,
    this.hasBorder = false,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget button = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? theme.colorScheme.primary.withOpacity(0.1),
        shape: BoxShape.circle,
        border: hasBorder
            ? Border.all(
                color: borderColor ?? theme.colorScheme.primary,
                width: 1.5,
              )
            : null,
        boxShadow: elevation != null
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: elevation!,
                  offset: Offset(0, elevation! / 2),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLoading ? null : onPressed,
          borderRadius: BorderRadius.circular(size / 2),
          child: Center(
            child: isLoading
                ? SizedBox(
                    width: iconSize,
                    height: iconSize,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: iconColor ?? theme.colorScheme.primary,
                    ),
                  )
                : Icon(
                    icon,
                    color: iconColor ?? theme.colorScheme.primary,
                    size: iconSize,
                  ),
          ),
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(
        message: tooltip!,
        child: button,
      );
    }

    return button;
  }
}

/// Social login button
class SocialButton extends StatelessWidget {
  final String label;
  final String? iconAsset; // For custom icons/images
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? iconColor;

  const SocialButton({
    super.key,
    required this.label,
    this.iconAsset,
    this.icon,
    this.onPressed,
    this.isLoading = false,
    this.backgroundColor,
    this.textColor,
    this.iconColor,
  });

  // Pre-configured social buttons
  const SocialButton.google({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
  })  : iconAsset = null,
        icon = Icons.g_mobiledata, // Replace with actual Google icon
        backgroundColor = Colors.white,
        textColor = Colors.black87,
        iconColor = Colors.red;

  const SocialButton.facebook({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
  })  : iconAsset = null,
        icon = Icons.facebook,
        backgroundColor = const Color(0xFF1877F2),
        textColor = Colors.white,
        iconColor = Colors.white;

  const SocialButton.apple({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
  })  : iconAsset = null,
        icon = Icons.apple,
        backgroundColor = Colors.black,
        textColor = Colors.white,
        iconColor = Colors.white;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: backgroundColor ?? Colors.white,
        foregroundColor: textColor ?? Colors.black87,
        elevation: 1,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.grey.shade300),
        ),
      ),
      child: isLoading
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (iconAsset != null)
                  Image.asset(iconAsset!, height: 24, width: 24)
                else if (icon != null)
                  Icon(icon, color: iconColor, size: 24),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    color: textColor ?? Colors.black87,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
    );
  }
}

/// Floating action button variant
class CustomFAB extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? label;
  final bool isExtended;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool isLoading;

  const CustomFAB({
    super.key,
    required this.icon,
    this.onPressed,
    this.label,
    this.isExtended = false,
    this.backgroundColor,
    this.foregroundColor,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (isExtended && label != null) {
      return FloatingActionButton.extended(
        onPressed: isLoading ? null : onPressed,
        backgroundColor: backgroundColor ?? theme.colorScheme.primary,
        foregroundColor: foregroundColor ?? Colors.white,
        icon: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Icon(icon),
        label: Text(
          label!,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      );
    }

    return FloatingActionButton(
      onPressed: isLoading ? null : onPressed,
      backgroundColor: backgroundColor ?? theme.colorScheme.primary,
      foregroundColor: foregroundColor ?? Colors.white,
      child: isLoading
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2.5,
              ),
            )
          : Icon(icon),
    );
  }
}

/// Link/Text button that looks like a hyperlink
class LinkButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final double fontSize;
  final bool underline;
  final FontWeight fontWeight;

  const LinkButton({
    super.key,
    required this.label,
    this.onPressed,
    this.color,
    this.fontSize = 14,
    this.underline = true,
    this.fontWeight = FontWeight.w500,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final linkColor = color ?? theme.colorScheme.primary;

    return GestureDetector(
      onTap: onPressed,
      child: Text(
        label,
        style: TextStyle(
          color: linkColor,
          fontSize: fontSize,
          fontWeight: fontWeight,
          decoration: underline ? TextDecoration.underline : TextDecoration.none,
          decorationColor: linkColor,
        ),
      ),
    );
  }
}

/// Confirmation/Action sheet button
class ActionSheetButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  final bool isDanger;

  const ActionSheetButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.color,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    final buttonColor = isDanger ? Colors.red : color;

    return ListTile(
      leading: icon != null
          ? Icon(icon, color: buttonColor ?? Colors.black87)
          : null,
      title: Text(
        label,
        style: TextStyle(
          color: buttonColor ?? Colors.black87,
          fontWeight: FontWeight.w500,
        ),
      ),
      onTap: onPressed,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }
}

/// Toggle button for settings
class SettingsToggleButton extends StatelessWidget {
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final IconData? icon;

  const SettingsToggleButton({
    super.key,
    required this.label,
    this.subtitle,
    required this.value,
    this.onChanged,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: icon != null
          ? Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                color: Theme.of(context).colorScheme.primary,
                size: 20,
              ),
            )
          : null,
      title: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            )
          : null,
      trailing: Switch.adaptive(
        value: value,
        onChanged: onChanged,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }
}