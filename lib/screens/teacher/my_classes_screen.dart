import 'package:flutter/material.dart';
import 'teacher_classes_screen.dart';

export 'teacher_classes_screen.dart';

/// Alias widget for [TeacherClassesScreen] for seamless compatibility
class MyClassesScreen extends StatelessWidget {
  final bool embedded;
  const MyClassesScreen({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    return TeacherClassesScreen(embedded: embedded);
  }
}
