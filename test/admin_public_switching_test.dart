import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:academic_management_system/screens/public/public_home_screen.dart';
import 'package:academic_management_system/screens/public/widgets/public_header.dart';
import 'package:academic_management_system/screens/public/widgets/public_mobile_app_view.dart';
import 'package:academic_management_system/widgets/public_curved_bottom_nav_bar.dart';
import 'package:academic_management_system/core/route_guard.dart';

void main() {
  testWidgets('PublicHeader displays Back to Admin Console when admin is active and handles return callback', (WidgetTester tester) async {
    bool returnedToAdmin = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: PublicHeader(
            isAdminSession: true,
            onReturnToAdmin: () {
              returnedToAdmin = true;
            },
          ),
          body: const SizedBox(),
        ),
      ),
    );

    // Verify 'Back to Admin Console' text is shown instead of 'Portal Login'
    expect(find.text('Back to Admin Console'), findsOneWidget);
    expect(find.text('Portal Login'), findsNothing);
    expect(find.byIcon(Icons.admin_panel_settings_rounded), findsOneWidget);

    // Tap 'Back to Admin Console'
    await tester.tap(find.text('Back to Admin Console'));
    await tester.pump();
    expect(returnedToAdmin, isTrue);
  });

  testWidgets('PublicHeader displays Portal Login when guest visitor', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          appBar: PublicHeader(
            isAdminSession: false,
          ),
          body: SizedBox(),
        ),
      ),
    );

    expect(find.text('Portal Login'), findsOneWidget);
    expect(find.text('Back to Admin Console'), findsNothing);
  });

  testWidgets('PublicHomeScreen renders admin preview banner and adapts for admin on mobile', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(750, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        routes: {
          AppRoutes.adminDashboard: (context) => const Scaffold(body: Text('Admin Dashboard Mock')),
        },
        home: const PublicHomeScreen(
          isAdminPreview: true,
        ),
      ),
    );
    await tester.pump();

    // Verify Admin Preview Mode notice banner is displayed
    expect(find.text('Admin Preview Mode • Return to Dashboard'), findsOneWidget);
    expect(find.text('Back to Admin'), findsOneWidget);
    expect(find.byIcon(Icons.admin_panel_settings_rounded), findsWidgets);

    // Tap 'Back to Admin' button
    await tester.tap(find.text('Back to Admin'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Admin Dashboard Mock'), findsOneWidget);
  });

  testWidgets('PublicCurvedBottomNavBar fires onProfileTap when profile tab is tapped', (WidgetTester tester) async {
    bool profileTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: PublicCurvedBottomNavBar(
            currentIndex: 0,
            onTabSelected: (_) {},
            onProfileTap: () {
              profileTapped = true;
            },
          ),
        ),
      ),
    );

    // Profile tab is labeled 'Profile'
    expect(find.text('Profile'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pump();

    expect(profileTapped, isTrue);
  });

  testWidgets('PublicMobileAppView Profile bottom nav tap returns to Admin when admin is active', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(750, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        routes: {
          AppRoutes.adminDashboard: (context) => const Scaffold(body: Text('Admin Dashboard Mock')),
        },
        home: const PublicMobileAppView(
          isAdminPreview: true,
        ),
      ),
    );
    await tester.pump();

    // Verify Profile tab exists and tap it
    expect(find.text('Profile'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // Should return to Admin Dashboard without asking to log in
    expect(find.text('Admin Dashboard Mock'), findsOneWidget);
  });
}


