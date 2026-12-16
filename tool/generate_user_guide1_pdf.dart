import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class _ManualPageSpec {
  final String sectionId;
  final String tocTitle;
  final String badge;
  final String headerTitle;
  final String subtitle;
  final List<_ScreenPreview> screenshots;
  final List<_WorkflowBlock> workflows;
  final String? leftTipTitle;
  final String? leftTipBody;
  final String? rightTipTitle;
  final String? rightTipBody;
  final _ReferenceTable? referenceTable;

  const _ManualPageSpec({
    required this.sectionId,
    required this.tocTitle,
    required this.badge,
    required this.headerTitle,
    required this.subtitle,
    required this.screenshots,
    required this.workflows,
    this.leftTipTitle,
    this.leftTipBody,
    this.rightTipTitle,
    this.rightTipBody,
    this.referenceTable,
  });
}

class _ScreenPreview {
  final String assetPath;
  final String caption;
  const _ScreenPreview(this.assetPath, this.caption);
}

class _WorkflowBlock {
  final String? heading;
  final int startNumber;
  final List<(String, String)> steps;
  const _WorkflowBlock({this.heading, this.startNumber = 1, required this.steps});
}

class _ReferenceTable {
  final String heading;
  final List<String> headers;
  final List<List<String>> rows;
  const _ReferenceTable({
    required this.heading,
    required this.headers,
    required this.rows,
  });
}

Future<void> main() async {
  const forestGreen = PdfColor.fromInt(0xFF1D4314);
  const deepEmerald = PdfColor.fromInt(0xFF285C1D);
  const mintTint = PdfColor.fromInt(0xFFE8F5E9);
  const softOliveBorder = PdfColor.fromInt(0xFFD5E3D0);
  const warmIvory = PdfColor.fromInt(0xFFFCFBF7);
  const amberSoft = PdfColor.fromInt(0xFFFEF7E6);
  const amberBorder = PdfColor.fromInt(0xFFE9D29A);
  const amberDark = PdfColor.fromInt(0xFF8A5A00);
  const slateDark = PdfColor.fromInt(0xFF0F172A);
  const slateMuted = PdfColor.fromInt(0xFF475569);
  const slateLight = PdfColor.fromInt(0xFF64748B);
  const white = PdfColors.white;

  // Load crisp Windows Segoe UI fonts when available; fall back to Helvetica.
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
    title: 'Al Fatah Dars - Complete App User & Training Manual',
    author: 'Masjid Al Fatah Integrated Dars',
    theme: theme,
  );

  final Map<String, pw.MemoryImage> imgCache = {};
  Future<pw.MemoryImage> loadImg(String path) async {
    if (imgCache.containsKey(path)) return imgCache[path]!;
    final bytes = await File(path).readAsBytes();
    final mem = pw.MemoryImage(bytes);
    imgCache[path] = mem;
    return mem;
  }

  final logoImg = await loadImg('assets/images/logo_icon.png');

  /// Renders inline **bold** segments cleanly without external markdown dependencies.
  pw.Widget buildRichParagraph(
    String input, {
    double fontSize = 9.0,
    PdfColor baseColor = slateMuted,
    PdfColor boldColor = slateDark,
    double lineSpacing = 2.1,
  }) {
    final parts = input.split('**');
    final spans = <pw.InlineSpan>[];
    for (int i = 0; i < parts.length; i++) {
      final chunk = parts[i];
      if (chunk.isEmpty) continue;
      final isBold = i.isOdd;
      spans.add(
        pw.TextSpan(
          text: chunk,
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: isBold ? boldColor : baseColor,
          ),
        ),
      );
    }
    return pw.RichText(
      text: pw.TextSpan(
        style: pw.TextStyle(
          fontSize: fontSize,
          color: baseColor,
          lineSpacing: lineSpacing,
        ),
        children: spans,
      ),
    );
  }

  pw.Widget buildPhoneMockup(pw.MemoryImage screenshot, {double width = 186, String? caption}) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          width: width,
          padding: const pw.EdgeInsets.all(5.5),
          decoration: pw.BoxDecoration(
            color: const PdfColor.fromInt(0xFF1E293B),
            borderRadius: pw.BorderRadius.circular(20),
            border: pw.Border.all(
              color: const PdfColor.fromInt(0xFF334155),
              width: 1.4,
            ),
            boxShadow: [
              pw.BoxShadow(
                color: PdfColor.fromInt(0x26000000),
                blurRadius: 10,
                offset: const PdfPoint(0, 4),
              ),
            ],
          ),
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Container(
                width: 34,
                height: 3.5,
                margin: const pw.EdgeInsets.only(top: 1.5, bottom: 4.5),
                decoration: pw.BoxDecoration(
                  color: const PdfColor.fromInt(0xFF475569),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
              ),
              pw.ClipRRect(
                horizontalRadius: 14,
                verticalRadius: 14,
                child: pw.Image(
                  screenshot,
                  width: width - 11,
                  fit: pw.BoxFit.contain,
                ),
              ),
              pw.Container(
                width: 40,
                height: 2.5,
                margin: const pw.EdgeInsets.only(top: 4.5, bottom: 1.5),
                decoration: pw.BoxDecoration(
                  color: const PdfColor.fromInt(0xFF64748B),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
        if (caption != null && caption.isNotEmpty) ...[
          pw.SizedBox(height: 5),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: pw.BoxDecoration(
              color: mintTint,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Text(
              caption,
              style: pw.TextStyle(
                fontSize: 7.8,
                fontWeight: pw.FontWeight.bold,
                color: forestGreen,
              ),
            ),
          ),
        ],
      ],
    );
  }

  pw.Widget buildStepCard(int number, String title, String detail) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 7.5),
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8.5),
      decoration: pw.BoxDecoration(
        color: white,
        borderRadius: pw.BorderRadius.circular(9),
        border: pw.Border.all(color: softOliveBorder, width: 0.85),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: 20,
            height: 20,
            decoration: pw.BoxDecoration(
              color: forestGreen,
              shape: pw.BoxShape.circle,
            ),
            alignment: pw.Alignment.center,
            child: pw.Text(
              '$number',
              style: pw.TextStyle(
                color: white,
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(width: 9),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    fontSize: 10.2,
                    fontWeight: pw.FontWeight.bold,
                    color: slateDark,
                  ),
                ),
                pw.SizedBox(height: 2.5),
                buildRichParagraph(
                  detail,
                  fontSize: 8.9,
                  baseColor: slateMuted,
                  boldColor: forestGreen,
                  lineSpacing: 1.9,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget buildTipCallout(String title, String body, {bool isWarning = false}) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 10.5, vertical: 8.5),
      decoration: pw.BoxDecoration(
        color: isWarning ? amberSoft : mintTint,
        borderRadius: pw.BorderRadius.circular(9),
        border: pw.Border.all(
          color: isWarning ? amberBorder : softOliveBorder,
          width: 0.9,
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 9.2,
              fontWeight: pw.FontWeight.bold,
              color: isWarning ? amberDark : forestGreen,
            ),
          ),
          pw.SizedBox(height: 3),
          buildRichParagraph(
            body,
            fontSize: 8.3,
            baseColor: slateDark,
            boldColor: isWarning ? amberDark : forestGreen,
            lineSpacing: 1.85,
          ),
        ],
      ),
    );
  }

  pw.Widget buildReferenceTable(_ReferenceTable table) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 6),
      decoration: pw.BoxDecoration(
        color: white,
        borderRadius: pw.BorderRadius.circular(9),
        border: pw.Border.all(color: softOliveBorder, width: 0.9),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: pw.BoxDecoration(
              color: mintTint,
              borderRadius: const pw.BorderRadius.only(
                topLeft: pw.Radius.circular(8),
                topRight: pw.Radius.circular(8),
              ),
            ),
            child: pw.Text(
              table.heading,
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: forestGreen,
              ),
            ),
          ),
          pw.Table(
            border: pw.TableBorder(
              horizontalInside: pw.BorderSide(color: softOliveBorder, width: 0.5),
              verticalInside: pw.BorderSide(color: softOliveBorder, width: 0.5),
            ),
            columnWidths: table.headers.length == 2
                ? const {0: pw.FlexColumnWidth(1.3), 1: pw.FlexColumnWidth(2.4)}
                : const {
                    0: pw.FlexColumnWidth(1.2),
                    1: pw.FlexColumnWidth(1.3),
                    2: pw.FlexColumnWidth(2.1),
                  },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF6F9F4)),
                children: table.headers
                    .map(
                      (h) => pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        child: pw.Text(
                          h,
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                            color: slateDark,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              ...table.rows.map(
                (r) => pw.TableRow(
                  children: r
                      .asMap()
                      .entries
                      .map(
                        (e) => pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                          child: pw.Text(
                            e.value,
                            style: pw.TextStyle(
                              fontSize: 8,
                              fontWeight: e.key == 0 ? pw.FontWeight.bold : pw.FontWeight.normal,
                              color: e.key == 0 ? slateDark : slateMuted,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget buildPageHeader(String badge, String sectionTitle, int pageNum, int totalPages) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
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
                  fontSize: 8.2,
                  fontWeight: pw.FontWeight.bold,
                  color: forestGreen,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            pw.Text(
              'Al Fatah Dars Training Manual  |  Page $pageNum of $totalPages',
              style: pw.TextStyle(
                fontSize: 8.2,
                color: slateLight,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Text(
          sectionTitle,
          style: pw.TextStyle(
            fontSize: 17.5,
            fontWeight: pw.FontWeight.bold,
            color: forestGreen,
          ),
        ),
        pw.SizedBox(height: 3.5),
        pw.Container(
          height: 2,
          width: 56,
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
      padding: const pw.EdgeInsets.only(top: 7),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: softOliveBorder, width: 0.8)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Masjid Al Fatah Integrated Dars • Pulamanthole, Malappuram',
            style: pw.TextStyle(fontSize: 8.2, color: slateMuted),
          ),
          pw.Text(
            'Complete Operational & Training Manual v1.0',
            style: pw.TextStyle(
              fontSize: 8.2,
              fontWeight: pw.FontWeight.bold,
              color: forestGreen,
            ),
          ),
        ],
      ),
    );
  }

  // ─── DEFINE ALL OPERATIONAL MANUAL CONTENT PAGES ─────────────────────────────
  // Cover + Overview TOC occupy Page 1 (and Full Workflow Index on Page 2 if needed — wait: we can put Cover + Complete TOC on Page 1 & 2, OR fit Cover + Complete Section/Sub-Section TOC cleanly!).
  // Let's put Cover + Role Quick Start on Page 1, and Detailed Step-by-Step Index (Table of Contents) on Page 2?
  // Wait: Section 1 starts right after TOC so every TOC item has exact page numbers computed directly from page index!
  // Let's keep Page 1 as Cover + Quick Section Jump Index (Sections 1-4 + Subsections 2.A..2.F, 3.A..3.C, 4.A..4.C all neatly aligned!).

  final pages = <_ManualPageSpec>[
    // PAGE 2: SEC 1.1 — ANDROID APK INSTALL & IN-APP UPDATES
    const _ManualPageSpec(
      sectionId: '1',
      tocTitle: 'Section 1: Installation, In-App Updates, Public Portal & Login',
      badge: 'SECTION 1  •  SETUP & UPDATES',
      headerTitle: 'APK Installation & Automatic In-App Updates',
      subtitle:
          'How to install Masjid Al Fatah Mobile on Android phones and receive seamless one-tap version updates directly inside the app.',
      screenshots: [
        _ScreenPreview('guide_screenshots/01_landing_page.png', 'App Home & Update Check'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Part A — Installing the Android APK (First-Time Setup)',
          steps: [
            (
              'Step 1 -> Download the App Installer (APK)',
              'Open the official download link shared by Masjid Al Fatah Administration in Chrome or open the **al_fatah.apk** file from your **Files** / **Downloads** folder.',
            ),
            (
              'Step 2 -> Allow "Install Unknown Apps"',
              'When Android displays a security prompt ("For your security, your phone currently isn\'t allowed to install unknown apps"), tap **Settings** -> toggle **Allow from this source** to ON, then press **Back**.',
            ),
            (
              'Step 3 -> Complete Installation & Launch',
              'Tap **Install** and wait a few seconds. Once finished, tap **Open**. The Splash Screen opens automatically onto the Public Landing Page.',
            ),
          ],
        ),
        _WorkflowBlock(
          heading: 'Part B — Automatic In-App Updates',
          steps: [
            (
              'Step 1 -> Automatic Version Detection',
              'Within 1 second of opening the app (on **Public Home**, **Admin**, **Teacher**, or **Student** dashboards), the app checks for new releases. If a newer version exists, an **Update Available** popup appears showing the version jump and release notes.',
            ),
            (
              'Step 2 -> Tap "Update Now" & Watch Live Progress',
              'Tap **Update Now** inside the popup (or **Later** to postpone optional updates). On Android, the dialog switches to **Downloading Update** with a live progress bar ("Downloading update... XX%").',
            ),
            (
              'Step 3 -> Confirm Native Android Installer Prompt',
              'Once at 100% (**Ready to Install**), Android\'s system installer opens automatically — tap **Update** (grant **Allow from this source** for Al Fatah if asked once). If you closed the prompt accidentally, tap **Install Update**.',
            ),
          ],
        ),
      ],
      leftTipTitle: 'Browser Download Fallback',
      leftTipBody:
          'If a host like Google Drive shows a large-file warning page and blocks direct in-app download, the app automatically opens the download URL in your browser so you never get stuck.',
    ),

    // PAGE 3: SEC 1.2 — PUBLIC LANDING PAGE, EVENTS & PHOTO GALLERY
    const _ManualPageSpec(
      sectionId: '1b',
      tocTitle: '  • Public Landing Page, Campus Events & Photo Downloads',
      badge: 'SECTION 1  •  PUBLIC PORTAL',
      headerTitle: 'Public Landing Page & Campus Events Showcase',
      subtitle:
          'Visitors, parents, and prospective students can explore programs, browse Campus Events & Fest photo galleries, and contact the office without logging in.',
      screenshots: [
        _ScreenPreview('guide_screenshots/01_landing_page.png', 'Public Home & Bottom Dock'),
        _ScreenPreview('guide_screenshots/01b_event_details.png', 'Event Details & Gallery'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Exploring Campus Information & Contact Links',
          steps: [
            (
              'Step 1 -> Search, Filter Chips & Quick Services Grid',
              'Use **Search programs, mudarris, kitabs...** or tap filter chips (**All**, **Programs**, **Batches**, **Mudarris**, **Admissions**, **Contact**). Under **Our Services**, tap **Call Us** for direct office dialing, **WhatsApp** for admission chat, or **Location** for Google Maps.',
            ),
            (
              'Step 2 -> Browse Bottom Navigation Tabs & Quick Sheet',
              'Switch tabs along the curved bottom dock: **Home**, **Programs** (all events & curriculum), **Mudarris** (scholar directory), and **Profile** (opens your dashboard or Login). Tap the center floating green button for **Quick Actions & Inquiries**.',
            ),
          ],
        ),
        _WorkflowBlock(
          heading: 'Viewing Event Schedules & Saving Photos to Phone',
          steps: [
            (
              'Step 1 -> Open Any Campus Event Card',
              'Swipe sideways in **Campus Events & Fest** (or tap **View All >** to open the full vertical list), then tap **View Details** on any event card.',
            ),
            (
              'Step 2 -> Check Schedules & Download High-Res Photos',
              'Switch between **Overview**, **Schedule / Programs**, and **Gallery** tabs. Tap any photo in **Gallery** (or the top banner photo) to zoom full-screen, then tap the **Save Photo** (download) icon at top-right to save it to your device.',
            ),
          ],
        ),
      ],
      rightTipTitle: 'Esteemed Mudarris Directory',
      rightTipBody:
          'Scroll down on **Home** or tap **Mudarris** in the bottom dock (or **See All >**) to inspect each scholar\'s qualification, specialization, contact info, and bio.',
    ),

    // PAGE 4: SEC 1.3 — UNIFIED PORTAL LOGIN (ADMIN, TEACHER, STUDENT)
    const _ManualPageSpec(
      sectionId: '1c',
      tocTitle: '  • Unified Sign-In (Admin, Teacher & Student Login)',
      badge: 'SECTION 1  •  AUTHENTICATION',
      headerTitle: 'Signing In: Admin, Teacher & Student Portals',
      subtitle:
          'One unified Portal Login screen routes Admins and Teachers via Username/Email + Password, and Students securely via Name / Admission No + Date of Birth.',
      screenshots: [
        _ScreenPreview('guide_screenshots/02_login.png', 'Unified Portal Login Screen'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Option A — Administrator & Teacher (Mudarris) Sign-In',
          steps: [
            (
              'Step 1 -> Open the Portal Login Screen',
              'On the Public Landing Page, tap **Portal Login** at top-right (or tap **Profile** in the bottom dock / Quick Services grid).',
            ),
            (
              'Step 2 -> Keep the "Teacher" Toggle Selected',
              'Confirm the top segmented toggle highlights **Teacher** (**Admin & Faculty Management Portal**). This mode handles both Admin and Mudarris logins.',
            ),
            (
              'Step 3 -> Enter Username or Email & Password',
              'Type your **Email Address or Username** (e.g., **usthad_abdul** or **admin@alfatah.edu**), enter your **Password** (use the eye icon to check spelling), then tap **Login as Teacher**.',
            ),
          ],
        ),
        _WorkflowBlock(
          heading: 'Option B — Student Passwordless Sign-In',
          steps: [
            (
              'Step 1 -> Switch to the "Student" Tab',
              'Tap **Student** on the top toggle so the banner displays **Student Portal • DOB Authentication**.',
            ),
            (
              'Step 2 -> Enter Identifier & Pick Date of Birth (DOB)',
              'Type your **Student Name or Admission Number** (Full Name, Roll Number, or Admission/Register Number), then tap **Date of Birth (DOB)** to choose your birth date (**DD/MM/YYYY**) from the calendar.',
            ),
            (
              'Step 3 -> Tap "Login as Student"',
              'Tap **Login as Student** to open your Student Academic Console. Once signed in, the app remembers your session automatically across restarts.',
            ),
          ],
        ),
      ],
      leftTipTitle: 'Initial Database Setup',
      leftTipBody:
          'Only when deploying a brand-new empty system, tap **Setup Initial Admin** at the bottom of the login card to create the primary Administrator.',
    ),

    // PAGE 5: SEC 2 — ADMIN DASHBOARD & CONSOLE NAVIGATION MAP
    const _ManualPageSpec(
      sectionId: '2',
      tocTitle: 'Section 2: Complete Administrator Guide',
      badge: 'SECTION 2  •  ADMINISTRATOR OVERVIEW',
      headerTitle: 'Admin Dashboard & Console Navigation Map',
      subtitle:
          'Administrators oversee institutional setup, admissions, faculty accounts, daily schedules, marks auditing, PDF attendance registers, and campus events.',
      screenshots: [
        _ScreenPreview('guide_screenshots/03_admin_dashboard.png', 'Admin Dashboard (Mobile)'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Navigating the Admin Console',
          steps: [
            (
              'Step 1 -> Top AppBar Quick Controls',
              'The top header displays the active page title, a green **Globe icon** (**View Website** to preview Public Landing Page), your **Avatar** badge, red **Sign Out** icon, and a live date/time pill.',
            ),
            (
              'Step 2 -> Hero Banner & Live KPI Stat Cards',
              'Use the green **Masjid Al Fatah** banner buttons (**Student Marks** and **Schedule Class**) for 1-tap shortcuts, or tap any KPI card (**Total Teachers, Total Students, Active Batches, Today\'s Classes, Student Marks**) to jump to that module.',
            ),
            (
              'Step 3 -> Core Bottom Tabs & "More" Modules Sheet',
              'Use the 5-item bottom bar (**Dashboard**, **Classes**, **Attendance**, **Students**, **More**). Tapping **More** opens **More Admin Modules** with all extra tools listed below.',
            ),
          ],
        ),
      ],
      referenceTable: _ReferenceTable(
        heading: 'More Admin Modules Directory (Bottom Bar -> More)',
        headers: ['Menu Item', 'Badge', 'Purpose'],
        rows: [
          ['Public Website / Landing Page', 'PUBLIC', 'Preview public visitor site & edit Mudarris cards'],
          ['Events & Fest', 'EVENTS', 'Publish & edit fests, seminars, gallery photos'],
          ['Teachers', 'FACULTY', 'Add/edit Mudarris logins & public faculty showcase'],
          ['Batches', 'CLASSES', 'Create cohorts, inspect enrolled batch rosters'],
          ['Student Marks', 'MARKS', 'Audit, search, edit, or delete all exam scores'],
          ['Attendance Reports', 'REPORTS', 'Generate & export Monthly Matrix Register PDFs'],
          ['System Settings', 'SETTINGS', 'Configure Academy Name, Code, Term & Phone'],
        ],
      ),
      leftTipTitle: 'Order of Setup Best Practice',
      leftTipBody:
          'Always create **Academic Batches** and **Teachers** first before enrolling **Students** or **Scheduling Classes**, since students and classes link directly to an existing Batch.',
    ),

    // PAGE 6: SEC 2.A — ADMIN: MANAGING ACADEMIC BATCHES
    const _ManualPageSpec(
      sectionId: '2a',
      tocTitle: '  • 2.A Managing Academic Batches (Create, View Roster, Edit, Delete)',
      badge: 'SECTION 2.A  •  ACADEMIC BATCHES',
      headerTitle: 'Managing Academic Batches Step-by-Step',
      subtitle:
          'Organize students into structured cohorts and Dars levels before enrolling learners or assigning timetables.',
      screenshots: [
        _ScreenPreview('guide_screenshots/03b_admin_batches.png', 'Compact Academic Batches List'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Creating a New Academic Batch',
          steps: [
            (
              'Step 1 -> Open Academic Batches',
              'In the Admin Console bottom bar, tap **More** -> **Batches** (or tap the **Active Batches** KPI card on the Admin Dashboard).',
            ),
            (
              'Step 2 -> Tap "+ Add Batch"',
              'Tap the green **+ Add Batch** button at top-right to open the **Create New Batch** dialog.',
            ),
            (
              'Step 3 -> Fill Required Batch Fields & Save',
              'Enter **Batch Name *** (e.g., **8 th** or **9 th bach**), **Batch Number *** code (e.g., **8** or **3@2026**), and **Course *** name (e.g., **HS** or **Islamic Da\'wa**), then tap **Create Batch**.',
            ),
          ],
        ),
        _WorkflowBlock(
          heading: 'Viewing Enrolled Students, Editing & Deleting',
          startNumber: 4,
          steps: [
            (
              'Step 4 -> Tap Any Batch Card to Inspect Roster',
              'Tap directly on a white Batch card to slide up the **Enrolled Students** bottom sheet showing the total count, Roll Number badges, and student names inside that cohort.',
            ),
            (
              'Step 5 -> Edit or Delete a Batch',
              'Tap the soft-green **Edit** pencil icon on the bottom-right of a batch card to update its name, code, or course and tap **Save Changes**. Tap the soft-red **Trash** icon -> **Delete** in the confirmation popup to remove an unused batch.',
            ),
          ],
        ),
      ],
      leftTipTitle: 'Clean Batch Naming',
      leftTipBody:
          'Keep **Batch Number** short (e.g., **7, 8, 3@2026**) so it renders neatly inside pill badges on class schedules and student reports.',
    ),

    // PAGE 7: SEC 2.B — ADMIN: MANAGING TEACHERS & PUBLIC FACULTY
    const _ManualPageSpec(
      sectionId: '2b',
      tocTitle: '  • 2.B Managing Teachers (Mudarris) & Public Faculty Profiles',
      badge: 'SECTION 2.B  •  TEACHERS & MUDARRIS',
      headerTitle: 'Managing Teachers & Public Faculty Cards',
      subtitle:
          'Create Mudarris login credentials for attendance and marks entry, and curate the public Esteemed Mudarris faculty cards.',
      screenshots: [
        _ScreenPreview('guide_screenshots/03f_admin_teachers.png', 'Teacher Management & Shortcuts'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Adding or Editing a Teacher Login Account',
          steps: [
            (
              'Step 1 -> Navigate to Teacher Management',
              'Tap **More** -> **Teachers** (or tap the **Total Teachers** card on Admin Dashboard), then tap **Add Teacher** to open **Add New Teacher**.',
            ),
            (
              'Step 2 -> Upload Teacher Profile Photo (Cloudinary)',
              'Tap the circular avatar (**Tap to upload photo**) and choose **Take Photo** or **Choose from Gallery** (or **Remove Photo** later). The photo uploads automatically.',
            ),
            (
              'Step 3 -> Fill Credentials & Save Account',
              'Enter **Full Name ***, **Phone Number (Number) ***, **Email Address ***, **User Name (Username) *** (min 3 chars, e.g. **abdul_rahman**), and **Password *** (min 6 chars), then tap **Create Teacher Account**.',
            ),
            (
              'Step 4 -> View Classes, Toggle Status, Edit or Delete',
              'Tap a teacher card (or **Eye** icon) to inspect **Assigned Classes**. Tap the **ACTIVE / INACTIVE** badge to toggle status, the **Pencil** icon to update profile/password (**Save Changes**), or the **Trash** icon to delete.',
            ),
          ],
        ),
        _WorkflowBlock(
          heading: 'Publishing Public Landing Page Mudarris Showcase',
          startNumber: 5,
          steps: [
            (
              'Step 5 -> Open "Manage Public Faculty & Mudarris"',
              'Tap **Manage Public Faculty & Mudarris** inside Teachers (or tap the green notepad **Edit** icon at top-right when viewing the Public Landing Page). Tap **Add New Mudarris** (or **Seed Default Faculty**), upload photo, fill **Designation / Role**, **Qualifications**, **Specialization / Subjects**, **Scholarly Bio**, and **Sort Order**, then tap **Add Mudarris**.',
            ),
          ],
        ),
      ],
      leftTipTitle: 'Share Login Details Carefully',
      leftTipBody:
          'Teachers sign in under the **Teacher** login tab using either their **User Name** (e.g., **abdul_rahman**) or **Email Address** along with the **Password** set here.',
    ),

    // PAGE 8: SEC 2.C — ADMIN: MANAGING STUDENTS
    const _ManualPageSpec(
      sectionId: '2c',
      tocTitle: '  • 2.C Enrolling & Managing Students (Add, Search, Filter, Delete)',
      badge: 'SECTION 2.C  •  STUDENT ROSTER',
      headerTitle: 'Managing Students: Enroll, Search, Edit & Delete',
      subtitle:
          'Maintain the Firestore student roster with auto-generated unique Register Numbers, mandatory Date of Birth (DOB) for login, and Cloudinary photos.',
      screenshots: [
        _ScreenPreview('guide_screenshots/03c_admin_students.png', 'Student Roster & Filters'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Enrolling a New Student',
          steps: [
            (
              'Step 1 -> Open Student Roster & Tap "+ Add Student"',
              'Tap **Students** in the bottom navigation bar, then tap **+ Add Student** (**Add Student to Firestore** on tablet/desktop). Ensure at least one Batch exists first.',
            ),
            (
              'Step 2 -> Upload Photo & Verify Locked Register Number',
              'Optionally tap the circular avatar (**Tap to upload photo (Cloudinary)**) to select a student photo. Notice the **Register Number** box is **LOCKED** and auto-generates cleanly on save.',
            ),
            (
              'Step 3 -> Fill Mandatory Enrollment & Login Fields',
              'Enter **Full Name ***, tap **Date of Birth (DOB) *** to select the birth date (**DD/MM/YYYY** — required for Student Login), pick **Assigned Batch *** from the dropdown, and enter a unique **Roll Number (Unique in Batch) *** (e.g., **001**, **101**).',
            ),
            (
              'Step 4 -> Optional Details & Save Record',
              'Optionally add **Place / City (Optional)**, **Phone Number (Optional)**, and **Email Address (Optional)**, then tap **Add to Firestore**.',
            ),
          ],
        ),
        _WorkflowBlock(
          heading: 'Searching, Filtering, Editing & Cleanup Actions',
          startNumber: 5,
          steps: [
            (
              'Step 5 -> Filter Roster or Inspect Student Profile',
              'Type in **Search student...** (matches name or roll number) or select a cohort under **All Batches**. On any student card, tap **View Profile** to open full attendance & qualification history, **Edit** pencil (**Save Changes**), or **Delete** icon (**Delete Student**).',
            ),
          ],
        ),
      ],
      leftTipTitle: 'Database Cleanup Controls',
      leftTipBody:
          'Top toolbar buttons let Admins clear only seeded demo entries (**Delete Demo**, if present) or reset all test students (**Delete All** -> **Delete Everything**). Use with care!',
    ),

    // PAGE 9: SEC 2.D — ADMIN: SCHEDULING CLASSES & TIMETABLES
    const _ManualPageSpec(
      sectionId: '2d',
      tocTitle: '  • 2.D Scheduling Classes & Managing Weekly Timetables',
      badge: 'SECTION 2.D  •  CLASS MANAGEMENT',
      headerTitle: 'Scheduling Classes & Weekly Timetables',
      subtitle:
          'Assign Subjects, Mudarris teachers, Batches, recurring days of the week, and exact class timings so teachers can mark daily attendance.',
      screenshots: [
        _ScreenPreview('guide_screenshots/03d_admin_classes.png', 'Class Management & Timetable'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Creating a New Class Schedule',
          steps: [
            (
              'Step 1 -> Open Class Management',
              'Tap **Classes** in the bottom navigation bar (or tap **+ Schedule Class** inside the green Dashboard hero banner).',
            ),
            (
              'Step 2 -> Tap "+ Schedule Class"',
              'Tap the olive-green **+ Schedule Class** button to launch the **Schedule New Class** form dialog.',
            ),
            (
              'Step 3 -> Select Subject, Teacher & Target Batch',
              'Type **Subject / Topic *** (e.g., **HIFZ**, **ZANJAAN**, **Fiqh & Usool-ul-Fiqh**), choose **Assigned Teacher *** from the dropdown, and pick the **Target Batch *** (e.g., **8 th (8)**).',
            ),
            (
              'Step 4 -> Select Recurring Days & Timings, Then Save',
              'Tap day chips under **Class Days *** (**Mon**, **Tue**, **Wed**, **Thu**, **Fri**, **Sat**, **Sun**), tap **Start Time *** and **End Time *** clocks (End Time must be after Start Time), then tap **Save Class Schedule**.',
            ),
          ],
        ),
        _WorkflowBlock(
          heading: 'Searching, Inspecting & Updating Timetables',
          startNumber: 5,
          steps: [
            (
              'Step 5 -> Filter by Teacher/Batch or Use 3-Dot Menu',
              'Filter using **Search classes...**, **All Teachers**, and **All Batches**. Tap a card (or its top-right **3-dot menu**) and choose **View Details**, **Edit Class**, or **Delete Class**.',
            ),
          ],
        ),
      ],
      leftTipTitle: 'Automatic Teacher Dashboard Sync',
      leftTipBody:
          'Any class scheduled for today\'s weekday automatically shows under **Today\'s Schedule** on the assigned Mudarris\'s dashboard.',
    ),

    // PAGE 10: SEC 2.E — ADMIN: ATTENDANCE INSPECTOR & PDF REPORTS
    const _ManualPageSpec(
      sectionId: '2e',
      tocTitle: '  • 2.E Attendance Inspection & Exporting Monthly Register PDFs',
      badge: 'SECTION 2.E  •  ATTENDANCE & REPORTS',
      headerTitle: 'Attendance Inspector & Monthly PDF Registers',
      subtitle:
          'Audit daily attendance rates by batch and date range, review individual present/absent logs, and export official Monthly Matrix PDF registers.',
      screenshots: [
        _ScreenPreview('guide_screenshots/03g_admin_reports.png', 'Monthly Attendance Register Export'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Inspecting Batch Attendance Logs (Attendance Tab)',
          steps: [
            (
              'Step 1 -> Open "Attendance" Tab & Choose Date Filter',
              'Tap **Attendance** in the bottom navigation bar. Use the calendar dropdown to filter logs by **All Time**, **Today**, **This Week**, **This Month**, or **Custom Date / Range**.',
            ),
            (
              'Step 2 -> Select a Batch Card to Audit Records',
              'Tap any Batch card to view **Total Logs**, **Present Count**, **Absent Count**, and **Attendance Rate**. Filter student rows via search or **All Statuses** / **Present Only** / **Absent Only**.',
            ),
          ],
        ),
        _WorkflowBlock(
          heading: 'Exporting Monthly Attendance Register as PDF',
          startNumber: 3,
          steps: [
            (
              'Step 3 -> Open "Attendance Reports"',
              'Tap **More** -> **Attendance Reports** (or tap **Monthly Register PDF** on desktop/tablet Attendance Inspector).',
            ),
            (
              'Step 4 -> Choose Month, Batch & Academic Year',
              'Use **<** / **>** arrows (or tap the **Month & Year** selector) to pick the target month, pick a cohort under **BATCH SELECTOR**, and select **ACADEMIC YEAR**.',
            ),
            (
              'Step 5 -> Inspect Register Tabs & Tap "Export as PDF"',
              'Review data across the three tabs (**Student Summaries**, **Monthly Matrix**, **Daily Session Logs**), then tap **Export as PDF** (with the gold border) to generate, preview, share, or print the official Dars register.',
            ),
          ],
        ),
      ],
      leftTipTitle: 'System Settings Note',
      leftTipBody:
          'Under **More -> System Settings**, Admins can update **Academy Name**, **Institution Code**, **Academic Year**, **Current Term**, and **Contact Phone** saved in Firestore.',
    ),

    // PAGE 11: SEC 2.F — ADMIN: EVENTS & FEST + ADMIN MARKS AUDIT
    const _ManualPageSpec(
      sectionId: '2f',
      tocTitle: '  • 2.F Publishing Campus Events & Fest + Admin Marks Audit',
      badge: 'SECTION 2.F  •  EVENTS & MARKS AUDIT',
      headerTitle: 'Campus Events Publishing & Admin Marks Audit',
      subtitle:
          'Publish multi-photo campus fests, seminars, and competitions live across all portals, and audit, edit, or delete student exam records.',
      screenshots: [
        _ScreenPreview('guide_screenshots/03e_admin_events.png', 'Events & Fest Console'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Creating & Publishing a Campus Event / Fest',
          steps: [
            (
              'Step 1 -> Open "Events & Fest" & Tap "+ Add Event"',
              'Tap **More** -> **Events & Fest**, then tap the green **+ Add Event** button to launch the **Add Campus Event** sheet.',
            ),
            (
              'Step 2 -> Upload Poster & Multiple Gallery Photos',
              'Tap **+ Add Photos** to pick one or multiple images from your device (the first image automatically serves as the cover card photo; all photos upload to Cloudinary).',
            ),
            (
              'Step 3 -> Tag Category, Event Details & Bullet Lists',
              'Choose a **Category / Badge Tag** (**FEST**, **SEMINAR**, **COMPETITION**, **UPCOMING**, **CONVOCATION**, **PROGRAM**), fill **Event Title**, **Date & Time / Duration**, **Venue / Location**, **Short Highlight**, **Status / Entry Label** (default **Open for All**), and **Full Description**.',
            ),
            (
              'Step 4 -> Add Program Schedule Bullets & Publish',
              'Type items under **Key Highlights** and **Schedule / Programs List** tapping the **+** button after each item, then tap **Publish Event**. Events go live instantly on Public, Teacher, and Student screens.',
            ),
            (
              'Step 5 -> Manage Events & Audit Student Marks (Admin)',
              'Tap any event card to preview, or use its **Edit** pencil (**Save Changes**) / **Delete** icon. For marks auditing, open **More -> Student Marks**, filter by Class/Subject/Exam Type, and tap **Edit** or **Delete** (or **Enter Marks** to record new scores).',
            ),
          ],
        ),
      ],
      leftTipTitle: 'Multi-Portal Broadcast',
      leftTipBody:
          'Every published event appears automatically on the **Public Landing Page**, **Teacher Dashboard**, and **Student Dashboard** without needing an app update.',
    ),

    // PAGE 12: SEC 3 — TEACHER DASHBOARD & PORTAL NAVIGATION
    const _ManualPageSpec(
      sectionId: '3',
      tocTitle: 'Section 3: Complete Teacher (Mudarris) Guide',
      badge: 'SECTION 3  •  TEACHER PORTAL OVERVIEW',
      headerTitle: 'Mudarris Dashboard, Performance & Website Switch',
      subtitle:
          'Everything a Mudarris needs on one screen: daily classes, live attendance completion stats, quick marks entry, and 1-tap Public Home switching.',
      screenshots: [
        _ScreenPreview('guide_screenshots/04_teacher_dashboard.png', 'Teacher Dashboard (Mudarris)'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Understanding Your Mudarris Workspace',
          steps: [
            (
              'Step 1 -> Top Header Bar Controls',
              'Displays your name (**TEACHER** badge) and live clock pill. Top-right circular icons let you: tap **Home** (**Go to Landing Page**), check the **Notification Bell**, view your **Avatar** dot, or **Logout**.',
            ),
            (
              'Step 2 -> Noorani Emerald Hero Card & KPIs',
              'Shows how many classes are scheduled today plus two quick buttons: **Student Marks** and **My Classes**. Underneath, **Performance Overview** shows **Today\'s Classes**, **Total Classes**, **Student Marks**, **Batches**, and overall attendance progress.',
            ),
            (
              'Step 3 -> Bottom Bar & Today\'s Schedule Action Buttons',
              'Switch tabs smoothly via the bottom bar (**Dashboard**, **My Classes**, **Student Marks**, **All Students**). Scroll down to **Today\'s Schedule** cards and tap **Marks** or **Mark Attendance** directly.',
            ),
          ],
        ),
      ],
      rightTipTitle: 'Seamless Public Landing Page Switch',
      rightTipBody:
          'Tapping the **Home** icon at top-right lets you preview Campus Events & Mudarris pages **without signing out**. Tap **Back to Portal** (top-right) or your **Profile Avatar** in the bottom dock to jump straight back.',
    ),

    // PAGE 13: SEC 3.A — TEACHER: TAKING & EDITING DAILY ATTENDANCE
    const _ManualPageSpec(
      sectionId: '3a',
      tocTitle: '  • 3.A Taking & Updating Daily Class Attendance (Step-by-Step)',
      badge: 'SECTION 3.A  •  DAILY ATTENDANCE',
      headerTitle: 'Taking & Updating Class Attendance Step-by-Step',
      subtitle:
          'Record student presence in seconds with 1-tap P/A toggles, bulk All Present / All Absent helpers, and historical date editing up to 90 days back.',
      screenshots: [
        _ScreenPreview('guide_screenshots/04c_teacher_classes.png', 'My Classes 2x2 Grid'),
        _ScreenPreview('guide_screenshots/04d_teacher_attendance.png', 'Mark Attendance Roster'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Recording Today\'s Class Attendance',
          steps: [
            (
              'Step 1 -> Open Your Scheduled Class',
              'From **Dashboard**, tap **Mark Attendance** on any session under **Today\'s Schedule** — OR tap **My Classes** in the bottom bar and tap any class card (or tap **3-dot menu -> Mark Attendance**).',
            ),
            (
              'Step 2 -> Verify Session Date & Class Time',
              'At the top card, verify **Date** (defaults to Today) and **Time**. Watch the live **Present** / **Absent** summary pill above the chips.',
            ),
            (
              'Step 3 -> Use Quick Bulk Buttons ("All Present" / "All Absent")',
              'Under **Student Roster**, tap **All Present** (or **All Absent**) to quickly mark the majority of the class with one tap.',
            ),
            (
              'Step 4 -> Toggle Individual Students ("P" / "A") & Save',
              'Tap the circular green **P** / red **A** toggle beside any student to switch between **PRESENT** and **ABSENT**, then tap the green **Save Attendance** button.',
            ),
          ],
        ),
        _WorkflowBlock(
          heading: 'Reviewing / Editing Past Dates & Scheduling Classes',
          startNumber: 5,
          steps: [
            (
              'Step 5 -> Reviewing Past Logs & Scheduling',
              'To edit past attendance, tap the **Date:** chip and pick any date (up to 90 days prior). Existing records load automatically (**Existing Logs Loaded** badge); adjust toggles and tap **Update Attendance**. Teachers can also add classes via **+ Schedule** in **My Classes**; monthly register PDFs are exported in **Admin -> Attendance Reports -> Export as PDF**.',
            ),
          ],
        ),
      ],
      rightTipTitle: 'Confirm Saved Notification',
      rightTipBody:
          'Always wait for the green **"Attendance saved successfully"** (or **"Attendance updated successfully"**) banner before leaving the screen.',
    ),

    // PAGE 14: SEC 3.B — TEACHER: ADDING & MANAGING STUDENT MARKS
    const _ManualPageSpec(
      sectionId: '3b',
      tocTitle: '  • 3.B Adding & Managing Student Marks (By Batch & Single Student)',
      badge: 'SECTION 3.B  •  STUDENT MARKS ENTRY',
      headerTitle: 'Entering & Managing Student Marks Step-by-Step',
      subtitle:
          'Record Internal/Institutional test scores for an entire batch at once, or enter Single Student internal and External/Board marksheets with auto-grades.',
      screenshots: [
        _ScreenPreview('guide_screenshots/04b_teacher_marks.png', 'Student Marks Settings & Modes'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Workflow 1 — Entering Marks "By Batch" (Whole Class)',
          steps: [
            (
              'Step 1 -> Open "Student Marks" & Select "By Batch"',
              'Tap **Student Marks** in the bottom bar (or **Marks** on a class card) and make sure the top mode switch is set to **By Batch**.',
            ),
            (
              'Step 2 -> Choose Category, Exam Name, Subject, Date & Max Marks',
              'Keep **Internal / Institutional** selected. Type **EXAMINATION NAME** (or pick presets like **Unit Test 1**, **Mid-Term Exam**, **Annual / Final Exam**), verify **SUBJECT** and **EXAM DATE**, and set **MAX MARKS** (tap the checkmark icon to apply to every row).',
            ),
            (
              'Step 3 -> Select Batch/Class, Enter Scores & Tap "Save All Marks"',
              'Pick your Batch/Class from **Select Batch / Class**, type **MARKS OBTAINED** next to each student (Percentage & Grade auto-calculate live), then tap **Save All Marks**.',
            ),
          ],
        ),
        _WorkflowBlock(
          heading: 'Workflow 2 — "Single Student", External Board Exams & Editing Marks',
          startNumber: 4,
          steps: [
            (
              'Step 4 -> Recording for a "Single Student" or External Board Exam',
              'Switch top mode to **Single Student**, search & pick the student from **Select Student**, type **Marks Obtained** + optional **Teacher Remarks & Observations**, and tap **Save Student Mark**. Choosing **External / Board / Previous Academic** unlocks **BOARD / INSTITUTION NAME**, **YEAR OF PASSING**, plus **SSLC (10)** / **Plus Two** templates and **+ Add Subject**.',
            ),
            (
              'Step 5 -> Editing or Deleting Previously Recorded Marks',
              'To update saved Internal scores, re-select the same Batch/Class, Exam Name, Subject, and Date (**Saved** rows load automatically), modify scores, and save. Full record-level **Edit** / **Delete** audit controls are available under **Admin Console -> More -> Student Marks**.',
            ),
          ],
        ),
      ],
      leftTipTitle: 'Error Validation Guard',
      leftTipBody:
          'The app prevents saving invalid entries where **Marks Obtained** exceeds **Max Marks**, highlighting the row in red until corrected.',
    ),

    // PAGE 15: SEC 3.C — TEACHER: STUDENT ROSTERS & PORTAL SWITCHING
    const _ManualPageSpec(
      sectionId: '3c',
      tocTitle: '  • 3.C Exploring Student Rosters & Switching to Landing Page',
      badge: 'SECTION 3.C  •  ROSTER & NAVIGATION',
      headerTitle: 'Student Rosters & Switching Between Portals',
      subtitle:
          'Quickly look up any student\'s Roll Number, contact info, attendance records, and academic marksheet, or jump smoothly to the Public Website.',
      screenshots: [
        _ScreenPreview('guide_screenshots/04e_teacher_students.png', 'Teacher All Students Directory'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Searching Students & Inspecting Profiles',
          steps: [
            (
              'Step 1 -> Open "All Students" from the Bottom Navigation Bar',
              'Tap **All Students** (right-most tab). The header pill displays **Enrolled Students: X of Y** across all active academy cohorts.',
            ),
            (
              'Step 2 -> Search by Name/Roll or Filter by Batch',
              'Type a student\'s name, roll number, or batch in **Search student by name or roll...**, or pick a specific cohort from the **All Batches** filter dropdown.',
            ),
            (
              'Step 3 -> View Full Profile or Quick Summary Sheet',
              'Tap any student card (or the green **View Profile >** pill button) to inspect their full profile, attendance history, and examination marks. Long-press any card for a quick slide-up summary.',
            ),
          ],
        ),
        _WorkflowBlock(
          heading: 'Switching to Public Landing Page & Returning',
          startNumber: 4,
          steps: [
            (
              'Step 4 -> Tap the "Home" Icon -> Return with "Back to Portal"',
              'Tap the circular **Home** icon in the top Teacher AppBar to browse Campus Events, Downloads, and Faculty profiles as a visitor. When finished, tap **Back to Portal** (top-right green pill) or your bottom **Profile** avatar to return immediately.',
            ),
          ],
        ),
      ],
      leftTipTitle: 'Class Card Shortcut Menu',
      leftTipBody:
          'In **My Classes**, tapping the **3-dot menu** at top-right of any class card gives direct links to **Mark Attendance**, **Enter / View Marks**, **Edit Class**, and **Delete Class**.',
    ),

    // PAGE 16: SEC 4 — STUDENT PORTAL: LOGIN, KPIS & CAMPUS EVENTS
    const _ManualPageSpec(
      sectionId: '4',
      tocTitle: 'Section 4: Complete Student & Parent Guide',
      badge: 'SECTION 4  •  STUDENT PORTAL GUIDE',
      headerTitle: 'Student Portal: Sign-In, Overview & Campus Events',
      subtitle:
          'Students and parents enjoy passwordless DOB login, instant academic KPI cards, and interactive access to Campus Events & photo downloads.',
      screenshots: [
        _ScreenPreview('guide_screenshots/05_student_dashboard.png', 'Student Dashboard & KPIs'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Logging In & Understanding Your Dashboard',
          steps: [
            (
              'Step 1 -> Sign In Without a Password (Roll No / Name + DOB)',
              'Open **Portal Login** -> switch toggle to **Student** -> enter your **Student Name or Admission Number** (or Roll Number) -> pick your **Date of Birth (DOB)** -> tap **Login as Student**.',
            ),
            (
              'Step 2 -> Review Student Identity Banner',
              'Top green card displays your photo avatar, **Assalamu Alaikum** greeting, assigned **Batch**, **ACTIVE** status badge, **Roll No**, **Admission** number, **DOB**, and **Place**.',
            ),
            (
              'Step 3 -> Check Real-Time Overview KPI Cards',
              'Inspect the 4 live metric tiles immediately below: **Attendance Rate** (with attended count), **Enrolled Subjects**, **Published Results**, and **Average Score %**.',
            ),
            (
              'Step 4 -> Browse Campus Events & Download Photos',
              'Swipe horizontally in **Campus Events & Fest**, tap **View Details** -> switch to **Gallery** -> tap any image -> tap the top-right **Save Photo** download icon.',
            ),
          ],
        ),
      ],
      leftTipTitle: 'Forgot Your Roll Number or DOB?',
      leftTipBody:
          'Contact your class Mudarris or the Campus Admin Office so they can verify or update your **Date of Birth (DOB)** and **Roll Number** in Firestore.',
    ),

    // PAGE 17: SEC 4.B — STUDENT: ATTENDANCE LOGS & PUBLISHED MARKS
    const _ManualPageSpec(
      sectionId: '4b',
      tocTitle: '  • 4.B Tracking Attendance Filters & Checking Published Exam Marks',
      badge: 'SECTION 4.B  •  ATTENDANCE & RESULTS',
      headerTitle: 'Checking Attendance History & Published Results',
      subtitle:
          'Filter class-by-class attendance over custom date periods and review detailed exam scorecards with percentage bars and teacher remarks.',
      screenshots: [
        _ScreenPreview('guide_screenshots/05b_student_attendance.png', 'My Attendance & Date Filter'),
        _ScreenPreview('guide_screenshots/05c_student_marks.png', 'Published Marks Scorecard'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Checking Attendance Percentage & Filtering Logs',
          steps: [
            (
              'Step 1 -> Open "My Attendance" Tab',
              'Scroll below Campus Events and make sure the **My Attendance** tab is selected. Review **Total Marked**, **Present**, **Absent**, and **Attendance %** at the top.',
            ),
            (
              'Step 2 -> Filter by Today, Week, Month or Custom Date Range',
              'Under **Recent Session Log**, tap the calendar dropdown (default **All Time**) and pick **Today**, **This Week**, **This Month**, or **Custom Date / Range**. All stats and **PRESENT / ABSENT** rows recalculate immediately.',
            ),
          ],
        ),
        _WorkflowBlock(
          heading: 'Viewing Published Exam Results & Subject Breakdown',
          startNumber: 3,
          steps: [
            (
              'Step 3 -> Switch to the "Published Marks" Tab',
              'Tap **Published Marks** on the tab bar (**Published Examination Results**) to view every evaluated assessment.',
            ),
            (
              'Step 4 -> Review Score, Percentage Bar, Grades & Remarks',
              'Each exam card displays the **Exam Name**, **Subject** (or **Subject Breakdown** table for multi-subject/board exams), **Exam Date**, **Grade Badge** (**A+**, **A**, etc.), **Passed** pill, score (**e.g., 100 / 100**), progress bar, and teacher remarks.',
            ),
          ],
        ),
      ],
      rightTipTitle: 'Color-Coded Progress Indicator',
      rightTipBody:
          'Score progress bars turn **Emerald Green** at 75%+, **Amber Gold** at 50%-74%, and **Red** below 50% for quick visual performance tracking.',
    ),

    // PAGE 18: SEC 4.C — STUDENT: TIMETABLE, DIGITAL ID CARD & SIGN OUT
    const _ManualPageSpec(
      sectionId: '4c',
      tocTitle: '  • 4.C Enrolled Subjects Timetable, Digital ID Card & Sign Out',
      badge: 'SECTION 4.C  •  TIMETABLE & STUDENT ID',
      headerTitle: 'Curriculum Timetable, Digital Student ID & Sign Out',
      subtitle:
          'View your active batch\'s subjects, Mudarris instructors, and weekly class timings, and carry your verified Masjid Al Fatah Digital Student ID.',
      screenshots: [
        _ScreenPreview('guide_screenshots/05d_student_id_card.png', 'Official Student Identification Card'),
      ],
      workflows: [
        _WorkflowBlock(
          heading: 'Checking Subjects & Official Digital ID Card',
          steps: [
            (
              'Step 1 -> Check "Enrolled Subjects" & Class Timetable',
              'Tap the **Enrolled Subjects** tab (**Curriculum & Class Timetable**) to see every subject assigned to your batch, including the **Mudarris / Teacher name**, optional room, repeating weekdays badge, and **Start - End** class timings.',
            ),
            (
              'Step 2 -> Open "Student ID & Profile" Tab',
              'Swipe the tab strip left if needed and tap **Student ID & Profile** to view your **Official Student Identification Card**.',
            ),
            (
              'Step 3 -> Verify All Official Credentials',
              'Your card lists your verified photo, **Student Full Name**, **Admission Number**, **Roll Number**, **Enrolled Batch**, **Date of Birth (DOB)**, **Place / City**, **Contact Phone**, **Email Address**, and **Status** (**ACTIVE**).',
            ),
            (
              'Step 4 -> Sign Out Safely on Shared Devices',
              'When using a parent\'s or shared device, tap the red **Sign Out** icon in the top-right AppBar corner and confirm **Sign Out** in the popup dialog.',
            ),
          ],
        ),
      ],
      referenceTable: _ReferenceTable(
        heading: 'Official Campus Support & Inquiry Channels',
        headers: ['Channel', 'Details'],
        rows: [
          ['Institution', 'Masjid Al Fatah Integrated Dars, Pulamanthole, Malappuram'],
          ['Phone / WhatsApp', '+91 90612 92081 (Tap Call Us / WhatsApp on Public Home)'],
          ['Official Email', 'alfatahintegrateddars@gmail.com'],
        ],
      ),
      leftTipTitle: 'Data Sync Guarantee',
      leftTipBody:
          'Student Attendance and Published Marks stream live from Firebase Firestore — new entries saved by your Mudarris appear automatically.',
    ),
  ];

  // Compute exact 1-based page numbers dynamically (Page 1 = Cover & Full Table of Contents)
  final totalPages = 1 + pages.length;
  final Map<String, int> tocPageNumbers = {};
  for (int i = 0; i < pages.length; i++) {
    tocPageNumbers[pages[i].sectionId] = i + 2;
  }

  // ─── PAGE 1: COVER PAGE & TABLE OF CONTENTS ──────────────────────────────────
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
              // Top Forest Green Hero Banner
              pw.Container(
                padding: const pw.EdgeInsets.fromLTRB(32, 32, 32, 24),
                decoration: pw.BoxDecoration(
                  color: forestGreen,
                  borderRadius: const pw.BorderRadius.only(
                    bottomLeft: pw.Radius.circular(30),
                    bottomRight: pw.Radius.circular(30),
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      children: [
                        pw.Container(
                          width: 54,
                          height: 54,
                          padding: const pw.EdgeInsets.all(9),
                          decoration: pw.BoxDecoration(
                            color: white,
                            borderRadius: pw.BorderRadius.circular(15),
                          ),
                          child: pw.Image(logoImg, fit: pw.BoxFit.contain),
                        ),
                        pw.SizedBox(width: 14),
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                              decoration: pw.BoxDecoration(
                                color: deepEmerald,
                                borderRadius: pw.BorderRadius.circular(6),
                              ),
                              child: pw.Text(
                                'COMPLETE OPERATIONAL HANDBOOK',
                                style: pw.TextStyle(
                                  fontSize: 8,
                                  fontWeight: pw.FontWeight.bold,
                                  color: mintTint,
                                  letterSpacing: 0.9,
                                ),
                              ),
                            ),
                            pw.SizedBox(height: 5),
                            pw.Text(
                              'Masjid Al Fatah Integrated Dars • Pulamanthole, Malappuram',
                              style: pw.TextStyle(
                                fontSize: 11.5,
                                color: mintTint,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 16),
                    pw.Text(
                      'Al Fatah Dars —\nComplete App User & Training Manual',
                      style: pw.TextStyle(
                        fontSize: 25,
                        fontWeight: pw.FontWeight.bold,
                        color: white,
                        lineSpacing: 3.5,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      'Comprehensive, screen-verified operational instructions for Public Visitors, Administrators, Mudarris (Teachers), and Students & Parents.',
                      style: pw.TextStyle(
                        fontSize: 10.2,
                        color: const PdfColor.fromInt(0xFFD9EAD3),
                        lineSpacing: 2.2,
                      ),
                    ),
                  ],
                ),
              ),

              // Table of Contents Container
              pw.Expanded(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(32, 16, 32, 18),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'Table of Contents',
                            style: pw.TextStyle(
                              fontSize: 14.5,
                              fontWeight: pw.FontWeight.bold,
                              color: slateDark,
                            ),
                          ),
                          pw.Text(
                            '$totalPages Pages  •  Verified on Android v1.0.0',
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                              color: forestGreen,
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 8),
                      pw.Expanded(
                        child: pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: pw.BoxDecoration(
                            color: white,
                            borderRadius: pw.BorderRadius.circular(12),
                            border: pw.Border.all(color: softOliveBorder),
                          ),
                          child: pw.Column(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                            children: pages.map((spec) {
                              final pNum = tocPageNumbers[spec.sectionId]!;
                              final isMainSection = !spec.tocTitle.startsWith('  ');
                              return pw.Container(
                                padding: pw.EdgeInsets.symmetric(
                                  vertical: isMainSection ? 3.5 : 1.5,
                                  horizontal: 4,
                                ),
                                decoration: isMainSection
                                    ? const pw.BoxDecoration(
                                        color: PdfColor.fromInt(0xFFF3F8F1),
                                        borderRadius: pw.BorderRadius.all(pw.Radius.circular(5)),
                                      )
                                    : null,
                                child: pw.Row(
                                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                                  children: [
                                    pw.Expanded(
                                      child: pw.Text(
                                        spec.tocTitle,
                                        style: pw.TextStyle(
                                          fontSize: isMainSection ? 9.6 : 8.7,
                                          fontWeight: isMainSection ? pw.FontWeight.bold : pw.FontWeight.normal,
                                          color: isMainSection ? forestGreen : slateDark,
                                        ),
                                      ),
                                    ),
                                    pw.Text(
                                      'Page $pNum',
                                      style: pw.TextStyle(
                                        fontSize: isMainSection ? 9.0 : 8.4,
                                        fontWeight: pw.FontWeight.bold,
                                        color: isMainSection ? forestGreen : slateLight,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      pw.SizedBox(height: 10),
                      // Bottom Cover Info Strip
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: pw.BoxDecoration(
                          color: mintTint,
                          borderRadius: pw.BorderRadius.circular(10),
                          border: pw.Border.all(color: softOliveBorder),
                        ),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text(
                                  'Official Help & Office Support',
                                  style: pw.TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: pw.FontWeight.bold,
                                    color: forestGreen,
                                  ),
                                ),
                                pw.Text(
                                  'Pulamanthole, Malappuram • +91 90612 92081 • alfatahintegrateddars@gmail.com',
                                  style: pw.TextStyle(fontSize: 8.5, color: slateDark),
                                ),
                              ],
                            ),
                            pw.Text(
                              'Edition: Mobile v1.0.0',
                              style: pw.TextStyle(
                                fontSize: 8.5,
                                fontWeight: pw.FontWeight.bold,
                                color: forestGreen,
                              ),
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

  // ─── BUILD ALL CONTENT PAGES SEQUENTIALLY ────────────────────────────────────
  for (int idx = 0; idx < pages.length; idx++) {
    final spec = pages[idx];
    final pageNum = idx + 2;
    final loadedShots = <(pw.MemoryImage, String)>[];
    for (final s in spec.screenshots) {
      loadedShots.add((await loadImg(s.assetPath), s.caption));
    }

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 22, 28, 20),
        build: (context) {
          final hasDualShots = loadedShots.length >= 2;
          final phoneWidth = hasDualShots ? 148.0 : 184.0;

          return pw.Container(
            color: warmIvory,
            padding: const pw.EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                buildPageHeader(spec.badge, spec.headerTitle, pageNum, totalPages),
                pw.SizedBox(height: 6),
                pw.Text(
                  spec.subtitle,
                  style: pw.TextStyle(
                    fontSize: 9.2,
                    color: slateMuted,
                    lineSpacing: 1.9,
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Expanded(
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      // Left Column: Real Android Screenshot(s) + Left Tip Box
                      pw.SizedBox(
                        width: hasDualShots ? 156 : 192,
                        child: pw.Column(
                          mainAxisAlignment: pw.MainAxisAlignment.start,
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            buildPhoneMockup(
                              loadedShots[0].$1,
                              width: phoneWidth,
                              caption: loadedShots[0].$2,
                            ),
                            if (hasDualShots) ...[
                              pw.SizedBox(height: 10),
                              buildPhoneMockup(
                                loadedShots[1].$1,
                                width: phoneWidth,
                                caption: loadedShots[1].$2,
                              ),
                            ],
                            if (spec.leftTipTitle != null && spec.leftTipBody != null) ...[
                              pw.SizedBox(height: 10),
                              buildTipCallout(spec.leftTipTitle!, spec.leftTipBody!),
                            ],
                          ],
                        ),
                      ),
                      pw.SizedBox(width: 14),
                      // Right Column: Detailed Workflows, Tables & Notes
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            ...spec.workflows.map((wf) {
                              return pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  if (wf.heading != null) ...[
                                    pw.Padding(
                                      padding: const pw.EdgeInsets.only(bottom: 6, top: 2),
                                      child: pw.Text(
                                        wf.heading!,
                                        style: pw.TextStyle(
                                          fontSize: 10.6,
                                          fontWeight: pw.FontWeight.bold,
                                          color: forestGreen,
                                        ),
                                      ),
                                    ),
                                  ],
                                  ...wf.steps.asMap().entries.map(
                                        (e) => buildStepCard(
                                          wf.startNumber + e.key,
                                          e.value.$1,
                                          e.value.$2,
                                        ),
                                      ),
                                  pw.SizedBox(height: 3),
                                ],
                              );
                            }),
                            if (spec.referenceTable != null)
                              buildReferenceTable(spec.referenceTable!),
                            if (spec.rightTipTitle != null && spec.rightTipBody != null) ...[
                              pw.SizedBox(height: 4),
                              buildTipCallout(spec.rightTipTitle!, spec.rightTipBody!),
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

  final outFile = File('Al_Fatah_Dars_User_Guide1.pdf');
  await outFile.writeAsBytes(await doc.save());
  stdout.writeln(
    'Generated ${outFile.path} ($totalPages pages, ${await outFile.length()} bytes)',
  );
}
