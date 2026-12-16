class AppConstants {
  static const String appName = 'Masjid Al Fatah';
  static const String appFullName = 'Masjid Al Fatah Integrated Dars';
  static const String arabicName = 'مسجد الفتح';
  static const String englishName = 'MASJID AL FATAH';
  static const String appSubtitle = 'Masjid Al Fatah, Pulamanthole';
  static const String campusLocation = 'Pulamanthole, Malappuram';

  // Firestore Collections
  static const String usersCollection = 'users';
  static const String teachersCollection = 'teachers';
  static const String usernameLookupCollection = 'username_lookup';
  static const String studentLookupCollection = 'student_lookup';
  static const String studentAchievementsCollection = 'student_achievements';
  static const String facultyCollection = 'faculty';
  static const String heroBannersCollection = 'hero_banners';
  static const String batchesCollection = 'batches';
  static const String studentsCollection = 'students';
  static const String classesCollection = 'classes';
  static const String attendanceCollection = 'attendance';
  static const String marksCollection = 'marks';
  static const String studentDailyReportsCollection = 'student_daily_reports';
  static const String studentWeeklySulookCollection = 'student_weekly_sulook';
  static const String studentProjectsCollection = 'student_projects';
  static const String settingsCollection = 'settings';

  // Institution Public Info
  static const String arabicTitle = 'مسجد الفتح - الأكاديمية الإسلامية';
  static const String mapsUrl = 'https://maps.app.goo.gl/9qm6iddVhFZmbM1o7';
  static const String contactPhone = '+919061292081';
  static const String contactEmail = 'alfatahintegrateddars@gmail.com';
  static const String instagramUrl =
      'https://www.instagram.com/masjidalfatah_puml?lqvp=MW5raTVhaDRwcHBydA==';
  static const String instagramHandle = '@masjidalfatah_puml';
  static const String facebookUrl =
      'https://www.facebook.com/share/1A8G4zv3Dx/';
  static const String facebookPageName = 'Masjidul Fatah';
  static const String tagline =
      'Al Fatah Integrated Dars is dedicated to molding a new generation of balanced leaders. We seamlessly blend authentic Islamic scholarship with contemporary knowledge, equips students with essential modern skills and academic excellence while maintaining deep spiritual roots.';
  static const String vision =
      'To foster a modern generation of globally competitive leaders who possess cutting-edge skills for the contemporary world, firmly rooted in comprehensive Islamic knowledge, moral integrity, and spiritual excellence without compromise.';
  static const String mission =
      'Our mission is to empower students with uncompromised traditional Islamic scholarship while seamlessly integrating top-tier modern education and contemporary skills. Through comprehensive academic programs, continuous mentorship, and hands-on training, we strive to build a supportive ecosystem that transforms every learner into a morally upright, globally competent, and future-ready professional.';

  // Exam Types
  static const List<String> examTypes = [
    'Unit Test 1',
    'Unit Test 2',
    'Mid-Term Exam',
    'Term 1 Final',
    'Term 2 Final',
    'Annual Examination',
  ];

  // Roles
  static const String roleAdmin = 'admin';
  static const String roleTeacher = 'teacher';
  static const String roleStudent = 'student';

  // Statuses
  static const String statusActive = 'active';
  static const String statusInactive = 'inactive';

  // Attendance Statuses
  static const String attendancePresent = 'present';
  static const String attendanceAbsent = 'absent';

  // Date formats
  static const String dateFormatDisplay = 'dd MMM yyyy';
  static const String dateFormatDb = 'yyyy-MM-dd';
  static const String timeFormatDisplay = 'hh:mm a';
}
