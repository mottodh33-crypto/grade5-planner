import 'exam_info.dart';
import 'study_subject.dart';

/// 개별 시험(중간고사, 기말고사, 모의고사 등) 단위의 누적 보관 세션 모델.
class ExamSession {
  ExamSession({
    required this.id,
    required this.examInfo,
    this.subjects = const <StudySubject>[],
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final ExamInfo examInfo;
  final List<StudySubject> subjects;
  final DateTime createdAt;

  String get displayTitle {
    final trimmed = examInfo.title.trim();
    return trimmed.isNotEmpty ? trimmed : '기본 시험';
  }

  int get totalCompletedSteps =>
      subjects.fold<int>(0, (sum, item) => sum + item.completedCount);

  int get totalSteps => subjects.length * StudySubject.totalSteps;

  ExamSession copyWith({
    String? id,
    ExamInfo? examInfo,
    List<StudySubject>? subjects,
    DateTime? createdAt,
  }) {
    return ExamSession(
      id: id ?? this.id,
      examInfo: examInfo ?? this.examInfo,
      subjects: subjects ?? this.subjects,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'examInfo': examInfo.toJson(),
      'subjects': subjects.map((item) => item.toJson()).toList(growable: false),
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory ExamSession.fromJson(Map<String, dynamic> json) {
    final rawExam = json['examInfo'];
    final examInfo = rawExam is Map
        ? ExamInfo.fromJson(Map<String, dynamic>.from(rawExam))
        : ExamInfo();

    final rawSubjects = json['subjects'];
    final subjects = rawSubjects is List
        ? rawSubjects
            .whereType<Map>()
            .map(
              (item) => StudySubject.fromJson(Map<String, dynamic>.from(item)),
            )
            .where((item) => item.id.isNotEmpty && item.name.isNotEmpty)
            .toList(growable: false)
        : const <StudySubject>[];

    final rawCreatedAt = json['createdAt'];
    final parsedCreatedAt = rawCreatedAt is String
        ? DateTime.tryParse(rawCreatedAt)
        : null;

    return ExamSession(
      id: (json['id'] as String?) ?? '',
      examInfo: examInfo,
      subjects: subjects,
      createdAt: parsedCreatedAt ?? DateTime.now(),
    );
  }
}
