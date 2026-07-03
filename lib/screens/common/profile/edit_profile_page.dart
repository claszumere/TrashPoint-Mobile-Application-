// lib/screens/common/profile/edit_profile_page.dart

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:trash_point/providers/auth_provider.dart';

class EditProfilePage extends StatefulWidget {
  // 🆕 Fixed: Made optional with default value
  final String? openImagePicker;

  const EditProfilePage({
    super.key,
    this.openImagePicker,
  });

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  // ✅ FIX: Store both File and Bytes for cross-platform compatibility
  File? _selectedImage;
  Uint8List? _selectedImageBytes; // 🆕 For cross-platform image display
  // ignore: unused_field
  String? _selectedImageName; // 🆕 Store image name
  
  bool _hasChanges = false;
  bool _isLoading = false;
  bool _isUploadingImage = false;
  double _uploadProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _loadCurrentData();

    // 🆕 Auto-open image picker if requested
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleAutoOpenImagePicker();
    });
  }

  // 🆕 Handle auto-opening image picker based on parameter
  void _handleAutoOpenImagePicker() {
    if (widget.openImagePicker != null) {
      switch (widget.openImagePicker!.toLowerCase()) {
        case 'camera':
          _pickImage(ImageSource.camera);
          break;
        case 'gallery':
          _pickImage(ImageSource.gallery);
          break;
        default:
          break;
      }
    }
  }

  void _loadCurrentData() {
    try {
      final authProvider = context.read<AuthProvider>();
      final editableData = authProvider.getEditableProfileData();

      _nameController.text = editableData['name']?.toString() ?? '';
      _phoneController.text = editableData['phone']?.toString() ?? '';
      _addressController.text = editableData['address']?.toString() ?? '';

      // Listen for changes
      _nameController.addListener(_onFieldChanged);
      _phoneController.addListener(_onFieldChanged);
      _addressController.addListener(_onFieldChanged);
    } catch (e) {
      debugPrint('Error loading profile data: $e');
    }
  }

  void _onFieldChanged() {
    try {
      final authProvider = context.read<AuthProvider>();
      final editableData = authProvider.getEditableProfileData();

      final hasChanges =
          _nameController.text != (editableData['name']?.toString() ?? '') ||
              _phoneController.text !=
                  (editableData['phone']?.toString() ?? '') ||
              _addressController.text !=
                  (editableData['address']?.toString() ?? '') ||
              _selectedImage != null ||
              _selectedImageBytes != null; // ✅ Also check bytes

      if (hasChanges != _hasChanges) {
        setState(() {
          _hasChanges = hasChanges;
        });
      }
    } catch (e) {
      debugPrint('Error checking changes: $e');
    }
  }

  @override
  void dispose() {
    _nameController.removeListener(_onFieldChanged);
    _phoneController.removeListener(_onFieldChanged);
    _addressController.removeListener(_onFieldChanged);
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('Edit Profile'),
        centerTitle: true,
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => _handleBackPress(context),
        ),
        actions: [
          if (_hasChanges)
            TextButton(
              onPressed: _isLoading ? null : _saveChanges,
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'Save',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
        ],
      ),
      body: Consumer<AuthProvider>(
        builder: (context, authProvider, child) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Profile Image Section
                  _buildImageSection(context, authProvider),

                  const SizedBox(height: 30),

                  // Form Fields
                  _buildFormSection(context, authProvider),

                  const SizedBox(height: 30),

                  // Save Button
                  _buildSaveButton(context, authProvider),

                  const SizedBox(height: 20),

                  // Messages
                  if (authProvider.errorMessage != null)
                    _buildMessage(
                      authProvider.errorMessage!,
                      Colors.red,
                      Icons.error_outline,
                    ),

                  if (authProvider.successMessage != null)
                    _buildMessage(
                      authProvider.successMessage!,
                      Colors.green,
                      Icons.check_circle_outline,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // 🆕 Handle back press with unsaved changes warning
  Future<void> _handleBackPress(BuildContext context) async {
    if (_hasChanges) {
      final shouldPop = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_outlined, color: Colors.orange),
              SizedBox(width: 8),
              Text('Discard Changes?'),
            ],
          ),
          content: const Text(
            'You have unsaved changes. Are you sure you want to go back?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );

      if (shouldPop == true && context.mounted) {
        Navigator.pop(context);
      }
    } else {
      Navigator.pop(context);
    }
  }

  // ============================================
  // 🆕 ENHANCED IMAGE SECTION WITH BETTER UI
  // ============================================
  Widget _buildImageSection(BuildContext context, AuthProvider authProvider) {
    final theme = Theme.of(context);

    return Center(
      child: Column(
        children: [
          // Profile Image with loading overlay
          Stack(
            children: [
              // Main Avatar
              GestureDetector(
                onTap: _isUploadingImage
                    ? null
                    : () => _showImageOptions(context, authProvider),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: theme.colorScheme.primary.withOpacity(0.3),
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: _buildProfileAvatar(context, authProvider, theme),
                ),
              ),

              // 🆕 Upload Progress Overlay
              if (_isUploadingImage)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withOpacity(0.5),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 40,
                            height: 40,
                            child: CircularProgressIndicator(
                              value:
                                  _uploadProgress > 0 ? _uploadProgress : null,
                              color: Colors.white,
                              strokeWidth: 3,
                            ),
                          ),
                          if (_uploadProgress > 0) ...[
                            const SizedBox(height: 8),
                            Text(
                              '${(_uploadProgress * 100).toInt()}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

              // Camera Button
              Positioned(
                bottom: 0,
                right: 0,
                child: GestureDetector(
                  onTap: _isUploadingImage
                      ? null
                      : () => _showImageOptions(context, authProvider),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _isUploadingImage
                          ? Colors.grey
                          : theme.colorScheme.primary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.camera_alt,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),

              // 🆕 Selected image indicator (new photo badge)
              if (_hasSelectedImage && !_isUploadingImage)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // 🆕 Dynamic helper text
          Text(
            _getImageHelperText(authProvider),
            style: TextStyle(
              color: _hasSelectedImage ? Colors.green : Colors.grey[600],
              fontSize: 14,
              fontWeight:
                  _hasSelectedImage ? FontWeight.w500 : FontWeight.normal,
            ),
          ),

          // 🆕 Show selected image actions
          if (_hasSelectedImage && !_isUploadingImage) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: _clearSelectedImage,
                  icon: const Icon(Icons.close, size: 18),
                  label: const Text('Cancel'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red,
                  ),
                ),
                const SizedBox(width: 16),
                TextButton.icon(
                  onPressed: () => _showImageOptions(context, authProvider),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Change'),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ✅ FIX: Helper to check if we have a selected image
  bool get _hasSelectedImage => _selectedImage != null || _selectedImageBytes != null;

  // ✅ FIX: Clear selected image
  void _clearSelectedImage() {
    setState(() {
      _selectedImage = null;
      _selectedImageBytes = null;
      _selectedImageName = null;
      _onFieldChanged();
    });
  }

  // 🆕 Get appropriate helper text
  String _getImageHelperText(AuthProvider authProvider) {
    if (_isUploadingImage) {
      return 'Uploading photo...';
    }
    if (_hasSelectedImage) {
      return 'New photo selected • Save to apply';
    }
    if (authProvider.hasProfileImage) {
      return 'Tap to change photo';
    }
    return 'Tap to add a profile photo';
  }

  // ✅ FIX: Build profile avatar with cross-platform image support
  Widget _buildProfileAvatar(
    BuildContext context,
    AuthProvider authProvider,
    ThemeData theme,
  ) {
    // Priority: Selected image > Current profile image > Initials
    
    // ✅ FIX: Use bytes if available (cross-platform)
    if (_selectedImageBytes != null) {
      return CircleAvatar(
        radius: 60,
        backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
        backgroundImage: MemoryImage(_selectedImageBytes!),
      );
    }
    
    // ✅ FIX: Use File only on non-web platforms
    if (_selectedImage != null && !kIsWeb) {
      return CircleAvatar(
        radius: 60,
        backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
        backgroundImage: FileImage(_selectedImage!),
      );
    }

    if (authProvider.hasProfileImage && authProvider.profileImageUrl != null) {
      return CachedNetworkImage(
        imageUrl: authProvider.profileImageUrl!,
        imageBuilder: (context, imageProvider) => CircleAvatar(
          radius: 60,
          backgroundImage: imageProvider,
        ),
        placeholder: (context, url) => CircleAvatar(
          radius: 60,
          backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
          child: const CircularProgressIndicator(strokeWidth: 2),
        ),
        errorWidget: (context, url, error) => _buildInitialsAvatar(
          authProvider.userInitials,
          theme,
        ),
      );
    }

    return _buildInitialsAvatar(authProvider.userInitials, theme);
  }

  // 🆕 Build initials avatar
  Widget _buildInitialsAvatar(String initials, ThemeData theme) {
    return CircleAvatar(
      radius: 60,
      backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
      child: Text(
        initials,
        style: TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }

  /// Build form section using standard TextFormField
  Widget _buildFormSection(BuildContext context, AuthProvider authProvider) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.person_outline,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              const Text(
                'Personal Information',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Full Name
          _buildTextField(
            controller: _nameController,
            label: 'Full Name',
            hint: 'Enter your full name',
            icon: Icons.person_outline,
            isRequired: true,
            textCapitalization: TextCapitalization.words,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Name is required';
              }
              if (value.length < 2) {
                return 'Name must be at least 2 characters';
              }
              return null;
            },
          ),

          const SizedBox(height: 16),

          // Email (Read-only)
          _buildTextField(
            controller:
                TextEditingController(text: authProvider.getUserEmail() ?? ''),
            label: 'Email',
            hint: 'Your email address',
            icon: Icons.email_outlined,
            readOnly: true,
            enabled: false,
            helperText: 'Email cannot be changed',
          ),

          const SizedBox(height: 16),

          // Phone
          _buildTextField(
            controller: _phoneController,
            label: 'Phone Number',
            hint: 'Enter your phone number',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            validator: (value) {
              if (value != null && value.isNotEmpty) {
                final digitsOnly = value.replaceAll(RegExp(r'[^\d]'), '');
                if (digitsOnly.length < 10) {
                  return 'Please enter a valid phone number';
                }
              }
              return null;
            },
          ),

          const SizedBox(height: 16),

          // Address
          _buildTextField(
            controller: _addressController,
            label: authProvider.isResident ? 'Address' : 'Assigned Area',
            hint: authProvider.isResident
                ? 'Enter your complete address'
                : 'Your assigned collection area',
            icon: Icons.location_on_outlined,
            maxLines: 2,
            isRequired: authProvider.isResident,
            validator: authProvider.isResident
                ? (value) {
                    if (value == null || value.isEmpty) {
                      return 'Address is required';
                    }
                    if (value.length < 5) {
                      return 'Please enter a complete address';
                    }
                    return null;
                  }
                : null,
          ),

          const SizedBox(height: 16),

          // Role-specific read-only fields
          if (authProvider.isResident &&
              authProvider.currentUser?.qrCode != null) ...[
            _buildTextField(
              controller: TextEditingController(
                  text: authProvider.getQRCode() ?? 'Not generated'),
              label: 'QR Code',
              icon: Icons.qr_code,
              readOnly: true,
              enabled: false,
              helperText: 'QR code is auto-generated',
            ),
            const SizedBox(height: 16),
          ],

          if (authProvider.isCollector) ...[
            _buildTextField(
              controller: TextEditingController(
                  text: authProvider.getVehicleNumber() ?? 'Not assigned'),
              label: 'Vehicle Number',
              icon: Icons.local_shipping_outlined,
              readOnly: true,
              enabled: false,
              helperText: 'Contact admin to change vehicle number',
            ),
          ],
        ],
      ),
    );
  }

  /// Standard text field builder
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
    IconData? icon,
    bool readOnly = false,
    bool enabled = true,
    bool isRequired = false,
    String? helperText,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization textCapitalization = TextCapitalization.none,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      readOnly: readOnly,
      enabled: enabled,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: isRequired ? '$label *' : label,
        hintText: hint,
        helperText: helperText,
        prefixIcon: icon != null ? Icon(icon) : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.primary,
            width: 2,
          ),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        filled: !enabled,
        fillColor: enabled ? null : Colors.grey.shade100,
      ),
      validator: validator,
    );
  }

  /// Build save button
  Widget _buildSaveButton(BuildContext context, AuthProvider authProvider) {
    final isDisabled = !_hasChanges ||
        _isLoading ||
        _isUploadingImage ||
        authProvider.isLoading;

    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton.icon(
        onPressed: isDisabled ? null : _saveChanges,
        icon: (authProvider.isLoading || _isLoading)
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : const Icon(Icons.save_outlined),
        label: Text(
          _getSaveButtonText(authProvider),
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.grey.shade300,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  // 🆕 Dynamic save button text
  String _getSaveButtonText(AuthProvider authProvider) {
    if (_isUploadingImage) return 'Uploading Image...';
    if (authProvider.isLoading || _isLoading) return 'Saving...';
    if (!_hasChanges) return 'No Changes';
    return 'Save Changes';
  }

  /// Build message widget
  Widget _buildMessage(String message, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontWeight: FontWeight.w500),
            ),
          ),
          GestureDetector(
            onTap: () {
              context.read<AuthProvider>().clearAllMessages();
            },
            child: Icon(Icons.close, color: color, size: 18),
          ),
        ],
      ),
    );
  }

  // ============================================
  // 🆕 ENHANCED IMAGE OPTIONS BOTTOM SHEET
  // ============================================
  void _showImageOptions(BuildContext context, AuthProvider authProvider) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),

              // Title
              const Text(
                'Change Profile Photo',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Choose an option below',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 24),

              // Options Grid
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildImageOptionItem(
                    context,
                    icon: Icons.camera_alt,
                    label: 'Camera',
                    color: Colors.blue,
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.camera);
                    },
                  ),
                  _buildImageOptionItem(
                    context,
                    icon: Icons.photo_library,
                    label: 'Gallery',
                    color: Colors.purple,
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.gallery);
                    },
                  ),
                  if (authProvider.hasProfileImage || _hasSelectedImage)
                    _buildImageOptionItem(
                      context,
                      icon: Icons.delete_outline,
                      label: 'Remove',
                      color: Colors.red,
                      onTap: () {
                        Navigator.pop(context);
                        _confirmRemoveImage(authProvider);
                      },
                    ),
                ],
              ),

              const SizedBox(height: 24),

              // Cancel button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 🆕 Build image option item for bottom sheet
  Widget _buildImageOptionItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
              border: Border.all(
                color: color.withOpacity(0.3),
                width: 2,
              ),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.grey[700],
            ),
          ),
        ],
      ),
    );
  }

  // 🆕 Confirm remove image dialog
  void _confirmRemoveImage(AuthProvider authProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Row(
          children: [
            Icon(Icons.delete_outline, color: Colors.red),
            SizedBox(width: 8),
            Text('Remove Photo'),
          ],
        ),
        content: const Text(
          'Are you sure you want to remove your profile photo? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: Colors.grey[600])),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(context);
              _removeImage(authProvider);
            },
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  // ============================================
  // ✅ FIX: ENHANCED IMAGE PICKER WITH CROSS-PLATFORM SUPPORT
  // ============================================
  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        // ✅ FIX: Read bytes for cross-platform compatibility
        final bytes = await image.readAsBytes();
        
        // For non-web platforms, also create File
        File? file;
        if (!kIsWeb) {
          file = File(image.path);
        }

        // 🆕 Show preview dialog
        final shouldUse = await _showImagePreview(bytes, image.name);

        if (shouldUse == true) {
          setState(() {
            _selectedImageBytes = bytes;
            _selectedImage = file;
            _selectedImageName = image.name;
            _hasChanges = true;
          });
        }
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(child: Text('Failed to pick image: $e')),
              ],
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ✅ FIX: Show image preview dialog using bytes (cross-platform)
  Future<bool?> _showImagePreview(Uint8List imageBytes, String imageName) async {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text('Preview Photo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              // ✅ FIX: Use Image.memory instead of Image.file
              child: Image.memory(
                imageBytes,
                width: 200,
                height: 200,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  debugPrint('Error loading image preview: $error');
                  return Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.broken_image, size: 48, color: Colors.grey),
                        SizedBox(height: 8),
                        Text('Preview unavailable', style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Use this photo as your profile picture?',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600]),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Choose Another'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Use This Photo'),
          ),
        ],
      ),
    );
  }

  // ============================================
  // 🆕 ENHANCED REMOVE IMAGE
  // ============================================
  /// Remove profile image
Future<void> _removeImage(AuthProvider authProvider) async {
  // Clear local selection first
  _clearSelectedImage();

  // If there's a remote image, remove it
  if (authProvider.hasProfileImage) {
    setState(() {
      _isUploadingImage = true;
    });

    try {
      final success = await authProvider.removeProfileImage();

      if (mounted) {
        setState(() {
          _isUploadingImage = false;
          // ✅ Clear local state
          _selectedImage = null;
          _selectedImageBytes = null;
          _selectedImageName = null;
        });

        if (success) {
        // ✅ Clear image cache for the old URL
         if (authProvider.profileImageUrl != null) {
            try {
              await CachedNetworkImage.evictFromCache(authProvider.profileImageUrl!);
                   debugPrint('✅ Cleared cached image');
                      } catch (e) {
                 debugPrint('⚠️ Could not clear cache: $e');
                        }
                           }
                                // Force rebuild
                                      setState(() {});
           // ... show snackbar   
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.white),
                  SizedBox(width: 8),
                  Text('Profile photo removed'),
                ],
              ),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      authProvider.errorMessage ?? 'Failed to remove photo',
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error removing image: $e');
      if (mounted) {
        setState(() {
          _isUploadingImage = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  } else {
    // No remote image, just clear local selection
    setState(() {
      _selectedImage = null;
      _selectedImageBytes = null;
      _selectedImageName = null;
    });
  }

  _onFieldChanged();
}

  // ============================================
  // ✅ FIX: ENHANCED SAVE CHANGES WITH BYTES SUPPORT
  // ============================================
  Future<void> _saveChanges() async {
    // Validate form
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = context.read<AuthProvider>();

      // Validate profile data
      final validation = authProvider.validateProfileData(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        address: _addressController.text.trim(),
      );

      if (validation['isValid'] != true) {
        final errors =
            validation['errors'] as List<dynamic>? ?? ['Invalid data'];
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(child: Text(errors.first.toString())),
                ],
              ),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        setState(() {
          _isLoading = false;
        });
        return;
      }

      // ✅ FIX: Upload image with bytes support
      if (_hasSelectedImage) {
        setState(() {
          _isUploadingImage = true;
          _uploadProgress = 0.0;
        });

        // Simulate progress
        _simulateUploadProgress();

        bool imageSuccess = false;
        
        // ✅ FIX: Use bytes if available, otherwise use File
        if (_selectedImageBytes != null) {
          // Use bytes-based upload if your auth provider supports it
          // For now, if we have a file, use that
          if (_selectedImage != null && !kIsWeb) {
            imageSuccess = await authProvider.updateProfileImage(_selectedImage!);
          } else {
            // TODO: Implement updateProfileImageFromBytes in AuthProvider
            // For now, show a warning on web
            debugPrint('⚠️ Web upload requires bytes-based implementation');
            imageSuccess = false;
          }
        } else if (_selectedImage != null) {
          imageSuccess = await authProvider.updateProfileImage(_selectedImage!);
        }

        setState(() {
          _isUploadingImage = false;
          _uploadProgress = 0.0;
        });

        if (!imageSuccess && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.warning_amber, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      authProvider.errorMessage ?? 'Failed to upload image',
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.orange,
              behavior: SnackBarBehavior.floating,
            ),
          );
          // Continue with other updates even if image fails
        }
      }

      // Update profile data
      final success = await authProvider.updateProfile(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim().isNotEmpty
            ? _phoneController.text.trim()
            : null,
        address: _addressController.text.trim().isNotEmpty
            ? _addressController.text.trim()
            : null,
      );

      if (mounted) {
        if (success) {
          _clearSelectedImage();
          setState(() {
            _hasChanges = false;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.white),
                  SizedBox(width: 8),
                  Text('Profile updated successfully!'),
                ],
              ),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );

          // Navigate back after success
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) {
              Navigator.pop(context);
            }
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      authProvider.errorMessage ?? 'Failed to update profile',
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error saving changes: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(child: Text('Error: $e')),
              ],
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isUploadingImage = false;
          _uploadProgress = 0.0;
        });
      }
    }
  }

  // 🆕 Simulate upload progress
  void _simulateUploadProgress() {
    Future.doWhile(() async {
      await Future.delayed(const Duration(milliseconds: 100));
      if (!mounted || !_isUploadingImage) return false;

      setState(() {
        _uploadProgress += 0.1;
        if (_uploadProgress > 0.9) _uploadProgress = 0.9;
      });

      return _uploadProgress < 0.9;
    });
  }
}