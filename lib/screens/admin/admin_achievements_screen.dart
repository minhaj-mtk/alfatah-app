import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../models/student_achievement_model.dart';
import '../../models/student_model.dart';
import '../../providers/academic_provider.dart';
import '../../services/cloudinary_service.dart';
import '../../services/firestore_service.dart';
import 'admin_shell_screen.dart';

class AdminAchievementsScreen extends StatefulWidget {
  const AdminAchievementsScreen({super.key});

  @override
  State<AdminAchievementsScreen> createState() =>
      _AdminAchievementsScreenState();
}

class _AdminAchievementsScreenState extends State<AdminAchievementsScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  String _selectedCategory = 'ALL';

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintBg = Color(0xFFE8F5E9);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAchievementForm({StudentAchievement? existing}) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _AchievementFormDialog(
        existing: existing,
        firestoreService: _firestoreService,
      ),
    );
  }

  Future<void> _confirmDelete(StudentAchievement achievement) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Delete Achievement?',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Remove "${achievement.achievementTitle}" by ${achievement.studentName}? It will no longer appear on the Public Landing Page.',
          style: GoogleFonts.inter(
            fontSize: 13.5,
            color: AppTheme.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _firestoreService.deleteAchievement(achievement.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Deleted achievement for "${achievement.studentName}"'),
            backgroundColor: _forestGreen,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminShellScreen(
      initialIndex: 4,
      title: 'Student Achievements',
      activeRoute: AppRoutes.adminAchievements,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row + Add Button
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Student Achievements',
                        style: GoogleFonts.outfit(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Manage Hifz ranks, fest winners, and honors displayed on the Public Landing Page',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openAchievementForm(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(
                    'Add Achievement',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _forestGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Search Bar
            TextField(
              controller: _searchController,
              onChanged: (val) =>
                  setState(() => _searchQuery = val.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText:
                    'Search by student name, achievement title, batch, or year...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppTheme.borderLight),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppTheme.borderLight),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Achievements Stream + Dynamic Category Filter Chips
            Expanded(
              child: StreamBuilder<List<StudentAchievement>>(
                stream: _firestoreService.streamAchievements(),
                builder: (context, snapshot) {
                  final allItems = snapshot.data ?? [];
                  final filterCategories =
                      StudentAchievement.buildFilterCategories(allItems);
                  final activeCategory =
                      filterCategories.contains(_selectedCategory)
                          ? _selectedCategory
                          : 'ALL';

                  Widget buildFilterChips() {
                    return SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: filterCategories.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, idx) {
                          final cat = filterCategories[idx];
                          final isSelected = activeCategory == cat;
                          return ChoiceChip(
                            label: Text(cat),
                            selected: isSelected,
                            onSelected: (_) =>
                                setState(() => _selectedCategory = cat),
                            selectedColor: _forestGreen,
                            backgroundColor: Colors.white,
                            labelStyle: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? Colors.white
                                  : AppTheme.textSecondary,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: isSelected
                                    ? _forestGreen
                                    : AppTheme.borderLight,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  }

                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return Column(
                      children: [
                        buildFilterChips(),
                        const Expanded(
                          child: Center(
                            child: CircularProgressIndicator(
                              color: _forestGreen,
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Failed to load achievements: ${snapshot.error}',
                        style: GoogleFonts.inter(color: AppTheme.danger),
                      ),
                    );
                  }

                  final filtered = allItems.where((a) {
                    final matchesCat = activeCategory == 'ALL' ||
                        a.category.toUpperCase() == activeCategory;
                    final matchesQuery = _searchQuery.isEmpty ||
                        a.studentName.toLowerCase().contains(_searchQuery) ||
                        a.achievementTitle
                            .toLowerCase()
                            .contains(_searchQuery) ||
                        a.batchName.toLowerCase().contains(_searchQuery) ||
                        a.category.toLowerCase().contains(_searchQuery) ||
                        a.yearOrDate.toLowerCase().contains(_searchQuery) ||
                        a.description.toLowerCase().contains(_searchQuery);
                    return matchesCat && matchesQuery;
                  }).toList();

                  Widget bodyArea;
                  if (filtered.isEmpty) {
                    bodyArea = Center(
                      child: Container(
                        padding: const EdgeInsets.all(28),
                        constraints: const BoxConstraints(maxWidth: 420),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: const BoxDecoration(
                                color: _mintBg,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.emoji_events_rounded,
                                size: 32,
                                color: _forestGreen,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              allItems.isEmpty
                                  ? 'No Student Achievements Yet'
                                  : 'No Matching Achievements',
                              style: GoogleFonts.outfit(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              allItems.isEmpty
                                  ? 'Tap "+ Add Achievement" to showcase student awards, Hifz ranks, and fest honors.'
                                  : 'Try clearing the search query or switching category filters.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  } else {
                    bodyArea = LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        if (width >= 760) {
                          final crossAxisCount = width >= 1180 ? 3 : 2;
                          return GridView.builder(
                            padding: const EdgeInsets.only(bottom: 80),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: crossAxisCount,
                              crossAxisSpacing: 14,
                              mainAxisSpacing: 14,
                              mainAxisExtent: 196,
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (context, idx) {
                              final item = filtered[idx];
                              return _AdminAchievementCard(
                                achievement: item,
                                isGridCard: true,
                                onEdit: () =>
                                    _openAchievementForm(existing: item),
                                onDelete: () => _confirmDelete(item),
                              );
                            },
                          );
                        }

                        return ListView.separated(
                          padding: const EdgeInsets.only(bottom: 80),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, idx) {
                            final item = filtered[idx];
                            return _AdminAchievementCard(
                              achievement: item,
                              isGridCard: false,
                              onEdit: () =>
                                  _openAchievementForm(existing: item),
                              onDelete: () => _confirmDelete(item),
                            );
                          },
                        );
                      },
                    );
                  }

                  return Column(
                    children: [
                      buildFilterChips(),
                      const SizedBox(height: 16),
                      Expanded(child: bodyArea),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminAchievementCard extends StatelessWidget {
  final StudentAchievement achievement;
  final bool isGridCard;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _AdminAchievementCard({
    required this.achievement,
    required this.isGridCard,
    required this.onEdit,
    required this.onDelete,
  });

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintBg = Color(0xFFE8F5E9);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFCFBF7),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Photo Thumbnail
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 82,
                  height: 92,
                  child: achievement.photoUrl.isNotEmpty
                      ? Image.network(
                          optimizeCloudinaryUrl(achievement.photoUrl, width: 300),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _photoPlaceholder(),
                        )
                      : _photoPlaceholder(),
                ),
              ),
              const SizedBox(width: 14),

              // Main Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize:
                      isGridCard ? MainAxisSize.max : MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _mintBg,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.emoji_events_rounded,
                                  size: 11,
                                  color: _forestGreen,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    achievement.category.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: _forestGreen,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (achievement.yearOrDate.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            achievement.yearOrDate,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            achievement.studentName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Container(
                          width: 16,
                          height: 16,
                          decoration: const BoxDecoration(
                            color: _forestGreen,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 11,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      achievement.achievementTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _forestGreen,
                      ),
                    ),
                    if (achievement.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        achievement.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                    if (isGridCard) const Spacer() else const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.school_rounded,
                          size: 13,
                          color: AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            achievement.batchName.isNotEmpty
                                ? achievement.batchName
                                : 'Al Fatah Dars',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Action Icons
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: _forestGreen,
                    ),
                    tooltip: 'Edit Achievement',
                    onPressed: onEdit,
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: AppTheme.danger,
                    ),
                    tooltip: 'Delete Achievement',
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _photoPlaceholder() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1D4314), Color(0xFF2E6520)],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.emoji_events_rounded,
          color: Colors.white.withValues(alpha: 0.75),
          size: 30,
        ),
      ),
    );
  }
}

class _AchievementFormDialog extends StatefulWidget {
  final StudentAchievement? existing;
  final FirestoreService firestoreService;

  const _AchievementFormDialog({
    this.existing,
    required this.firestoreService,
  });

  @override
  State<_AchievementFormDialog> createState() => _AchievementFormDialogState();
}

class _AchievementFormDialogState extends State<_AchievementFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final CloudinaryService _cloudinaryService = CloudinaryService();

  late final TextEditingController _studentNameCtrl;
  late final TextEditingController _batchCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _yearCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _sortOrderCtrl;
  late final TextEditingController _customCategoryCtrl;

  late String _category;
  bool _isCustomCategory = false;
  late String _currentPhotoUrl;
  Uint8List? _pickedPhotoBytes;
  String? _pickedPhotoName;

  bool _showStudentSuggestions = false;
  bool _isSaving = false;
  String? _statusText;

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintBg = Color(0xFFE8F5E9);

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _studentNameCtrl = TextEditingController(text: e?.studentName ?? '');
    _batchCtrl = TextEditingController(text: e?.batchName ?? '');
    _titleCtrl = TextEditingController(text: e?.achievementTitle ?? '');
    _yearCtrl = TextEditingController(
      text: e?.yearOrDate ?? DateTime.now().year.toString(),
    );
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _sortOrderCtrl = TextEditingController(
      text: (e?.sortOrder ?? 0).toString(),
    );

    final initialCat = (e?.category ?? 'ACADEMIC').trim().toUpperCase();
    final isPreset = StudentAchievement.categories.contains(initialCat);
    if (e != null && initialCat.isNotEmpty && !isPreset) {
      _isCustomCategory = true;
      _category = initialCat;
      _customCategoryCtrl = TextEditingController(text: initialCat);
    } else {
      _isCustomCategory = false;
      _category = isPreset ? initialCat : 'ACADEMIC';
      _customCategoryCtrl = TextEditingController();
    }
    _currentPhotoUrl = e?.photoUrl ?? '';
  }

  @override
  void dispose() {
    _studentNameCtrl.dispose();
    _batchCtrl.dispose();
    _titleCtrl.dispose();
    _yearCtrl.dispose();
    _descCtrl.dispose();
    _sortOrderCtrl.dispose();
    _customCategoryCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await _cloudinaryService.pickImage(
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 82,
      );
      if (picked != null && mounted) {
        setState(() {
          _pickedPhotoBytes = picked.bytes;
          _pickedPhotoName = picked.fileName;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not pick photo: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _statusText = _pickedPhotoBytes != null
          ? 'Uploading photo to Cloudinary...'
          : 'Saving achievement...';
    });

    try {
      String finalPhotoUrl = _currentPhotoUrl;
      if (_pickedPhotoBytes != null) {
        finalPhotoUrl = await _cloudinaryService.uploadAchievementPhoto(
          bytes: _pickedPhotoBytes!,
          fileName: _pickedPhotoName ??
              'achievement_${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
      }

      if (mounted) {
        setState(() => _statusText = 'Saving to Firestore...');
      }

      final sortOrder = int.tryParse(_sortOrderCtrl.text.trim()) ?? 0;
      final resolvedCategory = _isCustomCategory
          ? _customCategoryCtrl.text.trim().toUpperCase()
          : _category.trim().toUpperCase();
      final existing = widget.existing;
      final item = StudentAchievement(
        id: existing?.id ?? '',
        studentName: _studentNameCtrl.text.trim(),
        batchName: _batchCtrl.text.trim(),
        achievementTitle: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        category: resolvedCategory,
        yearOrDate: _yearCtrl.text.trim(),
        photoUrl: finalPhotoUrl,
        sortOrder: sortOrder,
        createdAt: existing?.createdAt,
      );

      if (existing == null) {
        await widget.firestoreService.addAchievement(item);
      } else {
        await widget.firestoreService.updateAchievement(item);
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              existing == null
                  ? 'Achievement published successfully!'
                  : 'Achievement updated successfully!',
            ),
            backgroundColor: _forestGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _statusText = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save achievement: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  List<StudentModel> _matchingStudents(List<StudentModel> students) {
    final query = _studentNameCtrl.text.trim().toLowerCase();
    if (query.isEmpty) return const [];
    return students
        .where((s) =>
            s.name.toLowerCase().contains(query) ||
            s.batchName.toLowerCase().contains(query))
        .take(5)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final academic = Provider.of<AcademicProvider>(context, listen: false);
    final allStudents = academic.students;
    final suggestions = _showStudentSuggestions
        ? _matchingStudents(allStudents)
        : const <StudentModel>[];
    final isEditing = widget.existing != null;
    final hasAnyPhoto = _pickedPhotoBytes != null || _currentPhotoUrl.isNotEmpty;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 540,
          maxHeight: MediaQuery.of(context).size.height * 0.90,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: _mintBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.emoji_events_rounded,
                      color: _forestGreen,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEditing
                              ? 'Edit Student Achievement'
                              : 'Add Student Achievement',
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Featured in the Public Landing Page showcase',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Body Form
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Cloudinary Photo Picker
                      Center(
                        child: Column(
                          children: [
                            Stack(
                              children: [
                                InkWell(
                                  onTap: _isSaving ? null : _pickPhoto,
                                  borderRadius: BorderRadius.circular(22),
                                  child: Container(
                                    width: 108,
                                    height: 108,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFCFBF7),
                                      borderRadius: BorderRadius.circular(22),
                                      border: Border.all(
                                        color:
                                            _forestGreen.withValues(alpha: 0.3),
                                        width: 2,
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(20),
                                      child: _pickedPhotoBytes != null
                                          ? Image.memory(
                                              _pickedPhotoBytes!,
                                              fit: BoxFit.cover,
                                            )
                                          : (_currentPhotoUrl.isNotEmpty
                                              ? Image.network(
                                                  optimizeCloudinaryUrl(_currentPhotoUrl, width: 300),
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) =>
                                                      _pickerPlaceholder(),
                                                )
                                              : _pickerPlaceholder()),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: -2,
                                  right: -2,
                                  child: InkWell(
                                    onTap: _isSaving ? null : _pickPhoto,
                                    borderRadius: BorderRadius.circular(18),
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: _forestGreen,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2.5,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.camera_alt_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                TextButton.icon(
                                  onPressed: _isSaving ? null : _pickPhoto,
                                  icon: const Icon(
                                    Icons.cloud_upload_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    hasAnyPhoto
                                        ? 'Change Photo'
                                        : 'Upload Student / Award Photo',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (hasAnyPhoto)
                                  TextButton.icon(
                                    onPressed: _isSaving
                                        ? null
                                        : () {
                                            setState(() {
                                              _pickedPhotoBytes = null;
                                              _pickedPhotoName = null;
                                              _currentPhotoUrl = '';
                                            });
                                          },
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 16,
                                      color: AppTheme.danger,
                                    ),
                                    label: Text(
                                      'Remove',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.danger,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 2. Student Name * (with live autocomplete from enrolled students)
                      TextFormField(
                        controller: _studentNameCtrl,
                        enabled: !_isSaving,
                        onChanged: (_) {
                          setState(() => _showStudentSuggestions = true);
                        },
                        decoration: InputDecoration(
                          labelText: 'Student Name *',
                          hintText: 'Type or pick an enrolled student',
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                          suffixIcon: _studentNameCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    setState(() {
                                      _studentNameCtrl.clear();
                                      _showStudentSuggestions = false;
                                    });
                                  },
                                )
                              : null,
                        ),
                        validator: (val) =>
                            (val == null || val.trim().isEmpty)
                                ? 'Student name is required'
                                : null,
                      ),

                      if (suggestions.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAF7),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _forestGreen.withValues(alpha: 0.25),
                            ),
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: suggestions.length,
                            separatorBuilder: (_, __) => const Divider(
                              height: 1,
                              color: AppTheme.borderLight,
                            ),
                            itemBuilder: (context, idx) {
                              final student = suggestions[idx];
                              return InkWell(
                                onTap: () {
                                  setState(() {
                                    _studentNameCtrl.text = student.name;
                                    if (student.batchName.isNotEmpty) {
                                      _batchCtrl.text = student.batchName;
                                    }
                                    if (!hasAnyPhoto &&
                                        student.photoUrl.isNotEmpty) {
                                      _currentPhotoUrl = student.photoUrl;
                                    }
                                    _showStudentSuggestions = false;
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.school_outlined,
                                        size: 16,
                                        color: _forestGreen,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          student.name,
                                          style: GoogleFonts.inter(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                      ),
                                      if (student.batchName.isNotEmpty)
                                        Text(
                                          student.batchName,
                                          style: GoogleFonts.inter(
                                            fontSize: 11.5,
                                            color: AppTheme.textSecondary,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),

                      // 3. Batch / Class
                      TextFormField(
                        controller: _batchCtrl,
                        enabled: !_isSaving,
                        decoration: const InputDecoration(
                          labelText: 'Batch / Class',
                          hintText: 'e.g., 8th Batch',
                          prefixIcon: Icon(Icons.school_outlined),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 4. Achievement Title *
                      TextFormField(
                        controller: _titleCtrl,
                        enabled: !_isSaving,
                        decoration: const InputDecoration(
                          labelText: 'Achievement Title *',
                          hintText: 'e.g., 1st Rank in Hifz-ul-Quran',
                          prefixIcon: Icon(Icons.emoji_events_outlined),
                        ),
                        validator: (val) =>
                            (val == null || val.trim().isEmpty)
                                ? 'Achievement title is required'
                                : null,
                      ),
                      const SizedBox(height: 16),

                      // 5. Category Tag Chips
                      Text(
                        'Category Tag',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ...StudentAchievement.categories.map((cat) {
                            final isSelected =
                                !_isCustomCategory && _category == cat;
                            return ChoiceChip(
                              label: Text(cat),
                              selected: isSelected,
                              onSelected: _isSaving
                                  ? null
                                  : (_) => setState(() {
                                        _isCustomCategory = false;
                                        _category = cat;
                                      }),
                              selectedColor: _forestGreen,
                              backgroundColor: const Color(0xFFF8FAFC),
                              labelStyle: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? Colors.white
                                    : AppTheme.textSecondary,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(
                                  color: isSelected
                                      ? _forestGreen
                                      : AppTheme.borderLight,
                                ),
                              ),
                            );
                          }),
                          ChoiceChip(
                            label: const Text('+ Custom'),
                            selected: _isCustomCategory,
                            onSelected: _isSaving
                                ? null
                                : (_) => setState(() {
                                      _isCustomCategory = true;
                                    }),
                            selectedColor: _forestGreen,
                            backgroundColor: const Color(0xFFF8FAFC),
                            labelStyle: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _isCustomCategory
                                  ? Colors.white
                                  : _forestGreen,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: _isCustomCategory
                                    ? _forestGreen
                                    : _forestGreen.withValues(alpha: 0.4),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_isCustomCategory) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _customCategoryCtrl,
                          enabled: !_isSaving,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [_UpperCaseTextFormatter()],
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Custom Category Tag *',
                            hintText:
                                "Enter custom category tag (e.g., QIRA'ATH, SPEECH, ARABIC FEST)",
                            hintMaxLines: 2,
                            prefixIcon: const Icon(
                              Icons.label_outline_rounded,
                              color: _forestGreen,
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide:
                                  const BorderSide(color: AppTheme.borderLight),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide:
                                  const BorderSide(color: AppTheme.borderLight),
                            ),
                          ),
                          validator: (val) {
                            if (!_isCustomCategory) return null;
                            if (val == null || val.trim().isEmpty) {
                              return 'Enter a custom category tag';
                            }
                            return null;
                          },
                        ),
                      ],
                      const SizedBox(height: 16),

                      // 6. Year / Date + Sort Order row
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: _yearCtrl,
                              enabled: !_isSaving,
                              decoration: const InputDecoration(
                                labelText: 'Year / Date',
                                hintText: 'e.g., 2026',
                                prefixIcon: Icon(Icons.calendar_today_rounded),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _sortOrderCtrl,
                              enabled: !_isSaving,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Order',
                                hintText: '0',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // 7. Short Description
                      TextFormField(
                        controller: _descCtrl,
                        enabled: !_isSaving,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Short Description',
                          hintText:
                              'Brief summary of the award, competition level, or recognition...',
                          alignLabelWithHint: true,
                        ),
                      ),

                      if (_statusText != null) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _forestGreen,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _statusText!,
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: _forestGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            const Divider(height: 1),

            // Actions Footer
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: _isSaving ? null : () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton.icon(
                      onPressed: _isSaving ? null : _save,
                      icon: Icon(
                        isEditing ? Icons.check_rounded : Icons.publish_rounded,
                        size: 18,
                      ),
                      label: Text(
                        isEditing ? 'Save Changes' : 'Publish Achievement',
                        style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _forestGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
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

  Widget _pickerPlaceholder() {
    return Container(
      color: _mintBg,
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.emoji_events_rounded,
            size: 36,
            color: _forestGreen,
          ),
          SizedBox(height: 4),
          Text(
            'Photo',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: _forestGreen,
            ),
          ),
        ],
      ),
    );
  }
}

class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}
