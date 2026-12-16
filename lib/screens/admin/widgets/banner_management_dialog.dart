import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/app_theme.dart';
import '../../../models/hero_banner_model.dart';
import '../../../services/hero_banner_service.dart';
import '../../../widgets/custom_text_field.dart';

/// Admin modal for uploading banner videos via the Vercel serverless upload API
/// (stored on GitHub and delivered via jsDelivr CDN) or adding direct video /
/// YouTube links into the Firestore `hero_banners` collection.
class BannerManagementDialog extends StatefulWidget {
  const BannerManagementDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const BannerManagementDialog(),
    );
  }

  @override
  State<BannerManagementDialog> createState() => _BannerManagementDialogState();
}

class _BannerManagementDialogState extends State<BannerManagementDialog> {
  final HeroBannerService _service = HeroBannerService();
  late final Stream<List<HeroBannerModel>> _bannersStream;
  bool _isImportingDefaults = false;

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintAccent = Color(0xFFE8F5E9);

  @override
  void initState() {
    super.initState();
    _bannersStream = _service.streamBanners();
  }

  Future<void> _openEditor({
    HeroBannerModel? existing,
    required int nextOrder,
    bool startWithUpload = true,
  }) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _BannerSlideEditorDialog(
        service: _service,
        existing: existing,
        defaultOrder: nextOrder,
        startWithUpload: existing == null ? startWithUpload : false,
      ),
    );
  }

  Future<void> _toggleActive(HeroBannerModel banner, bool value) async {
    try {
      await _service.updateBanner(banner.copyWith(isActive: value));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update slide status: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  Future<void> _confirmDelete(HeroBannerModel banner) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Remove Banner Slide?',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Remove "${banner.title.isNotEmpty ? banner.title : banner.sourceLabel}" from the landing page carousel?',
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
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _service.deleteBanner(banner.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Banner slide removed.'),
              backgroundColor: _forestGreen,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error deleting banner: $e'),
              backgroundColor: AppTheme.danger,
            ),
          );
        }
      }
    }
  }

  Future<void> _importBuiltInPlaylist() async {
    if (_isImportingDefaults) return;
    setState(() => _isImportingDefaults = true);
    try {
      final now = DateTime.now();
      const presets = [
        (
          badge: 'ADMISSIONS 2026-27',
          title: 'AL FATAH INTEGRATED DARS',
          subtitle: 'Masjidul Fatah, Pulamanthole',
        ),
        (
          badge: 'SCHOLARLY MENTORSHIP',
          title: 'Senior Mudarris Faculty Guidance',
          subtitle:
              'Accomplished Islamic scholars with personal moral tarbiyah.',
        ),
        (
          badge: 'OUR VISION & MISSION',
          title: 'Harmonizing Deen & Modern Education',
          subtitle:
              'Nurturing morally grounded scholars with academic excellence.',
        ),
        (
          badge: 'CAMPUS SHOWCASE',
          title: 'Al Fatah Academic Campus',
          subtitle: 'Research Centre, Library & Integrated Classrooms',
        ),
      ];
      for (int i = 0; i < HeroBannerService.defaultBuiltInVideoUrls.length; i++) {
        final meta = presets[i];
        await _service.addBanner(
          HeroBannerModel(
            id: '',
            badge: meta.badge,
            title: meta.title,
            subtitle: meta.subtitle,
            videoUrl: HeroBannerService.defaultBuiltInVideoUrls[i],
            order: i + 1,
            isActive: true,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Imported 4 default showcase videos into Firestore.'),
            backgroundColor: _forestGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to import defaults: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isImportingDefaults = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final isMobile = screen.width < 600;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: 20,
      ),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 680,
          maxHeight: screen.height * 0.88,
        ),
        child: StreamBuilder<List<HeroBannerModel>>(
          stream: _bannersStream,
          builder: (context, snapshot) {
            final banners = snapshot.data ?? const <HeroBannerModel>[];
            final nextOrder = banners.isEmpty
                ? 1
                : banners
                        .map((b) => b.order)
                        .reduce((a, b) => a > b ? a : b) +
                    1;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ─── HEADER ──────────────────────────────────────────────
                Container(
                  padding: EdgeInsets.fromLTRB(
                    isMobile ? 16 : 22,
                    16,
                    12,
                    14,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: AppTheme.borderLight),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _mintAccent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.video_collection_rounded,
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
                              'Banner / Media Manager',
                              style: GoogleFonts.outfit(
                                fontSize: isMobile ? 17 : 19,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              'Upload compressed MP4 clips or link videos for the Public Landing Page',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppTheme.textSecondary,
                        ),
                        tooltip: 'Close',
                      ),
                    ],
                  ),
                ),

                // ─── QUICK ACTION BAR ────────────────────────────────────
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    isMobile ? 14 : 22,
                    14,
                    isMobile ? 14 : 22,
                    8,
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _openEditor(
                          nextOrder: nextOrder,
                          startWithUpload: true,
                        ),
                        icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                        label: const Text('Upload Banner Video'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _forestGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _openEditor(
                          nextOrder: nextOrder,
                          startWithUpload: false,
                        ),
                        icon: const Icon(Icons.link_rounded, size: 18),
                        label: const Text('Paste Video / YouTube Link'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _forestGreen,
                          side: const BorderSide(color: _forestGreen),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // ─── BODY ────────────────────────────────────────────────
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      isMobile ? 14 : 22,
                      8,
                      isMobile ? 14 : 22,
                      20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (snapshot.connectionState == ConnectionState.waiting)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 36),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: _forestGreen,
                              ),
                            ),
                          )
                        else if (snapshot.hasError)
                          _InfoCard(
                            icon: Icons.error_outline_rounded,
                            color: AppTheme.danger,
                            title: 'Could not load hero banners',
                            message: '${snapshot.error}',
                          )
                        else if (banners.isEmpty) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: const BoxDecoration(
                                    color: _mintAccent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.movie_creation_outlined,
                                    color: _forestGreen,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Using 4 Built-in Showcase Videos',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.outfit(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Upload a compressed 5–15s MP4 clip (max 20 MB) or paste a direct video / YouTube link above to customize the landing page hero carousel immediately.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    color: AppTheme.textSecondary,
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextButton.icon(
                                  onPressed: _isImportingDefaults
                                      ? null
                                      : _importBuiltInPlaylist,
                                  icon: _isImportingDefaults
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: _forestGreen,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.playlist_add_rounded,
                                          size: 18,
                                        ),
                                  label: Text(
                                    _isImportingDefaults
                                        ? 'Importing built-in videos...'
                                        : 'Import Built-in 4 Videos to Edit',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              'Configured Slides (${banners.length})',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                          ...banners.map(
                            (banner) => _BannerSlideCard(
                              banner: banner,
                              onToggleActive: (v) => _toggleActive(banner, v),
                              onEdit: () => _openEditor(
                                existing: banner,
                                nextOrder: banner.order,
                                startWithUpload: false,
                              ),
                              onDelete: () => _confirmDelete(banner),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BannerSlideCard extends StatelessWidget {
  final HeroBannerModel banner;
  final ValueChanged<bool> onToggleActive;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _BannerSlideCard({
    required this.banner,
    required this.onToggleActive,
    required this.onEdit,
    required this.onDelete,
  });

  static const Color _forestGreen = Color(0xFF1D4314);

  @override
  Widget build(BuildContext context) {
    final badgeColor = banner.isJsDelivr
        ? const Color(0xFF047857)
        : (banner.isYouTube
            ? const Color(0xFFB91C1C)
            : const Color(0xFF1D4ED8));

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: banner.isActive ? Colors.white : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: banner.isActive
              ? _forestGreen.withValues(alpha: 0.22)
              : AppTheme.borderLight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '#${banner.order}',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: _forestGreen,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  banner.sourceLabel,
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: badgeColor,
                  ),
                ),
              ),
              const Spacer(),
              Switch.adaptive(
                value: banner.isActive,
                activeTrackColor: _forestGreen,
                onChanged: onToggleActive,
              ),
              IconButton(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 19),
                color: AppTheme.textSecondary,
                tooltip: 'Edit Slide',
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 19),
                color: AppTheme.danger,
                tooltip: 'Delete Slide',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (banner.title.isNotEmpty)
            Text(
              banner.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.outfit(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimary,
              ),
            ),
          if (banner.subtitle.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                banner.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.link_rounded,
                  size: 14,
                  color: AppTheme.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    banner.videoUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: banner.videoUrl));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Video URL copied to clipboard.'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  child: const Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(
                      Icons.copy_rounded,
                      size: 14,
                      color: _forestGreen,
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
}

class _BannerSlideEditorDialog extends StatefulWidget {
  final HeroBannerService service;
  final HeroBannerModel? existing;
  final int defaultOrder;
  final bool startWithUpload;

  const _BannerSlideEditorDialog({
    required this.service,
    required this.existing,
    required this.defaultOrder,
    required this.startWithUpload,
  });

  @override
  State<_BannerSlideEditorDialog> createState() =>
      _BannerSlideEditorDialogState();
}

class _BannerSlideEditorDialogState extends State<_BannerSlideEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _urlCtrl;
  late final TextEditingController _badgeCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _subtitleCtrl;
  late final TextEditingController _orderCtrl;

  late bool _uploadMode;
  bool _isActive = true;
  PickedBannerVideo? _pickedVideo;
  String? _pickError;

  bool _isBusy = false;
  double? _uploadProgress;
  String _statusMessage = '';

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintAccent = Color(0xFFE8F5E9);

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _uploadMode = widget.startWithUpload;
    _isActive = e?.isActive ?? true;
    _urlCtrl = TextEditingController(text: e?.videoUrl ?? '');
    _badgeCtrl = TextEditingController(
      text: e?.badge ?? 'AL FATAH INTEGRATED DARS',
    );
    _titleCtrl = TextEditingController(
      text: e?.title ?? 'AL FATAH\nINTEGRATED DARS',
    );
    _subtitleCtrl = TextEditingController(
      text: e?.subtitle ?? 'Masjidul Fatah, Pulamanthole',
    );
    _orderCtrl = TextEditingController(
      text: (e?.order ?? widget.defaultOrder).toString(),
    );
    _urlCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _badgeCtrl.dispose();
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _orderCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickVideo() async {
    setState(() => _pickError = null);
    try {
      final picked = await widget.service.pickVideo();
      if (picked != null && mounted) {
        setState(() {
          _pickedVideo = picked;
          _pickError = null;
        });
      }
    } on BannerVideoTooLargeException catch (e) {
      if (mounted) {
        setState(() {
          _pickedVideo = null;
          _pickError = e.toString();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _pickError = 'Could not pick video: $e');
      }
    }
  }

  Future<void> _handleSave() async {
    if (_uploadMode) {
      if (_pickedVideo == null && _urlCtrl.text.trim().isEmpty) {
        setState(() {
          _pickError =
              'Please choose a compressed MP4 clip (max 20 MB) or switch to "Paste Direct Video / YouTube Link".';
        });
        return;
      }
    } else {
      if (!_formKey.currentState!.validate()) return;
    }

    setState(() {
      _isBusy = true;
      _pickError = null;
      _uploadProgress = _uploadMode && _pickedVideo != null ? 0.05 : null;
      _statusMessage = _uploadMode && _pickedVideo != null
          ? 'Preparing video upload...'
          : 'Saving to Firestore...';
    });

    try {
      String finalUrl = _urlCtrl.text.trim();

      if (_uploadMode && _pickedVideo != null) {
        finalUrl = await widget.service.uploadBannerVideo(
          fileName: _pickedVideo!.fileName,
          bytes: _pickedVideo!.bytes,
          onProgress: (progress, status) {
            if (mounted) {
              setState(() {
                _uploadProgress = progress;
                _statusMessage = status;
              });
            }
          },
        );
        _urlCtrl.text = finalUrl;
      }

      if (mounted) {
        setState(() {
          _uploadProgress = null;
          _statusMessage = 'Saving banner to Firestore...';
        });
      }

      final now = DateTime.now();
      final existing = widget.existing;
      final parsedOrder =
          int.tryParse(_orderCtrl.text.trim()) ?? widget.defaultOrder;
      final badgeText = _badgeCtrl.text.trim().isNotEmpty
          ? _badgeCtrl.text.trim()
          : 'AL FATAH DARS';
      final titleText = _titleCtrl.text.trim().isNotEmpty
          ? _titleCtrl.text.trim()
          : 'AL FATAH INTEGRATED DARS';

      final model = HeroBannerModel(
        id: existing?.id ?? '',
        badge: badgeText,
        title: titleText,
        subtitle: _subtitleCtrl.text.trim(),
        videoUrl: finalUrl,
        order: parsedOrder,
        isActive: _isActive,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );

      if (existing == null) {
        await widget.service.addBanner(model);
      } else {
        await widget.service.updateBanner(model);
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              existing == null
                  ? 'Banner saved & live on Public Landing Page!'
                  : 'Banner slide updated!',
            ),
            backgroundColor: _forestGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _uploadProgress = null;
          _statusMessage = '';
          _pickError = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isEditing = widget.existing != null;
    final previewUrl = _urlCtrl.text.trim();
    final detectedYtId = HeroBannerModel.extractYouTubeId(previewUrl);

    return AlertDialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _mintAccent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isEditing ? Icons.edit_rounded : Icons.video_call_rounded,
              color: _forestGreen,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isEditing ? 'Edit Banner Slide' : 'Add Banner Video',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: (screenWidth - 48).clamp(280.0, 520.0),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ─── MODE SELECTOR ────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ModeTabButton(
                          selected: _uploadMode,
                          icon: Icons.cloud_upload_rounded,
                          label: 'Upload Banner Video',
                          onTap: _isBusy
                              ? null
                              : () => setState(() {
                                    _uploadMode = true;
                                    _pickError = null;
                                  }),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _ModeTabButton(
                          selected: !_uploadMode,
                          icon: Icons.link_rounded,
                          label: 'Paste Video / YouTube Link',
                          onTap: _isBusy
                              ? null
                              : () => setState(() {
                                    _uploadMode = false;
                                    _pickError = null;
                                  }),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // ─── UPLOAD MODE OR PASTE LINK MODE ───────────────────────
                if (_uploadMode) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _pickedVideo != null
                            ? _forestGreen.withValues(alpha: 0.45)
                            : AppTheme.borderLight,
                      ),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.video_file_outlined,
                          color: _forestGreen,
                          size: 32,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _pickedVideo != null
                              ? '${_pickedVideo!.fileName} (${_pickedVideo!.sizeMb.toStringAsFixed(2)} MB)'
                              : 'Select MP4 Banner Video (Max 20 MB)',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Recommended: compressed 5–15s MP4 clip. Uploads directly to GitHub CDN with muted loop.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _isBusy ? null : _pickVideo,
                          icon: const Icon(Icons.folder_open_rounded, size: 18),
                          label: Text(
                            _pickedVideo != null
                                ? 'Choose Another Video'
                                : 'Select Video File',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _forestGreen,
                            side: const BorderSide(color: _forestGreen),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  CustomTextField(
                    controller: _urlCtrl,
                    label: 'Paste Direct Video / YouTube Link',
                    hint: 'https://cdn.jsdelivr.net/... or https://youtu.be/...',
                    prefixIcon: Icons.link_rounded,
                    validator: (val) {
                      final trimmed = (val ?? '').trim();
                      if (trimmed.isEmpty) {
                        return 'Please enter a valid video or YouTube URL';
                      }
                      final uri = Uri.tryParse(trimmed);
                      if (uri == null ||
                          !uri.hasScheme ||
                          (!uri.isScheme('http') && !uri.isScheme('https'))) {
                        return 'Enter a valid http:// or https:// URL';
                      }
                      return null;
                    },
                  ),
                  if (previewUrl.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          Icon(
                            detectedYtId != null
                                ? Icons.play_circle_fill_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 14,
                            color: _forestGreen,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              detectedYtId != null
                                  ? 'Detected YouTube video ($detectedYtId)'
                                  : (previewUrl.contains('cdn.jsdelivr.net')
                                      ? 'Detected jsDelivr CDN MP4 URL'
                                      : 'Direct MP4 / streaming video URL'),
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _forestGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],

                if (_pickError != null) ...[
                  const SizedBox(height: 10),
                  _InfoCard(
                    icon: Icons.warning_amber_rounded,
                    color: AppTheme.danger,
                    title: 'Upload Notice',
                    message: _pickError!,
                  ),
                ],

                if (_isBusy) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _mintAccent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _forestGreen,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _statusMessage,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _forestGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: _uploadProgress,
                            minHeight: 6,
                            backgroundColor: Colors.white,
                            color: _forestGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 14),
                Text(
                  'Slide Overlay Details (Mobile Carousel & Playlist Order)',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: CustomTextField(
                        controller: _badgeCtrl,
                        label: 'Badge Label',
                        hint: 'e.g. ADMISSIONS 2026-27',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: CustomTextField(
                        controller: _orderCtrl,
                        label: 'Order',
                        hint: '1',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: _titleCtrl,
                  label: 'Headline Title',
                  hint: 'AL FATAH INTEGRATED DARS',
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: _subtitleCtrl,
                  label: 'Subtitle',
                  hint: 'Masjidul Fatah, Pulamanthole',
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Active on Public Landing Page',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  activeTrackColor: _forestGreen,
                  value: _isActive,
                  onChanged: _isBusy
                      ? null
                      : (v) => setState(() => _isActive = v),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isBusy ? null : () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: GoogleFonts.inter(color: AppTheme.textSecondary),
          ),
        ),
        ElevatedButton.icon(
          onPressed: _isBusy ? null : _handleSave,
          icon: Icon(
            _uploadMode
                ? Icons.cloud_upload_rounded
                : Icons.check_circle_outline_rounded,
            size: 18,
          ),
          label: Text(
            _uploadMode
                ? (isEditing ? 'Upload & Update' : 'Upload & Publish')
                : (isEditing ? 'Save Changes' : 'Save Banner Link'),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: _forestGreen,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _ModeTabButton({
    required this.selected,
    required this.icon,
    required this.label,
    this.onTap,
  });

  static const Color _forestGreen = Color(0xFF1D4314);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? _forestGreen : AppTheme.textSecondary,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? _forestGreen : AppTheme.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String message;

  const _InfoCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: AppTheme.textPrimary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
