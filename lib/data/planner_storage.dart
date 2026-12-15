import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/csat_schedule.dart';
import '../models/daily_planner_page.dart';
import '../models/exam_info.dart';
import '../models/exam_session.dart';
import '../models/study_log_entry.dart';
import '../models/study_subject.dart';
import '../models/university_gpa.dart';
import '../models/weekly_timetable.dart';
import '../theme/app_colors.dart';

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
  static const String dailyPlannerPagesKey = 'daily_planner_pages_v1';
  static const String csatSettingsKey = 'csat_settings_v1';
  static const String themeModeKey = 'theme_mode_v1';
  static const String themeModeV2Key = 'theme_mode_v2';
  static const String universityGpaKey = 'university_gpa_v1';
  static const String weeklyTimetableKey = 'weekly_timetable_v1';
  static const String dailyGoalMinutesKey = 'daily_focus_goal_minutes_v1';
  static const String weekStartOnMondayKey = 'week_start_on_monday_v1';
  static const String journeyStartDateKey = 'rgb_journey_start_date_v1';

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

  Future<Map<String, int>> loadDailyFocusSeconds() async {
    final prefs = await _prefs();
    final raw = prefs.getString(dailyFocusSecondsKey);
    if (raw == null || raw.isEmpty) {
      return const <String, int>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final result = <String, int>{};
        decoded.forEach((key, value) {
          if (key is String && key.isNotEmpty && value is num) {
            final seconds = value.toInt();
            if (seconds >= 0) {
              result[key] = seconds;
            }
          }
        });
        return result;
      }
    } catch (_) {
      // 손상된 로컬 데이터가 있더라도 앱 진입을 막지 않는다.
    }
    return const <String, int>{};
  }

  Future<void> saveDailyFocusSeconds(Map<String, int> data) async {
    final prefs = await _prefs();
    await prefs.setString(dailyFocusSecondsKey, jsonEncode(data));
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
}
