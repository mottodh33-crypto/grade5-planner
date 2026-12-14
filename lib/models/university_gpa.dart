/// 대학 학점 만점 체계 (4.5 만점 / 4.3 만점).
enum GpaScale {
  scale45,
  scale43;

  double get maxPoint => this == GpaScale.scale45 ? 4.5 : 4.3;

  String get label => this == GpaScale.scale45 ? '4.5 만점' : '4.3 만점';

  List<String> get grades {
    if (this == GpaScale.scale45) {
      return const <String>[
        'A+',
        'A0',
        'B+',
        'B0',
        'C+',
        'C0',
        'D+',
        'D0',
        'F',
        'P',
        'NP',
      ];
    }
    return const <String>[
      'A+',
      'A0',
      'A-',
      'B+',
      'B0',
      'B-',
      'C+',
      'C0',
      'C-',
      'D+',
      'D0',
      'D-',
      'F',
      'P',
      'NP',
    ];
  }

  /// P / NP 과목은 평점 계산 분모·분자에서 제외하므로 null을 반환한다.
  double? pointFor(String grade) {
    final upper = grade.trim().toUpperCase();
    if (upper == 'P' || upper == 'NP') {
      return null;
    }
    if (this == GpaScale.scale45) {
      switch (upper) {
        case 'A+':
          return 4.5;
        case 'A0':
        case 'A-':
          return 4.0;
        case 'B+':
          return 3.5;
        case 'B0':
        case 'B-':
          return 3.0;
        case 'C+':
          return 2.5;
        case 'C0':
        case 'C-':
          return 2.0;
        case 'D+':
          return 1.5;
        case 'D0':
        case 'D-':
          return 1.0;
        case 'F':
          return 0.0;
        default:
          return null;
      }
    }
    switch (upper) {
      case 'A+':
        return 4.3;
      case 'A0':
        return 4.0;
      case 'A-':
        return 3.7;
      case 'B+':
        return 3.3;
      case 'B0':
        return 3.0;
      case 'B-':
        return 2.7;
      case 'C+':
        return 2.3;
      case 'C0':
        return 2.0;
      case 'C-':
        return 1.7;
      case 'D+':
        return 1.3;
      case 'D0':
        return 1.0;
      case 'D-':
        return 0.7;
      case 'F':
        return 0.0;
      default:
        return null;
    }
  }
}

/// 대학 수강 과목 모델 (1~4학년 · 1학기/2학기/계절 · 전공/교양 · P/NP).
class UniversityCourse {
  UniversityCourse({
    required this.id,
    required this.name,
    int year = 1,
    int semester = 1,
    int credits = 3,
    this.grade = 'A+',
    this.isMajor = true,
  })  : year = year.clamp(1, 4),
        semester = semester.clamp(1, 3),
        credits = credits.clamp(1, 6);

  final String id;
  final String name;
  final int year;
  final int semester; // 1: 1학기, 2: 2학기, 3: 계절학기
  final int credits;
  final String grade;
  final bool isMajor;

  String get semesterLabel {
    switch (semester) {
      case 1:
        return '1학기';
      case 2:
        return '2학기';
      default:
        return '계절';
    }
  }

  UniversityCourse copyWith({
    String? id,
    String? name,
    int? year,
    int? semester,
    int? credits,
    String? grade,
    bool? isMajor,
  }) {
    return UniversityCourse(
      id: id ?? this.id,
      name: name ?? this.name,
      year: year ?? this.year,
      semester: semester ?? this.semester,
      credits: credits ?? this.credits,
      grade: grade ?? this.grade,
      isMajor: isMajor ?? this.isMajor,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'year': year,
      'semester': semester,
      'credits': credits,
      'grade': grade,
      'isMajor': isMajor,
    };
  }

  factory UniversityCourse.fromJson(Map<String, dynamic> json) {
    return UniversityCourse(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      year: (json['year'] as num?)?.toInt() ?? 1,
      semester: (json['semester'] as num?)?.toInt() ?? 1,
      credits: (json['credits'] as num?)?.toInt() ?? 3,
      grade: (json['grade'] as String?) ?? 'A+',
      isMajor: (json['isMajor'] as bool?) ?? true,
    );
  }
}

/// 대학 학점 집계 결과 모델 (전체 평점, 전공 평점, 취득 학점).
class UniversityGpaSummary {
  const UniversityGpaSummary({
    required this.overallGpa,
    required this.majorGpa,
    required this.earnedCredits,
    required this.majorEarnedCredits,
    required this.gradedCredits,
    required this.courseCount,
  });

  final double? overallGpa;
  final double? majorGpa;
  final int earnedCredits;
  final int majorEarnedCredits;
  final int gradedCredits;
  final int courseCount;

  factory UniversityGpaSummary.fromCourses(
    List<UniversityCourse> courses, {
    required GpaScale scale,
  }) {
    var totalGradedCredits = 0;
    var totalWeightedPoints = 0.0;
    var majorGradedCredits = 0;
    var majorWeightedPoints = 0.0;
    var earnedCredits = 0;
    var majorEarnedCredits = 0;

    for (final course in courses) {
      final upperGrade = course.grade.trim().toUpperCase();
      final isPassed = upperGrade != 'F' && upperGrade != 'NP';
      if (isPassed) {
        earnedCredits += course.credits;
        if (course.isMajor) {
          majorEarnedCredits += course.credits;
        }
      }

      final point = scale.pointFor(upperGrade);
      if (point != null) {
        totalGradedCredits += course.credits;
        totalWeightedPoints += point * course.credits;
        if (course.isMajor) {
          majorGradedCredits += course.credits;
          majorWeightedPoints += point * course.credits;
        }
      }
    }

    return UniversityGpaSummary(
      overallGpa: totalGradedCredits > 0
          ? totalWeightedPoints / totalGradedCredits
          : null,
      majorGpa: majorGradedCredits > 0
          ? majorWeightedPoints / majorGradedCredits
          : null,
      earnedCredits: earnedCredits,
      majorEarnedCredits: majorEarnedCredits,
      gradedCredits: totalGradedCredits,
      courseCount: courses.length,
    );
  }
}

/// 1~4학년 전체 대학 학점 계산기 저장 상태.
class UniversityGpaData {
  const UniversityGpaData({
    this.scale = GpaScale.scale45,
    this.targetGraduationCredits = 130,
    this.courses = const <UniversityCourse>[],
  });

  final GpaScale scale;
  final int targetGraduationCredits;
  final List<UniversityCourse> courses;

  UniversityGpaSummary get overallSummary =>
      UniversityGpaSummary.fromCourses(courses, scale: scale);

  UniversityGpaSummary summaryForYear(int year) =>
      UniversityGpaSummary.fromCourses(
        courses.where((c) => c.year == year).toList(growable: false),
        scale: scale,
      );

  UniversityGpaSummary summaryForTerm(int year, int semester) =>
      UniversityGpaSummary.fromCourses(
        courses
            .where((c) => c.year == year && c.semester == semester)
            .toList(growable: false),
        scale: scale,
      );

  List<UniversityCourse> coursesForYear(int year, {int? semester}) {
    return courses
        .where(
          (c) => c.year == year && (semester == null || c.semester == semester),
        )
        .toList(growable: false);
  }

  UniversityGpaData addCourse(UniversityCourse course) {
    return copyWith(courses: <UniversityCourse>[...courses, course]);
  }

  UniversityGpaData updateCourse(UniversityCourse updated) {
    return copyWith(
      courses: courses
          .map((c) => c.id == updated.id ? updated : c)
          .toList(growable: false),
    );
  }

  UniversityGpaData deleteCourse(String courseId) {
    return copyWith(
      courses: courses
          .where((c) => c.id != courseId)
          .toList(growable: false),
    );
  }

  UniversityGpaData copyWith({
    GpaScale? scale,
    int? targetGraduationCredits,
    List<UniversityCourse>? courses,
  }) {
    return UniversityGpaData(
      scale: scale ?? this.scale,
      targetGraduationCredits:
          (targetGraduationCredits ?? this.targetGraduationCredits)
              .clamp(60, 200),
      courses: courses ?? this.courses,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'scale': scale.name,
      'targetGraduationCredits': targetGraduationCredits,
      'courses': courses.map((c) => c.toJson()).toList(growable: false),
    };
  }

  factory UniversityGpaData.fromJson(Map<String, dynamic> json) {
    final rawScale = json['scale'] as String?;
    final scale =
        rawScale == GpaScale.scale43.name ? GpaScale.scale43 : GpaScale.scale45;
    final rawTarget = (json['targetGraduationCredits'] as num?)?.toInt() ?? 130;
    final rawCourses = json['courses'];
    final courses = rawCourses is List
        ? rawCourses
            .whereType<Map>()
            .map(
              (item) => UniversityCourse.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .where((c) => c.id.isNotEmpty && c.name.isNotEmpty)
            .toList(growable: false)
        : const <UniversityCourse>[];

    return UniversityGpaData(
      scale: scale,
      targetGraduationCredits: rawTarget.clamp(60, 200),
      courses: courses,
    );
  }
}
