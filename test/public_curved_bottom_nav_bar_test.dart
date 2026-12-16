import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:academic_management_system/widgets/public_curved_bottom_nav_bar.dart';
import 'package:academic_management_system/core/route_guard.dart';

void main() {
  testWidgets('PublicCurvedBottomNavBar renders all items and handles tab switching', (WidgetTester tester) async {
    int selectedTab = 0;
    bool profileTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        routes: {
          AppRoutes.login: (context) => const Scaffold(body: Text('Login Screen Mock')),
        },
        home: StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              floatingActionButton: PublicCurvedNavFab(
                onTap: () => showPublicQuickActionsSheet(context),
              ),
              floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
              bottomNavigationBar: PublicCurvedBottomNavBar(
                currentIndex: selectedTab,
                onTabSelected: (index) {
                  setState(() => selectedTab = index);
                },
                onProfileTap: () {
                  profileTapped = true;
                  Navigator.pushNamed(context, AppRoutes.login);
                },
              ),
            );
          },
        ),
      ),
    );

    // Verify all 4 labels are present
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Programs'), findsOneWidget);
    expect(find.text('Mudarris'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    // Verify Center FAB is present
    expect(find.byType(PublicCurvedNavFab), findsOneWidget);

    // Verify BottomAppBar has circular notched shape
    final bottomAppBar = tester.widget<BottomAppBar>(find.byType(BottomAppBar));
    expect(bottomAppBar.shape, isA<CircularNotchedRectangle>());
    expect(bottomAppBar.notchMargin, 8.0);

    // Tap 'Programs' item (index 1)
    await tester.tap(find.text('Programs'));
    await tester.pumpAndSettle();
    expect(selectedTab, 1);

    // Tap 'Mudarris' item (index 2)
    await tester.tap(find.text('Mudarris'));
    await tester.pumpAndSettle();
    expect(selectedTab, 2);

    // Tap 'Profile' item (index 3) - should trigger onProfileTap and navigate to /login
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(profileTapped, isTrue);
    expect(find.text('Login Screen Mock'), findsOneWidget);
  });

  testWidgets('PublicCurvedNavFab opens quick actions bottom sheet on tap', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: Builder(
            builder: (context) => PublicCurvedNavFab(
              onTap: () => showPublicQuickActionsSheet(context),
            ),
          ),
        ),
      ),
    );

    // Tap the FAB to open bottom sheet
    await tester.tap(find.byType(PublicCurvedNavFab));
    await tester.pumpAndSettle();

    // Verify sheet items
    expect(find.text('Quick Services & Inquiries'), findsOneWidget);
    expect(find.text('Admissions & Enrollment Inquiry'), findsOneWidget);
    expect(find.text('Curriculum & Syllabi Overview'), findsOneWidget);
    expect(find.text('Meet Our Mudarris Faculty'), findsOneWidget);
    expect(find.text('Call Campus Office'), findsOneWidget);
  });
}
