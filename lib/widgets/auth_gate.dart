import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/route_guard.dart';
import '../models/app_user.dart';
import '../providers/auth_provider.dart';
import '../screens/public/public_home_screen.dart';
import '../screens/admin/admin_shell_screen.dart';
import '../screens/teacher/teacher_shell_screen.dart';
import '../screens/student/student_dashboard_screen.dart';
import 'app_logo.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // 1. Loading / Waiting State: Clean splash screen with App Theme
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _AuthLoadingSplashScreen();
        }

        // 2. Active User Session Exists
        if (snapshot.hasData && snapshot.data != null) {
          final firebaseUser = snapshot.data!;
          final authProvider = Provider.of<AuthProvider>(context, listen: false);

          // Fast path: profile already loaded into state
          if (authProvider.currentUser != null) {
            return _buildRoleBasedDashboard(authProvider.currentUser!);
          }

          // Slow path: fetch profile using authenticated UID from Firestore
          return FutureBuilder<AppUser?>(
            future: authProvider.ensureProfileLoaded(firebaseUser),
            builder: (context, profileSnap) {
              if (profileSnap.connectionState == ConnectionState.waiting) {
                return const _AuthLoadingSplashScreen();
              }

              final user = profileSnap.data ?? authProvider.currentUser;
              if (user != null) {
                return _buildRoleBasedDashboard(user);
              }

              // Fallback if profile could not be loaded
              return const PublicHomeScreen();
            },
          );
        }

        // 3. User is null (not authenticated or logged out)
        return const PublicHomeScreen();
      },
    );
  }

  Widget _buildRoleBasedDashboard(AppUser user) {
    if (user.isStudent) {
      return StudentDashboardScreen(student: user.studentProfile);
    }
    if (user.isAdmin) {
      return const AdminShellScreen(initialIndex: 0, activeRoute: AppRoutes.adminDashboard);
    }
    return const TeacherShellScreen(initialIndex: 0);
  }
}

class _AuthLoadingSplashScreen extends StatelessWidget {
  const _AuthLoadingSplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFF8FAFC),
              Color(0xFFF1F5F9),
              Color(0xFFE8F5E9),
            ],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withValues(alpha: 0.15),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const AppLogo(height: 52, variant: LogoVariant.iconOnly),
              ),
              const SizedBox(height: 20),
              Text(
                AppConstants.arabicName,
                style: GoogleFonts.amiri(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppConstants.appFullName,
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 28),
              const SpinKitFadingCircle(
                color: AppTheme.primary,
                size: 32,
              ),
              const SizedBox(height: 14),
              Text(
                'Restoring session...',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
