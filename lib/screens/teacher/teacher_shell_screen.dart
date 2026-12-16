import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/academic_provider.dart';
import '../../models/teacher_model.dart';
import '../../core/route_guard.dart';
import '../../services/app_update_service.dart';
import 'widgets/teacher_glass_bottom_nav_bar.dart';
import 'widgets/teacher_header_bar.dart';
import 'teacher_dashboard_screen.dart';
import 'teacher_classes_screen.dart';
import 'teacher_marks_screen.dart';
import 'teacher_students_screen.dart';

class TeacherShellScreen extends StatefulWidget {
  final int initialIndex;
  final String? title;
  final String? activeRoute;
  final Widget? child;
  final bool? showBackButton;

  const TeacherShellScreen({
    super.key,
    this.initialIndex = 0,
    this.title,
    this.activeRoute,
    this.child,
    this.showBackButton,
  });

  @override
  State<TeacherShellScreen> createState() => _TeacherShellScreenState();
}

class _TeacherShellScreenState extends State<TeacherShellScreen> {
  late int _currentIndex;

  static const List<String> _tabTitles = [
    'Teacher Dashboard',
    'My Classes',
    'Student Marks',
    'All Students',
  ];

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _currentIndex = _resolveInitialIndex();
    _pages = [
      TeacherDashboardScreen(
        embedded: true,
        onNavigateTab: (index) {
          if (mounted) {
            setState(() {
              _currentIndex = index.clamp(0, 3);
            });
          }
        },
      ),
      const TeacherClassesScreen(embedded: true),
      const TeacherMarksScreen(embedded: true),
      const TeacherStudentsScreen(embedded: true),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppUpdateService.checkForUpdateIfNeeded(context);
      }
    });
  }

  int _resolveInitialIndex() {
    if (widget.activeRoute != null) {
      switch (widget.activeRoute) {
        case AppRoutes.teacherDashboard:
          return 0;
        case AppRoutes.teacherClasses:
          return 1;
        case AppRoutes.teacherMarks:
          return 2;
        case AppRoutes.teacherStudents:
          return 3;
      }
    }
    return widget.initialIndex.clamp(0, 3);
  }

  @override
  void didUpdateWidget(covariant TeacherShellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIndex != oldWidget.initialIndex || widget.activeRoute != oldWidget.activeRoute) {
      final newIndex = _resolveInitialIndex();
      if (newIndex != _currentIndex) {
        setState(() {
          _currentIndex = newIndex;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDetailView = widget.child != null;
    final currentTitle = widget.title ?? _tabTitles[_currentIndex];

    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final firebaseUid = FirebaseAuth.instance.currentUser?.uid;
    final effectiveUid = (firebaseUid != null && firebaseUid.isNotEmpty)
        ? firebaseUid
        : (user?.uid ?? '');
    final effectiveEmail = (FirebaseAuth.instance.currentUser?.email ?? user?.email ?? '').toLowerCase().trim();

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('teachers').snapshots(),
      builder: (context, snapshot) {
        String? teacherPhotoUrl = user?.photoUrl;

        if (snapshot.hasData && snapshot.data != null) {
          for (final doc in snapshot.data!.docs) {
            final data = doc.data();
            final docId = doc.id;
            final authUid = (data['authUid'] ?? '').toString();
            final email = (data['email'] ?? '').toString().toLowerCase().trim();

            final matchesUid = effectiveUid.isNotEmpty && (docId == effectiveUid || authUid == effectiveUid);
            final matchesEmail = effectiveEmail.isNotEmpty && email == effectiveEmail;

            if (matchesUid || matchesEmail) {
              final photo = (data['photoUrl'] ?? data['photoURL'])?.toString();
              if (photo != null && photo.trim().isNotEmpty) {
                teacherPhotoUrl = photo.trim();
                break;
              }
            }
          }
        }

        // Fallback: check AcademicProvider
        if (teacherPhotoUrl == null || teacherPhotoUrl.isEmpty) {
          try {
            final academic = Provider.of<AcademicProvider>(context, listen: false);
            final t = academic.teachers.firstWhere(
              (t) =>
                  (effectiveUid.isNotEmpty && (t.teacherId == effectiveUid || t.authUid == effectiveUid)) ||
                  (effectiveEmail.isNotEmpty && t.email.toLowerCase().trim() == effectiveEmail),
              orElse: () => TeacherModel(
                teacherId: '',
                name: '',
                email: '',
                authUid: '',
                createdAt: DateTime.now(),
              ),
            );
            if (t.photoUrl != null && t.photoUrl!.isNotEmpty) {
              teacherPhotoUrl = t.photoUrl;
            }
          } catch (_) {}
        }

        final showBottomBar = !isDetailView ||
            (widget.activeRoute != null &&
                [
                  AppRoutes.teacherDashboard,
                  AppRoutes.teacherClasses,
                  AppRoutes.teacherMarks,
                  AppRoutes.teacherStudents,
                  AppRoutes.teacherBatches,
                  AppRoutes.teacherDailyReport,
                  AppRoutes.teacherProjects,
                ].contains(widget.activeRoute));

        return Scaffold(
          backgroundColor: const Color(0xFFF4F7F2),
          extendBody: true,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                TeacherHeaderBar(
                  title: currentTitle,
                  photoUrl: teacherPhotoUrl,
                  showBackButton: widget.showBackButton ?? (isDetailView && Navigator.canPop(context)),
                ),
                Expanded(
                  child: isDetailView && widget.child != null
                      ? widget.child!
                      : IndexedStack(
                          index: _currentIndex,
                          children: _pages,
                        ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: showBottomBar
              ? TeacherGlassBottomNavBar(
                  currentIndex: _currentIndex,
                  onTap: (index) {
                    if (isDetailView) {
                      switch (index) {
                        case 0:
                          Navigator.pushReplacementNamed(context, AppRoutes.teacherDashboard);
                          break;
                        case 1:
                          Navigator.pushReplacementNamed(context, AppRoutes.teacherClasses);
                          break;
                        case 2:
                          Navigator.pushReplacementNamed(context, AppRoutes.teacherMarks);
                          break;
                        case 3:
                          Navigator.pushReplacementNamed(context, AppRoutes.teacherStudents);
                          break;
                      }
                    } else {
                      setState(() {
                        _currentIndex = index;
                      });
                    }
                  },
                )
              : null,
        );
      },
    );
  }
}
