import 'csat_schedule.dart';
import 'weekly_timetable.dart';

/// 사용자 수험/학습 트랙(정체성).
enum StudyUserTrack {
  highSchool,
  csatExaminee,
  civilAndCert,
  university;

  String get label {
    switch (this) {
      case StudyUserTrack.highSchool:
        return '고등학생 (내신·수능)';
      case StudyUserTrack.csatExaminee:
        return '수능 · N수 · 입시';
      case StudyUserTrack.civilAndCert:
        return '공시 · 전문직 · 자격증';
      case StudyUserTrack.university:
        return '대학생 (학점 · 어학)';
    }
  }

  String get shortLabel {
    switch (this) {
      case StudyUserTrack.highSchool:
        return '고등학생';
      case StudyUserTrack.csatExaminee:
        return '수능·N수';
      case StudyUserTrack.civilAndCert:
        return '공시·자격증';
      case StudyUserTrack.university:
        return '대학생';
    }
  }

  String get tagline {
    switch (this) {
      case StudyUserTrack.highSchool:
        return '내신 5등급 + 목표·순공 사선 비교';
      case StudyUserTrack.csatExaminee:
        return '수능 실전 타이머 + 목표·순공 사선 비교';
      case StudyUserTrack.civilAndCert:
        return '26종 시험 자동 타이머 + 순공 비교';
      case StudyUserTrack.university:
        return '대학 학점·시간표 + 어학·시험 순공';
    }
  }

  String get defaultPresetId {
    switch (this) {
      case StudyUserTrack.highSchool:
      case StudyUserTrack.csatExaminee:
        return 'csat';
      case StudyUserTrack.civilAndCert:
        return 'civil_service';
      case StudyUserTrack.university:
        return 'language';
    }
  }

  TimetableSchoolLevel get defaultTimetableLevel {
    switch (this) {
      case StudyUserTrack.highSchool:
        return TimetableSchoolLevel.highSchool;
      case StudyUserTrack.csatExaminee:
      case StudyUserTrack.civilAndCert:
        return TimetableSchoolLevel.examinee;
      case StudyUserTrack.university:
        return TimetableSchoolLevel.university;
    }
  }

  int get defaultDailyGoalMinutes {
    switch (this) {
      case StudyUserTrack.highSchool:
        return 300;
      case StudyUserTrack.csatExaminee:
      case StudyUserTrack.civilAndCert:
        return 480;
      case StudyUserTrack.university:
        return 240;
    }
  }

  List<String> get starterSubjectNames {
    switch (this) {
      case StudyUserTrack.highSchool:
        return const <String>['국어', '수학', '영어', '탐구'];
      case StudyUserTrack.csatExaminee:
        return const <String>['국어', '수학', '영어', '한국사', '탐구'];
      case StudyUserTrack.civilAndCert:
        return const <String>['전공 필수', '기출 풀이', '오답 정리'];
      case StudyUserTrack.university:
        return const <String>['전공 과목', '교양', '어학/자격증'];
    }
  }

  List<String> get recommendedPresetIds {
    switch (this) {
      case StudyUserTrack.highSchool:
        return const <String>['csat', 'language', 'certificate'];
      case StudyUserTrack.csatExaminee:
        return const <String>['csat', 'transfer', 'leet', 'language'];
      case StudyUserTrack.civilAndCert:
        return const <String>[
          'civil_service',
          'police',
          'firefighter',
          'cpa',
          'realtor',
          'certificate',
        ];
      case StudyUserTrack.university:
        return const <String>['language', 'leet', 'transfer', 'certificate'];
    }
  }

  static StudyUserTrack fromStorage(String? value) {
    for (final item in StudyUserTrack.values) {
      if (item.name == value) return item;
    }
    return StudyUserTrack.csatExaminee;
  }
}

/// 온보딩 선택, 맞춤 트랙, 타이머/백업 설정을 보관하는 사용자 프로필 모델.
class UserStudyProfile {
  const UserStudyProfile({
    this.track = StudyUserTrack.csatExaminee,
    this.goalExamPresetId = 'csat',
    this.onboardingCompleted = false,
    this.strictExitPause = true,
    this.keepScreenOn = true,
    this.includeExamInFocus = true,
    this.lastBackupAt,
  });

  final StudyUserTrack track;
  final String goalExamPresetId;
  final bool onboardingCompleted;
  final bool strictExitPause;
  final bool keepScreenOn;
  final bool includeExamInFocus;
  final DateTime? lastBackupAt;

  ExamPreset get goalExamPreset => examPresetById(goalExamPresetId);

  UserStudyProfile copyWith({
    StudyUserTrack? track,
    String? goalExamPresetId,
    bool? onboardingCompleted,
    bool? strictExitPause,
    bool? keepScreenOn,
    bool? includeExamInFocus,
    DateTime? lastBackupAt,
    bool clearLastBackupAt = false,
  }) {
    return UserStudyProfile(
      track: track ?? this.track,
      goalExamPresetId: goalExamPresetId ?? this.goalExamPresetId,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      strictExitPause: strictExitPause ?? this.strictExitPause,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      includeExamInFocus: includeExamInFocus ?? this.includeExamInFocus,
      lastBackupAt:
          clearLastBackupAt ? null : (lastBackupAt ?? this.lastBackupAt),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'track': track.name,
      'goalExamPresetId': goalExamPresetId,
      'onboardingCompleted': onboardingCompleted,
      'strictExitPause': strictExitPause,
      'keepScreenOn': keepScreenOn,
      'includeExamInFocus': includeExamInFocus,
      'lastBackupAt': lastBackupAt?.toIso8601String(),
    };
  }

  factory UserStudyProfile.fromJson(Map<String, dynamic> json) {
    final track = StudyUserTrack.fromStorage(json['track'] as String?);
    final rawPreset = (json['goalExamPresetId'] as String?)?.trim();
    final rawBackup = json['lastBackupAt'] as String?;
    return UserStudyProfile(
      track: track,
      goalExamPresetId:
          (rawPreset != null && rawPreset.isNotEmpty) ? rawPreset : track.defaultPresetId,
      onboardingCompleted: (json['onboardingCompleted'] as bool?) ?? false,
      strictExitPause: (json['strictExitPause'] as bool?) ?? true,
      keepScreenOn: (json['keepScreenOn'] as bool?) ?? true,
      includeExamInFocus: (json['includeExamInFocus'] as bool?) ?? true,
      lastBackupAt: rawBackup != null ? DateTime.tryParse(rawBackup) : null,
    );
  }
}
