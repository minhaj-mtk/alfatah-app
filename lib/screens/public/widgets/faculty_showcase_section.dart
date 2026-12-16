import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../../../core/app_theme.dart';
import '../../../core/constants.dart';
import '../../../core/responsive_utils.dart';
import '../../../models/faculty_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../utils/cloudinary_utils.dart';
import '../../../widgets/mudarris_profile_sheet.dart';
import '../utils/public_link_utils.dart';

class FacultyShowcaseSection extends StatelessWidget {
  final VoidCallback? onManageFacultyTap;
  final bool? isAdmin;

  const FacultyShowcaseSection({
    super.key,
    this.onManageFacultyTap,
    this.isAdmin,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = ResponsiveUtils.isMobile(width);
    final isSmall = ResponsiveUtils.isSmallMobile(width);
    
    bool adminMode = isAdmin ?? false;
    if (isAdmin == null) {
      try {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        adminMode = authProvider.currentUser?.isAdmin ?? false;
      } catch (_) {
        adminMode = false;
      }
    }

    return Container(
      width: double.infinity,
      color: AppTheme.softBg,
      padding: EdgeInsets.symmetric(
        horizontal: isSmall ? 16 : (isMobile ? 20 : 40),
        vertical: isSmall ? 40 : 64,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // ==================== SECTION PILL & TITLE ====================
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.mintAccent,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppTheme.forestGreen.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.supervised_user_circle_rounded,
                      size: 15,
                      color: AppTheme.forestGreen,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'ESTEEMED MUDARRIS FACULTY',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.forestGreen,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              Text(
                'Faculty & Mudarris Showcase',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: isSmall ? 26 : (isMobile ? 30 : 36),
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'هيئة التدريس والمشايخ الكرام',
                style: GoogleFonts.amiri(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.forestGreen,
                ),
              ),

              const SizedBox(height: 12),

              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Text(
                  'Guided by senior Islamic jurists and accomplished educators committed to imparting classical scholarship and character mentorship.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: AppTheme.textSecondary,
                    height: 1.5,
                  ),
                ),
              ),

              // Admin quick action button if logged in
              if (adminMode) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: onManageFacultyTap,
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text('Manage Faculty (Admin Console)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.forestGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],

              const SizedBox(height: 40),

              // ==================== STREAMBUILDER FROM FIRESTORE ====================
              StreamBuilder<QuerySnapshot>(
                stream: _safeStream(AppConstants.facultyCollection),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return _buildFacultyLoadingShimmer();
                  }

                  List<FacultyModel> facultyList = [];
                  if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
                    facultyList = snapshot.data!.docs
                        .map((doc) => FacultyModel.fromMap(
                              doc.data() as Map<String, dynamic>,
                              doc.id,
                            ))
                        .where((f) => f.isActive)
                        .toList();
                    facultyList.sort((a, b) => a.order.compareTo(b.order));
                  }

                  // Show clean empty state until real Mudarris profiles are added
                  if (facultyList.isEmpty) {
                    return _buildEmptyFacultyNotice(adminMode);
                  }

                  return _buildFacultyGrid(context, facultyList, isMobile);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Stream<QuerySnapshot>? _safeStream(String collectionName) {
    try {
      return FirebaseFirestore.instance.collection(collectionName).snapshots();
    } catch (_) {
      return null;
    }
  }

  Widget _buildFacultyGrid(
    BuildContext context,
    List<FacultyModel> facultyList,
    bool isMobile,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 950
            ? 3
            : (constraints.maxWidth > 650 ? 2 : 1);

        if (crossAxisCount == 1) {
          return Column(
            children: facultyList
                .map((f) => Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: _FacultyCard(faculty: f),
                    ))
                .toList(),
          );
        }

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 20,
            mainAxisSpacing: 20,
            childAspectRatio: crossAxisCount == 3 ? 0.78 : 0.85,
          ),
          itemCount: facultyList.length,
          itemBuilder: (context, index) {
            return _FacultyCard(faculty: facultyList[index]);
          },
        );
      },
    );
  }

  Widget _buildEmptyFacultyNotice(bool adminMode) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: AppTheme.mintAccent,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.school_outlined,
              size: 30,
              color: AppTheme.forestGreen,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Faculty profiles will be updated soon',
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Mudarris profiles added by the administration will appear here.',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppTheme.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          if (adminMode && onManageFacultyTap != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onManageFacultyTap,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Mudarris Profile'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.forestGreen,
                side: const BorderSide(color: AppTheme.forestGreen),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFacultyLoadingShimmer() {
    return Container(
      height: 280,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.forestGreen),
        ),
      ),
    );
  }
}

class _FacultyCard extends StatelessWidget {
  final FacultyModel faculty;

  const _FacultyCard({required this.faculty});

  @override
  Widget build(BuildContext context) {
    final hasPhoto = faculty.photoUrl != null && faculty.photoUrl!.trim().isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.forestGreen.withValues(alpha: 0.16),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => MudarrisProfileSheet.show(context, faculty: faculty),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ==================== AVATAR & DESIGNATION ROW ====================
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Mudarris Avatar
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.mintAccent,
                  border: Border.all(
                    color: AppTheme.forestGreen.withValues(alpha: 0.3),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.forestGreen.withValues(alpha: 0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: hasPhoto
                      ? Image.network(
                          optimizeCloudinaryUrl(faculty.photoUrl!, width: 300),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              _buildFallbackAvatar(),
                        )
                      : _buildFallbackAvatar(),
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Designation pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.forestGreen,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        faculty.designation,
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Mudarris Name
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            faculty.name,
                            style: GoogleFonts.outfit(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimary,
                              height: 1.2,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified_rounded,
                          size: 16,
                          color: AppTheme.forestGreen,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Qualification & Specialization
          if (faculty.qualification.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.softBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.school_outlined, size: 14, color: AppTheme.forestGreen),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      faculty.qualification,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],

          if (faculty.specialization.isNotEmpty) ...[
            Text(
              faculty.specialization,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.forestGreen,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
          ],

          // Bio snippet
          Expanded(
            child: Text(
              faculty.bio.isNotEmpty
                  ? faculty.bio
                  : 'Experienced Islamic faculty mentoring students in Quran, Fiqh, and contemporary leadership.',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppTheme.textSecondary,
                height: 1.5,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 4,
            ),
          ),

          const SizedBox(height: 14),

          // Contact & Inquiry Actions
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    final phone = faculty.phone.isNotEmpty ? faculty.phone : AppConstants.contactPhone;
                    PublicLinkUtils.openWhatsApp(context, phone);
                  },
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15, color: Color(0xFF25D366)),
                  label: Text(
                    'WhatsApp',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                onPressed: () {
                  final phone = faculty.phone.isNotEmpty ? faculty.phone : AppConstants.contactPhone;
                  PublicLinkUtils.callPhone(context, phone);
                },
                icon: const Icon(Icons.phone_outlined, size: 18),
                color: AppTheme.forestGreen,
                style: IconButton.styleFrom(
                  backgroundColor: AppTheme.mintAccent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                tooltip: 'Call Instructor Office',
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

  Widget _buildFallbackAvatar() {
    return Container(
      color: AppTheme.mintAccent,
      child: Center(
        child: Text(
          faculty.name.isNotEmpty
              ? faculty.name.replaceAll('Usthad ', '').substring(0, 1).toUpperCase()
              : 'U',
          style: GoogleFonts.outfit(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: AppTheme.forestGreen,
          ),
        ),
      ),
    );
  }
}
