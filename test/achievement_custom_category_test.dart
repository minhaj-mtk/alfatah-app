import 'package:academic_management_system/models/student_achievement_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('StudentAchievement preserves and normalizes custom category tags', () {
    final ach = StudentAchievement.fromMap({
      'studentName': 'Muhammed Suhail',
      'batchName': '8th Batch',
      'achievementTitle': 'First Prize in Arabic Elocution',
      'category': '  arabic fest  ',
      'yearOrDate': '2026',
    }, 'ach_custom_1');

    expect(ach.category, 'ARABIC FEST');
    expect(ach.toMap()['category'], 'ARABIC FEST');

    final customQirath = StudentAchievement(
      id: 'ach_custom_2',
      studentName: 'Ahmad Zayd',
      achievementTitle: 'Winner',
      category: "  qira'th & speech ",
    );
    expect(customQirath.toMap(forCreation: true)['category'], "QIRA'TH & SPEECH");

    final filterCats = StudentAchievement.buildFilterCategories([
      ach,
      customQirath,
      StudentAchievement(
        id: 'ach_preset',
        studentName: 'Bilal',
        achievementTitle: 'Hifz Topper',
        category: 'HIFZ',
      ),
    ]);

    expect(filterCats.first, 'ALL');
    expect(filterCats.contains('ACADEMIC'), isTrue);
    expect(filterCats.contains('SPORTS'), isTrue);
    expect(filterCats.contains('ARABIC FEST'), isTrue);
    expect(filterCats.contains("QIRA'TH & SPEECH"), isTrue);
    expect(filterCats.where((c) => c == 'HIFZ').length, 1);
  });
}
