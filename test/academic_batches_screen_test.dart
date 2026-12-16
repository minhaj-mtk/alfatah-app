import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:academic_management_system/providers/academic_provider.dart';
import 'package:academic_management_system/models/batch_model.dart';
import 'package:academic_management_system/models/student_model.dart';
import 'package:academic_management_system/models/class_model.dart';
import 'package:academic_management_system/models/faculty_model.dart';
import 'package:academic_management_system/models/teacher_model.dart';
import 'package:academic_management_system/screens/teacher/teacher_batches_screen.dart';
import 'package:academic_management_system/screens/teacher/academic_batches_screen.dart';
import 'package:academic_management_system/screens/teacher/widgets/teacher_glass_bottom_nav_bar.dart';
import 'package:academic_management_system/core/route_guard.dart';

class MockAcademicProvider extends ChangeNotifier implements AcademicProvider {
  @override
  List<BatchModel> batches = [
    BatchModel(
      batchId: 'b1',
      batchName: 'CS 2026 Batch A',
      batchNumber: 'CS-01',
      courseName: 'Computer Science',
      createdAt: DateTime.now(),
    ),
  ];

  @override
  List<StudentModel> students = [];

  @override
  List<ClassModel> classes = [];

  @override
  List<FacultyModel> faculty = [];

  @override
  List<TeacherModel> teachers = [];

  @override
  bool isLoading = false;

  @override
  String? errorMessage;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Widget buildTestScreen({AcademicProvider? provider, Widget? screen}) {
    return ChangeNotifierProvider<AcademicProvider>.value(
      value: provider ?? MockAcademicProvider(),
      child: MaterialApp(
        routes: {
          AppRoutes.teacherDashboard: (context) => const Scaffold(body: Text('Dashboard Mock')),
          AppRoutes.teacherClasses: (context) => const Scaffold(body: Text('Classes Mock')),
          AppRoutes.teacherMarks: (context) => const Scaffold(body: Text('Marks Mock')),
          AppRoutes.teacherStudents: (context) => const Scaffold(body: Text('Students Mock')),
        },
        home: screen ?? const AcademicBatchesScreen(),
      ),
    );
  }

  testWidgets('AcademicBatchesScreen displays AppBar with back button and Academic Batches title', (WidgetTester tester) async {
    await tester.pumpWidget(buildTestScreen());
    await tester.pump();

    // Verify AppBar and title
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.text('Academic Batches'), findsOneWidget);

    // Verify Back Button (IconButton with Icons.arrow_back)
    final backButtonFinder = find.byWidgetPredicate(
      (widget) => widget is IconButton && (widget.icon is Icon && (widget.icon as Icon).icon == Icons.arrow_back),
    );
    expect(backButtonFinder, findsOneWidget);
  });

  testWidgets('AcademicBatchesScreen includes Teacher Bottom Navigation Bar with 4 tabs', (WidgetTester tester) async {
    await tester.pumpWidget(buildTestScreen());
    await tester.pump();

    // Verify BottomNavigationBar presence
    expect(find.byType(TeacherGlassBottomNavBar), findsOneWidget);

    // Verify all standard 4 tabs
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('My Classes'), findsOneWidget);
    expect(find.text('Student Marks'), findsOneWidget);
    expect(find.text('All Students'), findsOneWidget);
  });

  testWidgets('Back button pops route when Navigator.canPop(context) is true', (WidgetTester tester) async {
    final mockProvider = MockAcademicProvider();

    await tester.pumpWidget(
      ChangeNotifierProvider<AcademicProvider>.value(
        value: mockProvider,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AcademicBatchesScreen()),
                  );
                },
                child: const Text('Open Batches'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Navigate to AcademicBatchesScreen
    await tester.tap(find.text('Open Batches'));
    await tester.pumpAndSettle();

    expect(find.text('Academic Batches'), findsOneWidget);

    // Tap back button
    final backButton = find.byWidgetPredicate(
      (widget) => widget is IconButton && (widget.icon is Icon && (widget.icon as Icon).icon == Icons.arrow_back),
    );
    await tester.tap(backButton);
    await tester.pumpAndSettle();

    // Should pop back to initial screen
    expect(find.text('Open Batches'), findsOneWidget);
    expect(find.text('Academic Batches'), findsNothing);
  });

  testWidgets('Tapping bottom nav bar tabs navigates to corresponding routes', (WidgetTester tester) async {
    await tester.pumpWidget(buildTestScreen());
    await tester.pump();

    // Tap 'My Classes'
    await tester.tap(find.text('My Classes'));
    await tester.pumpAndSettle();
    expect(find.text('Classes Mock'), findsOneWidget);
  });

  testWidgets('TeacherBatchesScreen typedef alias behaves identically', (WidgetTester tester) async {
    await tester.pumpWidget(buildTestScreen(screen: const TeacherBatchesScreen()));
    await tester.pump();

    expect(find.byType(AcademicBatchesScreen), findsOneWidget);
    expect(find.byType(TeacherBatchesScreen), findsOneWidget);
    expect(find.text('Academic Batches'), findsOneWidget);
  });
}
