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
    this.weightedGradeSum = 0,
  });

  final int totalSubjectCount;
  final int calculatedSubjectCount;
  final int totalCalculatedCredits;
  final double? weightedAverageGrade;
  final int achievedTargetCount;
  final int weightedGradeSum;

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
      weightedGradeSum: weightedSum,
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

/// 남은 학기 목표 등급 역산 시뮬레이션 상태.
enum TargetGradeStatus {
  noBaseline,
  achievable,
  comfortable,
  impossible,
}

/// 현재까지 반영된 내신 평균과 남은 학기 학점을 바탕으로 목표 등급 달성에 필요한 평균 등급을 계산한다.
class TargetGradeSimulation {
  const TargetGradeSimulation({
    required this.status,
    required this.currentAverage,
    required this.currentCredits,
    required this.targetAverage,
    required this.remainingSemesters,
    required this.creditsPerSemester,
    required this.remainingCredits,
    required this.requiredAverage,
    required this.bestPossibleAverage,
    required this.difficultyLabel,
  });

  final TargetGradeStatus status;
  final double? currentAverage;
  final int currentCredits;
  final double targetAverage;
  final int remainingSemesters;
  final int creditsPerSemester;
  final int remainingCredits;
  final double? requiredAverage;
  final double? bestPossibleAverage;
  final String difficultyLabel;

  factory TargetGradeSimulation.calculate({
    required GradeSummary summary,
    required double targetAverage,
    required int remainingSemesters,
    required int creditsPerSemester,
  }) {
    final clampedTarget = targetAverage.clamp(1.0, 5.0);
    final clampedSemesters = remainingSemesters.clamp(1, 6);
    final clampedCreditsPerSem = creditsPerSemester.clamp(1, 40);
    final remainingCredits = clampedSemesters * clampedCreditsPerSem;

    if (summary.totalCalculatedCredits <= 0 ||
        summary.weightedAverageGrade == null) {
      return TargetGradeSimulation(
        status: TargetGradeStatus.noBaseline,
        currentAverage: null,
        currentCredits: 0,
        targetAverage: clampedTarget,
        remainingSemesters: clampedSemesters,
        creditsPerSemester: clampedCreditsPerSem,
        remainingCredits: remainingCredits,
        requiredAverage: null,
        bestPossibleAverage: null,
        difficultyLabel: '성적 입력 전',
      );
    }

    final totalCredits = summary.totalCalculatedCredits + remainingCredits;
    final requiredAvg =
        (clampedTarget * totalCredits - summary.weightedGradeSum) /
            remainingCredits;
    final bestPossible =
        (summary.weightedGradeSum + remainingCredits) / totalCredits;

    if (requiredAvg < 1.0 - 1e-9) {
      return TargetGradeSimulation(
        status: TargetGradeStatus.impossible,
        currentAverage: summary.weightedAverageGrade,
        currentCredits: summary.totalCalculatedCredits,
        targetAverage: clampedTarget,
        remainingSemesters: clampedSemesters,
        creditsPerSemester: clampedCreditsPerSem,
        remainingCredits: remainingCredits,
        requiredAverage: requiredAvg,
        bestPossibleAverage: bestPossible,
        difficultyLabel: '목표 조정 필요',
      );
    }

    if (requiredAvg >= 5.0 - 1e-9) {
      return TargetGradeSimulation(
        status: TargetGradeStatus.comfortable,
        currentAverage: summary.weightedAverageGrade,
        currentCredits: summary.totalCalculatedCredits,
        targetAverage: clampedTarget,
        remainingSemesters: clampedSemesters,
        creditsPerSemester: clampedCreditsPerSem,
        remainingCredits: remainingCredits,
        requiredAverage: requiredAvg,
        bestPossibleAverage: bestPossible,
        difficultyLabel: '여유 달성',
      );
    }

    final String difficulty;
    if (requiredAvg <= 1.25) {
      difficulty = '초고난도 (거의 전 과목 1등급)';
    } else if (requiredAvg <= 1.80) {
      difficulty = '도전 가능 (1~2등급 중심)';
    } else if (requiredAvg <= 2.80) {
      difficulty = '충분히 달성 가능';
    } else {
      difficulty = '안정권';
    }

    return TargetGradeSimulation(
      status: TargetGradeStatus.achievable,
      currentAverage: summary.weightedAverageGrade,
      currentCredits: summary.totalCalculatedCredits,
      targetAverage: clampedTarget,
      remainingSemesters: clampedSemesters,
      creditsPerSemester: clampedCreditsPerSem,
      remainingCredits: remainingCredits,
      requiredAverage: requiredAvg,
      bestPossibleAverage: bestPossible,
      difficultyLabel: difficulty,
    );
  }
}
