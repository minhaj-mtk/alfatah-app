import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/route_guard.dart';
import '../models/app_user.dart';
import '../providers/auth_provider.dart';
import 'admin/admin_shell_screen.dart';
import 'public/public_home_screen.dart';
import 'student/student_dashboard_screen.dart';
import 'teacher/teacher_shell_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const Color _bgColor = Color(0xFFF6F9F6);
  static const Color _forestGreen = Color(0xFF1D4314);
  static const Color _mutedSlate = Color(0xFF64748B);

  late final AnimationController _controller;
  late final Animation<double> _logoFadeAnimation;
  late final Animation<double> _logoScaleAnimation;
  late final Animation<double> _textFadeAnimation;
  late final Animation<Offset> _textSlideAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    final logoCurve = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.75, curve: Curves.easeOutCubic),
    );
    _logoFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(logoCurve);
    _logoScaleAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(logoCurve);

    final textCurve = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 1.0, curve: Curves.easeOutCubic),
    );
    _textFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(textCurve);
    _textSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(textCurve);

    _controller.forward();
    _resolveSessionAndNavigate();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _resolveSessionAndNavigate() async {
    final minDisplayFuture = Future<void>.delayed(const Duration(milliseconds: 2000));
    final destinationFuture = _determineDestination();

    final results = await Future.wait<dynamic>([
      minDisplayFuture,
      destinationFuture,
    ]);

    if (!mounted) return;

    final Widget destination = results[1] as Widget;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, __, ___) => destination,
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            ),
            child: child,
          );
        },
      ),
    );
  }

  Future<Widget> _determineDestination() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);

      if (authProvider.currentUser != null) {
        return _buildRoleDashboard(authProvider.currentUser!);
      }

      User? firebaseUser;
      try {
        firebaseUser = FirebaseAuth.instance.currentUser ??
            await FirebaseAuth.instance
                .authStateChanges()
                .first
                .timeout(const Duration(seconds: 2));
      } catch (_) {
        try {
          firebaseUser = FirebaseAuth.instance.currentUser;
        } catch (_) {}
      }

      if (firebaseUser != null) {
        final user = await authProvider
            .ensureProfileLoaded(firebaseUser)
            .timeout(const Duration(seconds: 4), onTimeout: () => authProvider.currentUser);
        if (user != null) {
          return _buildRoleDashboard(user);
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Splash session check note: $e');
      }
    }

    return const PublicHomeScreen();
  }

  Widget _buildRoleDashboard(AppUser user) {
    if (user.isStudent) {
      return StudentDashboardScreen(student: user.studentProfile);
    }
    if (user.isAdmin) {
      return const AdminShellScreen(
        initialIndex: 0,
        activeRoute: AppRoutes.adminDashboard,
      );
    }
    return const TeacherShellScreen(initialIndex: 0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: Column(
            children: [
              const Spacer(),

              // ─── CENTER LOGO & BRAND TYPOGRAPHY ───────────────────────────
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FadeTransition(
                    opacity: _logoFadeAnimation,
                    child: ScaleTransition(
                      scale: _logoScaleAnimation,
                      child: Container(
                        width: 96,
                        height: 96,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: const Color(0xFFE2ECE2),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _forestGreen.withValues(alpha: 0.10),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assets/images/logo_icon.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.mosque_rounded,
                            color: _forestGreen,
                            size: 48,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 22),

                  FadeTransition(
                    opacity: _textFadeAnimation,
                    child: SlideTransition(
                      position: _textSlideAnimation,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Al Fatah',
                              style: GoogleFonts.outfit(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: _forestGreen,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Masjidul Fatah, Pulamanthole',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: _mutedSlate,
                                letterSpacing: 0.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const Spacer(),

              // ─── BOTTOM SUBTLE LOADER ─────────────────────────────────────
              const Padding(
                padding: EdgeInsets.only(bottom: 36),
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: _forestGreen,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
