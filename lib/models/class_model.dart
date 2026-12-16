import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class ClassModel {
  final String classId;
  final String className;
  final String subject;
  final String teacherId;
  final String teacherName;
  final String batchId;
  final String batchName;
  final String batchNumber;
  final String day; // Primary day, e.g. 'Monday', 'Everyday', 'Mon - Fri'
  final List<String> days; // e.g. ['Monday', 'Wednesday', 'Friday'] or ['Mon', 'Tue', ...]
  final String date; // Optional/legacy YYYY-MM-DD
  final String startTime; // e.g. "09:00 AM"
  final String endTime; // e.g. "10:30 AM"
  final String room;
  final String description;
  final DateTime createdAt;

  ClassModel({
    required this.classId,
    required this.className,
    required this.subject,
    required this.teacherId,
    required this.teacherName,
    required this.batchId,
    required this.batchName,
    required this.batchNumber,
    this.day = '',
    this.days = const [],
    this.date = '',
    required this.startTime,
    required this.endTime,
    this.room = '',
    this.description = '',
    required this.createdAt,
  });

  String get dayDisplay {
    if (day.isNotEmpty && (days.isEmpty || days.length == 1)) {
      return day;
    }
    if (days.isNotEmpty) {
      if (days.length == 7) return 'Everyday (Daily)';
      if (days.length == 5 && !days.contains('Sat') && !days.contains('Sun') && !days.contains('Saturday') && !days.contains('Sunday')) {
        return 'Mon - Fri (Weekdays)';
      }
      return days.join(', ');
    }
    if (day.isNotEmpty) return day;
    return 'Daily';
  }

  bool _matchesDayToken(
    String rawToken,
    DateTime dt,
    String dayFullLower,
    String dayAbbrLower,
  ) {
    final token = rawToken.trim().toLowerCase();
    if (token.isEmpty) return false;
    if (token == 'everyday' ||
        token == 'daily' ||
        token == 'everyday (daily)' ||
        token == 'every day' ||
        token == 'all' ||
        token == 'all days') {
      return true;
    }
    if ((token.contains('weekdays') ||
            token == 'mon - fri' ||
            token == 'mon-fri' ||
            token == 'monday - friday') &&
        dt.weekday >= DateTime.monday &&
        dt.weekday <= DateTime.friday) {
      return true;
    }
    if (token == dayFullLower || token == dayAbbrLower) {
      return true;
    }
    // Support 3-letter prefixes such as "thur"/"thurs" vs "thu"
    if (token.length >= 3 && dayFullLower.startsWith(token)) {
      return true;
    }
    return false;
  }

  bool isScheduledFor(DateTime dt) {
    final cleanDate = date.trim();
    if (days.isEmpty && day.trim().isEmpty) {
      if (cleanDate.isNotEmpty) {
        return cleanDate == DateFormat('yyyy-MM-dd').format(dt);
      }
      return true;
    }

    final dayFullLower = DateFormat('EEEE').format(dt).toLowerCase(); // e.g. "friday"
    final dayAbbrLower = DateFormat('EEE').format(dt).toLowerCase(); // e.g. "fri"

    if (days.any((d) => _matchesDayToken(d, dt, dayFullLower, dayAbbrLower))) {
      return true;
    }

    final rawDay = day.trim();
    if (rawDay.isNotEmpty) {
      if (_matchesDayToken(rawDay, dt, dayFullLower, dayAbbrLower)) {
        return true;
      }
      for (final part in rawDay.split(RegExp(r'[,/|]+'))) {
        if (_matchesDayToken(part, dt, dayFullLower, dayAbbrLower)) {
          return true;
        }
      }
    }

    return false;
  }

  /// Extracts the start time portion from single times or ranges (e.g.
  /// `"6:20 AM - 7:00 AM"` or `"7:45 AM – 10:30 AM"`) and parses `hour`,
  /// `minute`, and `AM`/`PM` into minutes since midnight (`0`..`1439`).
  /// Unparseable or empty strings return `9999` so they sort last.
  static int parseTimeToMinutes(String rawTime) {
    final normalized = rawTime
        .replaceAll(RegExp(r'[\s\u00A0\u202F]+'), ' ')
        .trim();
    if (normalized.isEmpty) return 9999;

    // Take only the start-time portion before "-", "–", "—", or "to".
    final startPart = normalized
        .split(RegExp(r'\s*(?:-|–|—|\bto\b)\s*', caseSensitive: false))
        .first
        .trim();
    final target = startPart.isNotEmpty ? startPart : normalized;

    final match = RegExp(
      r'(\d{1,2})\s*[:\.]\s*(\d{2})\s*(AM|PM)?',
      caseSensitive: false,
    ).firstMatch(target);

    if (match == null) {
      try {
        final dt = DateFormat.jm().parseStrict(target.toUpperCase());
        return dt.hour * 60 + dt.minute;
      } catch (_) {
        return 9999;
      }
    }

    int? hour = int.tryParse(match.group(1)!);
    final int? minute = int.tryParse(match.group(2)!);
    final String? period = match.group(3)?.toUpperCase();
    if (hour == null || minute == null || minute < 0 || minute > 59) {
      return 9999;
    }

    if (period != null) {
      if (hour < 1 || hour > 12) return 9999;
      if (period == 'PM' && hour != 12) {
        hour += 12;
      } else if (period == 'AM' && hour == 12) {
        hour = 0;
      }
    } else if (hour < 0 || hour > 23) {
      return 9999;
    }

    return hour * 60 + minute;
  }

  int get startTimeMinutes => parseTimeToMinutes(startTime);

  /// Chronological comparator ordering classes earliest-first by start time,
  /// tying-breaking by batch name and subject name ascending.
  static int compareByStartTime(ClassModel a, ClassModel b) {
    final startCmp = a.startTimeMinutes.compareTo(b.startTimeMinutes);
    if (startCmp != 0) return startCmp;

    final batchCmp = a.batchName
        .trim()
        .toLowerCase()
        .compareTo(b.batchName.trim().toLowerCase());
    if (batchCmp != 0) return batchCmp;

    final aSubject =
        (a.subject.isNotEmpty ? a.subject : a.className).trim().toLowerCase();
    final bSubject =
        (b.subject.isNotEmpty ? b.subject : b.className).trim().toLowerCase();
    final subjectCmp = aSubject.compareTo(bSubject);
    if (subjectCmp != 0) return subjectCmp;

    return parseTimeToMinutes(a.endTime)
        .compareTo(parseTimeToMinutes(b.endTime));
  }

  static String _stripHonorific(String raw) {
    return raw
        .replaceFirst(RegExp(r'^(ustadh|sheikh|teacher)\s+', caseSensitive: false), '')
        .trim();
  }

  /// Returns chronologically sorted classes for the signed-in user:
  /// all classes for Admins, or classes matched by teacher IDs or names.
  static List<ClassModel> classesForUser({
    required List<ClassModel> allClasses,
    bool isAdmin = false,
    String? userUid,
    String? userName,
    String? teacherProfileId,
    String? teacherProfileAuthUid,
    String? teacherProfileName,
  }) {
    if (isAdmin) {
      return List<ClassModel>.from(allClasses)..sort(compareByStartTime);
    }

    final teacherIds = <String>{
      if (userUid != null && userUid.trim().isNotEmpty) userUid.trim(),
      if (teacherProfileId != null && teacherProfileId.trim().isNotEmpty)
        teacherProfileId.trim(),
      if (teacherProfileAuthUid != null &&
          teacherProfileAuthUid.trim().isNotEmpty)
        teacherProfileAuthUid.trim(),
    };

    final rawNames = <String>[
      if (userName != null && userName.trim().isNotEmpty)
        userName.trim().toLowerCase(),
      if (teacherProfileName != null && teacherProfileName.trim().isNotEmpty)
        teacherProfileName.trim().toLowerCase(),
    ];
    final teacherNames = <String>{};
    for (final raw in rawNames) {
      teacherNames.add(raw);
      final stripped = _stripHonorific(raw);
      if (stripped.isNotEmpty) teacherNames.add(stripped);
    }

    if (teacherIds.isEmpty && teacherNames.isEmpty) {
      return const [];
    }

    final matched = allClasses.where((c) {
      final cId = c.teacherId.trim();
      if (cId.isNotEmpty && teacherIds.contains(cId)) {
        return true;
      }

      final cName = c.teacherName.trim().toLowerCase();
      if (cName.isEmpty) return false;
      final cStripped = _stripHonorific(cName);

      return teacherNames.any((n) {
        if (cName == n || cStripped == n) return true;
        return n.length >= 3 &&
            cStripped.length >= 3 &&
            (cStripped.contains(n) || n.contains(cStripped));
      });
    }).toList()
      ..sort(compareByStartTime);

    return matched;
  }

  factory ClassModel.fromMap(Map<String, dynamic> map, String docId) {
    final rawDays = (map['days'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
    final rawDay = map['day']?.toString() ?? (rawDays.isNotEmpty ? rawDays.join(', ') : '');

    return ClassModel(
      classId: docId,
      className: map['className'] ?? '',
      subject: map['subject'] ?? '',
      teacherId: map['teacherId'] ?? '',
      teacherName: map['teacherName'] ?? '',
      batchId: map['batchId'] ?? '',
      batchName: map['batchName'] ?? '',
      batchNumber: map['batchNumber'] ?? '',
      day: rawDay,
      days: rawDays,
      date: map['date'] ?? '',
      startTime: map['startTime'] ?? '',
      endTime: map['endTime'] ?? '',
      room: map['room'] ?? '',
      description: map['description'] ?? '',
      createdAt: map['createdAt'] != null && map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap({bool forCreation = false}) {
    final map = <String, dynamic>{
      'classId': classId,
      'className': className,
      'subject': subject,
      'teacherId': teacherId,
      'teacherName': teacherName,
      'batchId': batchId,
      'batchName': batchName,
      'batchNumber': batchNumber,
      'day': day.isNotEmpty ? day : dayDisplay,
      'days': days.isNotEmpty ? days : (day.isNotEmpty ? [day] : []),
      'date': date,
      'startTime': startTime,
      'endTime': endTime,
      'room': room,
      'description': description,
    };
    if (forCreation) {
      map['createdAt'] = FieldValue.serverTimestamp();
    } else {
      map['createdAt'] = Timestamp.fromDate(createdAt);
    }
    return map;
  }

  ClassModel copyWith({
    String? className,
    String? subject,
    String? teacherId,
    String? teacherName,
    String? batchId,
    String? batchName,
    String? batchNumber,
    String? day,
    List<String>? days,
    String? date,
    String? startTime,
    String? endTime,
    String? room,
    String? description,
  }) {
    return ClassModel(
      classId: classId,
      className: className ?? this.className,
      subject: subject ?? this.subject,
      teacherId: teacherId ?? this.teacherId,
      teacherName: teacherName ?? this.teacherName,
      batchId: batchId ?? this.batchId,
      batchName: batchName ?? this.batchName,
      batchNumber: batchNumber ?? this.batchNumber,
      day: day ?? this.day,
      days: days ?? this.days,
      date: date ?? this.date,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      room: room ?? this.room,
      description: description ?? this.description,
      createdAt: createdAt,
    );
  }
}
