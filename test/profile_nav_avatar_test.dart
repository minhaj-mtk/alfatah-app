import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:academic_management_system/widgets/public_curved_bottom_nav_bar.dart';

void main() {
  testWidgets('PublicCurvedBottomNavBar renders fallback person icon when unauthenticated / null avatar', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: PublicCurvedBottomNavBar(
            currentIndex: 0,
            onTabSelected: (_) {},
          ),
        ),
      ),
    );

    // Profile label should be present
    expect(find.text('Profile'), findsOneWidget);

    // When unauthenticated / no avatarUrl, renders Icons.person_outline_rounded
    expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);

    // No Image.network should be loaded
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('PublicCurvedBottomNavBar renders circular avatar with muted border when unselected', (WidgetTester tester) async {
    const testAvatarUrl = 'https://example.com/avatar.jpg';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: PublicCurvedBottomNavBar(
            currentIndex: 0, // Unselected Profile tab
            onTabSelected: (_) {},
            avatarUrl: testAvatarUrl,
          ),
        ),
      ),
    );

    // Profile label still present
    expect(find.text('Profile'), findsOneWidget);

    // Avatar ClipOval exists
    expect(find.byType(ClipOval), findsOneWidget);

    // Find the avatar container
    final containerFinder = find.ancestor(
      of: find.byType(ClipOval),
      matching: find.byType(AnimatedContainer),
    );
    expect(containerFinder, findsOneWidget);

    final container = tester.widget<AnimatedContainer>(containerFinder);
    final boxDecoration = container.decoration as BoxDecoration;

    // Verify circular shape and 26x26 size
    expect(boxDecoration.shape, BoxShape.circle);
    expect(container.constraints?.maxWidth, 26.0);
    expect(container.constraints?.maxHeight, 26.0);

    // Unselected border: 1.0px muted outline
    final border = boxDecoration.border as Border;
    expect(border.top.color, const Color(0xFFCBD5E1));
    expect(border.top.width, 1.0);
  });

  testWidgets('PublicCurvedBottomNavBar renders circular avatar with 2px Forest Green border when selected', (WidgetTester tester) async {
    const testAvatarUrl = 'https://example.com/avatar.jpg';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: PublicCurvedBottomNavBar(
            currentIndex: 3, // Selected Profile tab
            onTabSelected: (_) {},
            avatarUrl: testAvatarUrl,
          ),
        ),
      ),
    );

    // Find the avatar container
    final containerFinder = find.ancestor(
      of: find.byType(ClipOval),
      matching: find.byType(AnimatedContainer),
    );
    expect(containerFinder, findsOneWidget);

    final container = tester.widget<AnimatedContainer>(containerFinder);
    final boxDecoration = container.decoration as BoxDecoration;

    // Selected border: 2.0px Forest Green (0xFF1D4314)
    final border = boxDecoration.border as Border;
    expect(border.top.color, const Color(0xFF1D4314));
    expect(border.top.width, 2.0);
  });
}
