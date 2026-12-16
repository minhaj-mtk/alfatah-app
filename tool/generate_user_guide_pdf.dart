import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

Future<void> main() async {
  final forestGreen = PdfColor.fromInt(0xFF1D4314);
  final deepEmerald = PdfColor.fromInt(0xFF285C1D);
  final mintTint = PdfColor.fromInt(0xFFE8F5E9);
  final softOliveBorder = PdfColor.fromInt(0xFFD5E3D0);
  final warmIvory = PdfColor.fromInt(0xFFFCFBF7);
  final slateDark = PdfColor.fromInt(0xFF0F172A);
  final slateMuted = PdfColor.fromInt(0xFF475569);
  final slateLight = PdfColor.fromInt(0xFF94A3B8);
  final white = PdfColors.white;

  // Load crisp system TTF fonts if present on Windows; fallback to Helvetica
  pw.Font? regularFont;
  pw.Font? boldFont;
  final regFile = File(r'C:\Windows\Fonts\segoeui.ttf');
  final boldFile = File(r'C:\Windows\Fonts\segoeuib.ttf');
  if (await regFile.exists() && await boldFile.exists()) {
    regularFont = pw.Font.ttf((await regFile.readAsBytes()).buffer.asByteData());
    boldFont = pw.Font.ttf((await boldFile.readAsBytes()).buffer.asByteData());
  }

  final theme = pw.ThemeData.withFont(
    base: regularFont ?? pw.Font.helvetica(),
    bold: boldFont ?? pw.Font.helveticaBold(),
  );

  final doc = pw.Document(
    title: 'Al Fatah Dars - Official User Guide',
    author: 'Masjid Al Fatah Integrated Dars',
    theme: theme,
  );

  Future<pw.MemoryImage> loadImg(String path) async {
    final bytes = await File(path).readAsBytes();
    return pw.MemoryImage(bytes);
  }

  final logoImg = await loadImg('assets/images/logo_icon.png');
  final shotLanding = await loadImg('guide_screenshots/01_landing_page.png');
  final shotLogin = await loadImg('guide_screenshots/02_login.png');
  final shotAdmin = await loadImg('guide_screenshots/03_admin_dashboard.png');
  final shotTeacher = await loadImg('guide_screenshots/04_teacher_dashboard.png');
  final shotTeacherMarks = await loadImg('guide_screenshots/04b_teacher_marks.png');
  final shotStudent = await loadImg('guide_screenshots/05_student_dashboard.png');

  pw.Widget buildPhoneMockup(pw.MemoryImage screenshot, {double width = 205}) {
    return pw.Container(
      width: width,
      padding: const pw.EdgeInsets.all(6),
      decoration: pw.BoxDecoration(
        color: const PdfColor.fromInt(0xFF1E293B),
        borderRadius: pw.BorderRadius.circular(22),
        border: pw.Border.all(
          color: const PdfColor.fromInt(0xFF334155),
          width: 1.5,
        ),
        boxShadow: [
          pw.BoxShadow(
            color: PdfColor.fromInt(0x28000000),
            blurRadius: 12,
            offset: const PdfPoint(0, 5),
          ),
        ],
      ),
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          // Top speaker notch pill
          pw.Container(
            width: 38,
            height: 4,
            margin: const pw.EdgeInsets.only(top: 2, bottom: 5),
            decoration: pw.BoxDecoration(
              color: const PdfColor.fromInt(0xFF475569),
              borderRadius: pw.BorderRadius.circular(4),
            ),
          ),
          // Actual screenshot
          pw.ClipRRect(
            horizontalRadius: 15,
            verticalRadius: 15,
            child: pw.Image(
              screenshot,
              width: width - 12,
              fit: pw.BoxFit.contain,
            ),
          ),
          // Bottom home indicator
          pw.Container(
            width: 44,
            height: 3,
            margin: const pw.EdgeInsets.only(top: 5, bottom: 2),
            decoration: pw.BoxDecoration(
              color: const PdfColor.fromInt(0xFF64748B),
              borderRadius: pw.BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget buildStepCard(int number, String title, String detail) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 10),
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: white,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: softOliveBorder, width: 0.9),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: 22,
            height: 22,
            decoration: pw.BoxDecoration(
              color: forestGreen,
              shape: pw.BoxShape.circle,
            ),
            alignment: pw.Alignment.center,
            child: pw.Text(
              '$number',
              style: pw.TextStyle(
                color: white,
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: slateDark,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  detail,
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    color: slateMuted,
                    lineSpacing: 2.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget buildPageHeader(String badge, String sectionTitle, int pageNum) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Row(
              children: [
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: pw.BoxDecoration(
                    color: mintTint,
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Text(
                    badge,
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: forestGreen,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
            ),
            pw.Text(
              'Al Fatah Dars User Guide  |  Page $pageNum of 6',
              style: pw.TextStyle(
                fontSize: 8.5,
                color: slateLight,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Text(
          sectionTitle,
          style: pw.TextStyle(
            fontSize: 20,
            fontWeight: pw.FontWeight.bold,
            color: forestGreen,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Container(
          height: 2,
          width: 60,
          decoration: pw.BoxDecoration(
            color: forestGreen,
            borderRadius: pw.BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }

  pw.Widget buildPageFooter() {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: softOliveBorder, width: 0.8)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Masjid Al Fatah Integrated Dars • Pulamanthole, Malappuram',
            style: pw.TextStyle(fontSize: 8.5, color: slateMuted),
          ),
          pw.Text(
            'Academic Portal & Mobile Guide v1.0',
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: forestGreen,
            ),
          ),
        ],
      ),
    );
  }

  // ─── PAGE 1: COVER PAGE ──────────────────────────────────────────────────────
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      build: (context) {
        return pw.Container(
          color: warmIvory,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // Top Forest Green Banner
              pw.Container(
                padding: const pw.EdgeInsets.fromLTRB(36, 48, 36, 38),
                decoration: pw.BoxDecoration(
                  color: forestGreen,
                  borderRadius: const pw.BorderRadius.only(
                    bottomLeft: pw.Radius.circular(36),
                    bottomRight: pw.Radius.circular(36),
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      children: [
                        pw.Container(
                          width: 64,
                          height: 64,
                          padding: const pw.EdgeInsets.all(11),
                          decoration: pw.BoxDecoration(
                            color: white,
                            borderRadius: pw.BorderRadius.circular(18),
                          ),
                          child: pw.Image(logoImg, fit: pw.BoxFit.contain),
                        ),
                        pw.SizedBox(width: 16),
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: pw.BoxDecoration(
                                color: deepEmerald,
                                borderRadius: pw.BorderRadius.circular(6),
                              ),
                              child: pw.Text(
                                'OFFICIAL HANDBOOK',
                                style: pw.TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: pw.FontWeight.bold,
                                  color: mintTint,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ),
                            pw.SizedBox(height: 6),
                            pw.Text(
                              'Masjid Al Fatah Integrated Dars',
                              style: pw.TextStyle(
                                fontSize: 13,
                                color: mintTint,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 28),
                    pw.Text(
                      'Al Fatah Dars\nMobile App User Guide',
                      style: pw.TextStyle(
                        fontSize: 32,
                        fontWeight: pw.FontWeight.bold,
                        color: white,
                        lineSpacing: 4,
                      ),
                    ),
                    pw.SizedBox(height: 12),
                    pw.Text(
                      'Complete step-by-step visual walkthrough for Visitors, Administrators, Mudarris (Teachers), and Students across Android and Web platforms.',
                      style: pw.TextStyle(
                        fontSize: 11.5,
                        color: PdfColor.fromInt(0xFFD9EAD3),
                        lineSpacing: 3,
                      ),
                    ),
                  ],
                ),
              ),

              pw.Expanded(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(36, 28, 36, 28),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Inside This Guide',
                        style: pw.TextStyle(
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                          color: slateDark,
                        ),
                      ),
                      pw.SizedBox(height: 14),
                      ...[
                        ('01', 'Public Landing Page & Campus Events', 'Explore campus news, interactive fest galleries, Mudarris faculty, and quick admissions links.'),
                        ('02', 'Unified Portal Authentication', 'Sign in seamlessly as Admin, Teacher (username/email), or Student (Roll No & Date of Birth).'),
                        ('03', 'Administrator Console', 'Manage teachers, compact academic batches, class timetables, marks, reports, and campus events.'),
                        ('04', 'Mudarris / Teacher Portal', 'Track daily classes, mark student attendance, enter internal/board marks, and preview the website.'),
                        ('05', 'Student Academic Portal', 'Monitor real-time attendance percentage, enrolled subjects, published marks, and Student ID details.'),
                      ].map(
                        (item) => pw.Container(
                          margin: const pw.EdgeInsets.only(bottom: 10),
                          padding: const pw.EdgeInsets.all(12),
                          decoration: pw.BoxDecoration(
                            color: white,
                            borderRadius: pw.BorderRadius.circular(12),
                            border: pw.Border.all(color: softOliveBorder),
                          ),
                          child: pw.Row(
                            children: [
                              pw.Container(
                                width: 32,
                                height: 32,
                                decoration: pw.BoxDecoration(
                                  color: mintTint,
                                  borderRadius: pw.BorderRadius.circular(8),
                                ),
                                alignment: pw.Alignment.center,
                                child: pw.Text(
                                  item.$1,
                                  style: pw.TextStyle(
                                    fontSize: 11,
                                    fontWeight: pw.FontWeight.bold,
                                    color: forestGreen,
                                  ),
                                ),
                              ),
                              pw.SizedBox(width: 12),
                              pw.Expanded(
                                child: pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                                  children: [
                                    pw.Text(
                                      item.$2,
                                      style: pw.TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: pw.FontWeight.bold,
                                        color: slateDark,
                                      ),
                                    ),
                                    pw.SizedBox(height: 2),
                                    pw.Text(
                                      item.$3,
                                      style: pw.TextStyle(
                                        fontSize: 9.5,
                                        color: slateMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      pw.Spacer(),
                      pw.Container(
                        padding: const pw.EdgeInsets.all(14),
                        decoration: pw.BoxDecoration(
                          color: mintTint,
                          borderRadius: pw.BorderRadius.circular(12),
                          border: pw.Border.all(color: softOliveBorder),
                        ),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  'Campus Location',
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                    color: forestGreen,
                                  ),
                                ),
                                pw.Text(
                                  'Pulamanthole, Malappuram • Kerala',
                                  style: pw.TextStyle(fontSize: 10, color: slateDark),
                                ),
                              ],
                            ),
                            pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.end,
                              children: [
                                pw.Text(
                                  'Release Edition',
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                    color: forestGreen,
                                  ),
                                ),
                                pw.Text(
                                  'Al Fatah Mobile v1.0.0 • Captured on Android',
                                  style: pw.TextStyle(fontSize: 10, color: slateDark),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  // Helper to build a two-column visual guide page
  void addVisualGuidePage({
    required String badge,
    required String title,
    required String subtitle,
    required int pageNumber,
    required pw.MemoryImage primaryShot,
    required List<(String, String)> steps,
    pw.MemoryImage? secondaryShot,
    String? tipBoxTitle,
    String? tipBoxBody,
  }) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 24),
        build: (context) {
          return pw.Container(
            color: warmIvory,
            padding: const pw.EdgeInsets.all(16),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                buildPageHeader(badge, title, pageNumber),
                pw.SizedBox(height: 8),
                pw.Text(
                  subtitle,
                  style: pw.TextStyle(
                    fontSize: 10,
                    color: slateMuted,
                    lineSpacing: 2.2,
                  ),
                ),
                pw.SizedBox(height: 16),
                pw.Expanded(
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      // Left Column: Real Android Emulator Screenshot(s)
                      pw.Column(
                        mainAxisAlignment: pw.MainAxisAlignment.start,
                        children: [
                          buildPhoneMockup(
                            primaryShot,
                            width: secondaryShot != null ? 156 : 206,
                          ),
                          if (secondaryShot != null) ...[
                            pw.SizedBox(height: 8),
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: pw.BoxDecoration(
                                color: mintTint,
                                borderRadius: pw.BorderRadius.circular(6),
                              ),
                              child: pw.Text(
                                'Marks Entry View',
                                style: pw.TextStyle(
                                  fontSize: 8,
                                  fontWeight: pw.FontWeight.bold,
                                  color: forestGreen,
                                ),
                              ),
                            ),
                            pw.SizedBox(height: 6),
                            buildPhoneMockup(secondaryShot, width: 136),
                          ],
                        ],
                      ),
                      pw.SizedBox(width: 18),
                      // Right Column: Step-by-Step Guide Cards
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            ...steps.asMap().entries.map(
                                  (e) => buildStepCard(
                                    e.key + 1,
                                    e.value.$1,
                                    e.value.$2,
                                  ),
                                ),
                            if (tipBoxTitle != null && tipBoxBody != null) ...[
                              pw.SizedBox(height: 4),
                              pw.Container(
                                padding: const pw.EdgeInsets.all(11),
                                decoration: pw.BoxDecoration(
                                  color: mintTint,
                                  borderRadius: pw.BorderRadius.circular(10),
                                  border: pw.Border.all(color: softOliveBorder),
                                ),
                                child: pw.Column(
                                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                                  children: [
                                    pw.Text(
                                      tipBoxTitle,
                                      style: pw.TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: pw.FontWeight.bold,
                                        color: forestGreen,
                                      ),
                                    ),
                                    pw.SizedBox(height: 3),
                                    pw.Text(
                                      tipBoxBody,
                                      style: pw.TextStyle(
                                        fontSize: 8.8,
                                        color: slateDark,
                                        lineSpacing: 2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 8),
                buildPageFooter(),
              ],
            ),
          );
        },
      ),
    );
  }

  // ─── PAGE 2: PUBLIC LANDING PAGE ─────────────────────────────────────────────
  addVisualGuidePage(
    badge: '01  •  PUBLIC VISITORS & PARENTS',
    title: 'Public Landing Page & Campus Events',
    subtitle:
        'Visitors, prospective students, and parents can explore Masjid Al Fatah Integrated Dars without signing in, browse upcoming Campus Events & Fest, and connect directly with the campus office.',
    pageNumber: 2,
    primaryShot: shotLanding,
    steps: const [
      (
        'Top Header & Portal Access',
        'Tap "Portal Login" at the top-right to sign in, or tap your profile icon in the bottom navigation dock. Logged-in Admins and Teachers automatically see a "Back to Admin" or "Back to Portal" shortcut.',
      ),
      (
        'Our Services Quick Grid',
        'Instant one-tap access to Programs, Mudarris faculty, Direct Phone Call, WhatsApp Admissions Inquiry, Google Maps Campus Location, and Academy Information.',
      ),
      (
        'Campus Events & Fest Carousel',
        'Swipe horizontally across the latest 3 campus events. Tap "View All >" to open the full events list inside the Programs tab, or tap "View Details" for event schedules and downloadable photo galleries.',
      ),
      (
        'Esteemed Mudarris & Bottom Dock',
        'Scroll down to meet senior scholars, or use the curved bottom dock (Home, Programs, Mudarris, Profile) and the center quick-actions button to navigate effortlessly.',
      ),
    ],
    tipBoxTitle: 'In-App Updates',
    tipBoxBody:
        'Whenever a new release is published, the app automatically prompts you with an "Update Available" dialog and installs the APK directly inside Android.',
  );

  // ─── PAGE 3: PORTAL LOGIN SCREEN ─────────────────────────────────────────────
  addVisualGuidePage(
    badge: '02  •  AUTHENTICATION',
    title: 'Unified Portal Login',
    subtitle:
        'A single streamlined login portal routes Administrators, Mudarris (Teachers), and Students straight to their personalized workspaces while preserving active sessions across restarts.',
    pageNumber: 3,
    primaryShot: shotLogin,
    steps: const [
      (
        'Select Your Role Tab',
        'Use the top segmented toggle to switch between "Teacher" (used for both Teachers and Administrators) and "Student" authentication modes.',
      ),
      (
        'Teacher & Admin Sign-In',
        'Enter your registered username (e.g., usthad_abdul or admin) or email address along with your password, then tap "Login as Teacher".',
      ),
      (
        'Student Passwordless Sign-In',
        'Switch to the "Student" tab, enter your Roll Number, Admission Number, or Full Name, and select your Date of Birth (DOB) from the calendar picker.',
      ),
      (
        'Persistent Sessions & Return Flow',
        'Once signed in, the Splash Screen restores your session automatically on next launch. You can also browse the Public Landing Page and return to your dashboard without re-entering credentials.',
      ),
    ],
    tipBoxTitle: 'Need Login Help?',
    tipBoxBody:
        'Students who need their Roll Number or Date of Birth verified can contact their class Mudarris or the campus Admin office.',
  );

  // ─── PAGE 4: ADMIN DASHBOARD ─────────────────────────────────────────────────
  addVisualGuidePage(
    badge: '03  •  ADMINISTRATOR CONSOLE',
    title: 'Admin Dashboard & Academic Control',
    subtitle:
        'Administrators have full oversight of institution operations — from scheduling classes and managing teachers to publishing Campus Events & Fest photo galleries.',
    pageNumber: 4,
    primaryShot: shotAdmin,
    steps: const [
      (
        'Hero Banner Quick Actions',
        'Tap "Student Marks" to review and audit academic grades across classes, or "+ Schedule Class" to assign teachers, batches, and daily timetable slots.',
      ),
      (
        'Live Institutional Overview',
        'Monitor real-time counts for Total Teachers, Total Students, Active Batches, and Today\'s Scheduled Classes directly from the dashboard KPI cards.',
      ),
      (
        'Bottom Navigation Core Tabs',
        'Switch instantly between Dashboard, Classes, Attendance Inspector, Student Roster, and the "More" drawer for additional administrative modules.',
      ),
      (
        'More Modules: Batches & Events',
        'Open "More" to manage Teachers, compact Academic Batches (tap any batch card to inspect enrolled students), Attendance Reports, System Settings, and Events & Fest with multi-photo Cloudinary uploads.',
      ),
    ],
    tipBoxTitle: 'Two-Way Website Preview',
    tipBoxBody:
        'Tap the globe icon in the top-right Admin AppBar at any time to preview the Public Landing Page and manage Mudarris showcase cards live.',
  );

  // ─── PAGE 5: TEACHER DASHBOARD & MARKS ───────────────────────────────────────
  addVisualGuidePage(
    badge: '04  •  MUDARRIS / TEACHER PORTAL',
    title: 'Teacher Dashboard, Attendance & Marks',
    subtitle:
        'Designed for Mudarris faculty to track daily teaching schedules, record class attendance in seconds, and enter examination marks either batch-wide or individually.',
    pageNumber: 5,
    primaryShot: shotTeacher,
    secondaryShot: shotTeacherMarks,
    steps: const [
      (
        'Daily Overview & Live Schedule',
        'View your active classes for the day, total assigned subjects, recorded marks, batches count, and overall class attendance percentage at a glance.',
      ),
      (
        'Marking Class Attendance',
        'Tap any scheduled class card or open "My Classes" from the bottom bar to mark students Present or Absent and save live attendance logs.',
      ),
      (
        'Recording Student Marks',
        'Open "Student Marks" to record scores either "By Batch" or for a "Single Student", supporting both Internal/Institutional exams and External/Board assessments.',
      ),
      (
        'Seamless Landing Page Switch',
        'Tap the Home icon in the top-right header bar to visit the Public Landing Page without logging out, then tap "Back to Portal" or your avatar to return.',
      ),
    ],
  );

  // ─── PAGE 6: STUDENT DASHBOARD ───────────────────────────────────────────────
  addVisualGuidePage(
    badge: '05  •  STUDENT ACADEMIC PORTAL',
    title: 'Student Dashboard & Performance Tracker',
    subtitle:
        'Students and parents get a clear, real-time view of attendance history, enrolled subjects, published exam marks, campus events, and digital Student ID details.',
    pageNumber: 6,
    primaryShot: shotStudent,
    steps: const [
      (
        'Student Identity Hero Card',
        'Displays your verified profile photo, full name, assigned Batch, Roll Number, Date of Birth, and Active enrollment status.',
      ),
      (
        'Real-Time Academic KPIs',
        'Track your live Attendance Rate (e.g., 80.0% — 8 of 10 attended), Enrolled Subjects, Published Results count, and Overall Average Score.',
      ),
      (
        'Campus Events & Fest Updates',
        'Scroll right beneath your KPIs to browse upcoming campus fests, competitions, and download event gallery photos directly to your phone.',
      ),
      (
        'Detailed Academic Tabs',
        'Switch between My Attendance (with Today / This Week / This Month / Custom Date filters), Enrolled Subjects, Published Marks, and Student ID & Profile.',
      ),
    ],
    tipBoxTitle: 'Save Event Photos',
    tipBoxBody:
        'Inside any Campus Event detail view, tap any photo in the Gallery tab to zoom in full-screen and tap the Download icon to save it to your gallery.',
  );

  final outFile = File('Al_Fatah_Dars_User_Guide.pdf');
  await outFile.writeAsBytes(await doc.save());
  print('Generated ${outFile.path} (${await outFile.length()} bytes)');
}
