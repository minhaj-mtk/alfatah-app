import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../core/app_theme.dart';
import '../../../core/constants.dart';
import '../../../core/responsive_utils.dart';
import '../../../models/faculty_model.dart';
import '../../../providers/academic_provider.dart';
import '../../../utils/cloudinary_utils.dart';
import '../../../widgets/custom_text_field.dart';

class FacultyManagementDialog extends StatefulWidget {
  const FacultyManagementDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) => const FacultyManagementDialog(),
    );
  }

  @override
  State<FacultyManagementDialog> createState() => _FacultyManagementDialogState();
}

class _FacultyManagementDialogState extends State<FacultyManagementDialog> {
  // Cloudinary credentials & configuration
  static const String _cloudinaryCloudName = 't5mu4uog';
  static const String _cloudinaryFolder = 'dars_assets/teachers';
  static const String _primaryPreset = 'dars_assets_preset';
  static const String _fallbackPreset = 'teacher_preset';

  /// Uploads image bytes directly to Cloudinary's REST API.
  /// Tries the target preset 'dars_assets_preset', and falls back to 'teacher_preset'
  /// if the unsigned preset is not yet registered.
  Future<String> _uploadImageToCloudinary({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$_cloudinaryCloudName/image/upload',
    );

    Future<http.Response> postToCloudinary(String preset) async {
      final request = http.MultipartRequest('POST', uri);
      request.fields['upload_preset'] = preset;
      request.fields['folder'] = _cloudinaryFolder;
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: fileName.isNotEmpty ? fileName : 'mudarris_photo.jpg',
        ),
      );
      final streamedResponse =
          await request.send().timeout(const Duration(seconds: 30));
      return await http.Response.fromStream(streamedResponse)
          .timeout(const Duration(seconds: 30));
    }

    http.Response response = await postToCloudinary(_primaryPreset);

    // If 'dars_assets_preset' is not yet created in Cloudinary, fall back to active unsigned preset 'teacher_preset'
    if (response.statusCode != 200 && response.statusCode != 201) {
      try {
        final dynamic errBody = jsonDecode(response.body);
        final String? msg = (errBody is Map && errBody['error'] != null)
            ? errBody['error']['message']?.toString()
            : null;
        if (msg != null && msg.toLowerCase().contains('preset not found')) {
          response = await postToCloudinary(_fallbackPreset);
        }
      } catch (_) {}
    }

    final dynamic data = jsonDecode(response.body);
    if (response.statusCode == 200 || response.statusCode == 201) {
      final String? secureUrl = (data is Map)
          ? (data['secure_url'] as String? ?? data['url'] as String?)
          : null;
      if (secureUrl != null && secureUrl.isNotEmpty) {
        return secureUrl;
      }
      throw Exception('Cloudinary response missing secure_url');
    } else {
      final String errorMsg = (data is Map &&
              data['error'] != null &&
              data['error']['message'] != null)
          ? data['error']['message']
          : 'Cloudinary upload failed with status ${response.statusCode}';
      throw Exception(errorMsg);
    }
  }

  /// Opens image source selector sheet (Gallery / Camera / Remove)
  void _showImageSourceSelector({
    required BuildContext parentContext,
    required Future<void> Function(ImageSource source) onSourceSelected,
    bool hasPhoto = false,
    VoidCallback? onRemove,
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
                        color: AppTheme.mintAccent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.add_a_photo_rounded,
                        color: AppTheme.forestGreen,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Mudarris Profile Photo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.mintAccent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.camera_alt_rounded,
                        color: AppTheme.forestGreen, size: 20),
                  ),
                  title: Text(
                    'Take Photo',
                    style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary),
                  ),
                  subtitle: Text(
                    'Capture photo using device camera',
                    style: GoogleFonts.inter(
                        fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  onTap: () async {
                    Navigator.pop(modalCtx);
                    await onSourceSelected(ImageSource.camera);
                  },
                ),
                const SizedBox(height: 6),
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.mintAccent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.photo_library_rounded,
                        color: AppTheme.forestGreen, size: 20),
                  ),
                  title: Text(
                    'Choose from Gallery',
                    style: GoogleFonts.inter(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary),
                  ),
                  subtitle: Text(
                    'Select image from device storage',
                    style: GoogleFonts.inter(
                        fontSize: 12, color: AppTheme.textSecondary),
                  ),
                  onTap: () async {
                    Navigator.pop(modalCtx);
                    await onSourceSelected(ImageSource.gallery);
                  },
                ),
                if (hasPhoto && onRemove != null) ...[
                  const SizedBox(height: 6),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.danger.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.delete_outline_rounded,
                          color: AppTheme.danger, size: 20),
                    ),
                    title: Text(
                      'Remove Photo',
                      style: GoogleFonts.inter(
                          fontWeight: FontWeight.w600,
                          color: AppTheme.danger),
                    ),
                    subtitle: Text(
                      'Clear photo and revert to default avatar',
                      style: GoogleFonts.inter(
                          fontSize: 12, color: AppTheme.textSecondary),
                    ),
                    onTap: () {
                      Navigator.pop(modalCtx);
                      onRemove();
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

  void _openAddEditDialog([FacultyModel? faculty]) {
    final formKey = GlobalKey<FormState>();
    final isEditing = faculty != null;

    final nameCtrl = TextEditingController(text: faculty?.name ?? '');
    final designationCtrl = TextEditingController(
      text: faculty?.designation ?? 'Senior Mudarris',
    );
    final qualificationCtrl = TextEditingController(
      text: faculty?.qualification ?? 'Al-Alimiyyah (Dars)',
    );
    final specializationCtrl = TextEditingController(
      text: faculty?.specialization ?? 'Islamic Jurisprudence (Fiqh)',
    );
    final bioCtrl = TextEditingController(text: faculty?.bio ?? '');
    final phoneCtrl = TextEditingController(
      text: faculty?.phone ?? AppConstants.contactPhone,
    );
    final emailCtrl = TextEditingController(
      text: faculty?.email ?? AppConstants.contactEmail,
    );
    final orderCtrl = TextEditingController(
      text: (faculty?.order ?? 1).toString(),
    );

    // Image upload & state handling
    String? currentPhotoUrl = faculty?.photoUrl;
    Uint8List? pickedPhotoBytes;
    bool isUploadingImage = false;
    bool isSaving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDState) {
            final bool hasPhoto = pickedPhotoBytes != null ||
                (currentPhotoUrl != null && currentPhotoUrl!.trim().isNotEmpty);

            Future<void> pickAndUploadImage(ImageSource source) async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                final ImagePicker picker = ImagePicker();
                final XFile? pickedFile = await picker.pickImage(
                  source: source,
                  maxWidth: 1200,
                  maxHeight: 1200,
                  imageQuality: 82,
                );

                if (pickedFile == null) return;

                final Uint8List imageBytes = await pickedFile.readAsBytes();

                setDState(() {
                  isUploadingImage = true;
                  pickedPhotoBytes = imageBytes;
                });

                final String secureUrl = await _uploadImageToCloudinary(
                  bytes: imageBytes,
                  fileName: pickedFile.name,
                );

                setDState(() {
                  currentPhotoUrl = secureUrl;
                  isUploadingImage = false;
                });

                if (mounted) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Photo uploaded to Cloudinary successfully!'),
                      backgroundColor: AppTheme.success,
                    ),
                  );
                }
              } catch (e) {
                setDState(() {
                  isUploadingImage = false;
                });
                if (mounted) {
                  final errorMsg = e is TimeoutException
                      ? 'Upload timed out after 30 seconds. Please check your internet connection.'
                      : 'Failed to upload photo: ${e.toString().replaceAll('Exception: ', '')}';
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(errorMsg),
                      backgroundColor: AppTheme.danger,
                    ),
                  );
                }
              }
            }

            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.mintAccent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isEditing
                          ? Icons.edit_note_rounded
                          : Icons.person_add_rounded,
                      color: AppTheme.forestGreen,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isEditing
                          ? 'Edit Mudarris Profile'
                          : 'Add New Mudarris Profile',
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  if (!isSaving && !isUploadingImage)
                    IconButton(
                      icon: const Icon(Icons.close_rounded,
                          size: 20, color: AppTheme.textMuted),
                      onPressed: () => Navigator.pop(ctx),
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
                      children: [
                        // ==================== 1. TOP CENTERED AVATAR / PHOTO PICKER ====================
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              if (isUploadingImage) ...[
                                // Uploading state: Centered CircularProgressIndicator with disabled interaction
                                Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Container(
                                      width: 96,
                                      height: 96,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: AppTheme.mintAccent.withValues(alpha: 0.5),
                                        border: Border.all(
                                          color: const Color(0xFF1D4314).withValues(alpha: 0.5),
                                          width: 2.0,
                                        ),
                                      ),
                                      child: ClipOval(
                                        child: pickedPhotoBytes != null
                                            ? Image.memory(
                                                pickedPhotoBytes!,
                                                width: 96,
                                                height: 96,
                                                fit: BoxFit.cover,
                                              )
                                            : Container(color: AppTheme.mintAccent),
                                      ),
                                    ),
                                    Container(
                                      width: 96,
                                      height: 96,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.45),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Center(
                                        child: SizedBox(
                                          width: 32,
                                          height: 32,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 3,
                                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Uploading to Cloudinary...',
                                  style: GoogleFonts.outfit(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1D4314),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Please wait...',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ] else if (hasPhoto) ...[
                                // Photo Ready state: circular NetworkImage with 2px green border, edit badge, status, Change & Remove buttons
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      width: 96,
                                      height: 96,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: const Color(0xFF1D4314),
                                          width: 2.0,
                                        ),
                                      ),
                                      child: ClipOval(
                                        child: pickedPhotoBytes != null
                                            ? Image.memory(
                                                pickedPhotoBytes!,
                                                width: 96,
                                                height: 96,
                                                fit: BoxFit.cover,
                                              )
                                            : Image.network(
                                                optimizeCloudinaryUrl(currentPhotoUrl!.trim(), width: 300),
                                                width: 96,
                                                height: 96,
                                                fit: BoxFit.cover,
                                                loadingBuilder: (c, child, progress) {
                                                  if (progress == null) return child;
                                                  return const Center(
                                                    child: SizedBox(
                                                      width: 24,
                                                      height: 24,
                                                      child: CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color: Color(0xFF1D4314),
                                                      ),
                                                    ),
                                                  );
                                                },
                                                errorBuilder: (c, err, stack) => const Center(
                                                  child: Icon(
                                                    Icons.person_rounded,
                                                    size: 48,
                                                    color: Color(0xFF1D4314),
                                                  ),
                                                ),
                                              ),
                                      ),
                                    ),
                                    // Small edit/camera badge icon overlay on bottom-right of avatar circle
                                    Positioned(
                                      bottom: 0,
                                      right: 0,
                                      child: Material(
                                        color: const Color(0xFF1D4314),
                                        shape: const CircleBorder(),
                                        elevation: 3,
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: isSaving
                                              ? null
                                              : () => _showImageSourceSelector(
                                                    parentContext: dialogCtx,
                                                    hasPhoto: true,
                                                    onSourceSelected: (source) =>
                                                        pickAndUploadImage(source),
                                                    onRemove: () {
                                                      setDState(() {
                                                        currentPhotoUrl = null;
                                                        pickedPhotoBytes = null;
                                                      });
                                                    },
                                                  ),
                                          child: const Padding(
                                            padding: EdgeInsets.all(7),
                                            child: Icon(
                                              Icons.camera_alt_rounded,
                                              size: 15,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      size: 15,
                                      color: Color(0xFF1D4314),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Photo Ready',
                                      style: GoogleFonts.outfit(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF1D4314),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    TextButton.icon(
                                      onPressed: isSaving
                                          ? null
                                          : () => _showImageSourceSelector(
                                                parentContext: dialogCtx,
                                                hasPhoto: true,
                                                onSourceSelected: (source) =>
                                                    pickAndUploadImage(source),
                                                onRemove: () {
                                                  setDState(() {
                                                    currentPhotoUrl = null;
                                                    pickedPhotoBytes = null;
                                                  });
                                                },
                                              ),
                                      icon: const Icon(Icons.sync_rounded, size: 14),
                                      label: Text(
                                        'Change',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      style: TextButton.styleFrom(
                                        foregroundColor: const Color(0xFF1D4314),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                    Text('•', style: TextStyle(color: Colors.grey.shade400)),
                                    TextButton.icon(
                                      onPressed: isSaving
                                          ? null
                                          : () {
                                              setDState(() {
                                                currentPhotoUrl = null;
                                                pickedPhotoBytes = null;
                                              });
                                            },
                                      icon: const Icon(Icons.delete_outline_rounded, size: 14),
                                      label: Text(
                                        'Remove',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppTheme.danger,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                  ],
                                ),
                              ] else ...[
                                // No photo selected: circular mint container with Icons.add_a_photo_outlined & label
                                InkWell(
                                  onTap: isSaving
                                      ? null
                                      : () => _showImageSourceSelector(
                                            parentContext: dialogCtx,
                                            hasPhoto: false,
                                            onSourceSelected: (source) =>
                                                pickAndUploadImage(source),
                                          ),
                                  customBorder: const CircleBorder(),
                                  child: Container(
                                    width: 96,
                                    height: 96,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppTheme.mintAccent.withValues(alpha: 0.6),
                                      border: Border.all(
                                        color: const Color(0xFF1D4314).withValues(alpha: 0.25),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: const Center(
                                      child: Icon(
                                        Icons.add_a_photo_outlined,
                                        size: 34,
                                        color: Color(0xFF1D4314),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Upload Mudarris Photo',
                                  style: GoogleFonts.outfit(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Tap to select from device',
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // ==================== 2. FULL NAME & DESIGNATION ====================
                        CustomTextField(
                          controller: nameCtrl,
                          label: 'Full Name',
                          hint: 'e.g. Usthad Abdul Kareem',
                          prefixIcon: Icons.person_rounded,
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'Name is required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        CustomTextField(
                          controller: designationCtrl,
                          label: 'Designation / Role',
                          hint: 'e.g. Chief Instructor & Senior Mudarris',
                          prefixIcon: Icons.badge_rounded,
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'Designation is required'
                              : null,
                        ),
                        const SizedBox(height: 12),

                        // ==================== 3. QUALIFICATIONS ====================
                        CustomTextField(
                          controller: qualificationCtrl,
                          label: 'Qualifications',
                          hint: 'e.g. Al-Alimiyyah, M.A. Islamic Studies',
                          prefixIcon: Icons.school_rounded,
                        ),
                        const SizedBox(height: 12),

                        // ==================== 4. SPECIALIZATION / SUBJECTS ====================
                        CustomTextField(
                          controller: specializationCtrl,
                          label: 'Specialization / Subjects',
                          hint: 'e.g. Islamic Jurisprudence (Fiqh) & Quran Tajweed',
                          prefixIcon: Icons.menu_book_rounded,
                        ),
                        const SizedBox(height: 12),

                        // ==================== 5. SCHOLARLY BIO ====================
                        CustomTextField(
                          controller: bioCtrl,
                          label: 'Scholarly Bio',
                          hint: 'Summary of scholarship, teaching years, and mentorship...',
                          prefixIcon: Icons.description_rounded,
                          maxLines: 3,
                        ),
                        const SizedBox(height: 12),

                        // ==================== 6. PHONE / WHATSAPP & SORT ORDER ====================
                        Row(
                          children: [
                            Expanded(
                              child: CustomTextField(
                                controller: phoneCtrl,
                                label: 'Phone / WhatsApp',
                                hint: '+919061292081',
                                prefixIcon: Icons.phone_rounded,
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 92,
                              child: CustomTextField(
                                controller: orderCtrl,
                                label: 'Sort Order',
                                hint: '1',
                                keyboardType: TextInputType.number,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: (isSaving || isUploadingImage)
                      ? null
                      : () => Navigator.pop(ctx),
                  child: Text('Cancel',
                      style: GoogleFonts.inter(color: AppTheme.textSecondary)),
                ),
                ElevatedButton(
                  onPressed: (isSaving || isUploadingImage)
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDState(() => isSaving = true);

                          final academic = Provider.of<AcademicProvider>(
                              context,
                              listen: false);
                          final facultyModel = FacultyModel(
                            facultyId: faculty?.facultyId ?? '',
                            name: nameCtrl.text.trim(),
                            designation: designationCtrl.text.trim(),
                            qualification: qualificationCtrl.text.trim(),
                            specialization: specializationCtrl.text.trim(),
                            bio: bioCtrl.text.trim(),
                            photoUrl: (currentPhotoUrl != null &&
                                    currentPhotoUrl!.trim().isNotEmpty)
                                ? currentPhotoUrl!.trim()
                                : null,
                            phone: phoneCtrl.text.trim(),
                            email: emailCtrl.text.trim(),
                            order: int.tryParse(orderCtrl.text.trim()) ?? 1,
                            createdAt: faculty?.createdAt ?? DateTime.now(),
                          );

                          final messenger = ScaffoldMessenger.of(context);
                          final nav = Navigator.of(ctx);

                          if (isEditing) {
                            await academic.updateFaculty(facultyModel);
                          } else {
                            await academic.addFaculty(facultyModel);
                          }

                          if (ctx.mounted) {
                            nav.pop();
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(isEditing
                                    ? 'Faculty profile updated!'
                                    : 'Faculty profile added!'),
                                backgroundColor: AppTheme.success,
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.forestGreen,
                    foregroundColor: Colors.white,
                  ),
                  child: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          isUploadingImage
                              ? 'Uploading Photo...'
                              : (isEditing ? 'Save Changes' : 'Add Mudarris'),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmDelete(FacultyModel faculty) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Instructor Profile?'),
        content: Text(
            'Are you sure you want to remove ${faculty.name} from the public showcase?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final academic =
                  Provider.of<AcademicProvider>(context, listen: false);
              await academic.deleteFaculty(faculty.facultyId);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Faculty profile deleted'),
                    backgroundColor: AppTheme.danger,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.mintAccent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.group_rounded,
                color: AppTheme.forestGreen, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Faculty & Mudarris Management',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      content: SizedBox(
        width: ResponsiveUtils.dialogWidth(context, maxWidth: 640),
        height: 520,
        child: Column(
          children: [
            // Top action buttons bar
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.start,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _openAddEditDialog(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text(
                      'Add New Mudarris',
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.forestGreen,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 12),

            // Live list of faculty members
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection(AppConstants.facultyCollection)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  List<FacultyModel> list = [];
                  if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
                    list = snapshot.data!.docs
                        .map((d) => FacultyModel.fromMap(
                            d.data() as Map<String, dynamic>, d.id))
                        .toList();
                    list.sort((a, b) => a.order.compareTo(b.order));
                  }

                  if (list.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.people_outline_rounded,
                              size: 48, color: AppTheme.textMuted),
                          const SizedBox(height: 12),
                          Text(
                            'No faculty profiles found in database.',
                            style: GoogleFonts.inter(
                              color: AppTheme.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tap "Add New Mudarris" to create a profile.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                                fontSize: 12, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = list[index];
                      final hasItemPhoto = item.photoUrl != null &&
                          item.photoUrl!.trim().isNotEmpty;

                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppTheme.softBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppTheme.mintAccent,
                                border: Border.all(
                                  color: AppTheme.forestGreen
                                      .withValues(alpha: 0.25),
                                ),
                              ),
                              child: ClipOval(
                                child: hasItemPhoto
                                    ? Image.network(
                                        optimizeCloudinaryUrl(item.photoUrl!.trim(), width: 300),
                                        width: 38,
                                        height: 38,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Center(
                                          child: Text(
                                            '${item.order}',
                                            style: GoogleFonts.inter(
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.forestGreen,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Text(
                                          '${item.order}',
                                          style: GoogleFonts.inter(
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.forestGreen,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${item.designation} • ${item.specialization}',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => _openAddEditDialog(item),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              color: AppTheme.forestGreen,
                              tooltip: 'Edit Profile',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                            ),
                            IconButton(
                              onPressed: () => _confirmDelete(item),
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 18),
                              color: AppTheme.danger,
                              tooltip: 'Delete Profile',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
