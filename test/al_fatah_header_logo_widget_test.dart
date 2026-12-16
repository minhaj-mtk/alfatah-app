import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:academic_management_system/widgets/al_fatah_header_logo_widget.dart';

void main() {
  testWidgets('AlFatahHeaderLogoWidget displays static location label without dropdown arrow or redirect', (WidgetTester tester) async {
    bool headerTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            title: AlFatahHeaderLogoWidget(
              onTap: () => headerTapped = true,
            ),
          ),
        ),
      ),
    );

    // Verify Title text is rendered
    expect(find.text('Al Fatah Dars'), findsOneWidget);

    // Verify Badge 'DARS' is rendered
    expect(find.text('DARS'), findsOneWidget);

    // Verify Location text is rendered statically
    expect(find.text('Pulamanthole, Malappuram'), findsOneWidget);

    // Verify Location pin icon is rendered and dropdown arrow is absent
    expect(find.byIcon(Icons.location_on), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);

    // Verify tapping title/logo triggers onTap
    await tester.tap(find.text('Al Fatah Dars'));
    await tester.pump();
    expect(headerTapped, isTrue);
  });

  testWidgets('AlFatahHeaderLogoWidget supports custom values and toggles', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            title: const AlFatahHeaderLogoWidget(
              title: 'Custom Title',
              badgeText: 'ACADEMY',
              locationText: 'Calicut, Kerala',
            ),
          ),
        ),
      ),
    );

    expect(find.text('Custom Title'), findsOneWidget);
    expect(find.text('ACADEMY'), findsOneWidget);
    expect(find.text('Calicut, Kerala'), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);
  });
}
