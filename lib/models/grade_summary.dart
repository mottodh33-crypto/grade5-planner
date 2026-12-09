import 'exam_session.dart';
import 'study_subject.dart';

/// 2번 탭 최상단 요약 카드용 전체 내신 집계 모델.
class GradeSummary {
  const GradeSummary({
    required this.totalSubjectCount,
    required this.calculatedSubjectCount,
    required this.totalCalculatedCredits,
    required this.weightedAverageGrade,
    required this.achievedTargetCount,
  });

  final int totalSubjectCount;
  final int calculatedSubjectCount;
  final int totalCalculatedCredits;
  final double? weightedAverageGrade;
  final int achievedTargetCount;

  /// 숫자가 비어 있거나 입력 오류가 있는 과목, 학점 0 이하 과목은 평균에서 자동 제외한다.
  factory GradeSummary.fromSubjects(List<StudySubject> subjects) {
    var calculatedCount = 0;
    var creditSum = 0;
    var weightedSum = 0;
    var achievedCount = 0;

    for (final subject in subjects) {
      final grade = subject.estimatedGrade;
      if (grade == null || subject.credits <= 0) {
        continue;
      }
      calculatedCount++;
      creditSum += subject.credits;
      weightedSum += subject.credits * grade;
      if (subject.isTargetAchieved) {
        achievedCount++;
      }
    }

    return GradeSummary(
      totalSubjectCount: subjects.length,
      calculatedSubjectCount: calculatedCount,
      totalCalculatedCredits: creditSum,
      weightedAverageGrade: creditSum > 0 ? weightedSum / creditSum : null,
      achievedTargetCount: achievedCount,
    );
  }

  /// 여러 시험(중간·기말·학기별)에 걸친 전체 누적 가중 평균을 계산한다.
  factory GradeSummary.fromSessions(List<ExamSession> sessions) {
    final allSubjects = <StudySubject>[
      for (final session in sessions) ...session.subjects,
    ];
    return GradeSummary.fromSubjects(allSubjects);
  }
}
