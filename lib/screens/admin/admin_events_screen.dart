import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/app_theme.dart';
import '../../core/route_guard.dart';
import '../../models/campus_event_model.dart';
import '../../services/campus_event_service.dart';
import '../../services/cloudinary_service.dart';
import '../public/campus_event_details_screen.dart';
import 'admin_shell_screen.dart';

class AdminEventsScreen extends StatefulWidget {
  const AdminEventsScreen({super.key});

  @override
  State<AdminEventsScreen> createState() => _AdminEventsScreenState();
}

class _AdminEventsScreenState extends State<AdminEventsScreen> {
  final CampusEventService _eventService = CampusEventService();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'ALL';

  static const Color _forestGreen = Color(0xFF1D4314);
  static const List<String> _categories = [
    'ALL',
    'FEST',
    'SEMINAR',
    'COMPETITION',
    'UPCOMING',
    'CONVOCATION',
    'PROGRAM',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openEventForm({CampusEventModel? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _EventFormBottomSheet(
        existing: existing,
        eventService: _eventService,
      ),
    );
  }

  Future<void> _confirmDelete(CampusEventModel event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Delete Event?',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to delete "${event.title}"? This will remove it from the Public Landing Page, Teacher, and Student dashboards.',
          style: GoogleFonts.inter(fontSize: 13.5, color: AppTheme.textSecondary),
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _eventService.deleteEvent(event.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Deleted "${event.title}"'),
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
      title: 'Events & Fest',
      activeRoute: AppRoutes.adminEvents,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row + Add Button
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Campus Events & Fest',
                        style: GoogleFonts.outfit(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Manage fests, seminars, and programs showcased across all portals',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () => _openEventForm(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(
                    'Add Event',
                    style: GoogleFonts.inter(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _forestGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Search Bar
            TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search events by title, venue, or category...',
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
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),

            const SizedBox(height: 12),

            // Category Filter Chips
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final cat = _categories[idx];
                  final isSelected = _selectedCategory == cat;
                  return ChoiceChip(
                    label: Text(cat),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _selectedCategory = cat),
                    selectedColor: _forestGreen,
                    backgroundColor: Colors.white,
                    labelStyle: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.white : AppTheme.textSecondary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: isSelected ? _forestGreen : AppTheme.borderLight,
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 16),

            // Events Stream List
            Expanded(
              child: StreamBuilder<List<CampusEventModel>>(
                stream: _eventService.streamEvents(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(color: _forestGreen),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Failed to load events: ${snapshot.error}',
                        style: GoogleFonts.inter(color: AppTheme.danger),
                      ),
                    );
                  }

                  final allEvents = snapshot.data ?? [];
                  final filtered = allEvents.where((e) {
                    final matchesCat = _selectedCategory == 'ALL' ||
                        e.category.toUpperCase() == _selectedCategory;
                    final matchesQuery = _searchQuery.isEmpty ||
                        e.title.toLowerCase().contains(_searchQuery) ||
                        e.venue.toLowerCase().contains(_searchQuery) ||
                        e.category.toLowerCase().contains(_searchQuery);
                    return matchesCat && matchesQuery;
                  }).toList();

                  if (filtered.isEmpty) {
                    return Center(
                      child: Container(
                        padding: const EdgeInsets.all(28),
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
                                color: Color(0xFFE8F5E9),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.celebration_rounded,
                                size: 32,
                                color: _forestGreen,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              allEvents.isEmpty ? 'No Campus Events Yet' : 'No Matching Events',
                              style: GoogleFonts.outfit(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              allEvents.isEmpty
                                  ? 'Tap "Add Event" to publish your first fest, seminar, or campus program.'
                                  : 'Try adjusting your search query or category filter.',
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
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.only(bottom: 80),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, idx) {
                      final event = filtered[idx];
                      return _AdminEventListTile(
                        event: event,
                        onPreview: () => CampusEventDetailsScreen.show(context, event),
                        onEdit: () => _openEventForm(existing: event),
                        onDelete: () => _confirmDelete(event),
                      );
                    },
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

class _AdminEventListTile extends StatelessWidget {
  final CampusEventModel event;
  final VoidCallback onPreview;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _AdminEventListTile({
    required this.event,
    required this.onPreview,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final coverUrl = event.imageUrls.isNotEmpty ? event.imageUrls.first : null;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
        onTap: onPreview,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thumbnail
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 86,
                  height: 86,
                  child: coverUrl != null
                      ? Image.network(
                          optimizeCloudinaryUrl(coverUrl, width: 300),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _placeholder(),
                        )
                      : _placeholder(),
                ),
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            event.category.toUpperCase(),
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1D4314),
                            ),
                          ),
                        ),
                        if (event.imageUrls.isNotEmpty)
                          Text(
                            '${event.imageUrls.length} ${event.imageUrls.length == 1 ? 'photo' : 'photos'}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      event.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${event.dateTimeText} • ${event.venue}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              // Actions
              Column(
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20, color: Color(0xFF1D4314)),
                    tooltip: 'Edit Event',
                    onPressed: onEdit,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppTheme.danger),
                    tooltip: 'Delete Event',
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

  Widget _placeholder() {
    return Container(
      color: const Color(0xFFE8F5E9),
      child: const Icon(Icons.celebration_rounded, color: Color(0xFF1D4314), size: 30),
    );
  }
}

class _EventFormBottomSheet extends StatefulWidget {
  final CampusEventModel? existing;
  final CampusEventService eventService;

  const _EventFormBottomSheet({
    this.existing,
    required this.eventService,
  });

  @override
  State<_EventFormBottomSheet> createState() => _EventFormBottomSheetState();
}

class _EventFormBottomSheetState extends State<_EventFormBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final CloudinaryService _cloudinaryService = CloudinaryService();

  late final TextEditingController _titleCtrl;
  late final TextEditingController _dateTimeCtrl;
  late final TextEditingController _venueCtrl;
  late final TextEditingController _shortHighlightCtrl;
  late final TextEditingController _statusBadgeCtrl;
  late final TextEditingController _descriptionCtrl;
  final TextEditingController _highlightInputCtrl = TextEditingController();
  final TextEditingController _scheduleInputCtrl = TextEditingController();

  late String _category;
  late List<String> _existingImageUrls;
  final List<PickedImageResult> _pendingImages = [];
  late List<String> _highlights;
  late List<String> _scheduleItems;

  bool _isSaving = false;
  String? _uploadProgressText;

  static const Color _forestGreen = Color(0xFF1D4314);
  static const List<String> _categoryOptions = [
    'FEST',
    'SEMINAR',
    'COMPETITION',
    'UPCOMING',
    'CONVOCATION',
    'PROGRAM',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _dateTimeCtrl = TextEditingController(text: e?.dateTimeText ?? '');
    _venueCtrl = TextEditingController(text: e?.venue ?? '');
    _shortHighlightCtrl = TextEditingController(text: e?.shortHighlight ?? '');
    _statusBadgeCtrl = TextEditingController(text: e?.statusBadge ?? 'Open for All');
    _descriptionCtrl = TextEditingController(text: e?.description ?? '');
    _category = (e?.category != null && _categoryOptions.contains(e!.category.toUpperCase()))
        ? e.category.toUpperCase()
        : 'FEST';
    _existingImageUrls = List<String>.from(e?.imageUrls ?? []);
    _highlights = List<String>.from(e?.highlights ?? []);
    _scheduleItems = List<String>.from(e?.scheduleItems ?? []);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _dateTimeCtrl.dispose();
    _venueCtrl.dispose();
    _shortHighlightCtrl.dispose();
    _statusBadgeCtrl.dispose();
    _descriptionCtrl.dispose();
    _highlightInputCtrl.dispose();
    _scheduleInputCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    try {
      final picked = await _cloudinaryService.pickMultipleImages();
      if (picked.isNotEmpty && mounted) {
        setState(() {
          _pendingImages.addAll(picked);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick images: $e'), backgroundColor: AppTheme.danger),
        );
      }
    }
  }

  void _addHighlight() {
    final text = _highlightInputCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _highlights.add(text);
      _highlightInputCtrl.clear();
    });
  }

  void _addScheduleItem() {
    final text = _scheduleInputCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _scheduleItems.add(text);
      _scheduleInputCtrl.clear();
    });
  }

  Future<void> _saveEvent() async {
    if (!_formKey.currentState!.validate()) return;

    // Auto-flush any unsubmitted text in bullet inputs
    if (_highlightInputCtrl.text.trim().isNotEmpty) {
      _highlights.add(_highlightInputCtrl.text.trim());
      _highlightInputCtrl.clear();
    }
    if (_scheduleInputCtrl.text.trim().isNotEmpty) {
      _scheduleItems.add(_scheduleInputCtrl.text.trim());
      _scheduleInputCtrl.clear();
    }

    setState(() {
      _isSaving = true;
      _uploadProgressText = _pendingImages.isNotEmpty
          ? 'Uploading ${_pendingImages.length} photo(s) to Cloudinary...'
          : 'Saving event...';
    });

    try {
      final uploadedUrls = List<String>.from(_existingImageUrls);
      for (int i = 0; i < _pendingImages.length; i++) {
        if (mounted) {
          setState(() {
            _uploadProgressText = 'Uploading photo ${i + 1} of ${_pendingImages.length}...';
          });
        }
        final url = await _cloudinaryService.uploadEventPhoto(
          bytes: _pendingImages[i].bytes,
          fileName: _pendingImages[i].fileName,
        );
        uploadedUrls.add(url);
      }

      if (mounted) {
        setState(() => _uploadProgressText = 'Saving to Firestore...');
      }

      final now = DateTime.now();
      final event = CampusEventModel(
        id: widget.existing?.id ?? '',
        title: _titleCtrl.text.trim(),
        category: _category,
        dateTimeText: _dateTimeCtrl.text.trim(),
        venue: _venueCtrl.text.trim(),
        shortHighlight: _shortHighlightCtrl.text.trim(),
        statusBadge: _statusBadgeCtrl.text.trim().isEmpty
            ? 'Open for All'
            : _statusBadgeCtrl.text.trim(),
        description: _descriptionCtrl.text.trim(),
        highlights: _highlights,
        scheduleItems: _scheduleItems,
        imageUrls: uploadedUrls,
        createdAt: widget.existing?.createdAt ?? now,
        updatedAt: now,
      );

      if (widget.existing == null) {
        await widget.eventService.createEvent(event);
      } else {
        await widget.eventService.updateEvent(event);
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.existing == null
                  ? 'Event published successfully!'
                  : 'Event updated successfully!',
            ),
            backgroundColor: _forestGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _uploadProgressText = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving event: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle + Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
            child: Column(
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.celebration_rounded, color: _forestGreen, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.existing == null ? 'Add Campus Event' : 'Edit Campus Event',
                        style: GoogleFonts.outfit(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: _isSaving ? null : () => Navigator.pop(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Scrollable Form
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ─── 1. MULTI-IMAGE PICKER (CLOUDINARY) ─────────────────
                    Text(
                      'Event Poster & Gallery Photos',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'First photo is used as the cover image. Uploads to Cloudinary (dars_assets/events).',
                      style: GoogleFonts.inter(fontSize: 11.5, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 92,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          InkWell(
                            onTap: _isSaving ? null : _pickPhotos,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              width: 92,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAF7),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _forestGreen.withValues(alpha: 0.35),
                                  width: 1.5,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.add_photo_alternate_rounded,
                                      color: _forestGreen, size: 26),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Add Photos',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: _forestGreen,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ..._existingImageUrls.asMap().entries.map((entry) {
                            return _PhotoThumbTile(
                              onRemove: _isSaving
                                  ? null
                                  : () => setState(() => _existingImageUrls.removeAt(entry.key)),
                              child: Image.network(
                                optimizeCloudinaryUrl(entry.value, width: 300),
                                fit: BoxFit.cover,
                              ),
                            );
                          }),
                          ..._pendingImages.asMap().entries.map((entry) {
                            return _PhotoThumbTile(
                              onRemove: _isSaving
                                  ? null
                                  : () => setState(() => _pendingImages.removeAt(entry.key)),
                              child: Image.memory(
                                Uint8List.fromList(entry.value.bytes),
                                fit: BoxFit.cover,
                              ),
                            );
                          }),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // ─── 2. CATEGORY PILLS ──────────────────────────────────
                    Text(
                      'Category / Badge Tag',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _categoryOptions.map((cat) {
                        final selected = _category == cat;
                        return ChoiceChip(
                          label: Text(cat),
                          selected: selected,
                          onSelected: (_) => setState(() => _category = cat),
                          selectedColor: _forestGreen,
                          backgroundColor: const Color(0xFFF1F5F9),
                          labelStyle: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : AppTheme.textPrimary,
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 16),

                    // ─── 3. TEXT FIELDS ─────────────────────────────────────
                    _buildTextField(
                      controller: _titleCtrl,
                      label: 'Event Title',
                      hint: 'e.g., Al Fatah Sahityotsav / Annual Fest 2026',
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Title is required' : null,
                    ),
                    const SizedBox(height: 14),
                    _buildTextField(
                      controller: _dateTimeCtrl,
                      label: 'Date & Time / Duration',
                      hint: 'e.g., 15 Dec 2026 • 9:00 AM',
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Date & time is required' : null,
                    ),
                    const SizedBox(height: 14),
                    _buildTextField(
                      controller: _venueCtrl,
                      label: 'Venue / Location',
                      hint: 'e.g., Masjid Al Fatah Auditorium, Pulamanthole',
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Venue is required' : null,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            controller: _shortHighlightCtrl,
                            label: 'Short Highlight / Sub-tag',
                            hint: 'e.g., Cultural & Academic Fest',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildTextField(
                            controller: _statusBadgeCtrl,
                            label: 'Status / Entry Label',
                            hint: 'e.g., Open for All',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _buildTextField(
                      controller: _descriptionCtrl,
                      label: 'Full Description',
                      hint: 'Detailed summary of the event...',
                      maxLines: 4,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Description is required' : null,
                    ),

                    const SizedBox(height: 18),

                    // ─── 4. HIGHLIGHTS BULLET LIST ──────────────────────────
                    _buildBulletListEditor(
                      title: 'Key Highlights (Overview Bullets)',
                      hint: 'e.g., Qira\'at & Arabic Speech Competition',
                      controller: _highlightInputCtrl,
                      items: _highlights,
                      onAdd: _addHighlight,
                      onRemove: (idx) => setState(() => _highlights.removeAt(idx)),
                    ),

                    const SizedBox(height: 18),

                    // ─── 5. SCHEDULE / PROGRAMS BULLET LIST ─────────────────
                    _buildBulletListEditor(
                      title: 'Schedule / Programs List',
                      hint: 'e.g., 09:30 AM • Inaugural Session & Dua',
                      controller: _scheduleInputCtrl,
                      items: _scheduleItems,
                      onAdd: _addScheduleItem,
                      onRemove: (idx) => setState(() => _scheduleItems.removeAt(idx)),
                    ),

                    const SizedBox(height: 24),

                    if (_uploadProgressText != null) ...[
                      Row(
                        children: [
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: _forestGreen),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _uploadProgressText!,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _forestGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Submit Button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _saveEvent,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _forestGreen,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: Text(
                          widget.existing == null ? 'Publish Event' : 'Save Changes',
                          style: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.inter(fontSize: 13, color: AppTheme.textMuted),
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
              borderSide: const BorderSide(color: _forestGreen, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildBulletListEditor({
    required String title,
    required String hint,
    required TextEditingController controller,
    required List<String> items,
    required VoidCallback onAdd,
    required ValueChanged<int> onRemove,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                onSubmitted: (_) => onAdd(),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: GoogleFonts.inter(fontSize: 12.5, color: AppTheme.textMuted),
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
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: onAdd,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE8F5E9),
                foregroundColor: _forestGreen,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Icon(Icons.add_rounded, size: 20),
            ),
          ],
        ),
        if (items.isNotEmpty) ...[
          const SizedBox(height: 8),
          ...items.asMap().entries.map((entry) {
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAF7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: _forestGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      entry.value,
                      style: GoogleFonts.inter(fontSize: 12.5, color: AppTheme.textPrimary),
                    ),
                  ),
                  InkWell(
                    onTap: () => onRemove(entry.key),
                    child: const Icon(Icons.close_rounded, size: 17, color: AppTheme.danger),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}

class _PhotoThumbTile extends StatelessWidget {
  final Widget child;
  final VoidCallback? onRemove;

  const _PhotoThumbTile({
    required this.child,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 92,
      margin: const EdgeInsets.only(right: 10),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: child,
          ),
          if (onRemove != null)
            Positioned(
              top: 4,
              right: 4,
              child: InkWell(
                onTap: onRemove,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close_rounded, color: Colors.white, size: 14),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
