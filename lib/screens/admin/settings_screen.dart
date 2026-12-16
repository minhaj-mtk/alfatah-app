

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'admin_shell_screen.dart';
import '../../providers/auth_provider.dart';
import '../../services/firestore_service.dart';
import '../../services/seed_service.dart';
import '../../widgets/custom_text_field.dart';
import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/route_guard.dart';
import 'widgets/banner_management_dialog.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final SeedService _seedService = SeedService();

  final _academyNameCtrl = TextEditingController(text: AppConstants.appFullName);
  final _institutionCodeCtrl = TextEditingController(text: 'ALFATAH-DARS');
  final _academicYearCtrl = TextEditingController(text: '2026-2027');
  final _termCtrl = TextEditingController(text: 'Term 1 / Academic Session');
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController(text: '+91 98765 43210');

  bool _isLoading = false;
  bool _isSeeding = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    try {
      final settings = await _firestoreService.getSettings();
      if (settings != null) {
        if (settings['academyName'] != null) _academyNameCtrl.text = settings['academyName'];
        if (settings['institutionCode'] != null) _institutionCodeCtrl.text = settings['institutionCode'];
        if (settings['academicYear'] != null) _academicYearCtrl.text = settings['academicYear'];
        if (settings['currentTerm'] != null) _termCtrl.text = settings['currentTerm'];
        if (settings['contactPhone'] != null) _phoneCtrl.text = settings['contactPhone'];
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _saveSettings() async {
    setState(() => _isLoading = true);
    try {
      await _firestoreService.updateSettings({
        'academyName': _academyNameCtrl.text.trim(),
        'institutionCode': _institutionCodeCtrl.text.trim(),
        'academicYear': _academicYearCtrl.text.trim(),
        'currentTerm': _termCtrl.text.trim(),
        'contactPhone': _phoneCtrl.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Institution configuration saved to Firestore successfully!'),
            backgroundColor: AppTheme.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving settings: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSeedDatabase() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('Seed Sample Database?', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
        content: const Text(
          'This will populate your Firestore database with realistic sample records across all collections: '
          'Batches, Teachers, Students, Classes, Attendance, and Settings.\n\nExisting records with matching IDs will be safely merged/updated.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Proceed to Seed'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isSeeding = true);
    try {
      final counts = await _seedService.seedAllCollections();
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            backgroundColor: Colors.white,
            title: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: AppTheme.success, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Seeding Successful!',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: (MediaQuery.of(context).size.width - 64).clamp(240.0, 440.0),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'The Firestore collections were successfully populated:',
                      style: GoogleFonts.inter(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    _buildCollectionCountRow('Batches Collection', '${counts['batches']} batches'),
                    _buildCollectionCountRow('Teachers Collection', '${counts['teachers']} faculty members'),
                    _buildCollectionCountRow('Students Collection', '${counts['students']} enrolled students'),
                    _buildCollectionCountRow('Classes Collection', '${counts['classes']} scheduled lectures'),
                    _buildCollectionCountRow('Attendance Collection', '${counts['attendance']} attendance logs'),
                    _buildCollectionCountRow('Settings Collection', 'Institution configuration'),
                  ],
                ),
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Done'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Seeding failed: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSeeding = false);
    }
  }

  Widget _buildCollectionCountRow(String title, String count) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(title, style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
          ),
          const SizedBox(width: 8),
          Text(count, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final isMobile = MediaQuery.of(context).size.width < 650;
    final cardPad = isMobile ? 16.0 : 24.0;

    if (user != null && _emailCtrl.text.isEmpty) {
      _emailCtrl.text = user.email;
    }

    return AdminShellScreen(
      title: 'Portal Settings',
      activeRoute: AppRoutes.adminSettings,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(cardPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Admin Profile Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppTheme.borderLight),
              ),
              child: Padding(
                padding: EdgeInsets.all(cardPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Administrator Profile', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: AppTheme.primary,
                          child: Text(
                            user?.name.isNotEmpty == true ? user!.name[0].toUpperCase() : 'A',
                            style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.name ?? 'Admin',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600, color: AppTheme.textPrimary),
                              ),
                              Text(
                                user?.email ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryTint,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text('PRIMARY ADMINISTRATOR', style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Academy Settings Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppTheme.borderLight),
              ),
              child: Padding(
                padding: EdgeInsets.all(cardPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Academy Configuration', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _academyNameCtrl,
                      label: 'Academy / Institution Name',
                      hint: 'e.g. Al Fatah Integrated Dars',
                      prefixIcon: Icons.school_outlined,
                    ),
                    const SizedBox(height: 16),
                    if (isMobile) ...[
                      CustomTextField(
                        controller: _institutionCodeCtrl,
                        label: 'Institution Code',
                        hint: 'e.g. ALFATAH-DARS',
                        prefixIcon: Icons.tag_rounded,
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        controller: _academicYearCtrl,
                        label: 'Academic Year',
                        hint: 'e.g. 2026-2027',
                        prefixIcon: Icons.calendar_today_outlined,
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        controller: _termCtrl,
                        label: 'Current Term / Semester',
                        hint: 'e.g. Term 1 / Academic Session',
                        prefixIcon: Icons.access_time_rounded,
                      ),
                      const SizedBox(height: 16),
                      CustomTextField(
                        controller: _phoneCtrl,
                        label: 'Contact Phone',
                        hint: '+91 98765 43210',
                        prefixIcon: Icons.phone_outlined,
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: CustomTextField(
                              controller: _institutionCodeCtrl,
                              label: 'Institution Code',
                              hint: 'e.g. ALFATAH-DARS',
                              prefixIcon: Icons.tag_rounded,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: CustomTextField(
                              controller: _academicYearCtrl,
                              label: 'Academic Year',
                              hint: 'e.g. 2026-2027',
                              prefixIcon: Icons.calendar_today_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: CustomTextField(
                              controller: _termCtrl,
                              label: 'Current Term / Semester',
                              hint: 'e.g. Term 1 / Academic Session',
                              prefixIcon: Icons.access_time_rounded,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: CustomTextField(
                              controller: _phoneCtrl,
                              label: 'Contact Phone',
                              hint: '+91 98765 43210',
                              prefixIcon: Icons.phone_outlined,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: _isLoading ? null : _saveSettings,
                      icon: _isLoading
                          ? const SpinKitThreeBounce(color: Colors.white, size: 16)
                          : const Icon(Icons.save_rounded),
                      label: const Text('Save Institution Settings'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Hero Banner Media Manager Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppTheme.borderLight),
              ),
              child: Padding(
                padding: EdgeInsets.all(cardPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryTint,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.video_collection_rounded,
                            color: AppTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Banner / Media Manager',
                                style: GoogleFonts.outfit(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              Text(
                                'Upload landing page banner videos or paste direct video / YouTube links',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () => BannerManagementDialog.show(context),
                      icon: const Icon(Icons.cloud_upload_rounded),
                      label: const Text('Manage Banner Videos'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Firebase Collections & Seeding Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppTheme.borderLight),
              ),
              child: Padding(
                padding: EdgeInsets.all(cardPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryTint,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.storage_rounded, color: AppTheme.primary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Firebase Firestore Collections & Data Seeding',
                                style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                              ),
                              Text(
                                'Connected Project: al-fatah-erp',
                                style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Initialize and populate all 7 core collections with realistic sample records for Batches, Faculty, Students, Scheduled Classes, and Attendance Logs.',
                      style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildBadge('users'),
                        _buildBadge('teachers'),
                        _buildBadge('batches'),
                        _buildBadge('students'),
                        _buildBadge('classes'),
                        _buildBadge('attendance'),
                        _buildBadge('settings'),
                      ],
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: _isSeeding ? null : _handleSeedDatabase,
                      icon: _isSeeding
                          ? const SpinKitThreeBounce(color: Colors.white, size: 16)
                          : const Icon(Icons.auto_awesome_rounded),
                      label: Text(_isSeeding ? 'Seeding Collections...' : 'Seed Sample Collections Data'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(String name) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.primaryTint,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
      ),
      child: Text(
        '📁 $name',
        style: GoogleFonts.inter(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600),
      ),
    );
  }
}
