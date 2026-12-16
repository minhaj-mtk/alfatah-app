import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/app_user.dart';
import '../models/teacher_model.dart';
import '../models/batch_model.dart';
import '../models/student_model.dart';
import '../models/class_model.dart';
import '../models/attendance_model.dart';
import '../core/constants.dart';
import 'firestore_service.dart';

class SeedService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Check if the database has any admin user
  Future<bool> checkInitialAdminExists() async {
    try {
      final QuerySnapshot snapshot = await _db
          .collection(AppConstants.usersCollection)
          .where('role', isEqualTo: AppConstants.roleAdmin)
          .limit(1)
          .get();
      return snapshot.docs.isNotEmpty;
    } catch (_) {
      // Fail-closed: assume admin exists if lookup is blocked by security rules
      return true;
    }
  }

  /// Initialize only the admin account (for first-time portal setup)
  Future<bool> initializeAdminAccount({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final QuerySnapshot adminQuery = await _db
          .collection(AppConstants.usersCollection)
          .where('role', isEqualTo: AppConstants.roleAdmin)
          .limit(1)
          .get();

      if (adminQuery.docs.isNotEmpty) {
        throw Exception('An Admin account already exists in this system.');
      }

      final UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final User? user = credential.user;
      if (user == null) {
        throw Exception('Failed to create admin user credentials.');
      }

      final cleanEmail = email.trim().toLowerCase();
      final adminUsername = FirestoreService.normalizeUsernameKey(
        cleanEmail.split('@').first,
      );

      final AppUser adminUser = AppUser(
        uid: user.uid,
        name: name.trim(),
        email: cleanEmail,
        username: adminUsername,
        role: AppConstants.roleAdmin,
        active: true,
        createdAt: DateTime.now(),
      );

      await _db.collection(AppConstants.usersCollection).doc(user.uid).set(adminUser.toMap());
      if (adminUsername.isNotEmpty) {
        try {
          await _db
              .collection(AppConstants.usernameLookupCollection)
              .doc(adminUsername)
              .set(
                FirestoreService.usernameLookupPayload(
                  email: cleanEmail,
                  role: AppConstants.roleAdmin,
                  active: true,
                ),
              );
        } catch (_) {}
      }
      return true;
    } catch (e) {
      rethrow;
    }
  }

  /// Seed complete sample data across all Firestore collections:
  /// - Settings (institution_info)
  /// - Batches (4 batches)
  /// - Teachers (4 faculty members)
  /// - Students (12 students enrolled across batches)
  /// - Classes (6 scheduled classes with today's date & time slots)
  /// - Attendance (realistic marked records for classes)
  Future<Map<String, int>> seedAllCollections() async {
    final Map<String, int> counts = {
      'batches': 0,
      'teachers': 0,
      'students': 0,
      'classes': 0,
      'attendance': 0,
      'settings': 1,
    };

    final WriteBatch batch = _db.batch();
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final now = DateTime.now();

    // 1. SETTINGS COLLECTION
    final settingsRef = _db.collection(AppConstants.settingsCollection).doc('institution_info');
    batch.set(settingsRef, {
      'academyName': 'Al-Fatah Institute of Academic Excellence',
      'institutionCode': 'AIAE-2024',
      'academicYear': '2024-2025',
      'currentTerm': 'Fall Semester 2024',
      'contactEmail': 'info@al-fatah-erp.edu',
      'contactPhone': '+92 300 1234567',
      'address': 'Main Campus, Education City, Academic Road',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // 2. BATCHES COLLECTION
    final List<Map<String, String>> batchData = [
      {
        'id': 'batch_cs_2024_a',
        'name': 'BS Computer Science',
        'number': 'CS-2024-A',
        'course': 'Computer Science & Software',
        'start': '2024-01-15',
        'end': '2028-06-30',
      },
      {
        'id': 'batch_se_2024_b',
        'name': 'BS Software Engineering',
        'number': 'SE-2024-B',
        'course': 'Software Engineering',
        'start': '2024-02-01',
        'end': '2028-07-15',
      },
      {
        'id': 'batch_ai_2024_c',
        'name': 'BS Artificial Intelligence',
        'number': 'AI-2024-C',
        'course': 'Data Science & AI',
        'start': '2024-03-01',
        'end': '2028-08-30',
      },
      {
        'id': 'batch_it_2024_d',
        'name': 'BS Information Technology',
        'number': 'IT-2024-D',
        'course': 'Information Systems & Cloud',
        'start': '2024-01-15',
        'end': '2028-06-30',
      },
    ];

    for (var b in batchData) {
      final docRef = _db.collection(AppConstants.batchesCollection).doc(b['id']);
      final model = BatchModel(
        batchId: b['id']!,
        batchName: b['name']!,
        batchNumber: b['number']!,
        courseName: b['course']!,
        startDate: b['start']!,
        endDate: b['end']!,
        status: 'active',
        createdAt: now.subtract(const Duration(days: 90)),
      );
      batch.set(docRef, model.toMap(), SetOptions(merge: true));
      counts['batches'] = counts['batches']! + 1;
    }

    // 3. TEACHERS COLLECTION
    final List<Map<String, String>> teacherData = [
      {
        'id': 'teacher_tariq_01',
        'name': 'Prof. Dr. Tariq Mahmood',
        'email': 'tariq.mahmood@al-fatah.edu',
        'phone': '+92 301 9876543',
        'authUid': 'seed_teacher_uid_1',
      },
      {
        'id': 'teacher_ayesha_02',
        'name': 'Dr. Ayesha Khan',
        'email': 'ayesha.khan@al-fatah.edu',
        'phone': '+92 302 8765432',
        'authUid': 'seed_teacher_uid_2',
      },
      {
        'id': 'teacher_bilal_03',
        'name': 'Engr. Bilal Ahmed',
        'email': 'bilal.ahmed@al-fatah.edu',
        'phone': '+92 303 7654321',
        'authUid': 'seed_teacher_uid_3',
      },
      {
        'id': 'teacher_fatima_04',
        'name': 'Ms. Fatima Noor',
        'email': 'fatima.noor@al-fatah.edu',
        'phone': '+92 304 6543210',
        'authUid': 'seed_teacher_uid_4',
      },
    ];

    for (var t in teacherData) {
      final docRef = _db.collection(AppConstants.teachersCollection).doc(t['id']);
      final model = TeacherModel(
        teacherId: t['id']!,
        name: t['name']!,
        email: t['email']!,
        phone: t['phone']!,
        authUid: t['authUid']!,
        status: 'active',
        createdAt: now.subtract(const Duration(days: 120)),
      );
      batch.set(docRef, model.toMap(), SetOptions(merge: true));
      counts['teachers'] = counts['teachers']! + 1;
    }

    // 4. STUDENTS COLLECTION
    final List<Map<String, dynamic>> studentData = [
      // CS-2024-A students
      {
        'id': 'std_cs_001',
        'name': 'Muhammad Ali',
        'roll': 'CS24-001',
        'batchId': 'batch_cs_2024_a',
        'batchName': 'BS Computer Science (CS-2024-A)',
        'email': 'm.ali@student.al-fatah.edu',
        'phone': '+92 310 1111111',
        'dob': DateTime(2005, 5, 15),
      },
      {
        'id': 'std_cs_002',
        'name': 'Sara Ahmed',
        'roll': 'CS24-002',
        'batchId': 'batch_cs_2024_a',
        'batchName': 'BS Computer Science (CS-2024-A)',
        'email': 'sara.ahmed@student.al-fatah.edu',
        'phone': '+92 310 2222222',
        'dob': DateTime(2005, 8, 20),
      },
      {
        'id': 'std_cs_003',
        'name': 'Usman Raza',
        'roll': 'CS24-003',
        'batchId': 'batch_cs_2024_a',
        'batchName': 'BS Computer Science (CS-2024-A)',
        'email': 'usman.raza@student.al-fatah.edu',
        'phone': '+92 310 3333333',
        'dob': DateTime(2005, 2, 10),
      },
      // SE-2024-B students
      {
        'id': 'std_se_001',
        'name': 'Hamza Tariq',
        'roll': 'SE24-001',
        'batchId': 'batch_se_2024_b',
        'batchName': 'BS Software Engineering (SE-2024-B)',
        'email': 'hamza.t@student.al-fatah.edu',
        'phone': '+92 311 4444444',
        'dob': DateTime(2004, 11, 25),
      },
      {
        'id': 'std_se_002',
        'name': 'Zainab Bibi',
        'roll': 'SE24-002',
        'batchId': 'batch_se_2024_b',
        'batchName': 'BS Software Engineering (SE-2024-B)',
        'email': 'zainab.b@student.al-fatah.edu',
        'phone': '+92 311 5555555',
        'dob': DateTime(2005, 4, 12),
      },
      {
        'id': 'std_se_003',
        'name': 'Omer Farooq',
        'roll': 'SE24-003',
        'batchId': 'batch_se_2024_b',
        'batchName': 'BS Software Engineering (SE-2024-B)',
        'email': 'omer.f@student.al-fatah.edu',
        'phone': '+92 311 6666666',
        'dob': DateTime(2004, 9, 8),
      },
      // AI-2024-C students
      {
        'id': 'std_ai_001',
        'name': 'Hassan Javed',
        'roll': 'AI24-001',
        'batchId': 'batch_ai_2024_c',
        'batchName': 'BS Artificial Intelligence (AI-2024-C)',
        'email': 'hassan.j@student.al-fatah.edu',
        'phone': '+92 312 7777777',
        'dob': DateTime(2005, 7, 14),
      },
      {
        'id': 'std_ai_002',
        'name': 'Amina Malik',
        'roll': 'AI24-002',
        'batchId': 'batch_ai_2024_c',
        'batchName': 'BS Artificial Intelligence (AI-2024-C)',
        'email': 'amina.m@student.al-fatah.edu',
        'phone': '+92 312 8888888',
        'dob': DateTime(2005, 12, 3),
      },
      {
        'id': 'std_ai_003',
        'name': 'Bilal Shah',
        'roll': 'AI24-003',
        'batchId': 'batch_ai_2024_c',
        'batchName': 'BS Artificial Intelligence (AI-2024-C)',
        'email': 'bilal.shah@student.al-fatah.edu',
        'phone': '+92 312 9999999',
        'dob': DateTime(2004, 6, 19),
      },
      // IT-2024-D students
      {
        'id': 'std_it_001',
        'name': 'Danish Qureshi',
        'roll': 'IT24-001',
        'batchId': 'batch_it_2024_d',
        'batchName': 'BS Information Technology (IT-2024-D)',
        'email': 'danish.q@student.al-fatah.edu',
        'phone': '+92 313 1010101',
        'dob': DateTime(2005, 1, 30),
      },
      {
        'id': 'std_it_002',
        'name': 'Maham Iqbal',
        'roll': 'IT24-002',
        'batchId': 'batch_it_2024_d',
        'batchName': 'BS Information Technology (IT-2024-D)',
        'email': 'maham.i@student.al-fatah.edu',
        'phone': '+92 313 2020202',
        'dob': DateTime(2005, 10, 22),
      },
    ];

    for (var s in studentData) {
      final docRef = _db.collection(AppConstants.studentsCollection).doc(s['id'] as String);
      final model = StudentModel(
        studentId: s['id'] as String,
        name: s['name'] as String,
        rollNumber: s['roll'] as String,
        batchId: s['batchId'] as String,
        batchName: s['batchName'] as String,
        phone: s['phone'] as String,
        email: s['email'] as String,
        dob: s['dob'] as DateTime?,
        status: 'active',
        createdAt: now.subtract(const Duration(days: 60)),
      );
      batch.set(docRef, model.toMap(), SetOptions(merge: true));
      batch.set(
        _db.collection(AppConstants.studentLookupCollection).doc(docRef.id),
        FirestoreService.studentLookupPayload(model),
        SetOptions(merge: true),
      );
      counts['students'] = counts['students']! + 1;
    }

    // 5. CLASSES COLLECTION
    final List<Map<String, dynamic>> classData = [
      {
        'id': 'class_dsa_001',
        'name': 'Data Structures & Algorithms Lecture',
        'subject': 'Data Structures & Algorithms',
        'teacherId': 'teacher_tariq_01',
        'teacherName': 'Prof. Dr. Tariq Mahmood',
        'batchId': 'batch_cs_2024_a',
        'batchName': 'BS Computer Science',
        'batchNumber': 'CS-2024-A',
        'day': 'Mon - Fri (Weekdays)',
        'days': ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
        'startTime': '09:00 AM',
        'endTime': '10:30 AM',
        'room': 'Lab-301, CS Block',
        'desc': 'Binary Search Trees & Graph Traversals walkthrough',
      },
      {
        'id': 'class_db_002',
        'name': 'Database Systems & SQL Lab',
        'subject': 'Database Systems',
        'teacherId': 'teacher_bilal_03',
        'teacherName': 'Engr. Bilal Ahmed',
        'batchId': 'batch_cs_2024_a',
        'batchName': 'BS Computer Science',
        'batchNumber': 'CS-2024-A',
        'day': 'Monday, Wednesday, Friday',
        'days': ['Mon', 'Wed', 'Fri'],
        'startTime': '11:00 AM',
        'endTime': '12:30 PM',
        'room': 'Database Lab-2',
        'desc': 'Normalization, Indexes and Query Optimization',
      },
      {
        'id': 'class_se_003',
        'name': 'Agile Software Architecture',
        'subject': 'Software Architecture',
        'teacherId': 'teacher_fatima_04',
        'teacherName': 'Ms. Fatima Noor',
        'batchId': 'batch_se_2024_b',
        'batchName': 'BS Software Engineering',
        'batchNumber': 'SE-2024-B',
        'day': 'Tuesday, Thursday',
        'days': ['Tue', 'Thu'],
        'startTime': '10:00 AM',
        'endTime': '11:30 AM',
        'room': 'Seminar Hall A',
        'desc': 'Microservices and Clean Architecture patterns',
      },
      {
        'id': 'class_ai_004',
        'name': 'Deep Learning & Neural Networks',
        'subject': 'Artificial Intelligence',
        'teacherId': 'teacher_ayesha_02',
        'teacherName': 'Dr. Ayesha Khan',
        'batchId': 'batch_ai_2024_c',
        'batchName': 'BS Artificial Intelligence',
        'batchNumber': 'AI-2024-C',
        'day': 'Mon - Fri (Weekdays)',
        'days': ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
        'startTime': '01:30 PM',
        'endTime': '03:00 PM',
        'room': 'AI Research Lab-1',
        'desc': 'Convolutional Networks and Backpropagation implementations',
      },
      {
        'id': 'class_cloud_005',
        'name': 'Cloud Computing & DevOps',
        'subject': 'Cloud Infrastructure',
        'teacherId': 'teacher_bilal_03',
        'teacherName': 'Engr. Bilal Ahmed',
        'batchId': 'batch_it_2024_d',
        'batchName': 'BS Information Technology',
        'batchNumber': 'IT-2024-D',
        'day': 'Everyday',
        'days': ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        'startTime': '02:00 PM',
        'endTime': '03:30 PM',
        'room': 'Server Room Auditorium',
        'desc': 'Docker, Kubernetes and CI/CD pipelines',
      },
    ];

    for (var c in classData) {
      final docRef = _db.collection(AppConstants.classesCollection).doc(c['id']);
      final model = ClassModel(
        classId: c['id'],
        className: c['name'],
        subject: c['subject'],
        teacherId: c['teacherId'],
        teacherName: c['teacherName'],
        batchId: c['batchId'],
        batchName: c['batchName'],
        batchNumber: c['batchNumber'],
        day: c['day'] ?? '',
        days: (c['days'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
        startTime: c['startTime'],
        endTime: c['endTime'],
        room: c['room'],
        description: c['desc'],
        createdAt: now.subtract(const Duration(days: 10)),
      );
      batch.set(docRef, model.toMap(), SetOptions(merge: true));
      counts['classes'] = counts['classes']! + 1;
    }

    // 6. ATTENDANCE COLLECTION
    // Generate attendance logs for students in today's classes
    final List<Map<String, dynamic>> attendanceSeeds = [
      // DSA Class (class_dsa_001) - CS-2024-A students
      {
        'classId': 'class_dsa_001',
        'studentId': 'std_cs_001',
        'studentName': 'Muhammad Ali',
        'roll': 'CS24-001',
        'batchId': 'batch_cs_2024_a',
        'batchNumber': 'CS-2024-A',
        'teacherId': 'teacher_tariq_01',
        'status': 'present',
        'startTime': '09:00 AM',
        'endTime': '10:30 AM',
      },
      {
        'classId': 'class_dsa_001',
        'studentId': 'std_cs_002',
        'studentName': 'Sara Ahmed',
        'roll': 'CS24-002',
        'batchId': 'batch_cs_2024_a',
        'batchNumber': 'CS-2024-A',
        'teacherId': 'teacher_tariq_01',
        'status': 'present',
        'startTime': '09:00 AM',
        'endTime': '10:30 AM',
      },
      {
        'classId': 'class_dsa_001',
        'studentId': 'std_cs_003',
        'studentName': 'Usman Raza',
        'roll': 'CS24-003',
        'batchId': 'batch_cs_2024_a',
        'batchNumber': 'CS-2024-A',
        'teacherId': 'teacher_tariq_01',
        'status': 'absent',
        'startTime': '09:00 AM',
        'endTime': '10:30 AM',
      },
      // Software Architecture Class (class_se_003) - SE-2024-B students
      {
        'classId': 'class_se_003',
        'studentId': 'std_se_001',
        'studentName': 'Hamza Tariq',
        'roll': 'SE24-001',
        'batchId': 'batch_se_2024_b',
        'batchNumber': 'SE-2024-B',
        'teacherId': 'teacher_fatima_04',
        'status': 'present',
        'startTime': '10:00 AM',
        'endTime': '11:30 AM',
      },
      {
        'classId': 'class_se_003',
        'studentId': 'std_se_002',
        'studentName': 'Zainab Bibi',
        'roll': 'SE24-002',
        'batchId': 'batch_se_2024_b',
        'batchNumber': 'SE-2024-B',
        'teacherId': 'teacher_fatima_04',
        'status': 'present',
        'startTime': '10:00 AM',
        'endTime': '11:30 AM',
      },
      {
        'classId': 'class_se_003',
        'studentId': 'std_se_003',
        'studentName': 'Omer Farooq',
        'roll': 'SE24-003',
        'batchId': 'batch_se_2024_b',
        'batchNumber': 'SE-2024-B',
        'teacherId': 'teacher_fatima_04',
        'status': 'present',
        'startTime': '10:00 AM',
        'endTime': '11:30 AM',
      },
      // AI Class (class_ai_004) - AI-2024-C students
      {
        'classId': 'class_ai_004',
        'studentId': 'std_ai_001',
        'studentName': 'Hassan Javed',
        'roll': 'AI24-001',
        'batchId': 'batch_ai_2024_c',
        'batchNumber': 'AI-2024-C',
        'teacherId': 'teacher_ayesha_02',
        'status': 'present',
        'startTime': '01:30 PM',
        'endTime': '03:00 PM',
      },
      {
        'classId': 'class_ai_004',
        'studentId': 'std_ai_002',
        'studentName': 'Amina Malik',
        'roll': 'AI24-002',
        'batchId': 'batch_ai_2024_c',
        'batchNumber': 'AI-2024-C',
        'teacherId': 'teacher_ayesha_02',
        'status': 'present',
        'startTime': '01:30 PM',
        'endTime': '03:00 PM',
      },
      {
        'classId': 'class_ai_004',
        'studentId': 'std_ai_003',
        'studentName': 'Bilal Shah',
        'roll': 'AI24-003',
        'batchId': 'batch_ai_2024_c',
        'batchNumber': 'AI-2024-C',
        'teacherId': 'teacher_ayesha_02',
        'status': 'absent',
        'startTime': '01:30 PM',
        'endTime': '03:00 PM',
      },
    ];

    for (var att in attendanceSeeds) {
      final String docId = '${att['classId']}_${att['studentId']}';
      final docRef = _db.collection(AppConstants.attendanceCollection).doc(docId);
      final model = AttendanceModel(
        attendanceId: docId,
        classId: att['classId'],
        studentId: att['studentId'],
        studentName: att['studentName'],
        rollNumber: att['roll'],
        batchId: att['batchId'],
        batchNumber: att['batchNumber'],
        teacherId: att['teacherId'],
        date: todayStr,
        startTime: att['startTime'],
        endTime: att['endTime'],
        status: att['status'],
        markedAt: now,
      );
      batch.set(docRef, model.toMap(), SetOptions(merge: true));
      counts['attendance'] = counts['attendance']! + 1;
    }

    // Commit atomic batch write
    await batch.commit();
    return counts;
  }
}
