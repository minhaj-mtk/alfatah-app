import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/student_achievement_model.dart';
import '../../services/firestore_service.dart';
import '../../widgets/student_achievements_section.dart';

/// Full vertical list/grid gallery view of all Student Achievements
/// launched when tapping "View All >" from the Public Landing Page.
class StudentAchievementsGalleryScreen extends StatefulWidget {
  const StudentAchievementsGalleryScreen({super.key});

  @override
  State<StudentAchievementsGalleryScreen> createState() =>
      _StudentAchievementsGalleryScreenState();
}

class _StudentAchievementsGalleryScreenState
    extends State<StudentAchievementsGalleryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'ALL';

  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mintBg = Color(0xFFE8F5E9);

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _mintBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(
                Icons.emoji_events_rounded,
                color: _forestGreen,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Student Achievements',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: const Color(0xFFE2E8F0), height: 1),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            children: [
              // Search & Filter Controls
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (val) => setState(
                        () => _searchQuery = val.trim().toLowerCase(),
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search student, award, batch, or year...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide:
                              const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Achievements Grid / List & Dynamic Category Filters
              Expanded(
                child: StreamBuilder<List<StudentAchievement>>(
                  stream: FirestoreService().streamAchievements(),
                  builder: (context, snapshot) {
                    final all = snapshot.data ?? [];
                    final categories =
                        StudentAchievement.buildFilterCategories(all);
                    final activeCategory =
                        categories.contains(_selectedCategory)
                            ? _selectedCategory
                            : 'ALL';

                    Widget buildFilterRow() {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: categories.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, idx) {
                              final cat = categories[idx];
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
                                      : const Color(0xFF475569),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                  side: BorderSide(
                                    color: isSelected
                                        ? _forestGreen
                                        : const Color(0xFFE2E8F0),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    }

                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return Column(
                        children: [
                          buildFilterRow(),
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

                    final filtered = all.where((a) {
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

                    Widget listArea;
                    if (filtered.isEmpty) {
                      listArea = Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border:
                                  Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircleAvatar(
                                  radius: 26,
                                  backgroundColor: _mintBg,
                                  child: Icon(
                                    Icons.emoji_events_rounded,
                                    color: _forestGreen,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  all.isEmpty
                                      ? 'No Student Achievements Yet'
                                      : 'No Matching Achievements',
                                  style: GoogleFonts.outfit(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  all.isEmpty
                                      ? 'Published achievements will appear here soon.'
                                      : 'Try adjusting your search or category filter.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    } else {
                      listArea = LayoutBuilder(
                        builder: (context, constraints) {
                          final w = constraints.maxWidth;
                          if (w >= 680) {
                            final cols = w >= 1000 ? 3 : 2;
                            final textScale = MediaQuery.textScalerOf(context)
                                .scale(1.0)
                                .clamp(1.0, 1.35);
                            final cardExtent = 190.0 + (202.0 * textScale);
                            return GridView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: cols,
                                crossAxisSpacing: 16,
                                mainAxisSpacing: 16,
                                mainAxisExtent: cardExtent,
                              ),
                              itemCount: filtered.length,
                              itemBuilder: (context, idx) {
                                return StudentAchievementCard(
                                  achievement: filtered[idx],
                                  fixedHeight: cardExtent,
                                  isFocused: true,
                                );
                              },
                            );
                          }

                          return ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 16),
                            itemBuilder: (context, idx) {
                              return StudentAchievementCard(
                                achievement: filtered[idx],
                                isFocused: true,
                              );
                            },
                          );
                        },
                      );
                    }

                    return Column(
                      children: [
                        buildFilterRow(),
                        Expanded(child: listArea),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
