import 'package:academic_management_system/models/student_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  StudentModel makeStudent({
    required String id,
    required String name,
    required String registerNumber,
    required String rollNumber,
    String batchId = 'b_1',
    String batchName = 'BATCH_1',
  }) {
    return StudentModel(
      studentId: id,
      registerNumber: registerNumber,
      name: name,
      rollNumber: rollNumber,
      batchId: batchId,
      batchName: batchName,
      createdAt: DateTime(2026, 1, 1),
    );
  }

  test('rosterComparator sorts All Batches naturally by Register Number ascending',
      () {
    final students = [
      makeStudent(
        id: '5',
        name: 'Student E',
        registerNumber: 'REG-2026-020',
        rollNumber: '01',
        batchId: 'b_2',
        batchName: 'BATCH_2',
      ),
      makeStudent(
        id: '3',
        name: 'Student C',
        registerNumber: 'REG-2026-015',
        rollNumber: '10',
      ),
      makeStudent(
        id: '6',
        name: 'Student NoReg',
        registerNumber: '',
        rollNumber: '02',
      ),
      makeStudent(
        id: '2',
        name: 'Student B',
        registerNumber: 'REG-2026-002',
        rollNumber: '09',
      ),
      makeStudent(
        id: '4',
        name: 'Student Unpadded',
        registerNumber: 'REG-2026-3',
        rollNumber: '05',
      ),
      makeStudent(
        id: '0',
        name: 'Student PrevYear',
        registerNumber: 'REG-2025-099',
        rollNumber: '07',
      ),
      makeStudent(
        id: '1',
        name: 'Student A',
        registerNumber: 'REG-2026-001',
        rollNumber: '04',
      ),
    ];

    students.sort(StudentModel.rosterComparator(batchFilterId: null));

    expect(
      students.map((s) => s.registerNumber).toList(),
      [
        'REG-2025-099',
        'REG-2026-001',
        'REG-2026-002',
        'REG-2026-3',
        'REG-2026-015',
        'REG-2026-020',
        '',
      ],
    );
  });

  test('rosterComparator sorts specific batch strictly by numeric Roll Number ascending',
      () {
    final batchStudents = [
      makeStudent(
        id: '3',
        name: 'Zayd',
        registerNumber: 'REG-2026-001',
        rollNumber: '10',
      ),
      makeStudent(
        id: '2',
        name: 'Bilal',
        registerNumber: 'REG-2026-015',
        rollNumber: '2',
      ),
      makeStudent(
        id: '1',
        name: 'Ahmad',
        registerNumber: 'REG-2026-020',
        rollNumber: '01',
      ),
      makeStudent(
        id: '4',
        name: 'Omar',
        registerNumber: 'REG-2026-002',
        rollNumber: '#09',
      ),
    ];

    batchStudents.sort(StudentModel.rosterComparator(batchFilterId: 'b_1'));

    expect(
      batchStudents.map((s) => s.rollNumber).toList(),
      ['01', '2', '#09', '10'],
    );
  });
}
