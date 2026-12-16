import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../providers/auth_provider.dart';
import '../../models/student_model.dart';
import '../../services/firestore_service.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/app_logo.dart';
import '../../core/app_theme.dart';
import '../../core/constants.dart';
import '../../core/route_guard.dart';
import '../../core/responsive_utils.dart';

enum AuthRoleTab { teacherAdmin, student }

class LoginScreen extends StatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  // Role Tab Selection
  AuthRoleTab _selectedRole = AuthRoleTab.teacherAdmin;

  // Teacher / Admin Controllers
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocusNode = FocusNode();
  bool _obscurePassword = true;

  // Student Controllers
  final _firestoreService = FirestoreService();
  final _studentIdentifierController = TextEditingController();
  final _studentIdentifierFocusNode = FocusNode();
  final _studentDobController = TextEditingController();
  DateTime? _selectedStudentDob;
  List<StudentLookupEntry> _allStudentLookups = [];
  List<StudentLookupEntry> _filteredStudentLookups = [];
  String? _selectedStudentId;
  String? _selectedStudentName;
  bool _showStudentSuggestions = false;
  bool _isLoadingStudentLookups = false;
  bool _hasLoadedStudentLookups = false;

  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;
  Timer? _statusTimer;
  bool _isLoading = false;
  bool _isSuccess = false;
  bool _adminExists = true;
  String _loadingStatus = 'Authenticating...';

  @override
  void initState() {
    super.initState();
    _checkInitialAdminExists();
    _loadStudentLookups();
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -10.0).chain(CurveTween(curve: Curves.easeOut)), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -10.0, end: 10.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 10.0, end: -8.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -8.0, end: 8.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 8.0, end: -4.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -4.0, end: 0.0).chain(CurveTween(curve: Curves.easeIn)), weight: 1),
    ]).animate(_shakeController);
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _statusTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocusNode.dispose();
    _studentIdentifierController.dispose();
    _studentIdentifierFocusNode.dispose();
    _studentDobController.dispose();
    super.dispose();
  }

  Future<void> _pickStudentDob() async {
    if (_isLoading || _isSuccess) return;
    if (_showStudentSuggestions) {
      setState(() => _showStudentSuggestions = false);
    }
    FocusScope.of(context).unfocus();

    final now = DateTime.now();
    final initial = _selectedStudentDob ?? DateTime(now.year - 17, 1, 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1960),
      lastDate: now,
      helpText: 'Select Student Date of Birth',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.primary,
              onPrimary: Colors.white,
              onSurface: AppTheme.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedStudentDob = picked;
        _studentDobController.text = DateFormat('dd/MM/yyyy').format(picked);
      });
    }
  }

  void _handleTeacherLogin() async {
    if (_isLoading || _isSuccess) return;

    if (!_formKey.currentState!.validate()) {
      _shakeController.forward(from: 0.0);
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _isSuccess = false;
      _loadingStatus = 'Authenticating...';
    });

    _statusTimer?.cancel();
    _statusTimer = Timer(const Duration(milliseconds: 1300), () {
      if (mounted && _isLoading) {
        setState(() {
          _loadingStatus = 'Fetching your profile...';
        });
      }
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final success = await authProvider.login(
      _emailController.text.trim(),
      _passwordController.text,
    );

    _statusTimer?.cancel();

    if (!mounted) return;

    if (success) {
      setState(() {
        _isLoading = false;
        _isSuccess = true;
        _loadingStatus = 'Sign in successful! Redirecting...';
      });

      await Future.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;

      final user = authProvider.currentUser;
      if (user != null) {
        if (user.isAdmin) {
          Navigator.pushReplacementNamed(context, AppRoutes.adminDashboard);
        } else if (user.isTeacher) {
          Navigator.pushReplacementNamed(context, AppRoutes.teacherDashboard);
        }
      }
    } else {
      setState(() {
        _isLoading = false;
        _isSuccess = false;
      });

      _shakeController.forward(from: 0.0);

      final errorMsg = authProvider.errorMessage ?? 'Login failed. Please check your credentials.';
      _showErrorSnackBar(errorMsg);
    }
  }

  void _handleStudentLogin() async {
    if (_isLoading || _isSuccess) return;

    if (!_formKey.currentState!.validate()) {
      _shakeController.forward(from: 0.0);
      return;
    }

    if (_selectedStudentDob == null) {
      _shakeController.forward(from: 0.0);
      _showErrorSnackBar('Please select your Date of Birth');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _isSuccess = false;
      _loadingStatus = 'Verifying student details...';
    });

    _statusTimer?.cancel();
    _statusTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted && _isLoading) {
        setState(() {
          _loadingStatus = 'Matching Date of Birth...';
        });
      }
    });

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final success = await authProvider.loginStudent(
      identifier: _studentIdentifierController.text.trim(),
      dob: _selectedStudentDob!,
      studentId: _selectedStudentId,
    );

    _statusTimer?.cancel();
    if (!mounted) return;

    if (success) {
      setState(() {
        _isLoading = false;
        _isSuccess = true;
        _loadingStatus = 'Verified! Opening Student Dashboard...';
      });

      await Future.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;

      Navigator.pushReplacementNamed(context, AppRoutes.studentDashboard);
    } else {
      setState(() {
        _isLoading = false;
        _isSuccess = false;
      });

      _shakeController.forward(from: 0.0);

      final errorMsg = authProvider.errorMessage ?? 'Invalid student details or date of birth';
      _showErrorSnackBar(errorMsg);
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: AppTheme.danger,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _loadStudentLookups({bool forceRefresh = false}) async {
    if (_isLoadingStudentLookups) return;
    if (_hasLoadedStudentLookups && _allStudentLookups.isNotEmpty && !forceRefresh) {
      return;
    }
    if (mounted) {
      setState(() => _isLoadingStudentLookups = true);
    } else {
      _isLoadingStudentLookups = true;
    }
    try {
      final entries = await _firestoreService.fetchActiveStudentLookups();
      if (!mounted) return;
      setState(() {
        _allStudentLookups = entries;
        _hasLoadedStudentLookups = true;
        _isLoadingStudentLookups = false;
      });
      if (_selectedRole == AuthRoleTab.student &&
          _studentIdentifierController.text.trim().isNotEmpty &&
          _selectedStudentId == null) {
        _filterStudentSuggestions(_studentIdentifierController.text);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingStudentLookups = false);
      }
    }
  }

  void _onStudentIdentifierChanged(String value) {
    if (_selectedStudentName != null && value.trim() != _selectedStudentName) {
      _selectedStudentId = null;
      _selectedStudentName = null;
    }
    if (_allStudentLookups.isEmpty && !_isLoadingStudentLookups) {
      _loadStudentLookups(forceRefresh: true);
    }
    _filterStudentSuggestions(value);
  }

  void _filterStudentSuggestions(String value) {
    final q = value.trim().toLowerCase();
    if (q.isEmpty || _selectedStudentId != null) {
      if (_showStudentSuggestions || _filteredStudentLookups.isNotEmpty) {
        setState(() {
          _filteredStudentLookups = [];
          _showStudentSuggestions = false;
        });
      }
      return;
    }

    final startsWithMatches = <StudentLookupEntry>[];
    final containsMatches = <StudentLookupEntry>[];
    for (final entry in _allStudentLookups) {
      final lowerName = entry.name.toLowerCase();
      if (lowerName.startsWith(q)) {
        startsWithMatches.add(entry);
      } else if (lowerName.contains(q)) {
        containsMatches.add(entry);
      }
    }
    final results = [...startsWithMatches, ...containsMatches];

    setState(() {
      _filteredStudentLookups = results;
      _showStudentSuggestions = true;
    });
  }

  void _selectStudentSuggestion(StudentLookupEntry entry) {
    _studentIdentifierController.value = TextEditingValue(
      text: entry.name,
      selection: TextSelection.collapsed(offset: entry.name.length),
    );
    setState(() {
      _selectedStudentId = entry.studentId;
      _selectedStudentName = entry.name;
      _filteredStudentLookups = [];
      _showStudentSuggestions = false;
    });
    FocusScope.of(context).unfocus();
  }

  Widget _buildStudentSuggestionsCard() {
    Widget body;
    if (_isLoadingStudentLookups && _filteredStudentLookups.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Text(
              'Searching students...',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    } else if (_filteredStudentLookups.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Text(
          'No matching student found',
          style: GoogleFonts.inter(
            fontSize: 13,
            color: Colors.grey.shade600,
          ),
        ),
      );
    } else {
      body = ListView.separated(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: _filteredStudentLookups.length,
        separatorBuilder: (_, __) => const Divider(
          height: 1,
          thickness: 0.8,
          color: Color(0xFFE2E8F0),
        ),
        itemBuilder: (context, index) {
          final entry = _filteredStudentLookups[index];
          final subtitle = entry.secondarySubtitle;
          return InkWell(
            onTap: () => _selectStudentSuggestion(entry),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    entry.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 6),
      constraints: const BoxConstraints(maxHeight: 220),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: Colors.white,
          child: body,
        ),
      ),
    );
  }

  Future<void> _checkInitialAdminExists() async {
    try {
      final exists = await _firestoreService.checkInitialAdminExists();
      if (mounted) {
        setState(() {
          _adminExists = exists;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _adminExists = true;
        });
      }
    }
  }

  void _showSeedAdminDialog() {
    if (_adminExists) return;
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    final seedFormKey = GlobalKey<FormState>();
    bool seedSampleData = true;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              backgroundColor: Colors.white,
              title: Text(
                'Initial Admin Setup',
                style: GoogleFonts.outfit(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              content: SizedBox(
                width: ResponsiveUtils.dialogWidth(context, maxWidth: 440),
                child: Form(
                  key: seedFormKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Create the primary Administrator account and optionally populate all collections with sample records.',
                          style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                        ),
                        const SizedBox(height: 16),
                        CustomTextField(
                          controller: nameCtrl,
                          label: 'Admin Name',
                          hint: 'e.g. Principal / System Admin',
                          validator: (val) => val == null || val.trim().isEmpty ? 'Name is required' : null,
                        ),
                        const SizedBox(height: 12),
                        CustomTextField(
                          controller: emailCtrl,
                          label: 'Admin Email',
                          hint: 'admin@alfatah.edu',
                          keyboardType: TextInputType.emailAddress,
                          validator: (val) => val == null || !val.contains('@') ? 'Valid email required' : null,
                        ),
                        const SizedBox(height: 12),
                        CustomTextField(
                          controller: passCtrl,
                          label: 'Password',
                          hint: 'Minimum 6 characters',
                          isPassword: true,
                          obscureText: true,
                          validator: (val) => val == null || val.length < 6 ? 'Minimum 6 characters' : null,
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryTint,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                          ),
                          child: CheckboxListTile(
                            value: seedSampleData,
                            onChanged: (val) {
                              setDialogState(() {
                                seedSampleData = val ?? true;
                              });
                            },
                            title: Text(
                              'Seed full sample collections data',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              'Populates Batches, Teachers, Students, Classes & Attendance',
                              style: GoogleFonts.inter(fontSize: 11, color: AppTheme.textSecondary),
                            ),
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Cancel', style: GoogleFonts.inter(color: AppTheme.textSecondary)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (!seedFormKey.currentState!.validate()) return;
                    Navigator.pop(context);
                    final authProvider = Provider.of<AuthProvider>(context, listen: false);
                    final ok = await authProvider.setupInitialAdmin(
                      name: nameCtrl.text,
                      email: emailCtrl.text,
                      password: passCtrl.text,
                      seedSampleData: seedSampleData,
                    );
                    if (ok && mounted) {
                      Navigator.pushReplacementNamed(context, AppRoutes.adminDashboard);
                    }
                  },
                  child: const Text('Create Admin & Setup'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final size = MediaQuery.of(context).size;
    final isSmall = ResponsiveUtils.isSmallMobile(size.width);
    final isMobile = ResponsiveUtils.isMobile(size.width);
    final isStudent = _selectedRole == AuthRoleTab.student;

    return Scaffold(
      body: Stack(
        children: [
          // Background Gradient & Main Interactive Card
          Container(
            width: double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFF8FAFC),
                  Color(0xFFE8F5E9),
                  Color(0xFFF1F5F9),
                ],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isSmall ? 12 : (isMobile ? 16 : 24),
                    vertical: 20,
                  ),
                child: AnimatedBuilder(
                  animation: _shakeAnimation,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(_shakeAnimation.value, 0),
                      child: child,
                    );
                  },
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 480),
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: isSmall ? 18 : (isMobile ? 24 : 36),
                      vertical: isSmall ? 22 : 32,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppTheme.borderLight, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 30,
                          offset: const Offset(0, 15),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Input fields & Header group with subtle dimming when loading
                          IgnorePointer(
                            ignoring: _isLoading || _isSuccess,
                            child: AnimatedOpacity(
                              opacity: (_isLoading || _isSuccess) ? 0.6 : 1.0,
                              duration: const Duration(milliseconds: 250),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Back to Public Website Link
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                      onPressed: () {
                                        if (Navigator.canPop(context)) {
                                          Navigator.pop(context);
                                        } else {
                                          Navigator.pushReplacementNamed(context, AppRoutes.home);
                                        }
                                      },
                                      icon: const Icon(Icons.arrow_back_rounded, size: 15, color: AppTheme.primary),
                                      label: Text(
                                        'Back to Home',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.primary,
                                        ),
                                      ),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),

                                  // Brand Logo & Institution Emblem
                                  Center(
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AppTheme.primaryTint,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2), width: 1.5),
                                      ),
                                      child: const AppLogo(
                                        height: 58,
                                        variant: LogoVariant.iconOnly,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Center(
                                    child: Image.asset(
                                      'assets/images/masjid_name.png',
                                      height: 48,
                                      fit: BoxFit.contain,
                                      errorBuilder: (context, error, stackTrace) => Column(
                                        children: [
                                          Text(
                                            AppConstants.arabicName,
                                            style: GoogleFonts.amiri(
                                              fontSize: 26,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.primary,
                                            ),
                                          ),
                                          Text(
                                            AppConstants.englishName,
                                            style: GoogleFonts.outfit(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.primary,
                                              letterSpacing: 2,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${AppConstants.appFullName} • ${AppConstants.campusLocation}',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 20),

                                  // ==================== ROLE TOGGLE (TEACHER VS STUDENT) ====================
                                  Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: AppTheme.borderLight),
                                    ),
                                    child: Row(
                                      children: [
                                        // Option 1: Teacher / Admin
                                        Expanded(
                                          child: GestureDetector(
                                            onTap: () {
                                              if (_selectedRole != AuthRoleTab.teacherAdmin) {
                                                setState(() {
                                                  _selectedRole = AuthRoleTab.teacherAdmin;
                                                  _showStudentSuggestions = false;
                                                });
                                                authProvider.clearError();
                                              }
                                            },
                                            child: AnimatedContainer(
                                              duration: const Duration(milliseconds: 200),
                                              padding: const EdgeInsets.symmetric(vertical: 10),
                                              decoration: BoxDecoration(
                                                color: !isStudent ? Colors.white : Colors.transparent,
                                                borderRadius: BorderRadius.circular(10),
                                                boxShadow: !isStudent
                                                    ? [
                                                        BoxShadow(
                                                          color: Colors.black.withValues(alpha: 0.06),
                                                          blurRadius: 4,
                                                          offset: const Offset(0, 2),
                                                        ),
                                                      ]
                                                    : null,
                                              ),
                                              child: Row(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    Icons.admin_panel_settings_outlined,
                                                    size: 16,
                                                    color: !isStudent ? AppTheme.primary : AppTheme.textMuted,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Flexible(
                                                    child: Text(
                                                      'Teacher',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: GoogleFonts.inter(
                                                        fontSize: 13,
                                                        fontWeight: !isStudent ? FontWeight.bold : FontWeight.w500,
                                                        color: !isStudent ? AppTheme.primary : AppTheme.textSecondary,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),

                                        // Option 2: Student
                                        Expanded(
                                          child: GestureDetector(
                                            onTap: () {
                                              if (_selectedRole != AuthRoleTab.student) {
                                                setState(() {
                                                  _selectedRole = AuthRoleTab.student;
                                                });
                                                authProvider.clearError();
                                                _loadStudentLookups(forceRefresh: _allStudentLookups.isEmpty);
                                              }
                                            },
                                            child: AnimatedContainer(
                                              duration: const Duration(milliseconds: 200),
                                              padding: const EdgeInsets.symmetric(vertical: 10),
                                              decoration: BoxDecoration(
                                                color: isStudent ? Colors.white : Colors.transparent,
                                                borderRadius: BorderRadius.circular(10),
                                                boxShadow: isStudent
                                                    ? [
                                                        BoxShadow(
                                                          color: Colors.black.withValues(alpha: 0.06),
                                                          blurRadius: 4,
                                                          offset: const Offset(0, 2),
                                                        ),
                                                      ]
                                                    : null,
                                              ),
                                              child: Row(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    Icons.school_outlined,
                                                    size: 16,
                                                    color: isStudent ? AppTheme.primary : AppTheme.textMuted,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Flexible(
                                                    child: Text(
                                                      'Student',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: GoogleFonts.inter(
                                                        fontSize: 13,
                                                        fontWeight: isStudent ? FontWeight.bold : FontWeight.w500,
                                                        color: isStudent ? AppTheme.primary : AppTheme.textSecondary,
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
                                  ),
                                  const SizedBox(height: 14),

                                  // Contextual Pill
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryTint,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          isStudent ? Icons.school_rounded : Icons.verified_user_outlined,
                                          size: 16,
                                          color: AppTheme.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            isStudent
                                                ? 'Student Portal • DOB Authentication'
                                                : 'Admin & Faculty Management Portal',
                                            textAlign: TextAlign.center,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.inter(
                                              fontSize: isSmall ? 11 : 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.primary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 20),

                                  // Error Alert Banner
                                  if (authProvider.errorMessage != null) ...[
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: AppTheme.danger.withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: AppTheme.danger.withValues(alpha: 0.3)),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.error_outline, color: AppTheme.danger, size: 20),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              authProvider.errorMessage!,
                                              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.danger),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                  ],

                                  // ==================== DYNAMIC FORM FIELDS ====================
                                  if (!isStudent) ...[
                                    // TEACHER / ADMIN CREDENTIAL FIELDS
                                    CustomTextField(
                                      controller: _emailController,
                                      enabled: !_isLoading && !_isSuccess,
                                      label: 'Email Address or Username',
                                      hint: 'e.g. usthad_abdul or admin@alfatah.edu',
                                      prefixIcon: Icons.account_circle_outlined,
                                      keyboardType: TextInputType.text,
                                      textInputAction: TextInputAction.next,
                                      onFieldSubmitted: (_) {
                                        FocusScope.of(context).requestFocus(_passwordFocusNode);
                                      },
                                      validator: (val) {
                                        if (val == null || val.trim().isEmpty) {
                                          return 'Please enter your username or email';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 18),
                                    CustomTextField(
                                      controller: _passwordController,
                                      enabled: !_isLoading && !_isSuccess,
                                      focusNode: _passwordFocusNode,
                                      label: 'Password',
                                      hint: '••••••••',
                                      prefixIcon: Icons.lock_outline,
                                      isPassword: true,
                                      obscureText: _obscurePassword,
                                      textInputAction: TextInputAction.done,
                                      onFieldSubmitted: (_) => _handleTeacherLogin(),
                                      onToggleObscure: () {
                                        setState(() {
                                          _obscurePassword = !_obscurePassword;
                                        });
                                      },
                                      validator: (val) {
                                        if (val == null || val.isEmpty) return 'Password is required';
                                        return null;
                                      },
                                    ),
                                  ] else ...[
                                    // STUDENT FRIENDLY IDENTIFIER FIELDS
                                    CustomTextField(
                                      controller: _studentIdentifierController,
                                      focusNode: _studentIdentifierFocusNode,
                                      enabled: !_isLoading && !_isSuccess,
                                      label: 'Student Name or Admission Number',
                                      hint: 'e.g. CS24-001, REG-2024-001 or Muhammad Ali',
                                      prefixIcon: Icons.person_outline_rounded,
                                      keyboardType: TextInputType.text,
                                      textInputAction: TextInputAction.next,
                                      onChanged: _onStudentIdentifierChanged,
                                      validator: (val) {
                                        if (val == null || val.trim().isEmpty) {
                                          return 'Please enter your name, roll or admission number';
                                        }
                                        return null;
                                      },
                                    ),
                                    if (_showStudentSuggestions &&
                                        _studentIdentifierController.text.trim().isNotEmpty &&
                                        _selectedStudentId == null)
                                      _buildStudentSuggestionsCard(),
                                    const SizedBox(height: 18),

                                    // Student Date of Birth (DOB) Field with Interactive Picker
                                    InkWell(
                                      onTap: (_isLoading || _isSuccess) ? null : _pickStudentDob,
                                      child: IgnorePointer(
                                        child: CustomTextField(
                                          controller: _studentDobController,
                                          label: 'Date of Birth (DOB)',
                                          hint: 'DD/MM/YYYY (Tap to select your DOB)',
                                          prefixIcon: Icons.calendar_today_rounded,
                                          validator: (val) {
                                            if (_selectedStudentDob == null || val == null || val.trim().isEmpty) {
                                              return 'Please select your date of birth';
                                            }
                                            return null;
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),

                          // ==================== INTERACTIVE SUBMIT BUTTON ====================
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final isCompact = _isLoading || _isSuccess;
                              final buttonWidth = isCompact ? 52.0 : constraints.maxWidth;

                              final submitAction = isStudent ? _handleStudentLogin : _handleTeacherLogin;
                              final buttonText = isStudent ? 'Login as Student' : 'Login as Teacher';

                              return Center(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 350),
                                  curve: Curves.easeInOutCubic,
                                  width: buttonWidth,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: _isSuccess
                                        ? const Color(0xFF10B981)
                                        : AppTheme.primary,
                                    borderRadius: BorderRadius.circular(isCompact ? 26 : 14),
                                    boxShadow: [
                                      BoxShadow(
                                        color: (_isSuccess
                                                ? const Color(0xFF10B981)
                                                : AppTheme.primary)
                                            .withValues(alpha: 0.35),
                                        blurRadius: isCompact ? 16 : 12,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(isCompact ? 26 : 14),
                                      onTap: (_isLoading || _isSuccess) ? null : submitAction,
                                      child: Center(
                                        child: AnimatedSwitcher(
                                          duration: const Duration(milliseconds: 250),
                                          transitionBuilder: (child, anim) => ScaleTransition(
                                            scale: anim,
                                            child: FadeTransition(opacity: anim, child: child),
                                          ),
                                          child: _isSuccess
                                              ? const Icon(
                                                  Icons.check_rounded,
                                                  key: ValueKey('success_icon'),
                                                  color: Colors.white,
                                                  size: 28,
                                                )
                                              : _isLoading
                                                  ? const SizedBox(
                                                      key: ValueKey('loading_indicator'),
                                                      width: 22,
                                                      height: 22,
                                                      child: CircularProgressIndicator(
                                                        strokeWidth: 2.5,
                                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                                      ),
                                                    )
                                                  : FittedBox(
                                                      key: ValueKey('idle_$buttonText'),
                                                      fit: BoxFit.scaleDown,
                                                      child: Row(
                                                        mainAxisAlignment: MainAxisAlignment.center,
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Text(
                                                            buttonText,
                                                            style: GoogleFonts.inter(
                                                              fontSize: 16,
                                                              fontWeight: FontWeight.bold,
                                                              color: Colors.white,
                                                              letterSpacing: 0.3,
                                                            ),
                                                          ),
                                                          const SizedBox(width: 8),
                                                          const Icon(
                                                            Icons.arrow_forward_rounded,
                                                            size: 18,
                                                            color: Colors.white,
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),

                          // Dynamic Status Message with Fade and Slide Transition
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            transitionBuilder: (child, animation) => FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, 0.25),
                                  end: Offset.zero,
                                ).animate(animation),
                                child: child,
                              ),
                            ),
                            child: (_isLoading || _isSuccess)
                                ? Padding(
                                    key: ValueKey<String>(_loadingStatus),
                                    padding: const EdgeInsets.only(top: 14),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        if (_isSuccess)
                                          const Icon(
                                            Icons.check_circle_outline_rounded,
                                            size: 16,
                                            color: Color(0xFF10B981),
                                          )
                                        else
                                          const SizedBox(
                                            width: 12,
                                            height: 12,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary),
                                            ),
                                          ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            _loadingStatus,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.inter(
                                              fontSize: 13,
                                              color: _isSuccess ? const Color(0xFF10B981) : AppTheme.textSecondary,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                          const SizedBox(height: 24),

                          // Role Contextual Footer Options
                          if (!isStudent && !_adminExists) ...[
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'First time setup? ',
                                  style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary),
                                ),
                                InkWell(
                                  onTap: (_isLoading || _isSuccess) ? null : _showSeedAdminDialog,
                                  child: Text(
                                    'Setup Initial Admin',
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: (_isLoading || _isSuccess)
                                          ? AppTheme.textMuted
                                          : AppTheme.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            Center(
                              child: Text(
                                'Need help logging in? Contact your Class Ustadh or Admin office',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textMuted),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ),
          ),

          // Gentle Backdrop Fade & Blur Overlay during loading
          if (_isLoading)
            Positioned.fill(
              child: IgnorePointer(
                ignoring: true,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  builder: (context, value, child) {
                    return Opacity(
                      opacity: value,
                      child: child,
                    );
                  },
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 1.5, sigmaY: 1.5),
                    child: Container(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
