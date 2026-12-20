import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/csat_schedule.dart';
import '../models/daily_planner_page.dart';
import '../models/exam_info.dart';
import '../models/exam_session.dart';
import '../models/study_log_entry.dart';
import '../models/study_subject.dart';
import '../models/university_gpa.dart';
import '../models/user_study_profile.dart';
import '../models/weekly_timetable.dart';
import '../theme/app_colors.dart';

/// 전체 JSON 백업 복원 결과 요약.
class BackupRestoreResult {
  const BackupRestoreResult({
    required this.sessionCount,
    required this.subjectCount,
    required this.plannerDayCount,
    required this.focusDayCount,
    required this.totalFocusSeconds,
    this.exportedAt,
  });

  final int sessionCount;
  final int subjectCount;
  final int plannerDayCount;
  final int focusDayCount;
  final int totalFocusSeconds;
  final DateTime? exportedAt;
}

/// 기기 내 로컬 저장소(SharedPreferences) 전용 플래너·성적·공부 기록 저장소.
class PlannerStorage {
  PlannerStorage({SharedPreferences? preferences})
      : _injectedPreferences = preferences;

  // v1 단일 시험 하위 호환 키
  static const String examInfoKey = 'exam_info_v1';
  static const String subjectsKey = 'study_subjects_v1';

  // v2 다중 시험 및 날짜별 공부 로그 누적 키
  static const String sessionsKey = 'exam_sessions_v2';
  static const String activeSessionIdKey = 'active_exam_session_id_v2';
  static const String studyLogsKey = 'study_logs_v1';
  static const String dailyFocusSecondsKey = 'daily_focus_seconds_v1';
  static const String dailyExamSecondsKey = 'daily_exam_seconds_v1';
  static const String dailyPlannerPagesKey = 'daily_planner_pages_v1';
  static const String csatSettingsKey = 'csat_settings_v1';
  static const String themeModeKey = 'theme_mode_v1';
  static const String themeModeV2Key = 'theme_mode_v2';
  static const String universityGpaKey = 'university_gpa_v1';
  static const String weeklyTimetableKey = 'weekly_timetable_v1';
  static const String dailyGoalMinutesKey = 'daily_focus_goal_minutes_v1';
  static const String weekStartOnMondayKey = 'week_start_on_monday_v1';
  static const String journeyStartDateKey = 'rgb_journey_start_date_v1';
  static const String userProfileKey = 'user_study_profile_v1';

  static const String defaultSessionId = 'session_default';
  static const int defaultDailyGoalMinutes = 480;

  final SharedPreferences? _injectedPreferences;

  Future<SharedPreferences> _prefs() async {
    return _injectedPreferences ?? await SharedPreferences.getInstance();
  }

  Future<ExamInfo> loadExamInfo() async {
    final prefs = await _prefs();
    final raw = prefs.getString(examInfoKey);
    if (raw == null || raw.isEmpty) {
      return ExamInfo();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ExamInfo.fromJson(decoded);
      }
      if (decoded is Map) {
        return ExamInfo.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // 손상된 로컬 데이터가 있더라도 앱 진입을 막지 않는다.
    }
    return ExamInfo();
  }

  Future<void> saveExamInfo(ExamInfo info) async {
    final prefs = await _prefs();
    await prefs.setString(examInfoKey, jsonEncode(info.toJson()));
  }

  Future<List<StudySubject>> loadSubjects() async {
    final prefs = await _prefs();
    final raw = prefs.getString(subjectsKey);
    if (raw == null || raw.isEmpty) {
      return const <StudySubject>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(
              (item) => StudySubject.fromJson(Map<String, dynamic>.from(item)),
            )
            .where((subject) => subject.id.isNotEmpty && subject.name.isNotEmpty)
            .toList(growable: false);
      }
    } catch (_) {
      // 손상된 로컬 데이터가 있더라도 앱 진입을 막지 않는다.
    }
    return const <StudySubject>[];
  }

  Future<void> saveSubjects(List<StudySubject> subjects) async {
    final prefs = await _prefs();
    final encoded = jsonEncode(
      subjects.map((subject) => subject.toJson()).toList(growable: false),
    );
    await prefs.setString(subjectsKey, encoded);
  }

  /// 다중 시험 목록을 불러온다. v2 데이터가 없으면 기존 v1 데이터를 자동 이전한다.
  Future<List<ExamSession>> loadSessions() async {
    final prefs = await _prefs();
    final raw = prefs.getString(sessionsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final parsed = decoded
              .whereType<Map>()
              .map(
                (item) =>
                    ExamSession.fromJson(Map<String, dynamic>.from(item)),
              )
              .where((session) => session.id.isNotEmpty)
              .toList(growable: false);
          if (parsed.isNotEmpty) {
            return parsed;
          }
        }
      } catch (_) {
        // 손상된 로컬 데이터가 있더라도 앱 진입을 막지 않는다.
      }
    }

    final legacyExam = await loadExamInfo();
    final legacySubjects = await loadSubjects();
    return <ExamSession>[
      ExamSession(
        id: defaultSessionId,
        examInfo: legacyExam,
        subjects: legacySubjects,
      ),
    ];
  }

  Future<void> saveSessions(List<ExamSession> sessions) async {
    final prefs = await _prefs();
    final encoded = jsonEncode(
      sessions.map((session) => session.toJson()).toList(growable: false),
    );
    await prefs.setString(sessionsKey, encoded);
  }

  Future<String> loadActiveSessionId(List<ExamSession> sessions) async {
    if (sessions.isEmpty) return defaultSessionId;
    final prefs = await _prefs();
    final saved = prefs.getString(activeSessionIdKey);
    if (saved != null && sessions.any((session) => session.id == saved)) {
      return saved;
    }
    return sessions.first.id;
  }

  Future<void> saveActiveSessionId(String sessionId) async {
    final prefs = await _prefs();
    await prefs.setString(activeSessionIdKey, sessionId);
  }

  Future<List<StudyLogEntry>> loadStudyLogs() async {
    final prefs = await _prefs();
    final raw = prefs.getString(studyLogsKey);
    if (raw == null || raw.isEmpty) {
      return const <StudyLogEntry>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(
              (item) =>
                  StudyLogEntry.fromJson(Map<String, dynamic>.from(item)),
            )
            .where((entry) => entry.id.isNotEmpty)
            .toList(growable: false);
      }
    } catch (_) {
      // 손상된 로컬 데이터가 있더라도 앱 진입을 막지 않는다.
    }
    return const <StudyLogEntry>[];
  }

  Future<void> saveStudyLogs(List<StudyLogEntry> logs) async {
    final prefs = await _prefs();
    final encoded = jsonEncode(
      logs.map((entry) => entry.toJson()).toList(growable: false),
    );
    await prefs.setString(studyLogsKey, encoded);
  }

  Map<String, int> _parseSecondsMap(Object? raw) {
    if (raw is! Map) return const <String, int>{};
    final result = <String, int>{};
    raw.forEach((key, value) {
      if (key is String && key.isNotEmpty && value is num) {
        final seconds = value.toInt();
        if (seconds >= 0) {
          result[key] = seconds;
        }
      }
    });
    return result;
  }

  Future<Map<String, int>> _loadSecondsByKey(String key) async {
    final prefs = await _prefs();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      return const <String, int>{};
    }
    try {
      return _parseSecondsMap(jsonDecode(raw));
    } catch (_) {
      // 손상된 로컬 데이터가 있더라도 앱 진입을 막지 않는다.
    }
    return const <String, int>{};
  }

  Future<Map<String, int>> loadDailyFocusSeconds() =>
      _loadSecondsByKey(dailyFocusSecondsKey);

  Future<void> saveDailyFocusSeconds(Map<String, int> data) async {
    final prefs = await _prefs();
    await prefs.setString(dailyFocusSecondsKey, jsonEncode(data));
  }

  Future<Map<String, int>> loadDailyExamSeconds() =>
      _loadSecondsByKey(dailyExamSecondsKey);

  Future<void> saveDailyExamSeconds(Map<String, int> data) async {
    final prefs = await _prefs();
    await prefs.setString(dailyExamSecondsKey, jsonEncode(data));
  }

  Future<Map<String, DailyPlannerPage>> loadDailyPlannerPages() async {
    final prefs = await _prefs();
    final raw = prefs.getString(dailyPlannerPagesKey);
    if (raw == null || raw.isEmpty) {
      return <String, DailyPlannerPage>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final result = <String, DailyPlannerPage>{};
        decoded.forEach((key, value) {
          if (key is String && key.isNotEmpty) {
            if (value is Map<String, dynamic>) {
              result[key] = DailyPlannerPage.fromJson(
                value,
                fallbackDateKey: key,
              );
            } else if (value is Map) {
              result[key] = DailyPlannerPage.fromJson(
                Map<String, dynamic>.from(value),
                fallbackDateKey: key,
              );
            }
          }
        });
        return result;
      }
    } catch (_) {
      // 손상된 로컬 데이터가 있더라도 앱 진입을 막지 않는다.
    }
    return <String, DailyPlannerPage>{};
  }

  Future<void> saveDailyPlannerPages(Map<String, DailyPlannerPage> pages) async {
    final prefs = await _prefs();
    final encodedMap = <String, dynamic>{};
    pages.forEach((key, page) {
      if (!page.isEmpty) {
        encodedMap[key] = page.toJson();
      }
    });
    await prefs.setString(dailyPlannerPagesKey, jsonEncode(encodedMap));
  }

  Future<CsatSettings> loadCsatSettings() async {
    final prefs = await _prefs();
    final raw = prefs.getString(csatSettingsKey);
    if (raw == null || raw.isEmpty) {
      return const CsatSettings();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return CsatSettings.fromJson(decoded);
      }
      if (decoded is Map) {
        return CsatSettings.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // 손상된 로컬 데이터가 있더라도 기본 설정으로 안전하게 복구한다.
    }
    return const CsatSettings();
  }

  Future<void> saveCsatSettings(CsatSettings settings) async {
    final prefs = await _prefs();
    await prefs.setString(csatSettingsKey, jsonEncode(settings.toJson()));
  }

  /// 기본값은 내츄럴 모드(AppThemeMode.natural)이며, 사용자가 변경한 테마를 로컬에 저장한다.
  Future<AppThemeMode> loadAppThemeMode() async {
    final prefs = await _prefs();
    final raw = prefs.getString(themeModeV2Key);
    if (raw != null && raw.isNotEmpty) {
      return AppThemeModeX.fromStorage(raw);
    }
    return AppThemeMode.natural;
  }

  Future<void> saveAppThemeMode(AppThemeMode mode) async {
    final prefs = await _prefs();
    await prefs.setString(themeModeV2Key, mode.storageValue);
  }

  /// 하위 호환용 다크 여부 조회/저장.
  Future<bool> loadIsDarkMode() async {
    final mode = await loadAppThemeMode();
    return mode == AppThemeMode.dark;
  }

  Future<void> saveIsDarkMode(bool isDark) async {
    await saveAppThemeMode(isDark ? AppThemeMode.dark : AppThemeMode.light);
  }

  Future<UniversityGpaData> loadUniversityGpa() async {
    final prefs = await _prefs();
    final raw = prefs.getString(universityGpaKey);
    if (raw == null || raw.isEmpty) {
      return const UniversityGpaData();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return UniversityGpaData.fromJson(decoded);
      }
      if (decoded is Map) {
        return UniversityGpaData.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // 손상된 로컬 데이터가 있더라도 기본 학점 데이터로 복구한다.
    }
    return const UniversityGpaData();
  }

  Future<void> saveUniversityGpa(UniversityGpaData data) async {
    final prefs = await _prefs();
    await prefs.setString(universityGpaKey, jsonEncode(data.toJson()));
  }

  Future<WeeklyTimetableStore> loadWeeklyTimetable() async {
    final prefs = await _prefs();
    final raw = prefs.getString(weeklyTimetableKey);
    if (raw == null || raw.isEmpty) {
      return const WeeklyTimetableStore();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return WeeklyTimetableStore.fromJson(decoded);
      }
      if (decoded is Map) {
        return WeeklyTimetableStore.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {
      // 손상된 시간표 데이터가 있더라도 기본 시간표로 복구한다.
    }
    return const WeeklyTimetableStore();
  }

  Future<void> saveWeeklyTimetable(WeeklyTimetableStore store) async {
    final prefs = await _prefs();
    await prefs.setString(weeklyTimetableKey, jsonEncode(store.toJson()));
  }

  Future<int> loadDailyGoalMinutes() async {
    final prefs = await _prefs();
    final stored = prefs.getInt(dailyGoalMinutesKey);
    if (stored == null) return defaultDailyGoalMinutes;
    return stored.clamp(30, 960);
  }

  Future<void> saveDailyGoalMinutes(int minutes) async {
    final prefs = await _prefs();
    await prefs.setInt(dailyGoalMinutesKey, minutes.clamp(30, 960));
  }

  /// 기본값은 false(일·월·화·수·목·금·토)이며, true일 경우 월~일 주간을 사용한다.
  Future<bool> loadWeekStartOnMonday() async {
    final prefs = await _prefs();
    return prefs.getBool(weekStartOnMondayKey) ?? false;
  }

  Future<void> saveWeekStartOnMonday(bool value) async {
    final prefs = await _prefs();
    await prefs.setBool(weekStartOnMondayKey, value);
  }

  Future<DateTime?> loadJourneyStartDate() async {
    final prefs = await _prefs();
    final raw = prefs.getString(journeyStartDateKey);
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    return DateTime(year, month, day);
  }

  Future<void> saveJourneyStartDate(DateTime? date) async {
    final prefs = await _prefs();
    if (date == null) {
      await prefs.remove(journeyStartDateKey);
      return;
    }
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    await prefs.setString(journeyStartDateKey, '${date.year}-$m-$d');
  }

  Future<UserStudyProfile> loadUserStudyProfile() async {
    final prefs = await _prefs();
    final raw = prefs.getString(userProfileKey);
    if (raw == null || raw.isEmpty) {
      return const UserStudyProfile();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return UserStudyProfile.fromJson(decoded);
      }
      if (decoded is Map) {
        return UserStudyProfile.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // 손상된 로컬 프로필이 있더라도 기본 프로필로 복구한다.
    }
    return const UserStudyProfile();
  }

  Future<void> saveUserStudyProfile(UserStudyProfile profile) async {
    final prefs = await _prefs();
    await prefs.setString(userProfileKey, jsonEncode(profile.toJson()));
  }

  /// 앱의 모든 로컬 데이터를 단일 JSON 문자열로 백업한다.
  Future<String> exportFullBackupJson({DateTime? now}) async {
    final sessions = await loadSessions();
    final activeSessionId = await loadActiveSessionId(sessions);
    final studyLogs = await loadStudyLogs();
    final dailyFocusSeconds = await loadDailyFocusSeconds();
    final dailyExamSeconds = await loadDailyExamSeconds();
    final dailyPages = await loadDailyPlannerPages();
    final csatSettings = await loadCsatSettings();
    final universityGpa = await loadUniversityGpa();
    final weeklyTimetable = await loadWeeklyTimetable();
    final dailyGoalMinutes = await loadDailyGoalMinutes();
    final weekStartOnMonday = await loadWeekStartOnMonday();
    final journeyStartDate = await loadJourneyStartDate();
    final themeMode = await loadAppThemeMode();
    final userProfile = await loadUserStudyProfile();

    String? formattedJourneyStart;
    if (journeyStartDate != null) {
      final m = journeyStartDate.month.toString().padLeft(2, '0');
      final d = journeyStartDate.day.toString().padLeft(2, '0');
      formattedJourneyStart = '${journeyStartDate.year}-$m-$d';
    }

    final encodedPages = <String, dynamic>{};
    dailyPages.forEach((key, page) {
      if (!page.isEmpty) {
        encodedPages[key] = page.toJson();
      }
    });

    final payload = <String, dynamic>{
      'schemaVersion': 1,
      'app': 'modu_exam',
      'exportedAt': (now ?? DateTime.now()).toIso8601String(),
      'data': <String, dynamic>{
        'sessions': sessions.map((s) => s.toJson()).toList(growable: false),
        'activeSessionId': activeSessionId,
        'studyLogs': studyLogs.map((l) => l.toJson()).toList(growable: false),
        'dailyFocusSeconds': dailyFocusSeconds,
        'dailyExamSeconds': dailyExamSeconds,
        'dailyPlannerPages': encodedPages,
        'csatSettings': csatSettings.toJson(),
        'universityGpa': universityGpa.toJson(),
        'weeklyTimetable': weeklyTimetable.toJson(),
        'dailyGoalMinutes': dailyGoalMinutes,
        'weekStartOnMonday': weekStartOnMonday,
        'journeyStartDate': formattedJourneyStart,
        'themeMode': themeMode.storageValue,
        'userProfile': userProfile.toJson(),
      },
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// JSON 백업 문자열을 검증·파싱한 뒤 모든 로컬 저장소를 원자적으로 복원한다.
  Future<BackupRestoreResult> importFullBackupJson(String rawJson) async {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('백업 코드를 먼저 입력해 주세요.');
    }

    final Object? decodedRaw;
    try {
      decodedRaw = jsonDecode(trimmed);
    } catch (_) {
      throw const FormatException('JSON 형식이 올바르지 않습니다.');
    }

    if (decodedRaw is! Map) {
      throw const FormatException('유효한 모두의 시험 백업 데이터가 아닙니다.');
    }
    final root = Map<String, dynamic>.from(decodedRaw);
    if (root['app'] != 'modu_exam' ||
        root['schemaVersion'] is! num ||
        root['data'] is! Map) {
      throw const FormatException('모두의 시험 백업 파일 형식이 아닙니다.');
    }
    final schemaVersion = (root['schemaVersion'] as num).toInt();
    if (schemaVersion < 1) {
      throw const FormatException('지원하지 않는 백업 버전입니다.');
    }

    final data = Map<String, dynamic>.from(root['data'] as Map);
    final rawSessions = data['sessions'];
    if (rawSessions is! List || rawSessions.isEmpty) {
      throw const FormatException('백업 데이터에 시험 세션 정보가 없습니다.');
    }
    final sessions = rawSessions
        .whereType<Map>()
        .map((item) => ExamSession.fromJson(Map<String, dynamic>.from(item)))
        .where((s) => s.id.isNotEmpty)
        .toList(growable: false);
    if (sessions.isEmpty) {
      throw const FormatException('복원할 수 있는 유효한 시험 데이터가 없습니다.');
    }

    final rawActiveId = data['activeSessionId'] as String?;
    final activeSessionId =
        (rawActiveId != null && sessions.any((s) => s.id == rawActiveId))
            ? rawActiveId
            : sessions.first.id;

    final rawLogs = data['studyLogs'];
    final studyLogs = rawLogs is List
        ? rawLogs
            .whereType<Map>()
            .map(
              (item) => StudyLogEntry.fromJson(Map<String, dynamic>.from(item)),
            )
            .where((entry) => entry.id.isNotEmpty)
            .toList(growable: false)
        : const <StudyLogEntry>[];

    final dailyFocusSeconds = Map<String, int>.from(
      _parseSecondsMap(data['dailyFocusSeconds']),
    )..removeWhere((_, sec) => sec <= 0);
    final dailyExamSeconds = Map<String, int>.from(
      _parseSecondsMap(data['dailyExamSeconds']),
    )..removeWhere((_, sec) => sec <= 0);

    final dailyPages = <String, DailyPlannerPage>{};
    final rawPages = data['dailyPlannerPages'];
    if (rawPages is Map) {
      rawPages.forEach((key, value) {
        if (key is String && key.isNotEmpty && value is Map) {
          final page = DailyPlannerPage.fromJson(
            Map<String, dynamic>.from(value),
            fallbackDateKey: key,
          );
          if (!page.isEmpty) {
            dailyPages[key] = page;
          }
        }
      });
    }

    final rawCsat = data['csatSettings'];
    final csatSettings = rawCsat is Map
        ? CsatSettings.fromJson(Map<String, dynamic>.from(rawCsat))
        : const CsatSettings();

    final rawGpa = data['universityGpa'];
    final universityGpa = rawGpa is Map
        ? UniversityGpaData.fromJson(Map<String, dynamic>.from(rawGpa))
        : const UniversityGpaData();

    final rawTimetable = data['weeklyTimetable'];
    final weeklyTimetable = rawTimetable is Map
        ? WeeklyTimetableStore.fromJson(Map<String, dynamic>.from(rawTimetable))
        : const WeeklyTimetableStore();

    final dailyGoalMinutes =
        ((data['dailyGoalMinutes'] as num?)?.toInt() ?? defaultDailyGoalMinutes)
            .clamp(30, 960);
    final weekStartOnMonday = (data['weekStartOnMonday'] as bool?) ?? false;

    DateTime? journeyStartDate;
    final rawJourney = data['journeyStartDate'] as String?;
    if (rawJourney != null && rawJourney.isNotEmpty) {
      final parts = rawJourney.split('-');
      if (parts.length == 3) {
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        if (y != null && m != null && d != null) {
          journeyStartDate = DateTime(y, m, d);
        }
      }
    }

    final themeMode = AppThemeModeX.fromStorage(data['themeMode'] as String?);
    final rawProfile = data['userProfile'];
    final userProfile = rawProfile is Map
        ? UserStudyProfile.fromJson(Map<String, dynamic>.from(rawProfile))
        : const UserStudyProfile(onboardingCompleted: true);

    await saveSessions(sessions);
    await saveActiveSessionId(activeSessionId);
    await saveStudyLogs(studyLogs);
    await saveDailyFocusSeconds(dailyFocusSeconds);
    await saveDailyExamSeconds(dailyExamSeconds);
    await saveDailyPlannerPages(dailyPages);
    await saveCsatSettings(csatSettings);
    await saveUniversityGpa(universityGpa);
    await saveWeeklyTimetable(weeklyTimetable);
    await saveDailyGoalMinutes(dailyGoalMinutes);
    await saveWeekStartOnMonday(weekStartOnMonday);
    await saveJourneyStartDate(journeyStartDate);
    await saveAppThemeMode(themeMode);
    await saveUserStudyProfile(userProfile);

    var totalSubjects = 0;
    for (final session in sessions) {
      totalSubjects += session.subjects.length;
    }
    var totalFocusSeconds = 0;
    for (final sec in dailyFocusSeconds.values) {
      if (sec > 0) totalFocusSeconds += sec;
    }
    for (final sec in dailyExamSeconds.values) {
      if (sec > 0) totalFocusSeconds += sec;
    }
    final exportedAtRaw = root['exportedAt'] as String?;
    return BackupRestoreResult(
      sessionCount: sessions.length,
      subjectCount: totalSubjects,
      plannerDayCount: dailyPages.length,
      focusDayCount: dailyFocusSeconds.length,
      totalFocusSeconds: totalFocusSeconds,
      exportedAt: exportedAtRaw != null ? DateTime.tryParse(exportedAtRaw) : null,
    );
  }
}
