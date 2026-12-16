import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'admin_shell_screen.dart';
import '../../providers/academic_provider.dart';
import '../../models/teacher_model.dart';
import '../../models/class_model.dart';
import '../../widgets/custom_text_field.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../core/responsive_utils.dart';
import '../../services/firestore_service.dart';
import '../../utils/cloudinary_utils.dart';
import '../public/widgets/faculty_management_dialog.dart';

class TeachersScreen extends StatefulWidget {
  const TeachersScreen({super.key});

  @override
  State<TeachersScreen> createState() => _TeachersScreenState();
}

class _TeachersScreenState extends State<TeachersScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  TeacherModel? _selectedTeacher; // for side-panel preview
  final FirestoreService _firestoreService = FirestoreService();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showAddTeacherDialog([TeacherModel? teacher]) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: teacher?.name ?? '');
    final phoneCtrl = TextEditingController(text: teacher?.phone ?? '');
    final emailCtrl = TextEditingController(text: teacher?.email ?? '');
    final usernameCtrl = TextEditingController(
      text: teacher?.username ?? (teacher?.email.isNotEmpty == true ? teacher!.email.split('@').first : ''),
    );
    final passCtrl = TextEditingController(text: teacher?.password ?? '');
    final isEditing = teacher != null;
    bool obscurePass = true;

    // Photo state
    String? _photoUrl = teacher?.photoUrl;
    String? currentPhotoUrl = teacher?.photoUrl;
    Uint8List? pickedPhotoBytes;
    String? pickedPhotoName;
    bool photoRemoved = false;
    bool isUploadingPhoto = false;
    bool isSaving = false;

    StateSetter? dialogSetState;
    nameCtrl.addListener(() {
      dialogSetState?.call(() {});
    });

    Future<void> pickAndUploadPhoto(ImageSource source) async {
      try {
        final ImagePicker picker = ImagePicker();
        final XFile? pickedFile = await picker.pickImage(
          source: source,
          maxWidth: 1200,
          maxHeight: 1200,
          imageQuality: 82,
        );

        if (pickedFile == null) return;

        // 1. Read image bytes (ensures full compatibility across Flutter Web & Mobile)
        final Uint8List imageBytes = await pickedFile.readAsBytes();

        // Set _isUploading = true to display the loading indicator
        dialogSetState?.call(() {
          isUploadingPhoto = true;
          pickedPhotoBytes = imageBytes;
          pickedPhotoName = pickedFile.name;
        });

        // 2. Send direct multipart POST request to Cloudinary with teacher_preset
        final uri = Uri.parse('https://api.cloudinary.com/v1_1/t5mu4uog/image/upload');
        final request = http.MultipartRequest('POST', uri);
        request.fields['upload_preset'] = 'teacher_preset';
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            imageBytes,
            filename: pickedFile.name.isNotEmpty ? pickedFile.name : 'teacher_photo.jpg',
          ),
        );

        // 30s timeout
        final streamedResponse = await request.send().timeout(const Duration(seconds: 30));
        final response = await http.Response.fromStream(streamedResponse).timeout(const Duration(seconds: 30));

        // 3. Response & State Handling:
        if (response.statusCode == 200 || response.statusCode == 201) {
          final dynamic data = jsonDecode(response.body);
          final String? secureUrl = data['secure_url'] as String? ?? data['url'] as String?;

          if (secureUrl == null || secureUrl.isEmpty) {
            throw Exception('Cloudinary response missing secure_url');
          }

          // Update state: _photoUrl = secure_url
          dialogSetState?.call(() {
            _photoUrl = secureUrl;
            currentPhotoUrl = secureUrl;
            photoRemoved = false;
            isUploadingPhoto = false;
          });

          // Update Firestore teacher document with photoUrl: secure_url
          if (teacher != null) {
            try {
              await FirebaseFirestore.instance
                  .collection('teachers')
                  .doc(teacher.teacherId)
                  .update({
                'photoUrl': secureUrl,
                'updatedAt': FieldValue.serverTimestamp(),
              });
              await _firestoreService.updateTeacherPhoto(teacher.teacherId, secureUrl, teacher.authUid);
              if (mounted) {
                final academic = Provider.of<AcademicProvider>(context, listen: false);
                await academic.updateTeacher(teacher.copyWith(photoUrl: secureUrl));
              }
            } catch (e) {
              if (kDebugMode) {
                debugPrint('Notice updating Firestore immediately on upload: $e');
              }
            }
          }

          // Trigger a success SnackBar
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Photo uploaded successfully!'),
                backgroundColor: AppTheme.success,
              ),
            );
          }
        } else {
          String errorMessage = 'Cloudinary upload failed with status ${response.statusCode}';
          try {
            final dynamic errData = jsonDecode(response.body);
            if (errData is Map && errData['error'] != null && errData['error']['message'] != null) {
              errorMessage = errData['error']['message'];
            }
          } catch (_) {}
          throw Exception(errorMessage);
        }
      } catch (e) {
        dialogSetState?.call(() {
          isUploadingPhoto = false;
        });
        if (mounted) {
          final errorMsg = e is TimeoutException
              ? 'Upload timed out after 30 seconds. Please check your internet connection.'
              : 'Failed to upload photo: ${e.toString().replaceAll('Exception: ', '')}';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMsg),
              backgroundColor: AppTheme.danger,
            ),
          );
        }
      }
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(builder: (dialogCtx, setDState) {
          dialogSetState = setDState;
          final bool hasActivePhoto = pickedPhotoBytes != null ||
              (!photoRemoved && currentPhotoUrl != null && currentPhotoUrl!.trim().isNotEmpty);

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppTheme.primaryTint, borderRadius: BorderRadius.circular(10)),
                  child: Icon(
                    isEditing ? Icons.manage_accounts_rounded : Icons.person_add_alt_1_rounded,
                    color: AppTheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isEditing ? 'Edit Teacher Profile' : 'Add New Teacher',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                  ),
                ),
                if (!isSaving)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20, color: AppTheme.textMuted),
                    onPressed: () => Navigator.pop(dialogCtx),
                    tooltip: 'Close',
                  ),
              ],
            ),
            content: SizedBox(
              width: ResponsiveUtils.dialogWidth(context, maxWidth: 520),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // --- Profile Photo Avatar UI ---
                      Center(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Material(
                                  color: Colors.transparent,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    onTap: (isSaving || isUploadingPhoto)
                                        ? null
                                        : () => _showPhotoOptionsModal(
                                              parentContext: dialogCtx,
                                              hasPhoto: hasActivePhoto,
                                              onSourceSelected: (source) => pickAndUploadPhoto(source),
                                              onRemoved: () async {
                                                setDState(() {
                                                  pickedPhotoBytes = null;
                                                  pickedPhotoName = null;
                                                  photoRemoved = true;
                                                  _photoUrl = null;
                                                  currentPhotoUrl = '';
                                                });
                                                if (teacher != null) {
                                                  try {
                                                    await FirebaseFirestore.instance
                                                        .collection('teachers')
                                                        .doc(teacher.teacherId)
                                                        .update({
                                                      'photoUrl': null,
                                                      'updatedAt': FieldValue.serverTimestamp(),
                                                    });
                                                  } catch (_) {}
                                                  await _firestoreService.updateTeacherPhoto(teacher.teacherId, '', teacher.authUid);
                                                  if (context.mounted) {
                                                    final academic = Provider.of<AcademicProvider>(context, listen: false);
                                                    await academic.updateTeacher(teacher.copyWith(photoUrl: '', clearPhoto: true));
                                                  }
                                                }
                                              },
                                            ),
                                    customBorder: const CircleBorder(),
                                    child: Container(
                                      width: 96,
                                      height: 96,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: AppTheme.primaryTint,
                                        border: Border.all(
                                          color: AppTheme.primary.withValues(alpha: 0.35),
                                          width: 2.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppTheme.primary.withValues(alpha: 0.12),
                                            blurRadius: 10,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: ClipOval(
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            // Image content
                                            if (pickedPhotoBytes != null)
                                              Image.memory(
                                                pickedPhotoBytes!,
                                                fit: BoxFit.cover,
                                              )
                                            else if (!photoRemoved &&
                                                currentPhotoUrl != null &&
                                                currentPhotoUrl!.trim().isNotEmpty &&
                                                currentPhotoUrl!.startsWith('http'))
                                              Image.network(
                                                optimizeCloudinaryUrl(currentPhotoUrl!.trim(), width: 300),
                                                fit: BoxFit.cover,
                                                loadingBuilder: (c, child, progress) {
                                                  if (progress == null) return child;
                                                  return Container(
                                                    color: AppTheme.primaryTintMedium,
                                                    child: const Center(
                                                      child: SizedBox(
                                                        width: 24,
                                                        height: 24,
                                                        child: CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary),
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                },
                                                errorBuilder: (c, err, stack) =>
                                                    _buildAvatarFallback(nameCtrl.text),
                                              )
                                            else
                                              _buildAvatarFallback(nameCtrl.text),

                                            // Loading overlay when uploading photo to Cloudinary
                                            if (isUploadingPhoto || isSaving)
                                              Container(
                                                color: Colors.black.withValues(alpha: 0.45),
                                                child: const Center(
                                                  child: SizedBox(
                                                    width: 28,
                                                    height: 28,
                                                    child: CircularProgressIndicator(
                                                      strokeWidth: 2.6,
                                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                                // Camera / Edit Overlay Badge on bottom-right
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Material(
                                    color: Colors.transparent,
                                    shape: const CircleBorder(),
                                    elevation: 3,
                                    child: InkWell(
                                      onTap: (isSaving || isUploadingPhoto)
                                          ? null
                                          : () => _showPhotoOptionsModal(
                                                parentContext: dialogCtx,
                                                hasPhoto: hasActivePhoto,
                                                onSourceSelected: (source) => pickAndUploadPhoto(source),
                                                onRemoved: () async {
                                                  setDState(() {
                                                    pickedPhotoBytes = null;
                                                    pickedPhotoName = null;
                                                    photoRemoved = true;
                                                    currentPhotoUrl = '';
                                                  });
                                                  if (teacher != null) {
                                                    await _firestoreService.updateTeacherPhoto(teacher.teacherId, '', teacher.authUid);
                                                    if (context.mounted) {
                                                      final academic = Provider.of<AcademicProvider>(context, listen: false);
                                                      await academic.updateTeacher(teacher.copyWith(photoUrl: '', clearPhoto: true));
                                                    }
                                                  }
                                                },
                                              ),
                                      customBorder: const CircleBorder(),
                                      child: Container(
                                        padding: const EdgeInsets.all(7),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primary,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.white, width: 2.5),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: 0.15),
                                              blurRadius: 4,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                          Icons.camera_alt_rounded,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            // Action / Helper Label with responsive padding and text truncation to prevent overflow
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16.0),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      isUploadingPhoto
                                          ? 'Uploading photo to Cloudinary...'
                                          : (pickedPhotoBytes != null
                                              ? (pickedPhotoName != null ? 'Selected: $pickedPhotoName' : 'New photo uploaded')
                                              : (hasActivePhoto
                                                  ? 'Tap avatar to change'
                                                  : 'Tap to upload photo')),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isUploadingPhoto
                                            ? AppTheme.primary
                                            : (pickedPhotoBytes != null ? AppTheme.primary : Colors.grey.shade700),
                                      ),
                                    ),
                                  ),
                                  if (hasActivePhoto) ...[
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: (isSaving || isUploadingPhoto)
                                          ? null
                                          : () async {
                                              setDState(() {
                                                pickedPhotoBytes = null;
                                                pickedPhotoName = null;
                                                photoRemoved = true;
                                                _photoUrl = null;
                                                currentPhotoUrl = '';
                                              });
                                              if (teacher != null) {
                                                try {
                                                  await FirebaseFirestore.instance
                                                      .collection('teachers')
                                                      .doc(teacher.teacherId)
                                                      .update({
                                                    'photoUrl': null,
                                                    'updatedAt': FieldValue.serverTimestamp(),
                                                  });
                                                } catch (_) {}
                                                await _firestoreService.updateTeacherPhoto(teacher.teacherId, '', teacher.authUid);
                                                if (context.mounted) {
                                                  final academic = Provider.of<AcademicProvider>(context, listen: false);
                                                  await academic.updateTeacher(teacher.copyWith(photoUrl: '', clearPhoto: true));
                                                }
                                              }
                                            },
                                      borderRadius: BorderRadius.circular(4),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppTheme.danger.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'Remove',
                                          style: GoogleFonts.inter(
                                            fontSize: 11,
                                            color: AppTheme.danger,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // --- Section: Basic Info ---
                      _sectionLabel('Teacher Information'),
                      const SizedBox(height: 10),
                      CustomTextField(
                        controller: nameCtrl,
                        label: 'Full Name *',
                        hint: 'e.g. Ustadh Abdul Rahman',
                        prefixIcon: Icons.person_outlined,
                        validator: (val) => val == null || val.trim().isEmpty ? 'Name is required' : null,
                      ),
                      const SizedBox(height: 12),
                      CustomTextField(
                        controller: phoneCtrl,
                        label: 'Phone Number (Number) *',
                        hint: '+91 98765 43210',
                        prefixIcon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                        validator: (val) => val == null || val.trim().isEmpty ? 'Phone number is required' : null,
                      ),
                      const SizedBox(height: 12),
                      CustomTextField(
                        controller: emailCtrl,
                        label: 'Email Address *',
                        hint: 'e.g. teacher@alfatah.edu',
                        prefixIcon: Icons.email_outlined,
                        readOnly: isEditing,
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) return 'Email is required';
                          if (!val.contains('@')) return 'Enter a valid email address';
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // --- Section: Login Credentials ---
                      _sectionLabel('Login Credentials (Username & Password)'),
                      Container(
                        margin: const EdgeInsets.only(top: 8, bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryTint,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.key_rounded, color: AppTheme.primary, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'The teacher can log into the Teacher Console using either their Username or Email address along with this Password.',
                                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      ),
                      
                      // USERNAME field
                      CustomTextField(
                        controller: usernameCtrl,
                        label: 'User Name (Username) *',
                        hint: 'e.g. abdul_rahman or usthad1',
                        prefixIcon: Icons.account_circle_outlined,
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) return 'Username is required';
                          if (val.trim().length < 3) return 'Username must be at least 3 characters';
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // PASSWORD label + field (Visible in both Add & Edit modes)
                      Row(children: [
                        const Icon(Icons.lock_outline_rounded, size: 15, color: AppTheme.primary),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            isEditing ? 'Password' : 'Password *',
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7ED),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppTheme.warning.withValues(alpha: 0.3)),
                          ),
                          child: Text('Keep private', style: GoogleFonts.inter(fontSize: 10, color: AppTheme.warning, fontWeight: FontWeight.w600)),
                        ),
                      ]),
                      const SizedBox(height: 6),
                      // Password field with show/hide eye toggle
                      TextFormField(
                        controller: passCtrl,
                        obscureText: obscurePass,
                        style: GoogleFonts.inter(color: AppTheme.textPrimary, fontSize: 14),
                        decoration: InputDecoration(
                          labelText: isEditing ? 'Password (leave blank to keep unchanged)' : 'Password *',
                          hintText: isEditing ? 'Leave blank to keep unchanged, or min 6 chars' : 'Minimum 6 characters',
                          labelStyle: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 13),
                          hintStyle: GoogleFonts.inter(color: AppTheme.textMuted, fontSize: 13),
                          prefixIcon: const Icon(Icons.lock_outline_rounded, color: AppTheme.primary, size: 20),
                          suffixIcon: IconButton(
                            tooltip: obscurePass ? 'Show password' : 'Hide password',
                            icon: Icon(
                              obscurePass ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                              color: AppTheme.textMuted,
                              size: 20,
                            ),
                            onPressed: () => setDState(() => obscurePass = !obscurePass),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppTheme.borderLight),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppTheme.borderLight),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                          ),
                        ),
                        validator: (val) {
                          final raw = val ?? '';
                          if (!isEditing) {
                            if (raw.isEmpty) return 'Password is required';
                            if (raw.length < 6) return 'Password must be at least 6 characters';
                          } else if (raw.trim().isNotEmpty && raw.length < 6) {
                            return 'Password must be at least 6 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Text(
                          isEditing
                              ? '💡 View/copy the current password or enter a new password (min 6 chars). Leave blank to keep existing.'
                              : '💡 Share the username/email and password with the teacher for console access.',
                          style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textMuted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(dialogCtx),
                child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
              ),
              ElevatedButton.icon(
                icon: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Icon(isEditing ? Icons.save_rounded : Icons.person_add_rounded, size: 18),
                label: Text(
                  isSaving
                      ? 'Saving...'
                      : (isEditing ? 'Save Changes' : 'Create Teacher Account'),
                ),
                onPressed: (isSaving || isUploadingPhoto)
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        final academic = Provider.of<AcademicProvider>(context, listen: false);

                        final messenger = ScaffoldMessenger.of(context);
                        final navigator = Navigator.of(dialogCtx);

                        setDState(() {
                          isSaving = true;
                        });

                        try {
                          final String? finalPhotoUrl = photoRemoved
                              ? null
                              : ((_photoUrl != null && _photoUrl!.trim().isNotEmpty)
                                  ? _photoUrl!.trim()
                                  : ((currentPhotoUrl != null && currentPhotoUrl!.trim().isNotEmpty)
                                      ? currentPhotoUrl!.trim()
                                      : null));

                          if (isEditing) {
                            final enteredPass = passCtrl.text;
                            final newPass = enteredPass.trim().isEmpty ? '' : enteredPass;
                            final passwordChanged =
                                newPass.isNotEmpty && newPass != teacher.password;

                            final updated = teacher.copyWith(
                              name: nameCtrl.text.trim(),
                              phone: phoneCtrl.text.trim(),
                              username: usernameCtrl.text.trim().toLowerCase(),
                              photoUrl: finalPhotoUrl,
                              clearPhoto: photoRemoved,
                            );

                            final ok = await academic.updateTeacherCredentials(
                              teacher: updated,
                              previousPassword: teacher.password,
                              newPassword: newPass,
                            );
                            setDState(() => isSaving = false);
                            if (ok) {
                              navigator.pop();
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    passwordChanged
                                        ? 'Teacher profile and password updated successfully!'
                                        : 'Teacher profile updated successfully!',
                                  ),
                                  backgroundColor: AppTheme.success,
                                ),
                              );
                            } else {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    academic.errorMessage ?? 'Error updating teacher profile',
                                  ),
                                  backgroundColor: AppTheme.danger,
                                ),
                              );
                            }
                          } else {
                            // Adding new teacher
                            final newTeacherId = _firestoreService.newTeacherDocId();

                            final ok = await academic.createTeacher(
                              teacherId: newTeacherId,
                              name: nameCtrl.text.trim(),
                              email: emailCtrl.text.trim(),
                              username: usernameCtrl.text.trim().toLowerCase(),
                              password: passCtrl.text,
                              phone: phoneCtrl.text.trim(),
                              photoUrl: finalPhotoUrl,
                            );

                            // Ensure photoUrl is updated directly on new teacher doc
                            if (ok && finalPhotoUrl != null) {
                              try {
                                await FirebaseFirestore.instance
                                    .collection('teachers')
                                    .doc(newTeacherId)
                                    .update({'photoUrl': finalPhotoUrl});
                              } catch (_) {}
                            }

                            setDState(() => isSaving = false);
                            if (ok) {
                              navigator.pop();
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Teacher "${nameCtrl.text.trim()}" created. Username: ${usernameCtrl.text.trim()}',
                                  ),
                                  backgroundColor: AppTheme.success,
                                  duration: const Duration(seconds: 5),
                                ),
                              );
                            } else {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(academic.errorMessage ?? 'Error creating teacher'),
                                  backgroundColor: AppTheme.danger,
                                ),
                              );
                            }
                          }
                        } catch (e) {
                          setDState(() {
                            isSaving = false;
                          });
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('Error saving teacher: $e'),
                              backgroundColor: AppTheme.danger,
                            ),
                          );
                        }
                      },
              ),
            ],
          );
        });
      },
    );
  }

  Widget _buildAvatarFallback(String name) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) {
      final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
      final initials = parts.length >= 2
          ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
          : parts[0][0].toUpperCase();

      return Container(
        color: AppTheme.primaryTintMedium,
        alignment: Alignment.center,
        child: Text(
          initials,
          style: GoogleFonts.outfit(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
      );
    }
    return Container(
      color: AppTheme.primaryTintMedium,
      alignment: Alignment.center,
      child: const Icon(
        Icons.person_rounded,
        size: 50,
        color: AppTheme.primary,
      ),
    );
  }

  void _showPhotoOptionsModal({
    required BuildContext parentContext,
    required bool hasPhoto,
    required Future<void> Function(ImageSource source) onSourceSelected,
    required VoidCallback onRemoved,
  }) {
    showModalBottomSheet(
      context: parentContext,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (modalCtx) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppTheme.borderLight,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.add_a_photo_rounded, color: AppTheme.primary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Teacher Profile Photo',
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.camera_alt_rounded, color: AppTheme.primary, size: 20),
                  ),
                  title: Text(
                    'Take Photo',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                  ),
                  subtitle: Text(
                    'Capture photo using camera',
                    style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  onTap: () async {
                    Navigator.pop(modalCtx);
                    await onSourceSelected(ImageSource.camera);
                  },
                ),
                const SizedBox(height: 6),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.photo_library_rounded, color: AppTheme.primary, size: 20),
                  ),
                  title: Text(
                    'Choose from Gallery',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                  ),
                  subtitle: Text(
                    'Select image from device storage',
                    style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  onTap: () async {
                    Navigator.pop(modalCtx);
                    await onSourceSelected(ImageSource.gallery);
                  },
                ),
                if (hasPhoto) ...[
                  const SizedBox(height: 6),
                  ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.danger.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.delete_outline_rounded, color: AppTheme.danger, size: 20),
                    ),
                    title: Text(
                      'Remove Photo',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppTheme.danger),
                    ),
                    subtitle: Text(
                      'Remove current profile picture',
                      style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                    ),
                    onTap: () {
                      Navigator.pop(modalCtx);
                      onRemoved();
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sectionLabel(String text) {
    return Row(
      children: [
        Container(width: 3, height: 18, decoration: BoxDecoration(color: AppTheme.primary, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 8),
        Text(text, style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
      ],
    );
  }

  void _confirmDelete(TeacherModel teacher) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Delete Teacher', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: AppTheme.danger)),
          content: Text(
            'Are you sure you want to delete teacher "${teacher.name}"? This action cannot be undone.',
            style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
              onPressed: () async {
                Navigator.pop(context);
                await Provider.of<AcademicProvider>(context, listen: false).deleteTeacher(teacher);
                if (_selectedTeacher?.teacherId == teacher.teacherId) {
                  setState(() => _selectedTeacher = null);
                }
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  /// Side panel or bottom sheet: shows teacher's classes & attendance buttons
  Widget _buildTeacherDetailPanel(
    TeacherModel teacher,
    List<ClassModel> allClasses, {
    VoidCallback? onClose,
    bool isSheet = false,
  }) {
    final teacherClasses = allClasses
        .where((c) => c.teacherId == teacher.teacherId || c.teacherName == teacher.name)
        .toList()
      ..sort(ClassModel.compareByStartTime);

    return Container(
      width: isSheet ? double.infinity : 360,
      decoration: BoxDecoration(
        color: Colors.white,
        border: isSheet ? null : const Border(left: BorderSide(color: AppTheme.borderLight)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppTheme.primary, AppTheme.primary.withValues(alpha: 0.8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: const Color(0xFF1D4225),
                      backgroundImage: (teacher.photoUrl != null && teacher.photoUrl!.trim().isNotEmpty)
                          ? NetworkImage(optimizeCloudinaryUrl(teacher.photoUrl!.trim(), width: 300))
                          : null,
                      onBackgroundImageError: (teacher.photoUrl != null && teacher.photoUrl!.trim().isNotEmpty)
                          ? (e, s) {
                              if (kDebugMode) {
                                debugPrint('Error loading teacher photo: $e');
                              }
                            }
                          : null,
                      child: (teacher.photoUrl == null || teacher.photoUrl!.trim().isEmpty)
                          ? Text(
                              teacher.name.isNotEmpty ? teacher.name[0].toUpperCase() : 'T',
                              style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(teacher.name, style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                          const SizedBox(height: 2),
                          Text(teacher.email, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFD1FAE5))),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                      onPressed: onClose ?? () => setState(() => _selectedTeacher = null),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: _infoChip(Icons.alternate_email_rounded, 'Login: ${teacher.email}')),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Flexible(
                      child: _infoChip(Icons.phone_outlined, teacher.phone.isNotEmpty ? teacher.phone : 'No phone'),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: teacher.isActive ? const Color(0xFF10B981) : AppTheme.danger,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        teacher.status.toUpperCase(),
                        style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Classes List
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Assigned Classes (${teacherClasses.length})',
                          style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _showAddTeacherDialog(teacher),
                        icon: const Icon(Icons.edit_outlined, size: 14),
                        label: const Text('Edit'),
                        style: TextButton.styleFrom(foregroundColor: AppTheme.primary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  teacherClasses.isEmpty
                      ? Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.borderLight),
                          ),
                          child: Column(
                            children: [
                              const Icon(Icons.calendar_today_outlined, color: AppTheme.textMuted, size: 36),
                              const SizedBox(height: 8),
                              Text('No classes assigned yet.', style: GoogleFonts.inter(color: AppTheme.textMuted, fontSize: 13)),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: () => Navigator.pushReplacementNamed(context, AppRoutes.adminClasses),
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: const Text('Schedule a Class'),
                                style: TextButton.styleFrom(foregroundColor: AppTheme.primary),
                              ),
                            ],
                          ),
                        )
                      : Expanded(
                          child: ListView.separated(
                            itemCount: teacherClasses.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final cls = teacherClasses[index];
                              return _buildClassTile(cls);
                            },
                          ),
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: const Color(0xFFD1FAE5), size: 14),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFD1FAE5)),
          ),
        ),
      ],
    );
  }

  Widget _buildClassTile(ClassModel cls) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(cls.className, style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                    const SizedBox(height: 2),
                    Text(cls.subject, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.primaryTint,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                ),
                child: Text(
                  cls.batchNumber.isNotEmpty ? cls.batchNumber : 'Batch',
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _classMeta(Icons.people_outline_rounded, cls.batchName),
              _classMeta(Icons.access_time_rounded, '${cls.startTime} – ${cls.endTime}'),
              if (cls.date.isNotEmpty) _classMeta(Icons.calendar_today_outlined, cls.date),
              if (cls.room.isNotEmpty) _classMeta(Icons.location_on_outlined, cls.room),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.pushReplacementNamed(context, AppRoutes.adminAttendance);
              },
              icon: const Icon(Icons.fact_check_rounded, size: 16),
              label: const Text('View Attendance for this Class'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 10),
                textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _classMeta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppTheme.textMuted),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ),
      ],
    );
  }

  void _showTeacherDetailSheet(TeacherModel teacher, List<ClassModel> allClasses) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.8,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          clipBehavior: Clip.antiAlias,
          child: _buildTeacherDetailPanel(
            teacher,
            allClasses,
            onClose: () => Navigator.pop(ctx),
            isSheet: true,
          ),
        );
      },
    );
  }

  Widget _buildMobileTeacherList(List<TeacherModel> teachers, AcademicProvider academic) {
    if (teachers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 32),
            const Icon(Icons.people_outline_rounded, size: 48, color: AppTheme.textMuted),
            const SizedBox(height: 12),
            Text('No teachers found.', style: GoogleFonts.inter(color: AppTheme.textMuted, fontSize: 16)),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () => _showAddTeacherDialog(),
              icon: const Icon(Icons.person_add_rounded),
              label: const Text('Add First Teacher'),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: teachers.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final teacher = teachers[index];
        final assignedCount = academic.classes.where((c) => c.teacherId == teacher.teacherId || c.teacherName == teacher.name).length;

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _showTeacherDetailSheet(teacher, academic.classes),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: const Color(0xFF1D4225),
                        backgroundImage: (teacher.photoUrl != null && teacher.photoUrl!.trim().isNotEmpty)
                            ? NetworkImage(optimizeCloudinaryUrl(teacher.photoUrl!.trim(), width: 300))
                            : null,
                        onBackgroundImageError: (teacher.photoUrl != null && teacher.photoUrl!.trim().isNotEmpty)
                            ? (e, s) {
                                if (kDebugMode) {
                                  debugPrint('Error loading teacher card photo: $e');
                                }
                              }
                            : null,
                        child: (teacher.photoUrl == null || teacher.photoUrl!.trim().isEmpty)
                            ? Text(
                                teacher.name.isNotEmpty ? teacher.name[0].toUpperCase() : 'T',
                                style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              teacher.name,
                              style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                            ),
                            Text(
                              '@${teacher.displayUsername}',
                              style: GoogleFonts.inter(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => academic.toggleTeacherStatus(teacher),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: teacher.isActive ? const Color(0xFF10B981).withValues(alpha: 0.12) : AppTheme.danger.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: teacher.isActive ? const Color(0xFF10B981) : AppTheme.danger),
                          ),
                          child: Text(
                            teacher.status.toUpperCase(),
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: teacher.isActive ? const Color(0xFF10B981) : AppTheme.danger,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.email_outlined, size: 14, color: AppTheme.textSecondary),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              teacher.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                            ),
                          ),
                        ],
                      ),
                      if (teacher.phone.isNotEmpty)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.phone_outlined, size: 14, color: AppTheme.textSecondary),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                teacher.phone,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const Divider(color: AppTheme.borderLight, height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '$assignedCount ${assignedCount == 1 ? 'Class' : 'Classes'} Assigned',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.visibility_outlined, color: AppTheme.primary, size: 18),
                            tooltip: 'View Classes',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                            onPressed: () => _showTeacherDetailSheet(teacher, academic.classes),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, color: AppTheme.textSecondary, size: 18),
                            tooltip: 'Edit Teacher',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                            onPressed: () => _showAddTeacherDialog(teacher),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.danger, size: 18),
                            tooltip: 'Delete Teacher',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                            onPressed: () => _confirmDelete(teacher),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final academic = Provider.of<AcademicProvider>(context);
    final filteredTeachers = academic.teachers.where((t) {
      final query = _searchQuery.toLowerCase();
      return t.name.toLowerCase().contains(query) || t.email.toLowerCase().contains(query);
    }).toList();

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 700;
    final isNarrow = screenWidth < 950;

    return AdminShellScreen(
      title: 'Teacher Management',
      activeRoute: AppRoutes.adminTeachers,
      child: isMobile
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Top Toolbar Mobile
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: AppTheme.borderLight),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CustomTextField(
                            controller: _searchController,
                            label: '',
                            hint: 'Search teacher...',
                            prefixIcon: Icons.search_rounded,
                            onChanged: (val) => setState(() => _searchQuery = val),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            onPressed: () => _showAddTeacherDialog(),
                            icon: const Icon(Icons.person_add_alt_1_rounded),
                            label: const Text('Add Teacher'),
                            style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => FacultyManagementDialog.show(context),
                            icon: const Icon(Icons.groups_rounded, size: 18),
                            label: const Text('Manage Public Faculty & Mudarris'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.primary,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Info Banner tip
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.primary.withValues(alpha: 0.15)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.key_rounded, color: AppTheme.primary, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Teachers log in using their Email/Username & Password. Tap a teacher to view classes.',
                            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.primary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  _buildMobileTeacherList(filteredTeachers, academic),
                ],
              ),
            )
          : Row(
              children: [
                // Left: Main table
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        // Top Toolbar
                        Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: AppTheme.borderLight),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: CustomTextField(
                                    controller: _searchController,
                                    label: '',
                                    hint: 'Search teacher by name or email...',
                                    prefixIcon: Icons.search_rounded,
                                    onChanged: (val) => setState(() => _searchQuery = val),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                OutlinedButton.icon(
                                  onPressed: () => FacultyManagementDialog.show(context),
                                  icon: const Icon(Icons.groups_rounded, size: 18),
                                  label: const Text('Public Faculty & Mudarris'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.primary,
                                    side: const BorderSide(color: AppTheme.borderLight),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton.icon(
                                  onPressed: () => _showAddTeacherDialog(),
                                  icon: const Icon(Icons.person_add_alt_1_rounded),
                                  label: const Text('Add Teacher'),
                                  style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16)),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Info Banner — credentials tip
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryTint,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.primary.withValues(alpha: 0.15)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.key_rounded, color: AppTheme.primary, size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Teachers log in to the Teacher Console using their Email (username) and the Password you set. Click a row to see their classes & attendance.',
                                  style: GoogleFonts.inter(fontSize: 12, color: AppTheme.primary),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Teachers Data Table
                        Expanded(
                          child: Card(
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: const BorderSide(color: AppTheme.borderLight),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: filteredTeachers.isEmpty
                                  ? Center(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          const Icon(Icons.people_outline_rounded, size: 48, color: AppTheme.textMuted),
                                          const SizedBox(height: 12),
                                          Text('No teachers found.', style: GoogleFonts.inter(color: AppTheme.textMuted, fontSize: 16)),
                                          const SizedBox(height: 8),
                                          ElevatedButton.icon(
                                            onPressed: () => _showAddTeacherDialog(),
                                            icon: const Icon(Icons.person_add_rounded),
                                            label: const Text('Add First Teacher'),
                                          ),
                                        ],
                                      ),
                                    )
                                  : SingleChildScrollView(
                                      scrollDirection: Axis.vertical,
                                      child: SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: DataTable(
                                          showCheckboxColumn: false,
                                          headingRowHeight: 48,
                                          dataRowMinHeight: 64,
                                          dataRowMaxHeight: 64,
                                          columns: [
                                            DataColumn(label: Text('Teacher Name', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                            DataColumn(label: Text('Username', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                            DataColumn(label: Text('Email', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                            DataColumn(label: Text('Phone', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                            DataColumn(label: Text('Status', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                            DataColumn(label: Text('Classes', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                            DataColumn(label: Text('Actions', style: GoogleFonts.inter(fontWeight: FontWeight.bold, color: AppTheme.textSecondary))),
                                          ],
                                          rows: filteredTeachers.map((teacher) {
                                            final assignedCount = academic.classes.where((c) => c.teacherId == teacher.teacherId || c.teacherName == teacher.name).length;
                                            final isSelected = _selectedTeacher?.teacherId == teacher.teacherId;

                                            return DataRow(
                                              selected: isSelected,
                                              color: WidgetStateProperty.resolveWith((states) {
                                                if (states.contains(WidgetState.selected)) return AppTheme.primaryTint;
                                                return null;
                                              }),
                                              onSelectChanged: (_) {
                                                if (isNarrow) {
                                                  _showTeacherDetailSheet(teacher, academic.classes);
                                                } else {
                                                  setState(() {
                                                    _selectedTeacher = isSelected ? null : teacher;
                                                  });
                                                }
                                              },
                                              cells: [
                                                DataCell(
                                                  Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      CircleAvatar(
                                                        radius: 16,
                                                        backgroundColor: const Color(0xFF1D4225),
                                                        backgroundImage: (teacher.photoUrl != null && teacher.photoUrl!.trim().isNotEmpty)
                                                            ? NetworkImage(optimizeCloudinaryUrl(teacher.photoUrl!.trim(), width: 300))
                                                            : null,
                                                        onBackgroundImageError: (teacher.photoUrl != null && teacher.photoUrl!.trim().isNotEmpty)
                                                            ? (e, s) {
                                                                if (kDebugMode) {
                                                                  debugPrint('Error loading teacher table photo: $e');
                                                                }
                                                              }
                                                            : null,
                                                        child: (teacher.photoUrl == null || teacher.photoUrl!.trim().isEmpty)
                                                            ? Text(
                                                                teacher.name.isNotEmpty ? teacher.name[0].toUpperCase() : 'T',
                                                                style: GoogleFonts.outfit(
                                                                  fontSize: 12,
                                                                  fontWeight: FontWeight.bold,
                                                                  color: Colors.white,
                                                                ),
                                                              )
                                                            : null,
                                                      ),
                                                      const SizedBox(width: 10),
                                                      Text(
                                                        teacher.name,
                                                        style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                DataCell(
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: AppTheme.primaryTint,
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: Text(
                                                      '@${teacher.displayUsername}',
                                                      style: GoogleFonts.inter(
                                                        fontWeight: FontWeight.w600,
                                                        color: AppTheme.primary,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  Row(
                                                    children: [
                                                      const Icon(Icons.email_outlined, size: 14, color: AppTheme.textSecondary),
                                                      const SizedBox(width: 6),
                                                      Text(teacher.email, style: GoogleFonts.inter(color: AppTheme.textSecondary, fontSize: 13)),
                                                    ],
                                                  ),
                                                ),
                                                DataCell(Text(teacher.phone.isNotEmpty ? teacher.phone : '—', style: GoogleFonts.inter(color: AppTheme.textSecondary))),
                                                DataCell(
                                                  InkWell(
                                                    onTap: () => academic.toggleTeacherStatus(teacher),
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                      decoration: BoxDecoration(
                                                        color: teacher.isActive
                                                            ? const Color(0xFF10B981).withValues(alpha: 0.12)
                                                            : AppTheme.danger.withValues(alpha: 0.12),
                                                        borderRadius: BorderRadius.circular(20),
                                                        border: Border.all(color: teacher.isActive ? const Color(0xFF10B981) : AppTheme.danger),
                                                      ),
                                                      child: Text(
                                                        teacher.status.toUpperCase(),
                                                        style: GoogleFonts.inter(
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.bold,
                                                          color: teacher.isActive ? const Color(0xFF10B981) : AppTheme.danger,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFFF1F5F9),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: Text(
                                                      '$assignedCount ${assignedCount == 1 ? 'Class' : 'Classes'}',
                                                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                                                    ),
                                                  ),
                                                ),
                                                DataCell(Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    IconButton(
                                                      icon: const Icon(Icons.edit_outlined, color: AppTheme.primary, size: 20),
                                                      tooltip: 'Edit Teacher & Credentials',
                                                      onPressed: () => _showAddTeacherDialog(teacher),
                                                    ),
                                                    IconButton(
                                                      icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.danger, size: 20),
                                                      tooltip: 'Delete Teacher',
                                                      onPressed: () => _confirmDelete(teacher),
                                                    ),
                                                  ],
                                                )),
                                              ],
                                            );
                                          }).toList(),
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Right: Detail side panel (only on wide screens)
                if (!isNarrow && _selectedTeacher != null)
                  _buildTeacherDetailPanel(_selectedTeacher!, academic.classes),
              ],
            ),
    );
  }
}
