import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:academic_management_system/core/app_theme.dart';
import 'package:academic_management_system/core/constants.dart';
import 'package:academic_management_system/core/route_guard.dart';
import 'package:academic_management_system/screens/public/public_home_screen.dart';
import 'package:academic_management_system/screens/public/widgets/public_header.dart';
import 'package:academic_management_system/screens/public/widgets/public_hero_banner.dart';
import 'package:academic_management_system/screens/public/widgets/vision_mission_section.dart';
import 'package:academic_management_system/screens/public/widgets/programs_batches_section.dart';
import 'package:academic_management_system/screens/public/widgets/faculty_showcase_section.dart';
import 'package:academic_management_system/screens/public/widgets/contact_location_footer.dart';

void main() {
  Widget createTestWidget() {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      home: const PublicHomeScreen(),
      routes: {
        AppRoutes.login: (context) => const Scaffold(body: Text('Login Screen Mock')),
      },
    );
  }

  testWidgets('PublicHomeScreen renders all major sections and components', (WidgetTester tester) async {
    // Set a tablet/desktop screen size to allow layout elements to render comfortably
    tester.view.physicalSize = const Size(1280, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(createTestWidget());
    await tester.pump();

    // Verify PublicHeader is present
    expect(find.byType(PublicHeader), findsOneWidget);
    expect(find.text('Portal Login'), findsWidgets);

    // Verify PublicHeroBanner is present
    expect(find.byType(PublicHeroBanner), findsOneWidget);
    expect(find.text(AppConstants.arabicName), findsWidgets);
    expect(find.text(AppConstants.appFullName), findsWidgets);
    expect(find.text('Call Now'), findsWidgets);
    expect(find.text('Open Map'), findsWidgets);

    // Verify Vision & Mission Section is present
    expect(find.byType(VisionMissionSection), findsOneWidget);
    expect(find.text('Our Vision'), findsOneWidget);
    expect(find.text('Our Mission'), findsOneWidget);

    // Verify Programs & Batches Section is present
    expect(find.byType(ProgramsBatchesSection), findsOneWidget);

    // Verify Faculty Showcase Section is present
    expect(find.byType(FacultyShowcaseSection), findsOneWidget);

    // Verify Contact & Location Footer is present
    expect(find.byType(ContactLocationFooter), findsOneWidget);

    // Pump pending video banner transition timer
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('MaterialApp boots without assertion error when initialRoute is "/" with routes table', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        initialRoute: AppRoutes.publicHome,
        routes: {
          AppRoutes.publicHome: (context) => const PublicHomeScreen(),
          AppRoutes.home: (context) => const PublicHomeScreen(),
          AppRoutes.login: (context) => const Scaffold(body: Text('Login Screen Mock')),
        },
      ),
    );
    await tester.pump();
    expect(find.byType(PublicHomeScreen), findsOneWidget);

    // Pump pending video banner transition timer
    await tester.pump(const Duration(seconds: 3));
  });
}
