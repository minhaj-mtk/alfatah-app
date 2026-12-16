import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'firebase_options.dart';
import 'core/app_theme.dart';
import 'core/constants.dart';
import 'core/route_guard.dart';
import 'providers/auth_provider.dart';
import 'providers/academic_provider.dart';
import 'providers/attendance_provider.dart';
import 'providers/mark_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/public/public_home_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/admin/teachers_screen.dart';
import 'screens/admin/batches_screen.dart';
import 'screens/admin/admin_marks_screen.dart';
import 'screens/admin/attendance_reports_screen.dart';
import 'screens/admin/admin_events_screen.dart';
import 'screens/admin/admin_achievements_screen.dart';
import 'screens/admin/settings_screen.dart';
import 'screens/admin/student_detail_screen.dart';
import 'screens/admin/admin_shell_screen.dart';
import 'screens/shared/daily_report_screen.dart';
import 'screens/shared/projects_screen.dart';
import 'screens/teacher/teacher_attendance_screen.dart';
import 'screens/teacher/teacher_batches_screen.dart';
import 'screens/teacher/teacher_marks_screen.dart';
import 'screens/teacher/teacher_shell_screen.dart';
import 'screens/student/student_dashboard_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (kIsWeb) {
      try {
        await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Auth persistence note: $e');
        }
      }
    }
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Firebase initialization note: $e');
    }
  }

  runApp(const AcademicManagementApp());
}

class AcademicManagementApp extends StatelessWidget {
  const AcademicManagementApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => AcademicProvider()),
        ChangeNotifierProvider(create: (_) => AttendanceProvider()),
        ChangeNotifierProvider(create: (_) => MarkProvider()),
      ],
      child: Consumer<AuthProvider>(
        builder: (context, authProvider, _) {
          return MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.lightTheme,
            themeMode: ThemeMode.light,
            home: const SplashScreen(),
            routes: {
              AppRoutes.home: (context) => const PublicHomeScreen(),
              AppRoutes.publicLanding: (context) => const PublicHomeScreen(isAdminPreview: true),
              AppRoutes.login: (context) => const LoginScreen(),
              AppRoutes.adminDashboard: (context) => const AdminShellScreen(initialIndex: 0, activeRoute: AppRoutes.adminDashboard),
              AppRoutes.adminTeachers: (context) => const TeachersScreen(),
              AppRoutes.adminBatches: (context) => const BatchesScreen(),
              AppRoutes.adminStudents: (context) => const AdminShellScreen(initialIndex: 3, activeRoute: AppRoutes.adminStudents),
              AppRoutes.adminClasses: (context) => const AdminShellScreen(initialIndex: 1, activeRoute: AppRoutes.adminClasses),
              AppRoutes.adminAttendance: (context) => const AdminShellScreen(initialIndex: 2, activeRoute: AppRoutes.adminAttendance),
              AppRoutes.adminMarks: (context) => const AdminMarksScreen(),
              AppRoutes.adminReports: (context) => const AttendanceReportsScreen(),
              AppRoutes.adminEvents: (context) => const AdminEventsScreen(),
              AppRoutes.adminAchievements: (context) => const AdminAchievementsScreen(),
              AppRoutes.adminDailyReport: (context) => const DailyReportScreen(isAdminMode: true),
              AppRoutes.adminProjects: (context) => const ProjectsScreen(isAdminMode: true),
              AppRoutes.adminSettings: (context) => const SettingsScreen(),
              AppRoutes.studentDetail: (context) => const StudentDetailScreen(),
              AppRoutes.studentProfile: (context) => const StudentDetailScreen(),
              AppRoutes.teacherDashboard: (context) => const TeacherShellScreen(initialIndex: 0),
              AppRoutes.teacherClasses: (context) => const TeacherShellScreen(initialIndex: 1),
              AppRoutes.teacherAttendance: (context) => const TeacherAttendanceScreen(),
              AppRoutes.teacherMarks: (context) => authProvider.currentUser?.isAdmin == true
                  ? const TeacherMarksScreen(isAdminMode: true)
                  : const TeacherShellScreen(initialIndex: 2),
              AppRoutes.teacherStudents: (context) => const TeacherShellScreen(initialIndex: 3),
              AppRoutes.teacherBatches: (context) => const TeacherBatchesScreen(),
              AppRoutes.teacherDailyReport: (context) => authProvider.currentUser?.isAdmin == true
                  ? const DailyReportScreen(isAdminMode: true)
                  : const DailyReportScreen(isAdminMode: false),
              AppRoutes.teacherProjects: (context) => authProvider.currentUser?.isAdmin == true
                  ? const ProjectsScreen(isAdminMode: true)
                  : const ProjectsScreen(isAdminMode: false),
              AppRoutes.studentDashboard: (context) => const StudentDashboardScreen(),
            },
          );
        },
      ),
    );
  }
}
