import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:grade5_planner/data/planner_storage.dart';
import 'package:grade5_planner/features/planner/widgets/daily_study_sheet_card.dart';
import 'package:grade5_planner/features/planner/widgets/focus_comparison_card.dart';
import 'package:grade5_planner/features/planner/widgets/monthly_focus_heatmap_card.dart';
import 'package:grade5_planner/main.dart';
import 'package:grade5_planner/models/csat_schedule.dart';
import 'package:grade5_planner/models/daily_planner_page.dart';
import 'package:grade5_planner/models/exam_info.dart';
import 'package:grade5_planner/models/exam_session.dart';
import 'package:grade5_planner/models/grade_summary.dart';
import 'package:grade5_planner/models/study_log_entry.dart';
import 'package:grade5_planner/models/study_subject.dart';
import 'package:grade5_planner/models/university_gpa.dart';
import 'package:grade5_planner/models/user_study_profile.dart';
import 'package:grade5_planner/models/weekly_timetable.dart';
import 'package:grade5_planner/services/dnd_service.dart';
import 'package:grade5_planner/services/focus_lock_service.dart';
import 'package:grade5_planner/services/screen_wake_service.dart';
import 'package:grade5_planner/services/screenshot_listener_service.dart';
import 'package:grade5_planner/services/study_card_sharer.dart';
import 'package:grade5_planner/services/timetable_image_picker.dart';
import 'package:grade5_planner/theme/app_colors.dart';
import 'package:grade5_planner/theme/app_theme.dart';
import 'package:grade5_planner/theme/app_tokens.dart';
import 'package:grade5_planner/utils/focus_time_formatter.dart';
import 'package:grade5_planner/utils/yearly_rgb_palette.dart';
import 'package:grade5_planner/widgets/animated_bottom_nav_bar.dart';
import 'package:grade5_planner/widgets/app_shell.dart';
import 'package:grade5_planner/widgets/pressable_scale.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('ExamInfo D-Day 계산 및 날짜 포맷을 정확히 반환한다', () {
    final baseDay = DateTime(2026, 11, 24, 15, 30);
    final futureExam = ExamInfo(
      title: '2학기 기말고사',
      examDate: DateTime(2026, 12, 8),
    );
    final todayExam = ExamInfo(
      title: '오늘 시험',
      examDate: DateTime(2026, 11, 24),
    );
    final pastExam = ExamInfo(
      title: '지난 시험',
      examDate: DateTime(2026, 11, 20),
    );

    expect(futureExam.dDayLabel(baseDay), 'D-14');
    expect(futureExam.formattedDate, '2026.12.08');
    expect(todayExam.dDayLabel(baseDay), 'D-Day');
    expect(pastExam.dDayLabel(baseDay), 'D+4');
  });

  test('5등급제 경계값(10/34/66/90/100%) 및 입력 예외 방어 로직을 검증한다', () {
    StudySubject makeRanked(
      int total,
      int rank, {
      int credits = 4,
      int target = 2,
    }) {
      return StudySubject(
        id: 's_${total}_$rank',
        name: '테스트',
        credits: credits,
        targetGrade: target,
        totalStudents: total,
        myRank: rank,
      );
    }

    expect(makeRanked(100, 10).estimatedGrade, 1);
    expect(makeRanked(100, 10).topPercentile, 10.0);
    expect(makeRanked(200, 21).estimatedGrade, 2); // 10.5%
    expect(makeRanked(100, 34).estimatedGrade, 2); // 34.0%
    expect(makeRanked(200, 69).estimatedGrade, 3); // 34.5%
    expect(makeRanked(100, 66).estimatedGrade, 3); // 66.0%
    expect(makeRanked(200, 133).estimatedGrade, 4); // 66.5%
    expect(makeRanked(100, 90).estimatedGrade, 4); // 90.0%
    expect(makeRanked(200, 181).estimatedGrade, 5); // 90.5%
    expect(makeRanked(100, 100).estimatedGrade, 5); // 100.0%

    final zeroStudents = makeRanked(0, 1);
    expect(zeroStudents.estimatedGrade, isNull);
    expect(zeroStudents.rankValidationError, '수강자 수는 1명 이상 입력해 주세요');

    final zeroRank = makeRanked(100, 0);
    expect(zeroRank.estimatedGrade, isNull);
    expect(zeroRank.rankValidationError, '내 석차는 1등 이상 입력해 주세요');

    final overRank = makeRanked(100, 120);
    expect(overRank.estimatedGrade, isNull);
    expect(overRank.rankValidationError, '내 석차는 수강자 수(100명) 이하로 입력해 주세요');

    const badScore = StudySubject(
      id: 'bad_score',
      name: '과학',
      credits: 3,
      targetGrade: 2,
      rawScore: 105,
      subjectAverage: 70,
    );
    expect(badScore.scoreValidationError, '원점수는 0~100 사이로 입력해 주세요');
    expect(badScore.scoreDiffFromAverage, isNull);

    const blankSubject = StudySubject(
      id: 'blank',
      name: '한국사',
      credits: 3,
      targetGrade: 2,
    );
    final zeroCredit = makeRanked(100, 10, credits: 0, target: 1);

    final summary = GradeSummary.fromSubjects(<StudySubject>[
      makeRanked(100, 10, credits: 4, target: 2),
      makeRanked(100, 50, credits: 2, target: 1),
      blankSubject,
      overRank,
      zeroCredit,
    ]);

    expect(summary.totalSubjectCount, 5);
    expect(summary.calculatedSubjectCount, 2);
    expect(summary.totalCalculatedCredits, 6);
    expect(summary.weightedAverageGrade, closeTo(10 / 6, 0.0001));
    expect(summary.achievedTargetCount, 1);
  });

  test('StudyLogStats 연속 공부일 및 다중 시험 GradeSummary.fromSessions 집계를 검증한다', () {
    final now = DateTime(2026, 11, 24, 18, 0);
    final logs = <StudyLogEntry>[
      StudyLogEntry(
        id: 'l1',
        sessionId: 's1',
        sessionTitle: '중간고사',
        subjectName: '수학',
        actionLabel: '1회독 완료',
        recordedAt: DateTime(2026, 11, 24, 10, 0),
      ),
      StudyLogEntry(
        id: 'l2',
        sessionId: 's1',
        sessionTitle: '중간고사',
        subjectName: '영어',
        actionLabel: '공부 기록',
        studyMinutes: 50,
        recordedAt: DateTime(2026, 11, 23, 21, 0),
      ),
      StudyLogEntry(
        id: 'l3',
        sessionId: 's1',
        sessionTitle: '중간고사',
        subjectName: '국어',
        actionLabel: '2회독 완료',
        studyMinutes: 40,
        recordedAt: DateTime(2026, 11, 22, 19, 0),
      ),
      StudyLogEntry(
        id: 'l4',
        sessionId: 's1',
        sessionTitle: '중간고사',
        subjectName: '국어',
        actionLabel: '1회독 완료',
        recordedAt: DateTime(2026, 11, 20, 15, 0), // 하루 공백으로 연속일 끊김
      ),
    ];

    final stats = StudyLogStats.fromLogs(logs, now: now);
    expect(stats.totalLogCount, 4);
    expect(stats.totalStudyDays, 4);
    expect(stats.currentStreakDays, 3);
    expect(stats.totalStudyMinutes, 90);

    final cumulative = GradeSummary.fromSessions(<ExamSession>[
      ExamSession(
        id: 's1',
        examInfo: ExamInfo(title: '1학기 중간고사'),
        subjects: const <StudySubject>[
          StudySubject(
            id: 'a',
            name: '수학',
            credits: 4,
            targetGrade: 2,
            totalStudents: 100,
            myRank: 10, // 1등급
          ),
        ],
      ),
      ExamSession(
        id: 's2',
        examInfo: ExamInfo(title: '1학기 기말고사'),
        subjects: const <StudySubject>[
          StudySubject(
            id: 'b',
            name: '수학',
            credits: 4,
            targetGrade: 2,
            totalStudents: 100,
            myRank: 50, // 3등급
          ),
        ],
      ),
    ]);

    expect(cumulative.totalCalculatedCredits, 8);
    expect(cumulative.weightedAverageGrade, 2.0);
    expect(cumulative.achievedTargetCount, 1);
  });

  testWidgets('2개 하단 탭, 50px 배너 슬롯, 빈 화면 상태를 정상 렌더링한다', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const Grade5PlannerApp());
    await tester.pumpAndSettle();

    expect(find.byType(AnimatedBottomNavBar), findsOneWidget);
    final navBar = tester.widget<AnimatedBottomNavBar>(
      find.byType(AnimatedBottomNavBar),
    );
    expect(navBar.items.length, 4);
    expect(navBar.items[0].label, '순공');
    expect(navBar.items[1].label, '시험');
    expect(navBar.items[2].label, '플래너');
    expect(navBar.items[3].label, '시간표');

    final bannerFinder = find.byKey(const Key('ad_banner_placeholder'));
    expect(bannerFinder, findsOneWidget);
    expect(tester.getSize(bannerFinder).height, 50.0);

    expect(find.text('등록된 시험 과목이 없어요'), findsOneWidget);
    expect(find.text('+ 첫 과목 추가하기'), findsOneWidget);

    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));
    expect(find.text('누적 공부 기록'), findsOneWidget);

    await _openCalculatorFromTimetable(tester, hsMode: true);

    expect(find.text('--.--'), findsOneWidget);
    expect(find.text('0 / 0과목'), findsOneWidget);
    expect(find.text('등록된 과목이 없어요'), findsOneWidget);
    expect(
      find.text('본 계산 결과는 단순 참고용이며 실제 학교 산출 기준과 다를 수 있습니다.'),
      findsOneWidget,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(tester.getSize(bannerFinder).height, 50.0);
  });

  testWidgets('1번 탭 시험 정보 설정, 과목 추가·체크·수정·삭제 및 로컬 유지가 동작한다', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('edit_exam_button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('exam_title_field')),
      '1학기 중간고사',
    );
    await tester.tap(find.byKey(const Key('exam_date_picker_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('선택'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('save_exam_button')));
    await tester.pumpAndSettle();

    expect(find.text('1학기 중간고사'), findsOneWidget);
    expect(find.textContaining('시험일 '), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('subject_name_field')),
      '수학 I',
    );
    await tester.ensureVisible(find.byKey(const Key('target_grade_2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('target_grade_2')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('subject_memo_field')),
      '1단원 함수',
    );

    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    expect(find.text('수학 I'), findsOneWidget);
    expect(find.text('1단원 함수'), findsOneWidget);
    expect(find.text('4학점 · 목표 2등급'), findsOneWidget);

    // 플래너 탭 진입 시 가운데 '교재' 탭이 없고 '일간' · '통계' 2개만 존재하는지 확인
    await _goBottomTab(tester, '플래너');
    expect(find.byKey(const Key('planner_tab_daily')), findsOneWidget);
    expect(find.byKey(const Key('planner_tab_textbook')), findsNothing);
    expect(find.byKey(const Key('planner_tab_stats')), findsOneWidget);

    // 순공 탭으로 돌아와 과목 수정·영속성·삭제 확인
    await _goBottomTab(tester, '순공');
    final prefs = await SharedPreferences.getInstance();
    final sessions = await PlannerStorage(preferences: prefs).loadSessions();
    final subId = sessions.first.subjects.first.id;

    await tester.ensureVisible(find.byKey(Key('subject_menu_$subId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('subject_menu_$subId')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('과목 수정'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('subject_name_field')),
      '수학 II',
    );
    await tester.tap(find.byKey(const Key('credits_increment')));
    await tester.pump();

    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    expect(find.text('수학 II'), findsOneWidget);
    expect(find.text('5학점 · 목표 2등급'), findsOneWidget);

    await tester.pumpWidget(
      Grade5PlannerApp(key: UniqueKey(), enableMobileAds: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('1학기 중간고사'), findsOneWidget);
    expect(find.text('수학 II'), findsOneWidget);
    expect(find.text('5학점 · 목표 2등급'), findsOneWidget);
    expect(find.text('1단원 함수'), findsOneWidget);

    await tester.ensureVisible(find.byKey(Key('subject_menu_$subId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('subject_menu_$subId')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('과목 삭제'));
    await tester.pumpAndSettle();

    expect(find.text('과목을 삭제할까요?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm_delete_button')));
    await tester.pumpAndSettle();

    expect(find.text('수학 II'), findsNothing);
    expect(find.text('등록된 시험 과목이 없어요'), findsOneWidget);

    await tester.pumpWidget(
      Grade5PlannerApp(key: UniqueKey(), enableMobileAds: false),
    );
    await tester.pumpAndSettle();
    expect(find.text('수학 II'), findsNothing);
  });

  testWidgets('1번 탭 과목이 2번 탭으로 자동 연동되고 내신 계산·예외·로컬 저장이 동작한다', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('subject_name_field')), '국어');
    await tester.ensureVisible(find.byKey(const Key('target_grade_2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('target_grade_2')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('subject_name_field')), '영어');
    await tester.tap(find.byKey(const Key('credits_decrement')));
    await tester.tap(find.byKey(const Key('credits_decrement')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    await _openCalculatorFromTimetable(tester, hsMode: true);

    expect(find.text('국어'), findsOneWidget);
    expect(find.text('4학점 · 목표 2등급'), findsOneWidget);
    expect(find.text('영어'), findsOneWidget);
    expect(find.text('2학점 · 목표 1등급'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final sessions = await PlannerStorage(preferences: prefs).loadSessions();
    final korId = sessions.first.subjects[0].id;
    final engId = sessions.first.subjects[1].id;

    await tester.ensureVisible(find.byKey(Key('raw_score_$korId')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(Key('raw_score_$korId')), '96');
    await tester.enterText(find.byKey(Key('subject_avg_$korId')), '74');
    await tester.ensureVisible(find.byKey(Key('my_rank_$korId')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(Key('total_students_$korId')), '200');
    await tester.enterText(find.byKey(Key('my_rank_$korId')), '15');
    await tester.pumpAndSettle();

    expect(find.text('예상 1등급 · 상위 7.5%'), findsOneWidget);
    expect(find.text('목표 달성'), findsOneWidget);
    expect(find.text('원점수 96점 · 평균 대비 +22.0점'), findsOneWidget);
    expect(find.text('1.00'), findsOneWidget);
    expect(find.text('1 / 2과목'), findsOneWidget);

    await tester.ensureVisible(find.byKey(Key('my_rank_$engId')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(Key('total_students_$engId')), '100');
    await tester.enterText(find.byKey(Key('my_rank_$engId')), '150');
    await tester.pumpAndSettle();

    expect(find.text('내 석차는 수강자 수(100명) 이하로 입력해 주세요'), findsOneWidget);
    expect(find.text('1.00'), findsOneWidget);

    await tester.ensureVisible(find.byKey(Key('my_rank_$engId')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(Key('my_rank_$engId')), '50');
    await tester.pumpAndSettle();

    expect(find.text('예상 3등급 · 상위 50.0%'), findsOneWidget);
    expect(find.text('목표까지 2등급'), findsOneWidget);
    expect(find.text('1.67'), findsOneWidget);
    expect(find.text('1 / 2과목'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('grade_table_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('grade_table_button')));
    await tester.pumpAndSettle();
    expect(find.text('2022 개정 5등급제 기준'), findsOneWidget);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      Grade5PlannerApp(key: UniqueKey(), enableMobileAds: false),
    );
    await tester.pumpAndSettle();
    await _openCalculatorFromTimetable(tester, hsMode: true);

    expect(find.text('1.67'), findsOneWidget);
    expect(find.text('1 / 2과목'), findsOneWidget);
    expect(find.text('예상 1등급 · 상위 7.5%'), findsOneWidget);
    expect(find.text('예상 3등급 · 상위 50.0%'), findsOneWidget);
  });

  testWidgets('다중 시험 누적 전환, 누적 내신 평균, 날짜별 공부·회독 로그 자동/수동 누적이 동작한다', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    // 첫 시험 이름 설정 및 과목 추가
    await tester.tap(find.byKey(const Key('edit_exam_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('exam_title_field')),
      '1학기 중간고사',
    );
    await tester.tap(find.byKey(const Key('save_exam_button')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('subject_name_field')), '수학');
    await tester.ensureVisible(find.byKey(const Key('target_grade_2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('target_grade_2')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    // 통계 서브탭으로 이동 후 '+ 기록 추가'로 수동 공부 시간/메모 기록
    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));
    await tester.ensureVisible(find.byKey(const Key('add_study_log_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_study_log_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('log_minutes_50')));
    await tester.enterText(
      find.byKey(const Key('study_log_memo_field')),
      '기출 문제 풀이',
    );
    await tester.ensureVisible(find.byKey(const Key('save_study_log_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_study_log_button')));
    await tester.pumpAndSettle();

    expect(find.text('1건'), findsOneWidget);
    expect(find.text('1일'), findsNWidgets(2)); // 공부한 날 + 연속 공부
    expect(find.text('누적 학습 시간 50분'), findsOneWidget);
    expect(find.text('수학 · 공부 기록'), findsOneWidget);

    // 2번 탭에서 1학기 중간고사 성적 입력 (10/100 -> 1등급)
    await _openCalculatorFromTimetable(tester, hsMode: true);

    final prefs = await SharedPreferences.getInstance();
    var sessions = await PlannerStorage(preferences: prefs).loadSessions();
    final firstSubId = sessions.first.subjects.first.id;

    await tester.ensureVisible(find.byKey(Key('my_rank_$firstSubId')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(Key('total_students_$firstSubId')), '100');
    await tester.enterText(find.byKey(Key('my_rank_$firstSubId')), '10');
    await tester.pumpAndSettle();
    expect(find.text('1.00'), findsOneWidget);

    // '+ 새 시험'으로 1학기 기말고사 추가 (과목 목록 복사)
    await tester.ensureVisible(find.byKey(const Key('add_session_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_session_button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('new_session_title_field')),
      '1학기 기말고사',
    );
    await tester.ensureVisible(
      find.byKey(const Key('create_session_submit_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create_session_submit_button')));
    await tester.pumpAndSettle();

    // 새 시험으로 전환되며 과목은 복사되고 점수는 초기화됨
    sessions = await PlannerStorage(preferences: prefs).loadSessions();
    expect(sessions.length, 2);
    final secondSessionId = sessions[1].id;
    final secondSubId = sessions[1].subjects.first.id;
    expect(find.text('미산출'), findsOneWidget);

    await tester.ensureVisible(find.byKey(Key('my_rank_$secondSubId')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(Key('total_students_$secondSubId')),
      '100',
    );
    await tester.enterText(find.byKey(Key('my_rank_$secondSubId')), '50');
    await tester.pumpAndSettle();

    // 기말고사 3.00 + 전체 2개 시험 누적 평균 (1+3)/2 = 2.00 (8학점)
    expect(find.text('3.00'), findsOneWidget);
    expect(find.text('전체 2개 시험 누적 평균'), findsOneWidget);
    expect(find.text('2.00 등급 (8학점)'), findsOneWidget);

    // 앱 재시작 시뮬레이션 후 두 시험과 누적 공부 기록 복원 확인
    await tester.pumpWidget(
      Grade5PlannerApp(key: UniqueKey(), enableMobileAds: false),
    );
    await tester.pumpAndSettle();

    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));
    expect(find.text('1건'), findsOneWidget);

    await _openCalculatorFromTimetable(tester, hsMode: true);
    expect(find.byKey(Key('session_chip_${sessions[0].id}')), findsOneWidget);
    expect(find.byKey(Key('session_chip_$secondSessionId')), findsOneWidget);

    // 첫 시험으로 다시 전환 시 기존 성적(1.00) 그대로 보존 확인
    await tester.tap(find.byKey(Key('session_chip_${sessions[0].id}')));
    await tester.pumpAndSettle();
    expect(find.text('1.00'), findsOneWidget);
  });

  testWidgets('폭 360px 작은 화면 및 키보드 viewInsets 환경에서 오버플로우 없이 동작한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });

    SharedPreferences.setMockInitialValues(<String, Object>{
      PlannerStorage.examInfoKey: jsonEncode(<String, dynamic>{
        'title': '2학년 2학기 기말고사 종합 평가 대비',
        'examDate': DateTime(2026, 12, 10).toIso8601String(),
      }),
      PlannerStorage.subjectsKey: jsonEncode(<Map<String, dynamic>>[
        const StudySubject(
          id: 'long_1',
          name: '심화 수학 및 기하 탐구 프로젝트',
          credits: 5,
          targetGrade: 1,
          scopeMemo: '1단원 벡터의 연산부터 4단원 공간도형 방정식까지 전 범위 핵심 유형 정리',
          rawScore: 94.5,
          subjectAverage: 71.2,
          totalStudents: 210,
          myRank: 18,
        ).toJson(),
      ]),
      PlannerStorage.studyLogsKey: jsonEncode(<Map<String, dynamic>>[
        StudyLogEntry(
          id: 'log_seed',
          sessionId: PlannerStorage.defaultSessionId,
          sessionTitle: '2학년 2학기 기말고사 종합 평가 대비',
          subjectId: 'long_1',
          subjectName: '심화 수학 및 기하 탐구 프로젝트',
          actionLabel: '1회독 완료',
          studyMinutes: 60,
          memo: '벡터 핵심 유형 15문제',
          recordedAt: DateTime.now(),
        ).toJson(),
      ]),
    });

    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('취소'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();

    await _openCalculatorFromTimetable(tester, hsMode: true);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(
      find.text('본 계산 결과는 단순 참고용이며 실제 학교 산출 기준과 다를 수 있습니다.'),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('focus_time_formatter가 HH:MM:SS, 한국어 시간, 날짜 키를 정확히 포맷한다', () {
    expect(formatFocusHms(0), '00:00:00');
    expect(formatFocusHms(65), '00:01:05');
    expect(formatFocusHms(3665), '01:01:05');
    expect(formatFocusHms(-5), '00:00:00');

    expect(formatFocusKoreanDuration(45), '00분 45초');
    expect(formatFocusKoreanDuration(85), '01분 25초');
    expect(formatFocusKoreanDuration(3665), '1시간 01분 05초');

    final ref = DateTime(2026, 11, 24, 9, 5);
    expect(focusDateKey(ref), '2026-11-24');
    expect(focusDisplayDate(ref), '2026.11.24');
  });

  testWidgets('순공 타이머 전체 화면 전환, 앱 이탈 자동 일시정지, 저장 및 1번 탭 누적 반영이 동작한다', (
    WidgetTester tester,
  ) async {
    var fakeNow = DateTime(2026, 11, 24, 14, 0, 0);
    DateTime clock() => fakeNow;

    await tester.pumpWidget(
      Grade5PlannerApp(enableMobileAds: false, clock: clock),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('today_focus_time')), findsOneWidget);
    expect(find.text('00:00:00'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('subject_name_field')),
      '수학 I',
    );
    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final sessions = await PlannerStorage(preferences: prefs).loadSessions();
    final subId = sessions.first.subjects.first.id;
    expect(
      tester.widget<Text>(find.byKey(Key('subject_focus_time_$subId'))).data,
      '00:00:00',
    );

    // '순공 시작' 탭 -> 하단 탭 및 배너 광고 없는 전체 화면 전환
    await tester.ensureVisible(find.byKey(Key('start_focus_$subId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('start_focus_$subId')));
    await tester.pumpAndSettle();

    expect(find.byType(AnimatedBottomNavBar), findsNothing);
    expect(find.byKey(const Key('ad_banner_placeholder')), findsNothing);
    expect(
      find.text('집중을 위해 폰 상단 바에서 방해금지 모드를 켜보세요'),
      findsOneWidget,
    );
    expect(find.text('00:00:00'), findsOneWidget);

    // Timestamp 기반 경과 시간 75초(00:01:15) 확인
    fakeNow = fakeNow.add(const Duration(seconds: 75));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('00:01:15'), findsOneWidget);

    // 앱 이탈(resumed -> inactive -> hidden -> paused) -> 백그라운드 5분 경과 -> 복귀(hidden -> inactive -> resumed)
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    fakeNow = fakeNow.add(const Duration(seconds: 300));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(find.text('00:01:15'), findsOneWidget);
    expect(find.byKey(const Key('auto_paused_banner')), findsOneWidget);
    expect(
      find.text('앱을 벗어나 타이머가 자동 일시정지되었습니다. 계속하려면 재개해 주세요.'),
      findsOneWidget,
    );
    expect(find.text('재개'), findsOneWidget);

    // 재개 후 10초 추가 집중 -> 00:01:25
    await tester.tap(find.byKey(const Key('focus_pause_resume_button')));
    await tester.pump();
    expect(find.byKey(const Key('auto_paused_banner')), findsNothing);

    fakeNow = fakeNow.add(const Duration(seconds: 10));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('00:01:25'), findsOneWidget);

    // 웹 탭 전환 등 hidden 상태 전환 시에도 동일하게 자동 일시정지
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    fakeNow = fakeNow.add(const Duration(seconds: 60));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(find.text('00:01:25'), findsOneWidget);
    expect(find.byKey(const Key('auto_paused_banner')), findsOneWidget);

    // '공부 종료 및 저장' -> 완료 다이얼로그 -> 확인 -> 1번 탭 반영
    await tester.tap(find.byKey(const Key('focus_finish_save_button')));
    await tester.pumpAndSettle();

    expect(find.text('수학 I 01분 25초 집중 완료!'), findsOneWidget);
    await tester.tap(find.byKey(const Key('focus_complete_confirm_button')));
    await tester.pumpAndSettle();

    expect(find.byType(AnimatedBottomNavBar), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('today_focus_time'))).data,
      '00:01:25',
    );
    expect(
      tester.widget<Text>(find.byKey(Key('subject_focus_time_$subId'))).data,
      '00:01:25',
    );
    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));
    expect(find.text('수학 I · 순공 완료'), findsOneWidget);

    // 앱 재시작 시뮬레이션 후 오늘 총 순공시간 및 과목 누적 순공시간 유지 확인
    await tester.pumpWidget(
      Grade5PlannerApp(key: UniqueKey(), enableMobileAds: false, clock: clock),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('today_focus_time'))).data,
      '00:01:25',
    );
    expect(
      tester.widget<Text>(find.byKey(Key('subject_focus_time_$subId'))).data,
      '00:01:25',
    );
  });

  testWidgets('폭 360px 화면에서 순공 타이머 전체 화면도 오버플로우 없이 렌더링된다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues(<String, Object>{
      PlannerStorage.subjectsKey: jsonEncode(<Map<String, dynamic>>[
        const StudySubject(
          id: 's360',
          name: '기하와 벡터 심화 특강 완벽 대비',
          credits: 4,
          targetGrade: 1,
          focusSeconds: 3665,
        ).toJson(),
      ]),
    });

    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.byKey(const Key('start_focus_s360')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start_focus_s360')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.text('기존 누적 01:01:05'), findsOneWidget);
    await tester.tap(find.byKey(const Key('focus_close_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('DailyPlannerPage 10분 타임테이블 선형 범위, 구간 요약, JSON 마이그레이션 및 16색 형광펜 팔레트를 검증한다', () {
    expect(DailyPlannerPage.startHour, 6);
    expect(DailyPlannerPage.defaultVisibleHourCount, 19);
    expect(DailyPlannerPage.hourCount, 24);
    expect(DailyPlannerPage.slotsPerHour, 6);
    expect(DailyPlannerPage.minutesPerSlot, 10);
    expect(DailyPlannerPage.totalSlots, 144);
    expect(DailyPlannerPage.hourLabelForRow(0), '06');
    expect(DailyPlannerPage.hourLabelForRow(18), '24');
    expect(DailyPlannerPage.hourLabelForRow(19), '01');
    expect(DailyPlannerPage.hourLabelForRow(23), '05');

    expect(formatTimetableKoreanHm(0), '00시간 00분');
    expect(formatTimetableKoreanHm(50), '00시간 50분');
    expect(formatTimetableKoreanHm(270), '04시간 30분');

    // 16색 형광펜 팔레트 및 자동 비중복/이계열 배정 검증
    expect(AppHighlighterPalette.presets.length, 16);
    expect(AppHighlighterPalette.inkColor, const Color(0xFF111827));
    expect(AppHighlighterPalette.colorAt(0), const Color(0xFF93C5FD));
    expect(AppHighlighterPalette.colorAt(15), const Color(0xFFCBD5E1));
    expect(
      AppHighlighterPalette.nextAutoColorIndex(const <int>[0], lastColorIndex: 0),
      1,
    );
    expect(
      AppHighlighterPalette.nextAutoColorIndex(
        const <int>[0, 1],
        lastColorIndex: 1,
      ),
      2,
    );

    // 선형 드래그 범위 색칠: 06:30(3) ~ 07:20(8) -> 3,4,5,6,7,8 (6칸=60분)
    var page = const DailyPlannerPage(dateKey: '2026-09-09');
    page = page.paintLinearRange(3, 8, 'subj_math');
    expect(page.slotSubjects.keys.toList(), <int>[3, 4, 5, 6, 7, 8]);
    expect(page.timetableMinutes, 60);
    expect(formatTimetableKoreanHm(page.timetableMinutes), '01시간 00분');
    expect(
      page.spanAtSlot(5)?.formatBadgeLabel('수학Ⅱ'),
      '06:30~07:30 · 수학Ⅱ (1시간)',
    );

    page = page.paintLinearRange(0, 4, 'subj_kor');
    expect(
      page.spanAtSlot(2)?.formatBadgeLabel('수학Ⅱ'),
      '06:00~06:50 · 수학Ⅱ (50분)',
    );
    page = page.eraseSlots(const <int>[3, 4]);
    expect(page.hasSlot(3), isFalse);

    final withTask = page.copyWith(
      quote: '오늘 배운 내용은 오늘 회독하기',
      tasks: const <DailyTaskItem>[
        DailyTaskItem(
          id: 't1',
          subjectId: 'subj_math',
          subjectTag: '수학Ⅱ',
          title: '개념원리 p.42~45',
          isDone: true,
        ),
      ],
    );
    final restored = DailyPlannerPage.fromJson(withTask.toJson());
    expect(restored.dateKey, '2026-09-09');
    expect(restored.quote, '오늘 배운 내용은 오늘 회독하기');
    expect(restored.tasks.length, 1);
    expect(restored.tasks.first.subjectId, 'subj_math');
    expect(restored.tasks.first.isDone, isTrue);
    expect(restored.slotSubjects[0], 'subj_kor');
    expect(restored.slotSubjects[8], 'subj_math');

    // v1 30분 completedSlots 하위 호환 마이그레이션 검증
    final migrated = DailyPlannerPage.fromJson(<String, dynamic>{
      'dateKey': '2026-09-09',
      'completedSlots': <int>[0],
    });
    expect(migrated.slotSubjects.keys.toList(), <int>[0, 1, 2]);
    expect(migrated.timetableMinutes, 30);

    // 순공 시간대 -> 10분 슬롯 매핑 검증 (새벽/자정 포함)
    final intervalSlots = DailyPlannerPage.computeSlotsByDateForIntervals(
      <({DateTime start, DateTime end})>[
        (
          start: DateTime(2026, 9, 9, 6, 0),
          end: DateTime(2026, 9, 9, 6, 50),
        ),
      ],
    );
    expect(intervalSlots['2026-09-09'], <int>{0, 1, 2, 3, 4});
  });

  testWidgets('종이 플래너 2단 분할, 16색 형광펜 연동, 10분 선형 드래그 색칠, 지우개/스크롤 모드 및 로컬 영속성을 검증한다', (
    WidgetTester tester,
  ) async {
    DateTime fixedClock() => DateTime(2026, 9, 9, 10, 0, 0);

    await tester.pumpWidget(
      Grade5PlannerApp(enableMobileAds: false, clock: fixedClock),
    );
    await tester.pumpAndSettle();
    await _goBottomTab(tester, '플래너');

    // 상단 날짜(YYYY년 MM월 DD일 (요일)) 및 총 기록 시간(00시간 00분) 확인
    expect(
      tester.widget<Text>(find.byKey(const Key('planner_full_date_text'))).data,
      '2026년 09월 09일 (수)',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '00시간 00분',
    );

    // 왼쪽 플래너에서 과목 2개 추가 ('수학Ⅱ', '영어') -> 16색 자동 비중복·다른 계열 배정
    await tester.ensureVisible(find.byKey(const Key('planner_add_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('planner_add_subject_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('subject_name_field')), '수학Ⅱ');
    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('planner_header_add_subject_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('planner_header_add_subject_button')));
    await tester.pumpAndSettle();
    // 1번 과목이 사용 중인 색(index 0)에는 '사용 중' 체크 아이콘이 표시되고, 자동 배정은 다른 계열(index 1)
    expect(find.byKey(const Key('subject_color_used_0')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('subject_name_field')), '영어');
    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final sessions = await PlannerStorage(preferences: prefs).loadSessions();
    final mathId = sessions.first.subjects[0].id;
    final engId = sessions.first.subjects[1].id;
    expect(sessions.first.subjects[0].colorIndex, 0);
    expect(sessions.first.subjects[1].colorIndex, 1);

    // 왼쪽 수학Ⅱ 형광펜 태그 탭 -> 수학Ⅱ가 활성 형광펜으로 선택됨
    await tester.tap(find.byKey(Key('planner_subject_tag_$mathId')));
    await tester.pumpAndSettle();

    // 오른쪽 10분 타임테이블: 06:30(row 0, col 3) -> 07:20(row 1, col 2) 선형 드래그 (6칸=1시간)
    final gridFinder = find.byKey(const Key('daily_timetable_grid_surface'));
    await tester.ensureVisible(gridFinder);
    await tester.pumpAndSettle();

    final scrollableBefore = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.byType(Scrollable),
      ).first,
    );
    final scrollOffsetBefore = scrollableBefore.position.pixels;

    final gridTopLeft = tester.getTopLeft(gridFinder);
    final gridSize = tester.getSize(gridFinder);
    final colWidth = (gridSize.width - 22.0) / 6.0;
    const rowHeight = 28.0;
    Offset slotCenter(int row, int col) =>
        gridTopLeft + Offset(22.0 + (col + 0.5) * colWidth, (row + 0.5) * rowHeight);

    final drag = await tester.startGesture(slotCenter(0, 3));
    await tester.pump();
    await drag.moveTo(slotCenter(1, 2));
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();

    // 칠하기 모드에서 아래로 드래그해도 세로 스크롤이 잠겨 화면이 밀리지 않음
    expect(scrollableBefore.position.pixels, scrollOffsetBefore);
    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '01시간 00분',
    );
    // 방금 칠한 구간 정보 배지 표시 확인 ('06:30~07:30 · 수학Ⅱ (1시간)')
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_slot_info_text'))).data,
      '06:30~07:30 · 수학Ⅱ (1시간)',
    );

    // 이미 칠해진 칸을 탭하면 구간 정보 배지 표시
    await tester.tapAt(slotCenter(0, 4));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_slot_info_text'))).data,
      '06:30~07:30 · 수학Ⅱ (1시간)',
    );

    // 수학Ⅱ 형광펜 색상을 3번(라벤더 #C4B5FD)으로 변경 시 타임테이블의 기존 칸 색상이 즉시 연동 변경
    await tester.tap(find.byKey(Key('planner_edit_subject_$mathId')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('subject_color_3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('subject_color_3')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    final painterAfterRecolor = tester
        .widget<CustomPaint>(find.byKey(const Key('daily_timetable_custom_paint')))
        .painter! as TenMinuteTimetablePainter;
    expect(painterAfterRecolor.colorForSlot(3), const Color(0xFFC4B5FD));
    expect(painterAfterRecolor.colorForSlot(8), const Color(0xFFC4B5FD));

    // 지우개 모드로 07:10~07:20(row 1, col 1~2) 2칸 드래그 삭제 -> 00시간 40분
    await tester.ensureVisible(find.byKey(const Key('tt_tool_eraser')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_tool_eraser')));
    await tester.pumpAndSettle();
    final eraseGridTopLeft = tester.getTopLeft(gridFinder);
    final eraseGridSize = tester.getSize(gridFinder);
    final eraseColWidth = (eraseGridSize.width - 22.0) / 6.0;
    Offset eraseSlotCenter(int row, int col) =>
        eraseGridTopLeft +
        Offset(22.0 + (col + 0.5) * eraseColWidth, (row + 0.5) * rowHeight);
    final eraseDrag = await tester.startGesture(eraseSlotCenter(1, 1));
    await tester.pump();
    await eraseDrag.moveTo(eraseSlotCenter(1, 2));
    await tester.pump();
    await eraseDrag.up();
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '00시간 40분',
    );

    // 칠하기 잠금 해제(스크롤 모드) 전환 확인
    await tester.ensureVisible(find.byKey(const Key('tt_tool_scroll_lock')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_tool_scroll_lock')));
    await tester.pumpAndSettle();
    expect(find.text('스크롤 중'), findsOneWidget);

    // 영어 과목에 할 일 추가 -> 체크 -> 수정 -> persistence 확인
    await tester.ensureVisible(find.byKey(Key('planner_add_task_for_$engId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('planner_add_task_for_$engId')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('daily_task_title_field')),
      '영단어 Day 3 암기',
    );
    await tester.ensureVisible(find.byKey(const Key('save_daily_task_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_daily_task_button')));
    await tester.pumpAndSettle();
    expect(find.text('영단어 Day 3 암기'), findsOneWidget);

    final savedPages =
        await PlannerStorage(preferences: prefs).loadDailyPlannerPages();
    final createdTaskId = savedPages['2026-09-09']!.tasks.first.id;
    await tester.ensureVisible(find.byKey(Key('toggle_daily_task_$createdTaskId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('toggle_daily_task_$createdTaskId')));
    await tester.pumpAndSettle();

    // 할 일 수정
    await tester.tap(find.byKey(Key('daily_task_menu_$createdTaskId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('edit_daily_task_$createdTaskId')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('daily_task_title_field')),
      '영단어 Day 3~4 암기',
    );
    await tester.ensureVisible(find.byKey(const Key('save_daily_task_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_daily_task_button')));
    await tester.pumpAndSettle();
    expect(find.text('영단어 Day 3~4 암기'), findsOneWidget);

    // 이전 날짜('<') 이동 후 독립 데이터 및 '오늘' 복귀 확인
    await tester.ensureVisible(find.byKey(const Key('prev_day_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('prev_day_button')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('planner_full_date_text'))).data,
      '2026년 09월 08일 (화)',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '00시간 00분',
    );
    expect(find.byKey(const Key('today_jump_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('today_jump_button')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '00시간 40분',
    );

    // 앱 재시작 후 영속성 확인
    await tester.pumpWidget(
      Grade5PlannerApp(
        key: UniqueKey(),
        enableMobileAds: false,
        clock: fixedClock,
      ),
    );
    await tester.pumpAndSettle();
    await _goBottomTab(tester, '플래너');

    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '00시간 40분',
    );
    expect(find.text('영단어 Day 3~4 암기'), findsOneWidget);
  });

  testWidgets('폭 360px 작은 화면에서 새벽 시간 펼치기·한눈에 보기(압축 뷰)가 다크·라이트 모드 모두 오버플로우 없이 렌더링된다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    DateTime fixedClock() => DateTime(2026, 9, 9, 10, 0, 0);
    final seedPage = DailyPlannerPage(
      dateKey: '2026-09-09',
      quote: '오늘의 분량은 오늘 끝내기',
      tasks: const <DailyTaskItem>[
        DailyTaskItem(
          id: 'p1',
          subjectId: 's_kor',
          subjectTag: '국어',
          title: '매삼비 17일차 지문 분석 및 채점 후 오답 정리',
          isDone: true,
        ),
        DailyTaskItem(
          id: 'p2',
          subjectId: 's_math',
          subjectTag: '수학Ⅱ',
          title: 'RPM 13-04까지 풀기',
          isDone: false,
        ),
      ],
      slotSubjects: const <int, String>{
        0: 's_kor',
        1: 's_kor',
        2: 's_kor',
        18: 's_math',
        19: 's_math',
        120: 's_math',
      },
    );

    SharedPreferences.setMockInitialValues(<String, Object>{
      PlannerStorage.sessionsKey: jsonEncode(<Map<String, dynamic>>[
        ExamSession(
          id: PlannerStorage.defaultSessionId,
          examInfo: ExamInfo(title: '2학기 중간고사'),
          subjects: const <StudySubject>[
            StudySubject(
              id: 's_kor',
              name: '국어',
              credits: 4,
              targetGrade: 1,
              colorIndex: 0,
            ),
            StudySubject(
              id: 's_math',
              name: '수학Ⅱ',
              credits: 4,
              targetGrade: 1,
              colorIndex: 1,
            ),
          ],
        ).toJson(),
      ]),
      PlannerStorage.dailyPlannerPagesKey: jsonEncode(<String, dynamic>{
        '2026-09-09': seedPage.toJson(),
      }),
    });

    await tester.pumpWidget(
      Grade5PlannerApp(enableMobileAds: false, clock: fixedClock),
    );
    await tester.pumpAndSettle();
    await _goBottomTab(tester, '플래너');
    expect(tester.takeException(), isNull);
    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '01시간 00분',
    );

    // 새벽 01~05시 펼치기
    await tester.ensureVisible(find.byKey(const Key('tt_toggle_dawn_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_toggle_dawn_button')));
    await tester.pumpAndSettle();
    expect(find.text('새벽 접기'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 한눈에 보기(압축 뷰) 토글
    await tester.ensureVisible(
      find.byKey(const Key('planner_compact_view_toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('planner_compact_view_toggle')));
    await tester.pumpAndSettle();
    expect(find.text('일반 뷰'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 라이트 모드(#F4F6F9 / #FFFFFF / #E5E8EB) 전환 후 무오버플로우 확인
    await tester.tap(find.byKey(const Key('planner_toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('수능 공식 시간표, 11월 셋째 주 목요일 계산, 고사실 가상 시계 및 CsatSettings 직렬화를 검증한다', () {
    expect(officialCsatPeriods.length, 7);
    expect(
      officialCsatPeriods.map((p) => p.durationMinutes).toList(),
      <int>[80, 100, 70, 30, 30, 30, 40],
    );

    final korean = officialCsatPeriods.first;
    expect(korean.timeRangeLabel, '08:40 ~ 10:00');
    expect(korean.virtualClockLabel(Duration.zero), '08:40:00');
    expect(
      korean.virtualClockLabel(const Duration(minutes: 25, seconds: 5)),
      '09:05:05',
    );
    expect(
      korean.virtualClockLabel(const Duration(minutes: 95)),
      '10:00:00',
    );

    // 2026-10-01 기준 -> 2026년 11월 셋째 주 목요일(2026-11-19)
    expect(
      nextCsatExamDate(DateTime(2026, 10, 1)),
      DateTime(2026, 11, 19),
    );
    // 2026-11-24 기준 -> 다음 해 11월 셋째 주 목요일(2027-11-18)
    expect(
      nextCsatExamDate(DateTime(2026, 11, 24)),
      DateTime(2027, 11, 18),
    );
    expect(
      formatCsatDDay(DateTime(2026, 11, 18), DateTime(2026, 11, 19)),
      'D-1',
    );
    expect(
      formatCsatDateWithWeekday(DateTime(2027, 11, 18)),
      '2027.11.18 (목)',
    );

    var settings = const CsatSettings();
    expect(settings.durationMinutesFor(korean), 80);
    settings = settings.setCustomDuration(korean, 40);
    expect(settings.durationMinutesFor(korean), 40);
    settings = settings.setCustomDuration(korean, 80);
    expect(settings.customDurationsMinutes.containsKey(korean.id), isFalse);

    settings = settings
        .copyWith(customExamDate: DateTime(2026, 11, 19), autoDndEnabled: false)
        .setCustomDuration(korean, 45)
        .markCompleted('2026-10-01', 'korean')
        .markCompleted('2026-10-01', 'history');

    expect(settings.completedCountOn('2026-10-01'), 2);
    expect(settings.isCompletedOn('2026-10-01', 'korean'), isTrue);

    final restored = CsatSettings.fromJson(settings.toJson());
    expect(restored.customExamDate, DateTime(2026, 11, 19));
    expect(restored.autoDndEnabled, isFalse);
    expect(restored.durationMinutesFor(korean), 45);
    expect(restored.completedCountOn('2026-10-01'), 2);
  });

  testWidgets('수능 대비모드 시간표 타이머, 예비령, 방해금지 자동 전환/해제 및 1번 탭 누적 연동이 동작한다', (
    WidgetTester tester,
  ) async {
    var fakeNow = DateTime(2026, 10, 1, 9, 0, 0);
    DateTime clock() => fakeNow;
    final fakeDnd = _FakeDndService(DndAvailability.granted);

    await tester.pumpWidget(
      Grade5PlannerApp(
        enableMobileAds: false,
        clock: clock,
        dndService: fakeDnd,
      ),
    );
    await tester.pumpAndSettle();

    // '시험' 탭 진입
    await _goBottomTab(tester, '시험');

    expect(find.text('수능 대비모드'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('csat_d_day_text'))).data,
      'D-49',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('csat_exam_date_text'))).data,
      '2026.11.19 (목)',
    );

    // 2교시 수학 맞춤 시간 조정(60분) 확인
    await tester.ensureVisible(find.byKey(const Key('csat_edit_duration_math')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('csat_edit_duration_math')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('csat_duration_field')), '60');
    await tester.tap(find.byKey(const Key('csat_save_duration_button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('맞춤 60분'), findsOneWidget);

    // 4교시 한국사(30분) 시험 시작 -> 방해금지 자동 켜짐 & 카운트다운/가상시계 동작
    await tester.ensureVisible(find.byKey(const Key('csat_start_history')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('csat_start_history')));
    await tester.pumpAndSettle();

    expect(fakeDnd.isDndActive, isTrue);
    expect(fakeDnd.enableCalls, 1);
    expect(
      find.text('방해금지 모드 자동 작동 중 (일시정지·종료 시 자동 해제)'),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('csat_remaining_time'))).data,
      '00:30:00',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('csat_virtual_clock'))).data,
      '수능 시계 14:50:00',
    );

    // 26분 경과 -> 남은 시간 00:04:00, 예비령(종료 5분 전) 배너 표시
    fakeNow = fakeNow.add(const Duration(minutes: 26));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.widget<Text>(find.byKey(const Key('csat_remaining_time'))).data,
      '00:04:00',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('csat_virtual_clock'))).data,
      '수능 시계 15:16:00',
    );
    expect(find.byKey(const Key('csat_warning_banner')), findsOneWidget);

    // 수동 일시정지 -> DND 해제, 재개 -> DND 재활성화
    await tester.tap(find.byKey(const Key('csat_pause_resume_button')));
    await tester.pumpAndSettle();
    expect(fakeDnd.isDndActive, isFalse);

    await tester.tap(find.byKey(const Key('csat_pause_resume_button')));
    await tester.pumpAndSettle();
    expect(fakeDnd.isDndActive, isTrue);
    expect(fakeDnd.enableCalls, 2);

    // 백그라운드 이탈 시 자동 일시정지 + DND 자동 해제
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(fakeDnd.isDndActive, isFalse);

    fakeNow = fakeNow.add(const Duration(seconds: 90));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.byKey(const Key('csat_auto_paused_banner')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('csat_remaining_time'))).data,
      '00:04:00',
    );

    // 재개 후 10초 더 풀고 저장
    await tester.tap(find.byKey(const Key('csat_pause_resume_button')));
    await tester.pump();
    fakeNow = fakeNow.add(const Duration(seconds: 10));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const Key('csat_finish_save_button')));
    await tester.pumpAndSettle();
    expect(fakeDnd.isDndActive, isFalse);
    expect(find.text('4교시 한국사 26분 10초 응시 완료!'), findsOneWidget);

    await tester.tap(find.byKey(const Key('csat_complete_confirm_button')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<Text>(find.byKey(const Key('csat_today_progress_text')))
          .data,
      '1 / 7 영역',
    );
    expect(find.text('오늘 완료'), findsOneWidget);

    // 1번 탭('순공') 및 '플래너 > 통계' 복귀 후 누적 순공시간·공부 기록 연동 확인
    await _goBottomTab(tester, '순공');
    expect(find.text('00:26:10'), findsOneWidget);
    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));
    expect(find.text('4교시 한국사 · 수능 실전'), findsOneWidget);

    // 재시작 후에도 수능 설정 및 순공시간 유지 확인
    await tester.pumpWidget(
      Grade5PlannerApp(
        key: UniqueKey(),
        enableMobileAds: false,
        clock: clock,
        dndService: fakeDnd,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('00:26:10'), findsOneWidget);

    await _goBottomTab(tester, '시험');
    expect(
      tester
          .widget<Text>(find.byKey(const Key('csat_today_progress_text')))
          .data,
      '1 / 7 영역',
    );
  });

  testWidgets('폭 360px 화면에서 방해금지 권한 안내, 일반 순공 타이머 자동 DND 및 수능 화면 무오버플로우를 검증한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fakeDnd = _FakeDndService(DndAvailability.needsPermission);

    await tester.pumpWidget(
      Grade5PlannerApp(
        enableMobileAds: false,
        dndService: fakeDnd,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 시험 대비모드 진입 -> 방해금지 권한 요청 CTA 검증
    await _goBottomTab(tester, '시험');
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(
      find.byKey(const Key('csat_dnd_permission_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('csat_dnd_permission_button')));
    await tester.pumpAndSettle();
    expect(fakeDnd.openSettingsCalls, 1);

    // 설정에서 권한 허용 후 복귀 시 상태 자동 갱신 확인
    fakeDnd.availability = DndAvailability.granted;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('csat_dnd_permission_button')), findsNothing);
    expect(
      find.text('방해금지 권한 허용됨 · 타이머 시작 시 자동 켜짐, 일시정지·종료 시 자동 해제됩니다.'),
      findsOneWidget,
    );

    // 1교시 국어 타이머 360px 무오버플로우 검증
    await tester.ensureVisible(find.byKey(const Key('csat_start_korean')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('csat_start_korean')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(fakeDnd.isDndActive, isTrue);

    await tester.tap(find.byKey(const Key('csat_timer_close_button')));
    await tester.pumpAndSettle();
    expect(fakeDnd.isDndActive, isFalse);

    // 일반 과목 순공 타이머에서도 방해금지 자동 켜짐/해제 동작 확인
    await _goBottomTab(tester, '순공');

    await tester.ensureVisible(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('subject_name_field')), '국어');
    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final sessions = await PlannerStorage(preferences: prefs).loadSessions();
    final subId = sessions.first.subjects.first.id;

    await tester.ensureVisible(find.byKey(Key('start_focus_$subId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('start_focus_$subId')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(fakeDnd.isDndActive, isTrue);
    expect(
      find.text('방해금지 모드 자동 작동 중 (일시정지·종료 시 자동 해제)'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('focus_pause_resume_button')));
    await tester.pumpAndSettle();
    expect(fakeDnd.isDndActive, isFalse);

    await tester.tap(find.byKey(const Key('focus_close_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('기본 다크 모드, 라이트 모드 전환·저장, 과목 컬러 선택 및 360px 4개 서브탭 무오버플로우를 검증한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 기본값 내츄럴 모드 확인
    expect(
      AppPalette.of(tester.element(find.byKey(const Key('today_focus_time'))))
          .mode,
      AppThemeMode.natural,
    );
    expect(find.text('내츄럴'), findsOneWidget);

    // 1탭 -> 화이트 모드로 전환 및 앱 재시작 후 영속성 확인
    await tester.tap(find.byKey(const Key('toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(
      AppPalette.of(tester.element(find.byKey(const Key('today_focus_time'))))
          .mode,
      AppThemeMode.light,
    );

    await tester.pumpWidget(
      Grade5PlannerApp(key: UniqueKey(), enableMobileAds: false),
    );
    await tester.pumpAndSettle();
    expect(
      AppPalette.of(tester.element(find.byKey(const Key('today_focus_time'))))
          .mode,
      AppThemeMode.light,
    );

    // 1탭 -> 블랙 모드로 전환 후 과목 컬러 선택 및 추가
    await tester.tap(find.byKey(const Key('toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(
      AppPalette.of(tester.element(find.byKey(const Key('today_focus_time'))))
          .mode,
      AppThemeMode.dark,
    );
    expect(
      Theme.of(tester.element(find.byKey(const Key('today_focus_time'))))
          .brightness,
      Brightness.dark,
    );

    await tester.ensureVisible(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('subject_name_field')),
      '미적분',
    );
    await tester.tap(find.byKey(const Key('subject_color_2')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final sessions = await PlannerStorage(preferences: prefs).loadSessions();
    expect(sessions.first.subjects.first.colorIndex, 2);

    // 블랙 모드에서 4개 하단 탭 및 플래너 서브탭 모두 360px 무오버플로우 확인
    for (final label in const <String>['순공', '시험', '플래너', '시간표']) {
      await _goBottomTab(tester, label);
      expect(tester.takeException(), isNull);
    }

    expect(find.byKey(const Key('planner_tab_textbook')), findsNothing);
    await _goPlannerSubTab(tester, const Key('planner_tab_daily'));
    expect(tester.takeException(), isNull);
    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('study_stats_card')), findsOneWidget);
    expect(find.text('과목별 누적 순공 비율'), findsOneWidget);
    expect(find.text('최근 7일 순공 추이'), findsOneWidget);

    // 민트 모드(1탭: 블랙 -> 민트)에서도 4개 하단 탭 및 360px 무오버플로우 확인
    await _goBottomTab(tester, '순공');
    await tester.ensureVisible(find.byKey(const Key('toggle_theme_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(
      AppPalette.of(tester.element(find.byKey(const Key('today_focus_time'))))
          .mode,
      AppThemeMode.mint,
    );

    // 내츄럴 모드(1탭: 민트 -> 내츄럴)에서도 4개 하단 탭 및 플래너 서브탭 모두 360px 무오버플로우 확인
    await tester.tap(find.byKey(const Key('toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(
      AppPalette.of(tester.element(find.byKey(const Key('today_focus_time'))))
          .mode,
      AppThemeMode.natural,
    );

    for (final label in const <String>['순공', '시험', '플래너', '시간표']) {
      await _goBottomTab(tester, label);
      expect(tester.takeException(), isNull);
    }
    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));
    expect(tester.takeException(), isNull);

    // 화이트 모드(1탭)에서도 360px 무오버플로우 확인
    await tester.ensureVisible(find.byKey(const Key('planner_toggle_theme_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('planner_toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(
      AppPalette.of(tester.element(find.byKey(const Key('yearly_rgb_ring_card'))))
          .mode,
      AppThemeMode.light,
    );
    expect(tester.takeException(), isNull);
  });

  test('365일/366일 RGB 원형 차트는 모든 날짜에 절대 겹치지 않는 고유 색상을 배정하고 기록을 집계한다', () {
    expect(isLeapYear(2024), isTrue);
    expect(isLeapYear(2026), isFalse);
    expect(daysInYear(2024), 366);
    expect(daysInYear(2026), 365);

    expect(dayOfYear(DateTime(2026, 1, 1)), 1);
    expect(dayOfYear(DateTime(2026, 12, 31)), 365);
    expect(dayOfYear(DateTime(2024, 2, 29)), 60);
    expect(dayOfYear(DateTime(2024, 12, 31)), 366);
    expect(dateFromDayOfYear(2024, 60), DateTime(2024, 2, 29));

    // 2026년 365일 전체 색상 무중복 검증
    final hexSet2026 = <String>{};
    for (var day = 1; day <= 365; day++) {
      final color = uniqueRgbColorForDayOfYear(day, totalDays: 365);
      hexSet2026.add(formatHexRgb(color));
    }
    expect(hexSet2026.length, 365);

    // 2024년 윤년 366일 전체 색상 무중복 검증
    final hexSet2024 = <String>{};
    for (var day = 1; day <= 366; day++) {
      final color = uniqueRgbColorForDayOfYear(day, totalDays: 366);
      hexSet2024.add(formatHexRgb(color));
    }
    expect(hexSet2024.length, 366);

    final sampleColor = uniqueRgbColorForDayOfYear(1, totalDays: 365);
    expect(formatHexRgb(sampleColor), '#F82C2C');
    expect(formatRgbChannels(sampleColor), 'RGB(248, 44, 44)');

    // 플래너 · 순공 타이머 · 공부 로그 합산 집계 (중복 날짜는 1회로 집계, 다른 연도 분리)
    final recorded2026 = collectRecordedDaysForYear(
      year: 2026,
      dailyPages: <String, DailyPlannerPage>{
        '2026-01-01': const DailyPlannerPage(
          dateKey: '2026-01-01',
          slotSubjects: <int, String>{0: DailyPlannerPage.defaultSubjectId},
        ),
        '2026-01-02': const DailyPlannerPage(dateKey: '2026-01-02'), // 빈 페이지 제외
        '2025-12-31': const DailyPlannerPage(
          dateKey: '2025-12-31',
          quote: '작년 기록',
        ),
      },
      dailyFocusSeconds: <String, int>{
        '2026-01-01': 120, // 1월 1일 중복
        '2026-03-01': 600,
      },
      studyLogs: <StudyLogEntry>[
        StudyLogEntry(
          id: 'l1',
          sessionId: 's1',
          sessionTitle: '1학기',
          subjectName: '수학',
          actionLabel: '1회독',
          recordedAt: DateTime(2026, 12, 9, 20, 0),
        ),
      ],
    );
    expect(
      recorded2026,
      <int>{1, dayOfYear(DateTime(2026, 3, 1)), dayOfYear(DateTime(2026, 12, 9))},
    );
  });

  testWidgets('매일 플래너 기록 시 365일 RGB 원형이 1칸씩 채워지고 365일 완성 및 360px 무오버플로우가 동작한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    DateTime fixedClock() => DateTime(2026, 12, 9, 10, 0, 0);

    await tester.pumpWidget(
      Grade5PlannerApp(enableMobileAds: false, clock: fixedClock),
    );
    await tester.pumpAndSettle();

    // 통계 탭 진입 -> 365일 공부 컬러 여정, 365일 중 0일 기록, '오늘의 색' 배지(HEX 코드 미표시) 확인
    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));
    expect(find.byKey(const Key('yearly_rgb_ring_card')), findsOneWidget);
    expect(find.byKey(const Key('yearly_monthly_bar_card')), findsOneWidget);
    expect(find.text('365일 공부 컬러 여정'), findsOneWidget);
    expect(find.text('YEAR RECAP'), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_journey_year_title'))).data,
      '2026 / 2027',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_ring_big_count'))).data,
      '0',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_ring_count_text'))).data,
      '365일 중 0일 기록',
    );
    expect(find.byKey(const Key('rgb_today_color_pill')), findsOneWidget);
    expect(find.text('오늘의 색'), findsOneWidget);
    expect(find.byKey(const Key('rgb_selected_day_color_code')), findsNothing);
    expect(find.textContaining('#'), findsNothing);

    // '오늘 플래너 기록하고 색 채우기' CTA -> 일간 탭 이동 (중복 미니 배지 미표시 확인)
    await tester.ensureVisible(find.byKey(const Key('rgb_go_to_planner_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rgb_go_to_planner_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('planner_rgb_mini_badge')), findsNothing);

    // 타임테이블 10분 칸 1개 클릭 후 통계 탭 복귀 -> 365일 중 1일 기록 및 오늘의 색 확인
    final gridFinder = find.byKey(const Key('daily_timetable_grid_surface'));
    await tester.ensureVisible(gridFinder);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(gridFinder) + const Offset(28, 12));
    await tester.pumpAndSettle();

    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_ring_big_count'))).data,
      '1',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_ring_count_text'))).data,
      '365일 중 1일 기록',
    );
    expect(find.text('오늘의 색'), findsOneWidget);

    // 휠 탭 인터랙션으로 다른 날짜 색상 검사 및 여정 회차 전환
    final wheelArea = find.byKey(const Key('rgb_wheel_gesture_area'));
    await tester.ensureVisible(wheelArea);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(wheelArea) + const Offset(75, 0));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_today_color_label'))).data,
      isNot('오늘의 색'),
    );
    expect(find.textContaining('#'), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('rgb_ring_prev_year')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rgb_ring_prev_year')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_journey_year_title'))).data,
      '2025 / 2026',
    );

    await tester.tap(find.byKey(const Key('rgb_ring_next_year')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_journey_year_title'))).data,
      '2026 / 2027',
    );
    expect(tester.takeException(), isNull);

    // 2026년 1월 1일~12월 31일 365일 전체 기록 시 '2026', 365일 중 365일 기록, 100%, '365일 RGB 완성!' 및 360px 3종 테마 무오버플로우 확인
    final allDays2026 = <String, int>{};
    for (var day = 1; day <= 365; day++) {
      final date = dateFromDayOfYear(2026, day);
      allDays2026[focusDateKey(date)] = 600;
    }
    SharedPreferences.setMockInitialValues(<String, Object>{
      PlannerStorage.dailyFocusSecondsKey: jsonEncode(allDays2026),
    });

    await tester.pumpWidget(
      Grade5PlannerApp(
        key: UniqueKey(),
        enableMobileAds: false,
        clock: fixedClock,
      ),
    );
    await tester.pumpAndSettle();
    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));

    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_journey_year_title'))).data,
      '2026',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_ring_big_count'))).data,
      '365',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_ring_count_text'))).data,
      '365일 중 365일 기록',
    );
    expect(find.text('100%'), findsOneWidget);
    expect(find.byKey(const Key('rgb_ring_completed_badge')), findsOneWidget);
    expect(find.text('365일 RGB 완성!'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 화이트 · 블랙 모드 전환 후에도 365일 RGB 차트 무오버플로우 확인
    await tester.ensureVisible(find.byKey(const Key('planner_toggle_theme_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('planner_toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('planner_toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('26종 시험 카탈로그(수능~자격증) 자동 시간표 및 CsatSettings 직접 추가 과목 직렬화를 검증한다', () {
    const expectedNames = <String>[
      '수능',
      '간호',
      '로스쿨',
      'LEET',
      '편입',
      '경찰',
      '소방',
      '공무원',
      '임용 유아',
      '임용 초등',
      '임용 중등',
      '임용 특수',
      '군무원',
      '회계사',
      '공인중개사',
      '세무사',
      '관세사',
      '법무사',
      '노무사',
      '감정평가사',
      '변리사',
      '행정사',
      '보험계리사',
      '고시',
      '어학',
      '자격증',
    ];

    expect(allExamPresets.length, 26);
    expect(allExamPresets.map((p) => p.id).toSet().length, 26);
    expect(
      allExamPresets.map((p) => p.name).toSet(),
      containsAll(expectedNames),
    );

    for (final preset in allExamPresets) {
      expect(preset.periods, isNotEmpty, reason: '${preset.name} 시간표 존재');
      for (final period in preset.periods) {
        expect(period.durationMinutes, inInclusiveRange(1, 300));
      }
    }

    var settings = const CsatSettings().copyWith(selectedPresetId: 'realtor');
    expect(settings.activePreset.name, '공인중개사');

    const customPeriod = CsatPeriod(
      id: 'custom_1',
      periodLabel: '직접 추가',
      subjectName: '민법 하프',
      startHour: 9,
      startMinute: 0,
      endHour: 9,
      endMinute: 45,
      durationMinutes: 45,
      warningBeforeMinutes: 5,
      detailNote: '직접 추가 · 종료 5분 전 예비령',
      isCustom: true,
    );
    settings = settings.addCustomPeriod('realtor', customPeriod);
    expect(settings.periodsForPreset(settings.activePreset).length, 4);

    final restored = CsatSettings.fromJson(settings.toJson());
    expect(restored.selectedPresetId, 'realtor');
    expect(restored.periodsForPreset(restored.activePreset).last.subjectName,
        '민법 하프');
    expect(restored.periodsForPreset(restored.activePreset).last.isCustom,
        isTrue);

    final afterDelete = restored.deleteCustomPeriod('realtor', 'custom_1');
    expect(afterDelete.periodsForPreset(afterDelete.activePreset).length, 3);
  });

  testWidgets('26종 시험 선택 시 자동 시간표가 설정되고 수동 과목·시간 추가, 360px 양 테마 무오버플로우가 동작한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    await _goBottomTab(tester, '시험');
    expect(find.text('수능 대비모드'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 26종 시험 선택 시트에서 '공인중개사' 검색 및 선택
    await tester.tap(find.byKey(const Key('open_exam_preset_picker_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('exam_preset_search_field')),
      '공인중개사',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('exam_preset_chip_realtor')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('exam_preset_chip_realtor')));
    await tester.pumpAndSettle();

    expect(find.text('공인중개사 대비모드'), findsOneWidget);
    expect(find.text('부동산학개론 · 민법'), findsOneWidget);
    expect(find.textContaining('100분'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);

    // 수동 과목 + 시간(45분) 추가
    await tester.ensureVisible(
      find.byKey(const Key('csat_add_custom_period_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('csat_add_custom_period_button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('custom_period_name_field')),
      '민법 하프',
    );
    await tester.enterText(
      find.byKey(const Key('custom_period_minutes_field')),
      '45',
    );
    await tester.ensureVisible(
      find.byKey(const Key('save_custom_period_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_custom_period_button')));
    await tester.pumpAndSettle();

    expect(find.text('민법 하프'), findsOneWidget);
    expect(find.textContaining('45분'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final loadedSettings =
        await PlannerStorage(preferences: prefs).loadCsatSettings();
    final customPeriod = loadedSettings.customPeriodsByPreset['realtor']!.first;

    // 추가한 과목 타이머 시작 -> 00:45:00 카운트다운 확인 후 닫기
    await tester.ensureVisible(find.byKey(Key('csat_start_${customPeriod.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('csat_start_${customPeriod.id}')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('csat_remaining_time'))).data,
      '00:45:00',
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('csat_timer_close_button')));
    await tester.pumpAndSettle();

    // 수동 추가 과목 삭제 확인
    await tester.ensureVisible(
      find.byKey(Key('csat_delete_custom_${customPeriod.id}')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('csat_delete_custom_${customPeriod.id}')));
    await tester.pumpAndSettle();
    expect(find.text('민법 하프'), findsNothing);

    // 양 테마 무오버플로우 및 재시작 후 선택한 시험('공인중개사') 유지 확인
    await tester.tap(find.byKey(const Key('exam_tab_toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      Grade5PlannerApp(key: UniqueKey(), enableMobileAds: false),
    );
    await tester.pumpAndSettle();
    await _goBottomTab(tester, '시험');
    expect(find.text('공인중개사 대비모드'), findsOneWidget);
  });

  test('월별 공부 일수 집계, 최다 학습월(동률 시 비율 우선), 최장 연속, 연간 순공시간 계산을 검증한다', () {
    expect(daysInMonth(2026, 2), 28);
    expect(daysInMonth(2024, 2), 29);
    expect(daysInMonth(2026, 4), 30);
    expect(daysInMonth(2026, 12), 31);

    final emptyCounts = computeMonthlyStudyCounts(
      year: 2026,
      recordedDays: const <int>{},
    );
    expect(emptyCounts.length, 12);
    expect(findMostDiligentMonth(emptyCounts), isNull);

    // 1월 10일(10/31) vs 2월 10일(10/28) -> 동률일 때 달성 비율이 더 높은 2월 우선
    final tieDays = <int>{
      for (var d = 1; d <= 10; d++) dayOfYear(DateTime(2026, 1, d)),
      for (var d = 1; d <= 10; d++) dayOfYear(DateTime(2026, 2, d)),
    };
    final tieCounts = computeMonthlyStudyCounts(
      year: 2026,
      recordedDays: tieDays,
    );
    final tieBest = findMostDiligentMonth(tieCounts);
    expect(tieBest, isNotNull);
    expect(tieBest!.month, 2);
    expect(tieBest.recordedDays, 10);
    expect(tieBest.totalDays, 28);

    // 연속 일수 & 연간 순공 합계(타 연도 제외)
    final streakDays = <int>{
      dayOfYear(DateTime(2026, 3, 1)),
      dayOfYear(DateTime(2026, 3, 2)),
      dayOfYear(DateTime(2026, 3, 3)),
      dayOfYear(DateTime(2026, 3, 5)),
      dayOfYear(DateTime(2026, 3, 6)),
    };
    expect(computeLongestStreakForYear(streakDays, totalDays: 365), 3);

    final totalSeconds = computeYearlyFocusSeconds(
      year: 2026,
      dailyFocusSeconds: const <String, int>{
        '2026-04-01': 3600,
        '2026-04-02': 1800,
        '2025-12-31': 9999,
      },
    );
    expect(totalSeconds, 5400);
  });

  testWidgets('모두의 시험 앱명, 2열 미니 캡슐 진행 바 월별 학습 일수 차트, 360px 4테마 무오버플로우를 검증한다',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final multiMonthFocus = <String, int>{};
    // 2월 5일, 3월 12일, 4월 20일 기록
    for (var d = 1; d <= 5; d++) {
      multiMonthFocus[focusDateKey(DateTime(2026, 2, d))] = 1800;
    }
    for (var d = 1; d <= 12; d++) {
      multiMonthFocus[focusDateKey(DateTime(2026, 3, d))] = 3600;
    }
    for (var d = 1; d <= 20; d++) {
      multiMonthFocus[focusDateKey(DateTime(2026, 4, d))] = 5400;
    }

    SharedPreferences.setMockInitialValues(<String, Object>{
      PlannerStorage.dailyFocusSecondsKey: jsonEncode(multiMonthFocus),
    });

    DateTime fixedClock() => DateTime(2026, 12, 14, 10, 0, 0);

    await tester.pumpWidget(
      Grade5PlannerApp(
        key: UniqueKey(),
        enableMobileAds: false,
        clock: fixedClock,
      ),
    );
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.title, '모두의 시험');

    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));

    expect(find.byKey(const Key('yearly_monthly_bar_chart')), findsOneWidget);
    expect(find.text('가장 열심히 한 달 · 4월 (20/30일)'), findsOneWidget);

    for (var month = 1; month <= 12; month++) {
      final monthCard = find.byKey(Key('monthly_bar_$month'));
      expect(monthCard, findsOneWidget);
      expect(
        find.descendant(of: monthCard, matching: find.text('$month월')),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(
        of: find.byKey(const Key('monthly_bar_4')),
        matching: find.text('최다'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('monthly_bar_4')),
        matching: find.text('20/30일 67%'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('monthly_bar_1')),
        matching: find.text('0/31일'),
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byKey(const Key('monthly_bar_3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('monthly_bar_3')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('monthly_selected_detail')),
        matching: find.text('3월 · 12 / 31일 공부 (39%)'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    for (var i = 0; i < 4; i++) {
      await tester.ensureVisible(
        find.byKey(const Key('planner_toggle_theme_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('planner_toggle_theme_button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  test('ExamSession.schoolYear 및 대학 1~4학년·전체 학점(4.5/4.3, 전공, P/NP, F) 집계를 검증한다', () {
    // 1) ExamSession.schoolYear 직렬화 및 하위 호환 기본값(1학년)
    final legacySession = ExamSession.fromJson(<String, dynamic>{
      'id': 's_legacy',
      'examInfo': <String, dynamic>{'title': '1학년 중간'},
    });
    expect(legacySession.schoolYear, 1);

    final y3Session = ExamSession(
      id: 's_y3',
      examInfo: ExamInfo(title: '3학년 기말'),
      schoolYear: 3,
    );
    expect(ExamSession.fromJson(y3Session.toJson()).schoolYear, 3);

    // 2) 대학 학점: 전공 A+(3학점) + 교양 B+(3학점) + 교양 P(2학점) + 전공 F(1학점) + 교양 NP(1학점)
    final courses = <UniversityCourse>[
      UniversityCourse(
        id: 'c1',
        name: '자료구조',
        year: 1,
        semester: 1,
        credits: 3,
        grade: 'A+',
        isMajor: true,
      ),
      UniversityCourse(
        id: 'c2',
        name: '글쓰기',
        year: 2,
        semester: 1,
        credits: 3,
        grade: 'B+',
        isMajor: false,
      ),
      UniversityCourse(
        id: 'c3',
        name: '채플',
        year: 2,
        semester: 2,
        credits: 2,
        grade: 'P',
        isMajor: false,
      ),
      UniversityCourse(
        id: 'c4',
        name: '미적분학',
        year: 3,
        semester: 1,
        credits: 1,
        grade: 'F',
        isMajor: true,
      ),
      UniversityCourse(
        id: 'c5',
        name: '봉사활동',
        year: 4,
        semester: 1,
        credits: 1,
        grade: 'NP',
        isMajor: false,
      ),
    ];

    final gpaData45 = UniversityGpaData(
      scale: GpaScale.scale45,
      targetGraduationCredits: 130,
      courses: courses,
    );
    final summary45 = gpaData45.overallSummary;
    // 평점 분모: 3(A+ 4.5) + 3(B+ 3.5) + 1(F 0.0) = 7학점 -> (13.5 + 10.5 + 0) / 7 = 24 / 7 = 3.42857...
    expect(summary45.gradedCredits, 7);
    expect(summary45.overallGpa!, closeTo(24.0 / 7.0, 0.0001));
    // 전공 평점 분모: 3(A+ 4.5) + 1(F 0.0) = 4학점 -> 13.5 / 4 = 3.375
    expect(summary45.majorGpa!, closeTo(3.375, 0.0001));
    // 취득 학점: F, NP 제외하고 P 포함 -> 3 + 3 + 2 = 8학점
    expect(summary45.earnedCredits, 8);
    expect(gpaData45.summaryForYear(1).overallGpa!, closeTo(4.5, 0.0001));
    expect(gpaData45.summaryForYear(2).overallGpa!, closeTo(3.5, 0.0001));
    expect(gpaData45.summaryForYear(2).earnedCredits, 5);

    // 4.3 만점 스케일: (4.3*3 + 3.3*3 + 0) / 7 = 22.8 / 7 = 3.2571...
    final gpaData43 = gpaData45.copyWith(scale: GpaScale.scale43);
    expect(gpaData43.overallSummary.overallGpa!, closeTo(22.8 / 7.0, 0.0001));

    // JSON 왕복 직렬화 검증
    final decoded = UniversityGpaData.fromJson(gpaData43.toJson());
    expect(decoded.scale, GpaScale.scale43);
    expect(decoded.targetGraduationCredits, 130);
    expect(decoded.courses.length, 5);
    expect(decoded.courses[2].grade, 'P');
  });

  testWidgets('2번 탭 고등 1~3학년별 내신 계산기 및 대학 1~4학년·총 학점 계산기(4.5/4.3)를 360px 양 테마에서 검증한다',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    // '시간표' 탭 -> '내신 계산기' 카드에서 진입 (기본: 고등 내신 전체)
    await _openCalculatorFromTimetable(tester, hsMode: true);
    expect(find.byKey(const Key('hs_year_breakdown_card')), findsOneWidget);

    // 2학년 탭 -> 빈 상태 -> '+ 2학년 시험 추가하기'로 '2학년 1학기 중간' 생성
    await tester.tap(find.byKey(const Key('hs_year_tab_2')));
    await tester.pumpAndSettle();
    expect(find.text('2학년 시험이 아직 없어요'), findsOneWidget);

    await tester.tap(find.byKey(const Key('hs_create_year_session_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('new_session_title_field')),
      '2학년 1학기 중간',
    );
    await tester.ensureVisible(find.byKey(const Key('create_session_submit_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create_session_submit_button')));
    await tester.pumpAndSettle();

    // 첫 과목 추가 -> 석차 입력 -> 2학년 내신 및 1~3 전체 반영 확인
    await tester.ensureVisible(find.byKey(const Key('calculator_empty_add_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('calculator_empty_add_subject_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('subject_name_field')), '문학');
    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final sessions = await PlannerStorage(preferences: prefs).loadSessions();
    final litSubjectId = sessions.last.subjects.first.id;
    await tester.ensureVisible(find.byKey(Key('my_rank_$litSubjectId')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(Key('total_students_$litSubjectId')), '200');
    await tester.enterText(find.byKey(Key('my_rank_$litSubjectId')), '10');
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('hs_year_avg_2'))).data,
      '1.00등급',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('hs_year_avg_all'))).data,
      '1.00등급',
    );

    // 대학 학점 모드 전환
    await tester.ensureVisible(find.byKey(const Key('calc_mode_university')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('calc_mode_university')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('uni_total_summary_card')), findsOneWidget);

    // 1) 1학년 1학기 전공 3학점 A+
    await tester.ensureVisible(find.byKey(const Key('uni_add_course_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('uni_add_course_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('uni_course_name_field')), '자료구조');
    await tester.ensureVisible(find.byKey(const Key('uni_course_save_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('uni_course_save_button')));
    await tester.pumpAndSettle();

    // 2) 2학년 1학기 교양 3학점 B+
    await tester.ensureVisible(find.byKey(const Key('uni_add_course_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('uni_add_course_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('uni_course_name_field')), '글쓰기');
    await tester.ensureVisible(find.byKey(const Key('uni_form_year_2')));
    await tester.tap(find.byKey(const Key('uni_form_year_2')));
    await tester.ensureVisible(find.byKey(const Key('uni_form_grade_B+')));
    await tester.tap(find.byKey(const Key('uni_form_grade_B+')));
    await tester.ensureVisible(find.byKey(const Key('uni_form_major_toggle')));
    await tester.tap(find.byKey(const Key('uni_form_major_toggle')));
    await tester.ensureVisible(find.byKey(const Key('uni_course_save_button')));
    await tester.tap(find.byKey(const Key('uni_course_save_button')));
    await tester.pumpAndSettle();

    // 3) 2학년 2학기 교양 2학점 P
    await tester.ensureVisible(find.byKey(const Key('uni_add_course_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('uni_add_course_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('uni_course_name_field')), '사회봉사');
    await tester.ensureVisible(find.byKey(const Key('uni_form_year_2')));
    await tester.tap(find.byKey(const Key('uni_form_year_2')));
    await tester.ensureVisible(find.byKey(const Key('uni_form_sem_2')));
    await tester.tap(find.byKey(const Key('uni_form_sem_2')));
    await tester.ensureVisible(find.byKey(const Key('uni_form_credit_2')));
    await tester.tap(find.byKey(const Key('uni_form_credit_2')));
    await tester.ensureVisible(find.byKey(const Key('uni_form_grade_P')));
    await tester.tap(find.byKey(const Key('uni_form_grade_P')));
    await tester.ensureVisible(find.byKey(const Key('uni_form_major_toggle')));
    await tester.tap(find.byKey(const Key('uni_form_major_toggle')));
    await tester.ensureVisible(find.byKey(const Key('uni_course_save_button')));
    await tester.tap(find.byKey(const Key('uni_course_save_button')));
    await tester.pumpAndSettle();

    // 총 평점 (4.5 + 3.5) / 2 = 4.00, 전공 평점 = 4.50, 취득 학점 = 8 / 130학점
    await tester.ensureVisible(find.byKey(const Key('uni_total_gpa')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('uni_total_gpa'))).data, '4.00');
    expect(tester.widget<Text>(find.byKey(const Key('uni_major_gpa'))).data, '4.50');
    expect(
      tester.widget<Text>(find.byKey(const Key('uni_total_credits'))).data,
      contains('8 / 130'),
    );

    // 4.3 만점 전환 -> (4.3 + 3.3) / 2 = 3.80
    await tester.ensureVisible(find.byKey(const Key('uni_scale_43')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('uni_scale_43')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('uni_total_gpa'))).data, '3.80');
    expect(tester.widget<Text>(find.byKey(const Key('uni_major_gpa'))).data, '4.30');

    // 학년별 탭 전환 확인
    await tester.ensureVisible(find.byKey(const Key('uni_year_tab_2')));
    await tester.tap(find.byKey(const Key('uni_year_tab_2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('uni_selected_year_gpa')), findsOneWidget);
    expect(find.text('자료구조'), findsNothing);
    expect(find.text('글쓰기'), findsOneWidget);

    await tester.tap(find.byKey(const Key('uni_year_tab_all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('uni_all_years_breakdown_card')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 화이트 · 블랙 모드 전환 무오버플로우 확인
    await tester.tap(find.byKey(const Key('calc_toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('calc_toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 재시작 후 대학 학점 로컬 저장 및 시간표 하단 학점계산기 요약 카드 실시간 연동 확인
    await tester.pumpWidget(
      Grade5PlannerApp(key: UniqueKey(), enableMobileAds: false),
    );
    await tester.pumpAndSettle();
    await _goBottomTab(tester, '시간표');
    await tester.ensureVisible(find.byKey(const Key('tt_gpa_mode_univ')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_gpa_mode_univ')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_gpa_avg_value'))).data,
      '3.80',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_gpa_credits_value'))).data,
      '8',
    );
    await tester.ensureVisible(
      find.byKey(const Key('tt_open_calculator_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_open_calculator_button')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('uni_total_gpa'))).data, '3.80');
    expect(tester.takeException(), isNull);
  });

  test('TimetableBellSettings 교시·점심 생성 및 과목 공통 이미지 + 개별 교시 오버라이드, 직렬화를 검증한다', () {
    // 1) 기본 설정: 09:00 1교시, 50분 수업, 10분 쉬는시간, 4교시 후 60분 점심
    final defaultSettings = TimetableBellSettings();
    final periods = defaultSettings.generatePeriods(maxPeriods: 6);
    expect(periods[0].startMinute, 540);
    expect(periods[0].endMinute, 590); // 09:00~09:50
    expect(periods[1].startMinute, 600); // 10:00
    expect(periods[3].startMinute, 720);
    expect(periods[3].endMinute, 770); // 4교시 12:00~12:50
    expect(defaultSettings.lunchRange, (startMinute: 770, endMinute: 830)); // 12:50~13:50
    expect(periods[4].startMinute, 830);
    expect(periods[4].endMinute, 880); // 5교시 13:50~14:40

    // 커스텀 교시 설정: 08:30 시작, 45분 수업, 10분 휴식, 3교시 후 50분 점심
    final customSettings = TimetableBellSettings(
      startHour: 8,
      endHour: 23,
      firstPeriodStartMinute: 510,
      classDurationMinutes: 45,
      breakDurationMinutes: 10,
      lunchAfterPeriod: 3,
      lunchDurationMinutes: 50,
    );
    final customPeriods = customSettings.generatePeriods(maxPeriods: 5);
    expect(customPeriods[0].rangeText, '08:30~09:15');
    expect(customPeriods[2].rangeText, '10:20~11:05');
    expect(customSettings.lunchRange, (startMinute: 665, endMinute: 715));
    expect(customPeriods[3].rangeText, '11:55~12:40');

    // 2) 고등(1~3) / 대학(1~4) × 4학기(방학 포함) 스코프 키 + 공통/개별 이미지 연동
    var store = const WeeklyTimetableStore();
    expect(store.activeKey, 'highSchool_y1_semester1');
    store = store.selectScope(
      level: TimetableSchoolLevel.university,
      year: 4,
      term: TimetableTerm.winterBreak,
    );
    expect(store.activeKey, 'university_y4_winterBreak');

    final tueMath = WeeklyTimetableBlock(
      id: 'b_tue_math',
      dayOfWeek: 2,
      startMinute: 540,
      endMinute: 590,
      periodNumber: 1,
      subjectName: '수학',
    );
    final thuMath = WeeklyTimetableBlock(
      id: 'b_thu_math',
      dayOfWeek: 4,
      startMinute: 660,
      endMinute: 710,
      periodNumber: 3,
      subjectName: '수학',
    );
    const sharedImg = TimetableCoverImage(base64Data: 'SHARED_B64');
    const overrideImg = TimetableCoverImage(base64Data: 'OVERRIDE_B64');

    store = store
        .upsertBlock(tueMath)
        .upsertBlock(thuMath)
        .setSubjectSharedImage('수학', sharedImg);

    expect(store.activePage.resolveImageForBlock(tueMath), sharedImg);
    expect(store.activePage.resolveImageForBlock(thuMath), sharedImg);

    // 목요일 3교시만 다른 이미지로 오버라이드
    store = store.setBlockOverrideImage('b_thu_math', overrideImg);
    final pageAfterOverride = store.activePage;
    expect(
      pageAfterOverride.resolveImageForBlock(pageAfterOverride.blocks[0]),
      sharedImg,
    );
    expect(
      pageAfterOverride.resolveImageForBlock(pageAfterOverride.blocks[1]),
      overrideImg,
    );
    expect(pageAfterOverride.hasCustomOverride(pageAfterOverride.blocks[1]), isTrue);

    // JSON 왕복 직렬화 검증 + 오버라이드 해제 시 공통 이미지 복귀
    final restored = WeeklyTimetableStore.fromJson(store.toJson())
        .clearBlockOverrideImage('b_thu_math');
    expect(restored.activeKey, 'university_y4_winterBreak');
    expect(
      restored.activePage.resolveImageForBlock(restored.activePage.blocks[1]),
      sharedImg,
    );
  });

  testWidgets('1번 탭 시간표(고등/대학 학기·방학, 09~22시 커스텀, 교시·점심 설정, 공통/개별 사진 연동)를 360px 양 테마에서 검증한다',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fakePicker = _FakeTimetableImagePicker(<String>[
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    ]);

    await tester.pumpWidget(
      Grade5PlannerApp(
        enableMobileAds: false,
        timetableImagePicker: fakePicker,
      ),
    );
    await tester.pumpAndSettle();

    // 4번 하단 탭 '시간표' 진입
    await _goBottomTab(tester, '시간표');

    expect(find.byKey(const Key('weekly_timetable_grid')), findsOneWidget);
    expect(find.byKey(const Key('tt_gpa_summary_card')), findsOneWidget);

    // 설정 시트에서 기본 시간 범위 및 앞뒤 확장: AM 8:00 ~ PM 11:00
    await _openTimetableSettingsSheet(tester);
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_time_range_text'))).data,
      'AM 9:00 ~ PM 10:00',
    );
    await tester.tap(find.byKey(const Key('tt_start_earlier')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_end_later')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_time_range_text'))).data,
      'AM 8:00 ~ PM 11:00',
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // 시간표 목록 시트: 대학생 2학년 겨울방학 전환 확인 후 고등 1학년 1학기 복귀
    await _openTimetableListSheet(tester);
    await tester.tap(find.byKey(const Key('tt_level_university')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_year_2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_term_winterBreak')));
    await tester.pumpAndSettle();
    expect(find.text('대학생 2학년 · 겨울방학'), findsOneWidget);

    await _openTimetableListSheet(tester);
    await tester.tap(find.byKey(const Key('tt_level_high_school')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_year_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_term_semester1')));
    await tester.pumpAndSettle();
    expect(find.text('고등학생 1학년 · 1학기'), findsOneWidget);

    // 설정 시트 -> 교시·점심 시간 커스텀 (수업 45분)
    await _openTimetableSettingsSheet(tester);
    await tester.tap(find.byKey(const Key('tt_bell_settings_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('tt_bell_class_field')), '45');
    await tester.ensureVisible(find.byKey(const Key('tt_bell_save_button')));
    await tester.tap(find.byKey(const Key('tt_bell_save_button')));
    await tester.pumpAndSettle();

    // 1) 화요일 1교시 '수학' 추가 + 과목 공통 이미지 업로드
    await tester.ensureVisible(find.byKey(const Key('tt_add_block_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_add_block_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('tt_block_subject_field')), '수학');
    await tester.ensureVisible(find.byKey(const Key('tt_block_day_2')));
    await tester.tap(find.byKey(const Key('tt_block_day_2')));
    await tester.ensureVisible(find.byKey(const Key('tt_pick_period_1')));
    await tester.tap(find.byKey(const Key('tt_pick_period_1')));
    await tester.ensureVisible(find.byKey(const Key('tt_pick_shared_image_button')));
    await tester.tap(find.byKey(const Key('tt_pick_shared_image_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('tt_block_save_button')));
    await tester.tap(find.byKey(const Key('tt_block_save_button')));
    await tester.pumpAndSettle();

    // 2) 목요일 3교시 '수학' 추가 (별도 사진 선택 없이도 화/목 모두 공통 이미지 연동됨)
    await tester.ensureVisible(find.byKey(const Key('tt_add_block_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_add_block_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('tt_block_subject_field')), '수학');
    await tester.ensureVisible(find.byKey(const Key('tt_block_day_4')));
    await tester.tap(find.byKey(const Key('tt_block_day_4')));
    await tester.ensureVisible(find.byKey(const Key('tt_pick_period_3')));
    await tester.tap(find.byKey(const Key('tt_pick_period_3')));
    await tester.ensureVisible(find.byKey(const Key('tt_block_save_button')));
    await tester.tap(find.byKey(const Key('tt_block_save_button')));
    await tester.pumpAndSettle();

    expect(find.text('공통'), findsNWidgets(2));
    expect(find.text('개별'), findsNothing);

    // 3) 목요일 3교시 블록 탭 -> '이 칸만 개별 사진' 업로드 -> 화요일은 공통, 목요일은 개별로 분기
    final prefs = await SharedPreferences.getInstance();
    final savedStore = await PlannerStorage(preferences: prefs).loadWeeklyTimetable();
    final thuBlock = savedStore.activePage.blocks.firstWhere((b) => b.dayOfWeek == 4);
    await tester.ensureVisible(find.byKey(Key('tt_block_${thuBlock.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('tt_block_${thuBlock.id}')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('tt_pick_override_image_button')));
    await tester.tap(find.byKey(const Key('tt_pick_override_image_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('tt_block_save_button')));
    await tester.tap(find.byKey(const Key('tt_block_save_button')));
    await tester.pumpAndSettle();

    expect(find.text('공통'), findsOneWidget);
    expect(find.text('개별'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 라이트 모드 무오버플로우 확인
    await tester.ensureVisible(find.byKey(const Key('tt_toggle_theme_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 재시작 후 영구 저장 확인
    await tester.pumpWidget(
      Grade5PlannerApp(
        key: UniqueKey(),
        enableMobileAds: false,
        timetableImagePicker: fakePicker,
      ),
    );
    await tester.pumpAndSettle();
    await _goBottomTab(tester, '시간표');
    expect(find.text('공통'), findsOneWidget);
    expect(find.text('개별'), findsOneWidget);
    await _openTimetableSettingsSheet(tester);
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_time_range_text'))).data,
      'AM 8:00 ~ PM 11:00',
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('수험·공시생 모드, 교시 프리셋 6종, 복수 블록 추가, 시즌 복사를 검증한다', () {
    expect(
      termLabelFor(TimetableSchoolLevel.examinee, TimetableTerm.semester1),
      '기본 루틴',
    );
    expect(
      termLabelFor(TimetableSchoolLevel.examinee, TimetableTerm.summerBreak),
      '기출·심화',
    );
    expect(
      termLabelFor(TimetableSchoolLevel.examinee, TimetableTerm.semester2),
      '파이널·실모',
    );
    expect(
      termLabelFor(TimetableSchoolLevel.examinee, TimetableTerm.winterBreak),
      '직장인·주말',
    );

    final workerDefaults = TimetableBellSettings.defaultFor(
      TimetableSchoolLevel.examinee,
      TimetableTerm.winterBreak,
    );
    expect(workerDefaults.startHour, 6);
    expect(workerDefaults.endHour, 23);
    expect(workerDefaults.showWeekend, isTrue);

    expect(allTimetableBellPresets.length, 6);
    expect(allTimetableBellPresets[2].id, 'csatRoutine');
    expect(allTimetableBellPresets[3].settings.classDurationMinutes, 90);

    var store = const WeeklyTimetableStore().selectScope(
      level: TimetableSchoolLevel.examinee,
      term: TimetableTerm.winterBreak,
    );
    expect(store.activeKey, 'examinee_y1_winterBreak');
    expect(describeScopeKey(store.activeKey), '수험·공시생 · 직장인·주말');

    var seq = 0;
    String nextId() => 'copy_${++seq}';

    store = store
        .updateActiveTitle('직장인 합격 루틴')
        .upsertBlocks(<WeeklyTimetableBlock>[
      WeeklyTimetableBlock(
        id: 'orig_1',
        dayOfWeek: 2,
        startMinute: 540,
        endMinute: 630,
        subjectName: '행정법',
      ),
      WeeklyTimetableBlock(
        id: 'orig_2',
        dayOfWeek: 4,
        startMinute: 540,
        endMinute: 630,
        subjectName: '행정법',
      ),
    ]).setSubjectSharedImage(
      '행정법',
      const TimetableCoverImage(presetId: 'exam_sprint'),
    );

    store = store.selectScope(term: TimetableTerm.summerBreak);
    expect(store.activeKey, 'examinee_y1_summerBreak');
    store = store.copyPageFrom('examinee_y1_winterBreak', idGenerator: nextId);

    final copied = store.activePage;
    expect(copied.title, '직장인 합격 루틴');
    expect(copied.blocks.length, 2);
    expect(copied.blocks[0].id, isNot('orig_1'));
    expect(
      copied.resolveImageForBlock(copied.blocks[0])?.presetId,
      'exam_sprint',
    );
  });

  testWidgets('수험·공시생 시간표, 교시 프리셋, 복수 요일 추가, 도장 찍기, 일괄 사진 꾸미기, 시즌 복사, 제목/PNG 저장을 검증한다',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fakePicker = _FakeTimetableImagePicker(<String>[
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    ]);

    await tester.pumpWidget(
      Grade5PlannerApp(
        enableMobileAds: false,
        timetableImagePicker: fakePicker,
      ),
    );
    await tester.pumpAndSettle();

    await _goBottomTab(tester, '시간표');

    // 1) 시간표 목록 -> 수험·공시생 -> 직장인·주말 기본 06:00~23:00 확인
    await _openTimetableListSheet(tester);
    await tester.tap(find.byKey(const Key('tt_level_examinee')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_term_winterBreak')));
    await tester.pumpAndSettle();
    await _openTimetableSettingsSheet(tester);
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_time_range_text'))).data,
      'AM 6:00 ~ PM 11:00',
    );

    // 2) 교시 프리셋 '공시 3블록 (90분)' 적용 -> AM 8:00 ~ PM 11:00 확인
    await tester.tap(find.byKey(const Key('tt_bell_settings_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('tt_bell_preset_civilThreeBlock')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_bell_preset_civilThreeBlock')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('tt_bell_save_button')));
    await tester.tap(find.byKey(const Key('tt_bell_save_button')));
    await tester.pumpAndSettle();
    await _openTimetableSettingsSheet(tester);
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_time_range_text'))).data,
      'AM 8:00 ~ PM 11:00',
    );

    // 3) 시간표 상단 제목 편집
    await tester.tap(find.byKey(const Key('tt_edit_title_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('tt_title_input_field')),
      '올해 꼭 합격한다',
    );
    await tester.tap(find.byKey(const Key('tt_title_save_button')));
    await tester.pumpAndSettle();
    expect(find.text('올해 꼭 합격한다'), findsOneWidget);

    // 4) 복수 요일 선택: '행정법' 화·목 동시 추가
    await tester.ensureVisible(find.byKey(const Key('tt_add_block_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_add_block_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('tt_block_subject_field')), '행정법');
    await tester.ensureVisible(find.byKey(const Key('tt_multi_day_toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_multi_day_toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_block_day_2')));
    await tester.tap(find.byKey(const Key('tt_block_day_4')));
    await tester.tap(find.byKey(const Key('tt_block_day_1')));
    await tester.ensureVisible(find.byKey(const Key('tt_block_save_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_block_save_button')));
    await tester.pumpAndSettle();
    expect(find.text('행정법'), findsAtLeastNWidgets(2));

    // 5) 과목 도장 찍기 -> 월요일 9시 빈 칸 탭으로 1초 추가
    await _openTimetableSettingsSheet(tester);
    await tester.ensureVisible(find.byKey(const Key('tt_stamp_subject_행정법')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_stamp_subject_행정법')));
    await tester.pumpAndSettle();

    final gridSurface = find.byKey(const Key('tt_grid_tap_surface'));
    await tester.ensureVisible(gridSurface);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(gridSurface) + const Offset(12, 60));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    var stored = await PlannerStorage(preferences: prefs).loadWeeklyTimetable();
    expect(stored.activePage.blocks.length, 3);

    // 6) 사진 꾸미기 일괄 적용 -> 3개 블록 모두 '공통' 배지 연동
    await _openTimetableSettingsSheet(tester);
    await tester.tap(find.byKey(const Key('tt_batch_photo_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('tt_batch_pick_행정법')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_batch_pick_행정법')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();
    expect(find.text('공통'), findsNWidgets(3));

    // 7) 시즌 복사 -> 기출·심화 탭으로 전체 복사 확인
    await _openTimetableListSheet(tester);
    await tester.tap(find.byKey(const Key('tt_term_summerBreak')));
    await tester.pumpAndSettle();
    expect(find.text('공통'), findsNothing);

    await _openTimetableActionsSheet(tester);
    await tester.tap(find.byKey(const Key('tt_copy_season_button')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('tt_copy_source_examinee_y1_winterBreak')),
    );
    await tester.pumpAndSettle();
    expect(find.text('올해 꼭 합격한다'), findsOneWidget);
    expect(find.text('공통'), findsNWidgets(3));

    // 8) 이미지 저장(PNG) 미리보기 다이얼로그 확인
    await _openTimetableActionsSheet(tester);
    await tester.tap(find.byKey(const Key('tt_export_image_button')));
    await tester.pump();
    for (var attempt = 0; attempt < 10; attempt++) {
      if (find.byKey(const Key('tt_export_preview_dialog')).evaluate().isNotEmpty) {
        break;
      }
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      });
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const Key('tt_export_preview_dialog')), findsOneWidget);
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    // 라이트 모드 무오버플로우 확인
    await tester.ensureVisible(find.byKey(const Key('tt_toggle_theme_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('CsatSettings 수동 시간표(manualPresetId), 총 소요시간 및 교시 간 쉬는시간 계산을 검증한다', () {
    expect(CsatSettings.manualPresetId, '__manual__');
    final csat = examPresetById('csat');
    const settings = CsatSettings();
    // 수능 공식 교시 합계(380분)
    expect(settings.totalDurationMinutesFor(csat.periods), 380);
    // 국어(10:00 끝) -> 수학(10:30 시작) = 30분
    expect(
      settings.breakMinutesBetween(csat.periods[0], csat.periods[1]),
      30,
    );
    // 수동 교시 추가 및 분리 저장
    const p1 = CsatPeriod(
      id: 'm1',
      periodLabel: '1교시',
      subjectName: '모의고사 A',
      startHour: 9,
      startMinute: 0,
      endHour: 9,
      endMinute: 50,
      durationMinutes: 50,
      warningBeforeMinutes: 5,
      detailNote: '수동 50분',
      isCustom: true,
    );
    final updated = settings.addCustomPeriod(CsatSettings.manualPresetId, p1);
    expect(updated.manualPeriods.length, 1);
    expect(updated.totalDurationMinutesFor(updated.manualPeriods), 50);
    expect(updated.periodsForPreset(csat).length, 7);
  });

  testWidgets('시험 1~마지막교시 자동 연속 타이머 및 수동 타이머(즉석·다중 교시) 모드를 360px에서 검증한다',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    await _goBottomTab(tester, '시험');

    // 1) 공인중개사(2교시) 선택 후 '1교시~2교시 자동 연속 시작' 실행
    await tester.ensureVisible(
      find.byKey(const Key('quick_exam_chip_realtor')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick_exam_chip_realtor')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('csat_start_full_exam_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('csat_start_full_exam_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('csat_sequence_progress_bar')), findsOneWidget);
    expect(find.text('1 / 3 교시'), findsOneWidget);

    // 2) '다음 교시로' -> 전환 대기 카드 -> '다음 교시 바로 시작' -> 2 / 3 교시 진입
    await tester.tap(find.byKey(const Key('csat_skip_to_next_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('csat_transition_banner')), findsOneWidget);

    await tester.tap(find.byKey(const Key('csat_start_next_period_button')));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3 교시'), findsOneWidget);

    await tester.tap(find.byKey(const Key('csat_timer_close_button')));
    await tester.pumpAndSettle();
    if (find.text('나가기').evaluate().isNotEmpty) {
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();
    }

    // 3) '수동 타이머' 탭 전환 -> 즉석 50분 시작 확인
    await tester.ensureVisible(find.byKey(const Key('csat_mode_manual')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('csat_mode_manual')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('manual_quick_min_50')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manual_quick_min_50')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('manual_quick_start_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manual_quick_start_button')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('csat_remaining_time'))).data,
      '00:50:00',
    );
    await tester.tap(find.byKey(const Key('csat_timer_close_button')));
    await tester.pumpAndSettle();
    if (find.text('나가기').evaluate().isNotEmpty) {
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();
    }

    // 4) 수동 교시 2개 추가 -> '1~2교시 자동 연속 시작' 확인
    for (final item in const <({String name, String min})>[
      (name: '직접 1교시', min: '30'),
      (name: '직접 2교시', min: '40'),
    ]) {
      await tester.ensureVisible(
        find.byKey(const Key('manual_add_period_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('manual_add_period_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('custom_period_name_field')),
        item.name,
      );
      await tester.enterText(
        find.byKey(const Key('custom_period_minutes_field')),
        item.min,
      );
      await tester.ensureVisible(
        find.byKey(const Key('save_custom_period_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('save_custom_period_button')));
      await tester.pumpAndSettle();
    }

    await tester.ensureVisible(
      find.byKey(const Key('manual_start_sequence_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manual_start_sequence_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('csat_sequence_progress_bar')), findsOneWidget);
    expect(find.text('1 / 2 교시'), findsOneWidget);

    await tester.tap(find.byKey(const Key('csat_timer_close_button')));
    await tester.pumpAndSettle();
    if (find.text('나가기').evaluate().isNotEmpty) {
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('시험 탭에서 26종 시험(수능·경찰·소방·공무원) 전환, 자동 연속 시작 및 시간표+학점계산기 통합 카드를 360px 양 테마에서 검증한다',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    // 1) '시험' 탭 진입 -> 기본 수능 프리셋 표시 확인
    await _goBottomTab(tester, '시험');
    expect(find.text('대학수학능력시험'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('csat_start_full_exam_button')),
        matching: find.textContaining('1교시~7교시 자동 연속 시작'),
      ),
      findsOneWidget,
    );

    // 2) 경찰 -> 소방 -> 공무원 즉시 전환
    await tester.ensureVisible(find.byKey(const Key('quick_exam_chip_police')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick_exam_chip_police')));
    await tester.pumpAndSettle();
    expect(find.text('경찰공무원 공채 필기'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('quick_exam_chip_firefighter')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick_exam_chip_firefighter')));
    await tester.pumpAndSettle();
    expect(find.text('소방공무원 공채 필기'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('quick_exam_chip_civil_service')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick_exam_chip_civil_service')));
    await tester.pumpAndSettle();
    expect(find.text('9급 · 7급 공무원 공채'), findsOneWidget);

    // 3) 1~4교시 자동 연속 시작 실행 확인
    await tester.ensureVisible(
      find.byKey(const Key('csat_start_full_exam_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('csat_start_full_exam_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('csat_sequence_progress_bar')), findsOneWidget);
    expect(find.text('1 / 4 교시'), findsOneWidget);

    await tester.tap(find.byKey(const Key('csat_timer_close_button')));
    await tester.pumpAndSettle();
    if (find.text('나가기').evaluate().isNotEmpty) {
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();
    }

    // 4) 에타 스타일 '시간표' 탭 진입 -> 학점계산기 요약 카드 및 실시간 반응형 반영 검증
    await _goBottomTab(tester, '시간표');
    expect(find.byKey(const Key('tt_gpa_summary_card')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('tt_gpa_mode_univ')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_gpa_mode_univ')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_gpa_avg_value'))).data,
      '--.--',
    );

    await tester.ensureVisible(
      find.byKey(const Key('tt_open_calculator_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_open_calculator_button')));
    await tester.pumpAndSettle();
    expect(find.text('대학 학점 계산기'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('uni_add_course_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('uni_add_course_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('uni_course_name_field')),
      '전자기학',
    );
    await tester.ensureVisible(find.byKey(const Key('uni_course_save_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('uni_course_save_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_gpa_avg_value'))).data,
      '4.50',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_gpa_credits_value'))).data,
      '3',
    );

    // 5) 라이트 모드 전환 후 360px 무오버플로우 확인
    await tester.ensureVisible(find.byKey(const Key('tt_toggle_theme_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('formatFocusCompactDuration, 최근 7일 순공 합계 및 연속 순공 일수를 정확히 계산한다', () {
    expect(formatFocusCompactDuration(0), '0분');
    expect(formatFocusCompactDuration(45), '45초');
    expect(formatFocusCompactDuration(1500), '25분');
    expect(formatFocusCompactDuration(7200), '2시간');
    expect(formatFocusCompactDuration(8100), '2시간 15분');

    final anchor = DateTime(2026, 12, 15, 10, 0);
    final focusMap = <String, int>{
      '2026-12-15': 3600,
      '2026-12-14': 7200,
      '2026-12-13': 1800,
      // 12-12 공백 -> 연속 순공은 3일
      '2026-12-11': 5400,
      // 7일 창(12-09 ~ 12-15) 밖 데이터
      '2026-12-01': 99999,
    };
    expect(
      computeRecentFocusSeconds(focusMap, anchorDate: anchor, days: 7),
      3600 + 7200 + 1800 + 5400,
    );
    expect(computeFocusStreakDays(focusMap, today: anchor), 3);

    // 오늘 미측정이라도 어제 기록이 있으면 어제부터 연속 일수 유지
    final graceMap = <String, int>{
      '2026-12-14': 3600,
      '2026-12-13': 3600,
    };
    expect(computeFocusStreakDays(graceMap, today: anchor), 2);

    // 오늘·어제 모두 0이면 연속 순공 0
    expect(
      computeFocusStreakDays(
        const <String, int>{'2026-12-12': 3600},
        today: anchor,
      ),
      0,
    );
  });

  testWidgets('순공시간 히어로 카드(일일 목표 설정·영구 저장, 1탭 자유 순공, 1초 과목 추가)를 360px 양 테마에서 검증한다',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    var fakeNow = DateTime(2026, 12, 15, 14, 0, 0);
    DateTime clock() => fakeNow;

    await tester.pumpWidget(
      Grade5PlannerApp(enableMobileAds: false, clock: clock),
    );
    await tester.pumpAndSettle();

    // 1) 순공 히어로 카드 및 기본 8시간 목표·텔레메트리 확인
    expect(find.byKey(const Key('pure_study_hero_card')), findsOneWidget);
    expect(find.text('목표 8시간'), findsOneWidget);
    expect(find.byKey(const Key('hero_quick_focus_button')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('hero_week_focus_text'))).data,
      '0분',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('hero_streak_days_text'))).data,
      '0일째',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('hero_daily_avg_text'))).data,
      '0분',
    );

    // 2) 하루 목표 10시간으로 변경 및 재시작 영속성 확인
    await tester.tap(find.byKey(const Key('edit_daily_goal_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('goal_preset_10')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_daily_goal_button')));
    await tester.pumpAndSettle();
    expect(find.text('목표 10시간'), findsOneWidget);

    await tester.pumpWidget(
      Grade5PlannerApp(
        key: UniqueKey(),
        enableMobileAds: false,
        clock: clock,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('목표 10시간'), findsOneWidget);

    // 3) 히어로 '지금 바로 순공 시작하기' -> 자유 순공 120초 집중 저장 -> 텔레메트리 즉시 반영
    await tester.ensureVisible(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();

    expect(find.text('자유 순공'), findsOneWidget);
    fakeNow = fakeNow.add(const Duration(seconds: 120));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('focus_finish_save_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('focus_complete_confirm_button')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('today_focus_time'))).data,
      '00:02:00',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('hero_week_focus_text'))).data,
      '2분',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('hero_streak_days_text'))).data,
      '1일째',
    );

    // 4) 1초 과목 추가('+ 국어') 동작 확인
    await tester.ensureVisible(find.byKey(const Key('quick_add_subject_국어')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick_add_subject_국어')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('empty_add_subject_button')),
        matching: find.text('+ 첫 과목 추가하기'),
      ),
      findsNothing,
    );
    expect(find.text('국어 순공 바로 시작'), findsOneWidget);

    // 5) 라이트 모드 전환 후 360px 무오버플로우 확인
    await tester.ensureVisible(find.byKey(const Key('toggle_theme_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('순공 타이머 종료·저장 시 공부 시간대의 10분 타임테이블 칸이 과목 형광펜 색으로 자동 채워진다', (
    WidgetTester tester,
  ) async {
    var fakeNow = DateTime(2026, 9, 9, 9, 0, 0);
    DateTime clock() => fakeNow;

    await tester.pumpWidget(
      Grade5PlannerApp(enableMobileAds: false, clock: clock),
    );
    await tester.pumpAndSettle();

    // 수학Ⅱ 과목 추가 (버터 옐로우 #FDE68A = index 4 선택)
    await tester.ensureVisible(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('subject_name_field')), '수학Ⅱ');
    await tester.ensureVisible(find.byKey(const Key('subject_color_4')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('subject_color_4')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final sessions = await PlannerStorage(preferences: prefs).loadSessions();
    final mathId = sessions.first.subjects.first.id;

    // 09:00 ~ 09:30 순공 시작 후 종료·저장
    await tester.ensureVisible(find.byKey(Key('start_focus_$mathId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('start_focus_$mathId')));
    await tester.pumpAndSettle();

    fakeNow = DateTime(2026, 9, 9, 9, 30, 0);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('focus_finish_save_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('focus_complete_confirm_button')));
    await tester.pumpAndSettle();

    // 플래너 Daily 탭은 목표(계획) 전용이므로 00시간 00분 유지, Focus 탭에 순공 09:00~09:30 (슬롯 18, 19, 20) 자동 기록 확인
    await _goBottomTab(tester, '플래너');
    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '00시간 00분',
    );
    final dailyPainter = tester
        .widget<CustomPaint>(find.byKey(const Key('daily_timetable_custom_paint')))
        .painter! as TenMinuteTimetablePainter;
    expect(dailyPainter.slotSubjects, isEmpty);

    await tester.tap(find.byKey(const Key('planner_tab_focus')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_tab_planned_time'))).data,
      '00시간 00분',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('focus_tab_actual_focus_time')))
          .data,
      '00시간 30분',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_diff_extra_text'))).data,
      '30분',
    );
    final comparePainter = tester
        .widget<CustomPaint>(
          find.byKey(const Key('focus_comparison_custom_paint')),
        )
        .painter! as FocusComparisonTimetablePainter;
    expect(comparePainter.plannedSlots, isEmpty);
    expect(comparePainter.focusSlots.keys.toList(), <int>[18, 19, 20]);

    // Focus 탭 09:00 칸 탭 시 읽기 전용 비교 안내 배지 확인
    final gridFinder = find.byKey(const Key('focus_comparison_grid_surface'));
    await tester.ensureVisible(gridFinder);
    await tester.pumpAndSettle();
    final gridTopLeft = tester.getTopLeft(gridFinder);
    final gridSize = tester.getSize(gridFinder);
    final colWidth = (gridSize.width - 22.0) / 6.0;
    await tester.tapAt(
      gridTopLeft + Offset(22.0 + 0.5 * colWidth, 3.5 * 26.0),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_compare_info_text'))).data,
      '09:00~09:30 · 계획 외 순공 · 수학Ⅱ (30분)',
    );
  });

  test('weekStartDate, weekDatesFor, weekNumberOfYear, formatWeekCode (일~토 및 월~일)을 검증한다', () {
    // 2026-01-01 (목) -> 일~토 주간: W01 (2025-12-28 일 ~ 2026-01-03 토)
    expect(formatWeekCode(DateTime(2026, 1, 1)), 'W01');
    expect(formatWeekCode(DateTime(2026, 1, 4)), 'W02');
    expect(weekStartDate(DateTime(2026, 12, 15)), DateTime(2026, 12, 13));
    expect(formatWeekCode(DateTime(2026, 12, 15)), 'W51');

    final sunSatDates = weekDatesFor(DateTime(2026, 12, 15));
    expect(sunSatDates.length, 7);
    expect(sunSatDates.first, DateTime(2026, 12, 13));
    expect(sunSatDates.last, DateTime(2026, 12, 19));
    expect(
      sunSatDates.map(koreanWeekdayShort).toList(),
      <String>['일', '월', '화', '수', '목', '금', '토'],
    );

    final monSunDates = weekDatesFor(DateTime(2026, 12, 15), startOnMonday: true);
    expect(monSunDates.first, DateTime(2026, 12, 14));
    expect(monSunDates.last, DateTime(2026, 12, 20));
    expect(
      monSunDates.map(koreanWeekdayShort).toList(),
      <String>['월', '화', '수', '목', '금', '토', '일'],
    );
  });

  testWidgets('W01 주차 네비게이터(일·월·화·수·목·금·토 스트립, 기록 점, 주간 요약, 월~일 전환)를 360px 양 테마에서 검증한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    DateTime fixedClock() => DateTime(2026, 12, 15, 10, 0, 0);

    await tester.pumpWidget(
      Grade5PlannerApp(enableMobileAds: false, clock: fixedClock),
    );
    await tester.pumpAndSettle();

    await _goBottomTab(tester, '플래너');
    expect(tester.takeException(), isNull);
    // Daily 탭에는 주간 카드 없이 종이 플래너만 깔끔하게 표시됨
    expect(find.byKey(const Key('weekly_strip_navigator')), findsNothing);

    // 2026-12-15 Daily 목표 타임테이블 10분 칸 기록 -> Focus 탭에서 요일 점 & 주간 목표 분리 집계 확인
    final gridFinder = find.byKey(const Key('daily_timetable_grid_surface'));
    await tester.ensureVisible(gridFinder);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(gridFinder) + const Offset(28, 12));
    await tester.pumpAndSettle();

    await _goPlannerSubTab(tester, const Key('planner_tab_focus'));
    expect(find.byKey(const Key('weekly_strip_navigator')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('week_code_badge')),
        matching: find.text('W51'),
      ),
      findsOneWidget,
    );
    for (var day = 13; day <= 19; day++) {
      expect(
        find.byKey(Key('week_day_cell_2026-12-$day')),
        findsOneWidget,
      );
    }
    expect(find.byKey(const Key('week_day_dot_2026-12-15')), findsOneWidget);

    // 주간 요약 펼치기 -> 순공 00시간 00분(수동 목표 미합산), 주간 목표 00시간 10분, '1 / 7일' 확인
    await tester.ensureVisible(find.byKey(const Key('week_summary_toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('week_summary_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('week_summary_panel')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('week_total_time_text'))).data,
      '00시간 00분',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('week_planned_time_text'))).data,
      '00시간 10분',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('week_recorded_days_text'))).data,
      '1 / 7일',
    );

    // 월(14일) 셀 탭 -> 선택 날짜 전환 확인
    await tester.ensureVisible(find.byKey(const Key('week_day_cell_2026-12-14')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('week_day_cell_2026-12-14')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('planner_full_date_text'))).data,
      '2026년 12월 14일 (월)',
    );

    // '<' 이전 주 이동 -> W50
    await tester.ensureVisible(find.byKey(const Key('week_prev_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('week_prev_button')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('week_code_badge')),
        matching: find.text('W50'),
      ),
      findsOneWidget,
    );

    // 일~토 -> 월~일 전환 후 앱 재시작 영속성 확인
    await tester.tap(find.byKey(const Key('week_start_day_toggle')));
    await tester.pumpAndSettle();
    expect(find.text('월~일'), findsOneWidget);

    await tester.pumpWidget(
      Grade5PlannerApp(
        key: UniqueKey(),
        enableMobileAds: false,
        clock: fixedClock,
      ),
    );
    await tester.pumpAndSettle();
    await _goPlannerSubTab(tester, const Key('planner_tab_focus'));
    await tester.ensureVisible(find.byKey(const Key('week_summary_toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('week_summary_toggle')));
    await tester.pumpAndSettle();
    expect(find.text('월~일'), findsOneWidget);

    // 라이트 모드 전환 후 360px 무오버플로우 확인
    await tester.ensureVisible(find.byKey(const Key('planner_toggle_theme_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('planner_toggle_theme_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('순공 타이머 상단 배너의 방해금지 자동 전환 1탭 ON/OFF 토글 및 영속성을 360px에서 검증한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fakeDnd = _FakeDndService(DndAvailability.granted);
    await tester.pumpWidget(
      Grade5PlannerApp(enableMobileAds: false, dndService: fakeDnd),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('quick_add_subject_국어')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick_add_subject_국어')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 초기 상태: 자동 ON + 방해금지 활성화
    expect(fakeDnd.isDndActive, isTrue);
    expect(find.byKey(const Key('focus_dnd_toggle_button')), findsOneWidget);
    expect(find.text('자동 ON'), findsOneWidget);

    // 1탭으로 자동 OFF -> 즉시 방해금지 해제 및 로컬 설정 저장
    await tester.tap(find.byKey(const Key('focus_dnd_toggle_button')));
    await tester.pumpAndSettle();
    expect(fakeDnd.isDndActive, isFalse);
    expect(find.text('자동 OFF'), findsOneWidget);
    expect(find.text('방해금지 자동 전환이 꺼져 있습니다'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final savedCsat =
        await PlannerStorage(preferences: prefs).loadCsatSettings();
    expect(savedCsat.autoDndEnabled, isFalse);

    // 앱 재시작 후에도 autoDndEnabled == false 유지 확인 후 다시 자동 ON 복구
    await tester.pumpWidget(
      Grade5PlannerApp(
        key: UniqueKey(),
        enableMobileAds: false,
        dndService: fakeDnd,
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();

    expect(fakeDnd.isDndActive, isFalse);
    expect(find.text('자동 OFF'), findsOneWidget);

    await tester.tap(find.byKey(const Key('focus_dnd_toggle_button')));
    await tester.pumpAndSettle();
    expect(fakeDnd.isDndActive, isTrue);
    expect(find.text('자동 ON'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('시험 탭 26종 시험 선택기는 잘림 없이 줄바꿈되며 아래로 펼치기/선택이 동작한다 (360px)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    await _goBottomTab(tester, '시험');
    expect(find.byKey(const Key('quick_exam_chip_language')), findsOneWidget);
    expect(find.text('전체 26종 펼치기'), findsOneWidget);
    expect(find.byKey(const Key('csat_inline_all_exams_panel')), findsNothing);
    expect(tester.takeException(), isNull);

    // '전체 26종 펼치기' 탭 시 아래로 인라인 전체 목록 오픈
    await tester.ensureVisible(find.byKey(const Key('quick_exam_all_chip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick_exam_all_chip')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('csat_inline_all_exams_panel')), findsOneWidget);
    expect(find.text('접기'), findsOneWidget);
    expect(find.byKey(const Key('inline_exam_chip_language')), findsOneWidget);

    // 인라인 목록에서 '어학' 선택 시 대비모드 전환 및 패널 자동 접힘
    await tester.ensureVisible(
      find.byKey(const Key('inline_exam_chip_language')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inline_exam_chip_language')));
    await tester.pumpAndSettle();

    expect(find.text('어학 대비모드'), findsOneWidget);
    expect(find.byKey(const Key('csat_inline_all_exams_panel')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('데일리 플래너 과목별 줄노트 빈 줄 표시 및 여러 줄 할 일 한 번에 추가·개별 체크를 360px 3종 테마에서 검증한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    // 과목 1개 추가 ('수학Ⅱ')
    await tester.ensureVisible(find.byKey(const Key('quick_add_subject_수학')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick_add_subject_수학')));
    await tester.pumpAndSettle();

    await _goBottomTab(tester, '플래너');
    expect(tester.takeException(), isNull);

    final prefs = await SharedPreferences.getInstance();
    final sessions = await PlannerStorage(preferences: prefs).loadSessions();
    final mathId = sessions.first.subjects.first.id;

    // 빈 줄노트 행 탭 -> 여러 줄 입력으로 3개 할 일 한 번에 등록
    final emptyLineFinder = find.byKey(Key('planner_empty_todo_line_$mathId'));
    await tester.ensureVisible(emptyLineFinder);
    await tester.pumpAndSettle();
    await tester.tap(emptyLineFinder);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('daily_task_title_field')),
      '개념원리 풀이\n오답 노트 정리\n기출 20문제',
    );
    await tester.pump();
    expect(find.byKey(const Key('daily_task_multiline_badge')), findsOneWidget);
    expect(find.text('3줄 등록'), findsOneWidget);
    expect(find.text('3줄 추가'), findsOneWidget);

    await tester.tap(find.byKey(const Key('save_daily_task_button')));
    await tester.pumpAndSettle();

    expect(find.text('개념원리 풀이'), findsOneWidget);
    expect(find.text('오답 노트 정리'), findsOneWidget);
    expect(find.text('기출 20문제'), findsOneWidget);

    // 각 줄 독립 체크 확인
    final pages =
        await PlannerStorage(preferences: prefs).loadDailyPlannerPages();
    final loadedTasks = pages.values.first.tasks;
    expect(loadedTasks.length, 3);
    await tester.ensureVisible(
      find.byKey(Key('toggle_daily_task_${loadedTasks[1].id}')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('toggle_daily_task_${loadedTasks[1].id}')));
    await tester.pumpAndSettle();

    final updatedPages =
        await PlannerStorage(preferences: prefs).loadDailyPlannerPages();
    expect(updatedPages.values.first.tasks[1].isDone, isTrue);
    expect(updatedPages.values.first.tasks[0].isDone, isFalse);

    // 3종 테마(내츄럴 -> 화이트 -> 블랙) 모두 무오버플로우 확인
    for (var i = 0; i < 2; i++) {
      await tester.ensureVisible(
        find.byKey(const Key('planner_toggle_theme_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('planner_toggle_theme_button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('데일리 플래너 간편 UX(+ 할 일 새 태그 자동 과목 등록, 1탭 색 변경, 시간 블록 추가·수정·삭제)를 360px 3종 테마에서 검증한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    await _goBottomTab(tester, '플래너');
    expect(tester.takeException(), isNull);

    // 1) '+ 할 일만 추가'에서 새 과목 태그 '물리' 입력 -> 정식 과목으로 자동 등록
    await tester.ensureVisible(find.text('+ 할 일만 추가'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ 할 일만 추가'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('daily_task_tag_field')),
      '물리',
    );
    await tester.enterText(
      find.byKey(const Key('daily_task_title_field')),
      '역학 문제 풀이',
    );
    await tester.ensureVisible(find.byKey(const Key('save_daily_task_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_daily_task_button')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final sessions = await PlannerStorage(preferences: prefs).loadSessions();
    expect(sessions.first.subjects.length, 1);
    final physicsSubject = sessions.first.subjects.first;
    expect(physicsSubject.name, '물리');
    expect(
      find.byKey(Key('tt_palette_subject_${physicsSubject.id}')),
      findsOneWidget,
    );

    // 2) 상단 '색 변경' 1탭 -> quick_color_5(로즈 핑크 #F9A8D4) 즉시 반영
    await tester.ensureVisible(find.byKey(const Key('tt_quick_color_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_quick_color_button')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('quick_color_5')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick_color_5')));
    await tester.pumpAndSettle();

    final updatedSessions =
        await PlannerStorage(preferences: prefs).loadSessions();
    expect(updatedSessions.first.subjects.first.colorIndex, 5);

    // 3) 상단 '+ 시간' 버튼 -> 1시간(tb_dur_60) 선택 -> 적용 -> 01시간 00분 반영 확인
    await tester.ensureVisible(
      find.byKey(const Key('tt_add_time_block_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_add_time_block_button')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('tb_dur_60')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tb_dur_60')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tb_save_button')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '01시간 00분',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_slot_info_text'))).data,
      '09:00~10:00 · 물리 (1시간)',
    );

    // 4) 선택 구간 배너 '수정' 탭 -> 1시간 30분(tb_dur_90) 변경
    await tester.ensureVisible(find.byKey(const Key('tt_slot_info_edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_slot_info_edit')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('tb_dur_90')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tb_dur_90')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tb_save_button')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '01시간 30분',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_slot_info_text'))).data,
      '09:00~10:30 · 물리 (1시간 30분)',
    );

    // 5) 선택 구간 배너 '삭제' 탭 -> 00시간 00분 초기화
    await tester.ensureVisible(find.byKey(const Key('tt_slot_info_delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_slot_info_delete')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '00시간 00분',
    );
    expect(find.byKey(const Key('tt_slot_info_badge')), findsNothing);

    // 6) 3종 테마(내츄럴 -> 화이트 -> 블랙) 무오버플로우 확인
    for (var i = 0; i < 2; i++) {
      await tester.ensureVisible(
        find.byKey(const Key('planner_toggle_theme_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('planner_toggle_theme_button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  test('StudyJourneyRange는 시작일(YYYY.MM.DD) 기준 365/366일 여정, 2026 / 2027 연도 표기 및 시작월 기준 12개월을 정확히 계산한다', () {
    // 1) 2026-12-16 시작 -> 2026.12.16 ~ 2027.12.15 (365일, '2026 / 2027')
    final decRange = studyJourneyRangeFor(DateTime(2026, 12, 16));
    expect(decRange.yearSpanTitle, '2026 / 2027');
    expect(decRange.periodLabel, '2026.12.16 ~ 2027.12.15');
    expect(decRange.totalDays, 365);
    expect(decRange.dayIndexForDate(DateTime(2026, 12, 16)), 1);
    // 2027-01-17은 16일(12/16~12/31) + 17일(1/1~1/17) = 33일차
    expect(decRange.dayIndexForDate(DateTime(2027, 1, 17)), 33);
    expect(decRange.dayIndexForDate(DateTime(2027, 12, 15)), 365);
    expect(decRange.dayIndexForDate(DateTime(2027, 12, 16)), isNull);
    expect(
      journeyCycleIndexForDate(DateTime(2026, 12, 16), DateTime(2027, 1, 17)),
      0,
    );

    final decCounts = computeMonthlyStudyCountsForRange(
      range: decRange,
      recordedDays: <int>{1, 2, 33},
    );
    expect(decCounts.length, 12);
    expect(
      decCounts.map((c) => c.month).toList(),
      <int>[12, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
    );
    expect(
      decCounts.fold<int>(0, (sum, item) => sum + item.totalDays),
      365,
    );
    expect(decCounts.first.recordedDays, 2); // 12월 16, 17일
    expect(decCounts[1].recordedDays, 1); // 1월 17일

    // 2) 2026-01-01 시작 -> '2026'
    final janRange = studyJourneyRangeFor(DateTime(2026, 1, 1));
    expect(janRange.yearSpanTitle, '2026');
    expect(janRange.totalDays, 365);

    // 3) 윤년 2/29 포함 여정 -> 366일
    final leapRange = studyJourneyRangeFor(DateTime(2023, 12, 16));
    expect(leapRange.yearSpanTitle, '2023 / 2024');
    expect(leapRange.totalDays, 366);
  });

  testWidgets('2026년 12월 16일 시작해 2027년 1월 17일에 조회해도 끊김 없이 2026 / 2027로 이어지고 따뜻한 피치·샌드 내츄럴 테마를 표시한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final crossYearFocus = <String, int>{
      for (var d = 16; d <= 31; d++) focusDateKey(DateTime(2026, 12, d)): 1800,
      for (var d = 1; d <= 17; d++) focusDateKey(DateTime(2027, 1, d)): 2400,
    };
    SharedPreferences.setMockInitialValues(<String, Object>{
      PlannerStorage.dailyFocusSecondsKey: jsonEncode(crossYearFocus),
    });

    DateTime jan2027Clock() => DateTime(2027, 1, 17, 14, 0, 0);

    await tester.pumpWidget(
      Grade5PlannerApp(enableMobileAds: false, clock: jan2027Clock),
    );
    await tester.pumpAndSettle();

    // 기본 내츄럴 모드: 따뜻한 피치·샌드 종이(#E7C7AD) + 에스프레소(#2B211B)
    final palette = AppPalette.of(
      tester.element(find.byKey(const Key('today_focus_time'))),
    );
    expect(palette.mode, AppThemeMode.natural);
    expect(palette.background, const Color(0xFFE7C7AD));
    expect(palette.primary, const Color(0xFF2B211B));

    // 통계 탭 진입 -> 12/16~1/17 연속 33일 + '2026 / 2027' 표기 확인
    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_journey_year_title'))).data,
      '2026 / 2027',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_journey_period_text'))).data,
      '2026.12.16 ~ 2027.12.15',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_ring_big_count'))).data,
      '33',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_ring_count_text'))).data,
      '365일 중 33일 기록',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('rgb_longest_streak_text'))).data,
      '연속 33일',
    );
    expect(find.byKey(const Key('rgb_pick_start_date_button')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('DailyPlannerPage focusSlots는 목표(slotSubjects)와 분리 저장되고 달성·미달성·계획외 순공 지표를 정확히 계산한다', () {
    // 1) 기존 JSON(focusSlots 미포함) 하위호환 파싱
    final legacy = DailyPlannerPage.fromJson(<String, dynamic>{
      'dateKey': '2026-12-16',
      'quote': '꾸준히',
      'slotSubjects': <String, String>{'18': 'math', '19': 'math'},
    });
    expect(legacy.slotSubjects, <int, String>{18: 'math', 19: 'math'});
    expect(legacy.focusSlots, isEmpty);
    expect(legacy.plannedMinutes, 20);
    expect(legacy.focusSlotMinutes, 0);

    // 2) 목표 09:00~10:00 (18~23, 60분) + 순공 09:30~10:30 (21~26, 60분)
    final page = const DailyPlannerPage(dateKey: '2026-12-16')
        .paintLinearRange(18, 23, 'math')
        .addFocusSlots(<int>[21, 22, 23, 24, 25, 26], 'math');
    expect(page.plannedMinutes, 60);
    expect(page.focusSlotMinutes, 60);
    expect(page.matchedSlotsCount, 3); // 21, 22, 23
    expect(page.plannedOnlySlotsCount, 3); // 18, 19, 20
    expect(page.extraFocusSlotsCount, 3); // 24, 25, 26
    expect(page.matchedMinutes, 30);
    expect(page.plannedOnlyMinutes, 30);
    expect(page.extraFocusMinutes, 30);
    expect(page.planAdherencePercent, 50);

    // 3) JSON 왕복 직렬화
    final restored = DailyPlannerPage.fromJson(page.toJson());
    expect(restored.slotSubjects, page.slotSubjects);
    expect(restored.focusSlots, page.focusSlots);
    expect(restored.matchedMinutes, 30);
    expect(restored.plannedOnlyMinutes, 30);
    expect(restored.extraFocusMinutes, 30);
  });

  testWidgets('Daily·Focus·Annual 3탭 구조와 목표 vs 타이머 순공(사선 Stipple) 비교 화면을 360px 3종 테마에서 검증한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    var fakeNow = DateTime(2026, 12, 16, 9, 30, 0);
    DateTime clock() => fakeNow;

    await tester.pumpWidget(
      Grade5PlannerApp(enableMobileAds: false, clock: clock),
    );
    await tester.pumpAndSettle();

    // 1) 순공 탭에서 수학Ⅱ 과목 추가 및 09:30~10:30 (60분) 순공 타이머 측정
    await tester.ensureVisible(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_subject_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('subject_name_field')), '수학Ⅱ');
    await tester.ensureVisible(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save_subject_button')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final mathId =
        (await PlannerStorage(preferences: prefs).loadSessions()).first.subjects.first.id;
    await tester.ensureVisible(find.byKey(Key('start_focus_$mathId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('start_focus_$mathId')));
    await tester.pumpAndSettle();

    fakeNow = DateTime(2026, 12, 16, 10, 30, 0);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('focus_finish_save_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('focus_complete_confirm_button')));
    await tester.pumpAndSettle();

    // 2) 플래너 탭 진입 -> Daily · Focus · Annual 세그먼트 및 깔끔한 Daily 시트 확인
    await _goBottomTab(tester, '플래너');
    expect(find.text('Daily'), findsOneWidget);
    expect(find.text('Focus'), findsOneWidget);
    expect(find.text('Annual'), findsOneWidget);
    expect(find.byKey(const Key('weekly_strip_navigator')), findsNothing);
    expect(find.byKey(const Key('edit_quote_button')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '00시간 00분',
    );

    // 3) Daily에서 +시간 버튼으로 목표 09:00~10:00 (60분) 등록
    await tester.ensureVisible(
      find.byKey(const Key('tt_add_time_block_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tt_add_time_block_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('tb_dur_60')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tb_dur_60')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tb_save_button')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('timetable_total_time'))).data,
      '01시간 00분',
    );

    // 4) Focus 탭 전환 -> W51 주간 카드, 목표 vs 실제 순공, 다짐 버튼 및 차이(30분/30분/30분) 확인
    await _goPlannerSubTab(tester, const Key('planner_tab_focus'));
    expect(find.byKey(const Key('weekly_strip_navigator')), findsOneWidget);
    expect(find.byKey(const Key('focus_comparison_card')), findsOneWidget);
    expect(find.byKey(const Key('edit_quote_button')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_tab_planned_time'))).data,
      '01시간 00분',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('focus_tab_actual_focus_time')))
          .data,
      '01시간 00분',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_diff_matched_text'))).data,
      '30분',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_diff_missed_text'))).data,
      '30분',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_diff_extra_text'))).data,
      '30분',
    );
    expect(find.text('계획 달성 (50%)'), findsOneWidget);

    // 5) 읽기 전용 Stipple 타임테이블 3가지 구간(미달성 목표 · 계획 달성 · 계획 외 순공) 탭 확인
    final gridFinder = find.byKey(const Key('focus_comparison_grid_surface'));
    await tester.ensureVisible(gridFinder);
    await tester.pumpAndSettle();
    Offset slotCenter(int row, int col) {
      final topLeft = tester.getTopLeft(gridFinder);
      final size = tester.getSize(gridFinder);
      final colWidth = (size.width - 22.0) / 6.0;
      return topLeft +
          Offset(22.0 + (col + 0.5) * colWidth, (row + 0.5) * 26.0);
    }

    // 09:10 -> 미달성 목표 (09:00~09:30)
    await tester.tapAt(slotCenter(3, 1));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_compare_info_text'))).data,
      '09:00~09:30 · 미달성 목표 · 수학Ⅱ (30분)',
    );

    // 09:40 -> 계획 달성 (09:30~10:00)
    await tester.tapAt(slotCenter(3, 4));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_compare_info_text'))).data,
      '09:30~10:00 · 계획 달성 · 수학Ⅱ (30분)',
    );

    // 10:10 -> 계획 외 순공 (10:00~10:30)
    await tester.tapAt(slotCenter(4, 1));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_compare_info_text'))).data,
      '10:00~10:30 · 계획 외 순공 · 수학Ⅱ (30분)',
    );

    // 6) Focus 탭 3종 테마(내츄럴 -> 화이트 -> 블랙) 무오버플로우 검증
    for (var i = 0; i < 2; i++) {
      await tester.ensureVisible(
        find.byKey(const Key('planner_toggle_theme_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('planner_toggle_theme_button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  test('UserStudyProfile 직렬화 및 PlannerStorage 전체 JSON 백업/복원(예외 방어 포함)을 검증한다', () async {
    const profile = UserStudyProfile(
      track: StudyUserTrack.civilAndCert,
      goalExamPresetId: 'civil_service',
      onboardingCompleted: true,
      strictExitPause: false,
      keepScreenOn: true,
    );
    final restoredProfile = UserStudyProfile.fromJson(profile.toJson());
    expect(restoredProfile.track, StudyUserTrack.civilAndCert);
    expect(restoredProfile.goalExamPresetId, 'civil_service');
    expect(restoredProfile.onboardingCompleted, isTrue);
    expect(restoredProfile.strictExitPause, isFalse);

    final storageA = PlannerStorage();
    await storageA.saveUserStudyProfile(profile);
    await storageA.saveDailyGoalMinutes(360);
    await storageA.saveDailyFocusSeconds(const <String, int>{'2026-12-16': 1800});
    await storageA.saveDailyPlannerPages(<String, DailyPlannerPage>{
      '2026-12-16': const DailyPlannerPage(dateKey: '2026-12-16')
          .paintLinearRange(12, 14, 'subj_1')
          .addFocusSlots(<int>[12, 13, 14], 'subj_1'),
    });
    await storageA.saveSessions(<ExamSession>[
      ExamSession(
        id: 'session_b',
        examInfo: ExamInfo(title: '국가직 9급'),
        subjects: const <StudySubject>[
          StudySubject(id: 'subj_1', name: '행정학', credits: 4, targetGrade: 1),
        ],
      ),
    ]);
    await storageA.saveActiveSessionId('session_b');

    final exportedJson = await storageA.exportFullBackupJson(
      now: DateTime(2026, 12, 16, 21, 0),
    );

    // 빈 저장소에 복원
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final storageB = PlannerStorage();
    final result = await storageB.importFullBackupJson(exportedJson);
    expect(result.sessionCount, 1);
    expect(result.subjectCount, 1);
    expect(result.plannerDayCount, 1);
    expect(result.totalFocusSeconds, 1800);

    final loadedProfile = await storageB.loadUserStudyProfile();
    expect(loadedProfile.track, StudyUserTrack.civilAndCert);
    expect(loadedProfile.strictExitPause, isFalse);
    final loadedPages = await storageB.loadDailyPlannerPages();
    expect(loadedPages['2026-12-16']!.slotSubjects.length, 3);
    expect(loadedPages['2026-12-16']!.focusSlots.length, 3);
    expect(await storageB.loadDailyGoalMinutes(), 360);

    // 잘못된 JSON 입력 시 기존 데이터를 손상시키지 않고 FormatException 발생
    await expectLater(
      storageB.importFullBackupJson('{"not_valid": true}'),
      throwsA(isA<FormatException>()),
    );
    expect(await storageB.loadDailyGoalMinutes(), 360);
  });

  testWidgets('10초 맞춤 온보딩으로 트랙·시험·목표·기본 과목이 자동 세팅되고 재실행 시 생략된다 (360px)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const Grade5PlannerApp(enableMobileAds: false, enableOnboarding: true),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('onboarding_screen')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 1단계: 공시 · 전문직 · 자격증 선택 후 다음
    await tester.ensureVisible(
      find.byKey(const Key('onboarding_track_civilAndCert')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_track_civilAndCert')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_next_button')));
    await tester.pumpAndSettle();

    // 2단계: 공무원 + 8시간(480) + 기본 과목 유지 -> 시작하기
    await tester.ensureVisible(
      find.byKey(const Key('onboarding_preset_civil_service')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_preset_civil_service')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_complete_button')));
    await tester.pumpAndSettle();

    // 온보딩 종료 -> 순공 탭에 트랙 배지 및 자동 생성 기본 과목 확인
    expect(find.byKey(const Key('onboarding_screen')), findsNothing);
    expect(find.byKey(const Key('identity_status_bar')), findsOneWidget);
    expect(find.text('공시·자격증'), findsOneWidget);
    expect(find.text('전공 필수'), findsOneWidget);
    expect(find.text('기출 풀이'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 시험 탭 -> 공무원 시간표 연동 확인
    await _goBottomTab(tester, '시험');
    expect(find.textContaining('공무원'), findsWidgets);

    // 앱 재실행 시 온보딩이 다시 뜨지 않음
    await tester.pumpWidget(
      Grade5PlannerApp(
        key: UniqueKey(),
        enableMobileAds: false,
        enableOnboarding: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('onboarding_screen')), findsNothing);
  });

  testWidgets('순공 타이머의 화면 유지(Wakelock), 절전 연속 측정 모드, 순수 블랙 OLED 시계를 검증한다 (360px)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fakeWake = _FakeScreenWakeService();
    var fakeNow = DateTime(2026, 12, 16, 14, 0, 0);
    DateTime clock() => fakeNow;

    await tester.pumpWidget(
      Grade5PlannerApp(
        enableMobileAds: false,
        clock: clock,
        wakeService: fakeWake,
      ),
    );
    await tester.pumpAndSettle();

    // 자유 순공 타이머 시작 -> Wakelock ON 확인
    await tester.ensureVisible(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();
    expect(fakeWake.calls.last, isTrue);

    // 엄격 집중 -> 절전 측정 모드로 전환
    await tester.tap(find.byKey(const Key('focus_strict_mode_toggle')));
    await tester.pumpAndSettle();
    expect(find.text('절전 측정'), findsOneWidget);

    // 백그라운드(paused) 10분 경과 후 resumed -> 자동 일시정지 없이 00:10:00 유지
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    fakeNow = fakeNow.add(const Duration(minutes: 10));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('auto_paused_banner')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_timer_display'))).data,
      '00:10:00',
    );

    // 절전 블랙 OLED 책상 시계 진입 및 탭으로 복귀
    await tester.tap(find.byKey(const Key('focus_oled_clock_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('focus_oled_clock_surface')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_timer_display'))).data,
      '00:10:00',
    );
    await tester.tap(find.byKey(const Key('focus_oled_clock_surface')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('focus_oled_clock_surface')), findsNothing);

    // 종료 및 저장 -> Wakelock OFF 확인
    await tester.tap(find.byKey(const Key('focus_finish_save_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('focus_complete_confirm_button')));
    await tester.pumpAndSettle();
    expect(fakeWake.lastEnabled, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('9:16 공부 인증샷 카드(3종 템플릿·비율 전환·복사) 및 설정·백업/복원 시트를 360px 3종 테마에서 검증한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    // 1) 상단 공유 아이콘 -> 9:16 인증샷 카드 시트 열기 & 템플릿/비율 전환
    await tester.tap(find.byKey(const Key('open_share_card_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('study_share_card_sheet')), findsOneWidget);
    expect(find.text('모두의 시험'), findsOneWidget);

    await tester.tap(find.byKey(const Key('share_tpl_daily')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('share_tpl_annual')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('share_ratio_feed')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('share_copy_text_button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 시트 닫기 및 스낵바 자동 소멸 대기
    await tester.ensureVisible(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // 2) 설정·백업 시트 열기 -> 백업 코드 복사 & 잘못된 JSON 복원 오류 표출 확인
    await tester.tap(find.byKey(const Key('open_settings_sheet_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('study_settings_backup_sheet')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('backup_copy_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('backup_copy_button')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('backup_restore_open_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('backup_restore_open_button')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('backup_restore_input')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('backup_restore_input')),
      '{"invalid": true}',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('backup_restore_confirm_button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('backup_restore_confirm_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('backup_restore_error')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 시트 닫고 3종 테마(내츄럴 -> 화이트 -> 블랙) 무오버플로우 확인
    await tester.ensureVisible(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const Key('toggle_theme_button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  test('동석차(중간석차) 계산·예외·직렬화, 목표 등급 역산 시뮬레이터, 월간 잔디 통계를 검증한다', () {
    // 1) 동석차(중간석차): 100명 중 10등, 동석차 2명 -> 중간석차 10.5등(10.5%) -> 2등급
    const tiedSubject = StudySubject(
      id: 'tied_math',
      name: '수학',
      credits: 4,
      targetGrade: 1,
      totalStudents: 100,
      myRank: 10,
      tiedCount: 2,
    );
    expect(tiedSubject.hasTiedRank, isTrue);
    expect(tiedSubject.midpointRank, closeTo(10.5, 0.0001));
    expect(tiedSubject.topPercentile, closeTo(10.5, 0.0001));
    expect(tiedSubject.estimatedGrade, 2);

    // 100명 중 9등, 동석차 3명 -> 중간석차 10.0등(10.0%) -> 1등급
    const borderOne = StudySubject(
      id: 'border_kor',
      name: '국어',
      credits: 4,
      targetGrade: 1,
      totalStudents: 100,
      myRank: 9,
      tiedCount: 3,
    );
    expect(borderOne.midpointRank, closeTo(10.0, 0.0001));
    expect(borderOne.estimatedGrade, 1);

    // JSON 직렬화 왕복
    final restored = StudySubject.fromJson(tiedSubject.toJson());
    expect(restored.tiedCount, 2);
    expect(restored.estimatedGrade, 2);

    // 예외 방어
    const invalidTie = StudySubject(
      id: 'bad_tie',
      name: '영어',
      credits: 3,
      targetGrade: 2,
      totalStudents: 100,
      myRank: 99,
      tiedCount: 3,
    );
    expect(invalidTie.rankValidationError, '석차와 동석차 합계가 수강자 수(100명)를 초과할 수 없어요');
    expect(invalidTie.estimatedGrade, isNull);

    // 2) 목표 등급 역산 시뮬레이터
    final emptySim = TargetGradeSimulation.calculate(
      summary: GradeSummary.fromSubjects(const <StudySubject>[]),
      targetAverage: 1.5,
      remainingSemesters: 2,
      creditsPerSemester: 20,
    );
    expect(emptySim.status, TargetGradeStatus.noBaseline);

    // 현재 8학점 평균 2.00 (weightedSum=16), 남은 2학기*12학점=24학점, 목표 1.50 -> (48-16)/24 = 1.333...
    final baseSummary = GradeSummary.fromSubjects(const <StudySubject>[
      StudySubject(
        id: 'a',
        name: '수학',
        credits: 4,
        targetGrade: 1,
        totalStudents: 100,
        myRank: 20, // 2등급
      ),
      StudySubject(
        id: 'b',
        name: '국어',
        credits: 4,
        targetGrade: 1,
        totalStudents: 100,
        myRank: 20, // 2등급
      ),
    ]);
    expect(baseSummary.weightedGradeSum, 16);
    final achievableSim = TargetGradeSimulation.calculate(
      summary: baseSummary,
      targetAverage: 1.5,
      remainingSemesters: 2,
      creditsPerSemester: 12,
    );
    expect(achievableSim.status, TargetGradeStatus.achievable);
    expect(achievableSim.requiredAverage, closeTo(32 / 24, 0.0001));

    // 목표 불가능 사례
    final highRankSummary = GradeSummary.fromSubjects(const <StudySubject>[
      StudySubject(
        id: 'c',
        name: '과학',
        credits: 20,
        targetGrade: 1,
        totalStudents: 100,
        myRank: 70, // 4등급 -> sum=80
      ),
    ]);
    final impossibleSim = TargetGradeSimulation.calculate(
      summary: highRankSummary,
      targetAverage: 1.2,
      remainingSemesters: 1,
      creditsPerSemester: 10,
    );
    expect(impossibleSim.status, TargetGradeStatus.impossible);
    expect(impossibleSim.bestPossibleAverage, closeTo(3.0, 0.0001));

    // 3) 월간 잔디 농도 단계 및 통계
    expect(MonthlyFocusStats.intensityLevel(0), 0);
    expect(MonthlyFocusStats.intensityLevel(1200), 1);
    expect(MonthlyFocusStats.intensityLevel(3600), 2);
    expect(MonthlyFocusStats.intensityLevel(10800), 3);
    expect(MonthlyFocusStats.intensityLevel(21600), 4);

    final monthlyStats = MonthlyFocusStats.compute(
      year: 2026,
      month: 12,
      dailyFocusSeconds: <String, int>{
        '2026-12-01': 1800,
        '2026-12-02': 7200,
        '2026-12-03': 14400,
        '2026-12-05': 25200,
      },
    );
    expect(monthlyStats.daysInMonth, 31);
    expect(monthlyStats.activeStudyDays, 4);
    expect(monthlyStats.longestMonthlyStreak, 3);
    expect(monthlyStats.totalFocusSeconds, 48600);
  });

  testWidgets('내신 계산기 동석차(중간석차)·목표 등급 시뮬레이터 및 월간 공부 잔디 달력을 360px 3종 테마에서 검증한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final now = DateTime(2026, 12, 16, 15, 0);
    SharedPreferences.setMockInitialValues(<String, Object>{
      PlannerStorage.sessionsKey: jsonEncode(<Map<String, dynamic>>[
        ExamSession(
          id: PlannerStorage.defaultSessionId,
          examInfo: ExamInfo(title: '1학년 2학기 기말'),
          schoolYear: 1,
          subjects: const <StudySubject>[
            StudySubject(
              id: 'math_hs',
              name: '수학',
              credits: 4,
              targetGrade: 1,
            ),
          ],
        ).toJson(),
      ]),
      PlannerStorage.dailyFocusSecondsKey: jsonEncode(<String, int>{
        '2026-12-10': 5400,
        '2026-12-15': 22000,
        '2026-12-16': 11000,
      }),
    });

    await tester.pumpWidget(
      Grade5PlannerApp(
        enableMobileAds: false,
        clock: () => now,
      ),
    );
    await tester.pumpAndSettle();

    // 1) Annual 탭 -> 월간 공부 잔디 달력 확인 및 날짜 선택 -> 플래너 이동
    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));
    expect(find.byKey(const Key('monthly_focus_heatmap_card')), findsOneWidget);
    expect(find.byKey(const Key('monthly_heatmap_month_label')), findsOneWidget);
    expect(find.text('2026년 12월'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('monthly_heatmap_day_2026-12-15')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('monthly_heatmap_day_2026-12-15')));
    await tester.pumpAndSettle();
    expect(find.textContaining('12월 15일'), findsWidgets);

    // 이전 달 이동 -> 11월 확인 후 다시 12월 복귀
    await tester.ensureVisible(
      find.byKey(const Key('monthly_heatmap_prev_month')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('monthly_heatmap_prev_month')));
    await tester.pumpAndSettle();
    expect(find.text('2026년 11월'), findsOneWidget);
    await tester.tap(find.byKey(const Key('monthly_heatmap_next_month')));
    await tester.pumpAndSettle();
    expect(find.text('2026년 12월'), findsOneWidget);

    // 3종 테마(내츄럴 -> 화이트 -> 블랙) 무오버플로우 확인
    for (var i = 0; i < 2; i++) {
      await tester.ensureVisible(
        find.byKey(const Key('planner_toggle_theme_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('planner_toggle_theme_button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // 2) 내신 계산기 -> 동석차 입력 및 목표 등급 시뮬레이터 인터랙션
    await _openCalculatorFromTimetable(tester, hsMode: true);
    expect(find.byKey(const Key('target_grade_simulator_card')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('tied_count_math_hs')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('total_students_math_hs')), '100');
    await tester.enterText(find.byKey(const Key('my_rank_math_hs')), '10');
    await tester.enterText(find.byKey(const Key('tied_count_math_hs')), '2');
    await tester.pumpAndSettle();

    expect(find.text('예상 2등급 · 상위 10.5%'), findsOneWidget);
    expect(find.byKey(const Key('subject_midpoint_rank_math_hs')), findsOneWidget);
    expect(find.text('동석차 2명 반영 · 중간석차 10.5등'), findsOneWidget);

    // 시뮬레이터 조작
    await tester.ensureVisible(find.byKey(const Key('sim_preset_15')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sim_preset_15')));
    await tester.tap(find.byKey(const Key('sim_semester_3')));
    await tester.tap(find.byKey(const Key('sim_credits_16')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sim_required_grade')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Android 앱 화면 고정(잠금) 및 집중 이탈 횟수·자리비움 리포트를 순공/시험 타이머에서 검증한다 (360px)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    var fakeNow = DateTime(2026, 12, 16, 16, 0, 0);
    DateTime clock() => fakeNow;

    // 1) Android 앱 고정 지원 환경: 순공 타이머 앱 잠금 ON + 이탈 카운터 + 자동 해제 검증
    final androidLock = _FakeFocusLockService(supported: true);
    await tester.pumpWidget(
      Grade5PlannerApp(
        enableMobileAds: false,
        clock: clock,
        focusLockService: androidLock,
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('focus_app_pin_toggle')), findsOneWidget);
    await tester.tap(find.byKey(const Key('focus_app_pin_toggle')));
    await tester.pumpAndSettle();
    expect(androidLock.startCalls, 1);
    expect(androidLock.pinned, isTrue);
    expect(find.byKey(const Key('focus_pin_active_badge')), findsOneWidget);

    // 엄격 집중 상태에서 앱 이탈 1회 (5초 자리비움)
    fakeNow = fakeNow.add(const Duration(seconds: 30));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    fakeNow = fakeNow.add(const Duration(seconds: 5));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('auto_paused_banner')), findsOneWidget);
    expect(find.byKey(const Key('focus_distraction_summary')), findsOneWidget);
    expect(find.textContaining('이탈 1회'), findsWidgets);
    expect(find.byKey(const Key('focus_integrity_label')), findsOneWidget);

    // 종료 및 저장 -> 앱 잠금 자동 해제 & 완료 리포트 배지 확인
    await tester.tap(find.byKey(const Key('focus_finish_save_button')));
    await tester.pumpAndSettle();
    expect(androidLock.stopCalls, 1);
    expect(androidLock.pinned, isFalse);
    expect(
      find.byKey(const Key('focus_complete_integrity_badge')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('focus_complete_confirm_button')));
    await tester.pumpAndSettle();

    // 2) 시험 타이머(수능): 앱 잠금 토글 및 이탈 횟수 배지 검증
    await _goBottomTab(tester, '시험');
    await tester.ensureVisible(
      find.byKey(const Key('csat_start_korean')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('csat_start_korean')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('csat_app_pin_toggle')), findsOneWidget);
    await tester.tap(find.byKey(const Key('csat_app_pin_toggle')));
    await tester.pumpAndSettle();
    expect(androidLock.pinned, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('csat_distraction_summary')), findsOneWidget);
    expect(find.text('시험 이탈 1회'), findsOneWidget);

    await tester.tap(find.byKey(const Key('csat_timer_close_button')));
    await tester.pumpAndSettle();
    expect(androidLock.pinned, isFalse);

    // 3) 웹/iOS 비지원 환경: 앱 잠금 탭 시 안내 다이얼로그 표출 확인
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final webLock = _FakeFocusLockService(supported: false);
    await tester.pumpWidget(
      Grade5PlannerApp(
        key: UniqueKey(),
        enableMobileAds: false,
        clock: clock,
        focusLockService: webLock,
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('focus_app_pin_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('focus_app_pin_info_dialog')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('에디토리얼 화이트·옵시디언 블랙·내츄럴·민트(#81E6A5) 4종 테마 및 설정 직접 선택·영속성을 360px에서 검증한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    // 1) 화이트(에디토리얼 오프화이트 + 차콜) · 블랙(옵시디언 + 웜아이보리) · 민트(#81E6A5) 토큰 검증
    expect(AppThemeMode.mint.previewSwatch, const Color(0xFF81E6A5));
    expect(AppPalette.light.primary, const Color(0xFF18181B));
    expect(AppPalette.dark.background, const Color(0xFF0E0F12));
    expect(AppPalette.dark.primary, const Color(0xFFEBEAE4));
    expect(AppPalette.mint.background, const Color(0xFF98EBB6));
    expect(AppPalette.mint.primary, const Color(0xFF123724));

    // 2) 설정 시트에서 4종 테마 중 민트 직접 선택
    await tester.tap(find.byKey(const Key('open_settings_sheet_button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('settings_theme_mint')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_theme_mint')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byIcon(Icons.close).first);
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    final mintPalette = AppPalette.of(
      tester.element(find.byKey(const Key('today_focus_time'))),
    );
    expect(mintPalette.mode, AppThemeMode.mint);
    expect(mintPalette.background, const Color(0xFF98EBB6));

    // 3) 민트 모드에서 4개 탭 360px 무오버플로우 & 재시작 후 민트 유지 확인
    for (final label in const <String>['순공', '시험', '플래너', '시간표']) {
      await _goBottomTab(tester, label);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(
      Grade5PlannerApp(key: UniqueKey(), enableMobileAds: false),
    );
    await tester.pumpAndSettle();
    expect(
      AppPalette.of(tester.element(find.byKey(const Key('today_focus_time'))))
          .mode,
      AppThemeMode.mint,
    );
  });

  testWidgets('1탭 공스타그램 인증 공유(히어로·타이머 완료·월간 잔디·투명 스티커·4색 카드·네이티브 공유 콜백)를 360px에서 검증한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    var fakeNow = DateTime(2026, 12, 16, 18, 0, 0);
    var shareCalls = 0;
    String? lastFileName;
    String? lastCaption;
    int? lastByteLength;

    Future<ShareCardOutcome> fakeSharer(
      Uint8List bytes, {
      required String fileName,
      required String caption,
    }) async {
      shareCalls += 1;
      lastFileName = fileName;
      lastCaption = caption;
      lastByteLength = bytes.length;
      return ShareCardOutcome.sharedNative;
    }

    await tester.pumpWidget(
      Grade5PlannerApp(
        enableMobileAds: false,
        clock: () => fakeNow,
        studyCardPngSharer: fakeSharer,
      ),
    );
    await tester.pumpAndSettle();

    // 1) 메인 히어로 카드 '인증 공유' 버튼으로 진입 -> 4종 템플릿 / 3종 형식 / 4종 색감 전환 & 공유
    await tester.ensureVisible(find.byKey(const Key('hero_share_card_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hero_share_card_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('study_share_card_sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('share_tpl_monthly')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('share_ratio_sticker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('share_theme_mint')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('share_theme_dark')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('share_save_png_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('share_save_png_button')));
    await tester.pump();
    for (var attempt = 0; attempt < 10; attempt++) {
      if (shareCalls > 0) {
        break;
      }
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      });
      await tester.pumpAndSettle();
    }

    expect(shareCalls, 1);
    expect(lastFileName, contains('monthlyGrass'));
    expect(lastCaption, contains('#공스타그램'));
    expect(lastByteLength, greaterThan(0));

    // 시트 닫기 및 스낵바 자동 소멸 대기
    await tester.ensureVisible(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // 2) 순공 타이머 종료 완료 다이얼로그 -> '오늘 공부 인증샷 1탭 공유' 버튼으로 바로 연결
    await tester.ensureVisible(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();

    fakeNow = fakeNow.add(const Duration(minutes: 2));
    await tester.tap(find.byKey(const Key('focus_finish_save_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('focus_complete_share_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('focus_complete_share_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('study_share_card_sheet')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('시험 시간 순공 통합/분리 모델·저장·백업 및 시간표 7일(월~일)·AM/PM 헬퍼를 검증한다', () async {
    // 1) UserStudyProfile.includeExamInFocus 기본값 true 및 JSON 왕복
    const defaultProfile = UserStudyProfile();
    expect(defaultProfile.includeExamInFocus, isTrue);
    final splitProfile = defaultProfile.copyWith(includeExamInFocus: false);
    final restoredProfile = UserStudyProfile.fromJson(splitProfile.toJson());
    expect(restoredProfile.includeExamInFocus, isFalse);

    // 2) DailyPlannerPage.filterExamFocusSlots 비파괴 필터링
    final basePage = DailyPlannerPage(
      dateKey: '2026-12-20',
      slotSubjects: const <int, String>{18: 'sub_math'},
      focusSlots: const <int, String>{
        18: 'sub_math',
        24: 'csat_korean',
      },
    );
    final includedPage = basePage.filterExamFocusSlots(includeExam: true);
    expect(includedPage.focusSlots.length, 2);
    final excludedPage = basePage.filterExamFocusSlots(includeExam: false);
    expect(excludedPage.focusSlots.length, 1);
    expect(excludedPage.focusSlots.containsKey(18), isTrue);
    expect(excludedPage.focusSlots.containsKey(24), isFalse);
    expect(basePage.focusSlots.length, 2);

    // 3) PlannerStorage dailyExamSeconds 저장/복원 + JSON 전체 백업 왕복
    final prefs = await SharedPreferences.getInstance();
    final storage = PlannerStorage(preferences: prefs);
    await storage.saveDailyExamSeconds(const <String, int>{
      '2026-12-20': 120,
    });
    final loadedExam = await storage.loadDailyExamSeconds();
    expect(loadedExam['2026-12-20'], 120);

    final backupJson = await storage.exportFullBackupJson(
      now: DateTime(2026, 12, 20, 12, 0),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final freshPrefs = await SharedPreferences.getInstance();
    final freshStorage = PlannerStorage(preferences: freshPrefs);
    final restoreResult = await freshStorage.importFullBackupJson(backupJson);
    expect(restoreResult.exportedAt, isNotNull);
    final restoredExam = await freshStorage.loadDailyExamSeconds();
    expect(restoredExam['2026-12-20'], 120);

    // 4) AM/PM 포맷 헬퍼
    expect(formatHourAmPm(0), 'AM 12');
    expect(formatHourAmPm(9), 'AM 9');
    expect(formatHourAmPm(12), 'PM 12');
    expect(formatHourAmPm(13), 'PM 1');
    expect(formatHourAmPm(22), 'PM 10');
    expect(formatHourAmPm(24), 'AM 12');
    expect(formatMinuteOfDayAmPm(540), 'AM 9:00');
    expect(formatMinuteOfDayAmPm(770), 'PM 12:50');
    expect(formatMinuteOfDayAmPm(1320), 'PM 10:00');

    // 5) TimetableBellSettings showWeekend 7일 기본값 및 레거시 마이그레이션
    expect(TimetableBellSettings().showWeekend, isTrue);
    final legacySettings = TimetableBellSettings.fromJson(
      const <String, dynamic>{'showWeekend': false},
    );
    expect(legacySettings.showWeekend, isTrue);
    final v2Settings = TimetableBellSettings.fromJson(
      const <String, dynamic>{
        'showWeekend': false,
        'weekendDefaultVersion': 2,
      },
    );
    expect(v2Settings.showWeekend, isFalse);
  });

  testWidgets(
      'Focus 첫 화면 순서 및 시험 시간 순공 포함/분리 ON/OFF 토글을 360px 4테마에서 검증한다',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fixedNow = DateTime(2026, 12, 20, 10, 30);
    const todayKey = '2026-12-20';

    final prefs = await SharedPreferences.getInstance();
    final storage = PlannerStorage(preferences: prefs);
    await storage.saveDailyFocusSeconds(const <String, int>{todayKey: 60});
    await storage.saveDailyExamSeconds(const <String, int>{todayKey: 120});
    await storage.saveDailyPlannerPages(<String, DailyPlannerPage>{
      todayKey: DailyPlannerPage(
        dateKey: todayKey,
        focusSlots: const <int, String>{
          18: 'sub_self',
          24: 'csat_korean',
        },
      ),
    });

    await tester.pumpWidget(
      Grade5PlannerApp(
        enableMobileAds: false,
        clock: () => fixedNow,
      ),
    );
    await tester.pumpAndSettle();

    // 기본값 ON(시험 포함): 순공 탭 히어로 00:03:00
    expect(
      tester.widget<Text>(find.byKey(const Key('today_focus_time'))).data,
      '00:03:00',
    );
    expect(find.byKey(const Key('hero_separate_exam_time')), findsNothing);

    // 플래너 -> Focus 서브탭 이동: 첫 화면에 FocusComparisonCard가 WeeklyStripNavigator보다 위
    await _goPlannerSubTab(tester, const Key('planner_tab_focus'));
    final compareTop =
        tester.getTopLeft(find.byKey(const Key('focus_comparison_card'))).dy;
    final stripTop =
        tester.getTopLeft(find.byKey(const Key('weekly_strip_navigator'))).dy;
    expect(compareTop, lessThan(stripTop));
    expect(find.text('계획 달성'), findsOneWidget);
    expect(find.text('계획 외 순공'), findsAtLeastNWidgets(1));
    expect(
      tester.getBottomRight(find.byKey(const Key('focus_diff_extra_text'))).dy,
      lessThanOrEqualTo(640),
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('focus_tab_actual_focus_time')))
          .data,
      '00시간 03분',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_diff_extra_text'))).data,
      '20분',
    );
    expect(find.byKey(const Key('focus_separate_exam_row')), findsNothing);

    // 시험 분리 OFF 토글
    await tester.tap(find.byKey(const Key('focus_toggle_exam_in_focus')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('focus_tab_actual_focus_time')))
          .data,
      '00시간 01분',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('focus_diff_extra_text'))).data,
      '10분',
    );
    expect(find.byKey(const Key('focus_separate_exam_row')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('focus_separate_exam_row')),
        matching: find.textContaining('00:02:00'),
      ),
      findsOneWidget,
    );

    // 4개 테마 순회 무오버플로우 확인
    for (var i = 0; i < 4; i++) {
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('planner_toggle_theme_button')));
      await tester.pumpAndSettle();
    }

    // 순공 탭 반영 확인
    await _goBottomTab(tester, '순공');
    expect(
      tester.widget<Text>(find.byKey(const Key('today_focus_time'))).data,
      '00:01:00',
    );
    expect(find.byKey(const Key('hero_separate_exam_time')), findsOneWidget);

    // 시험 탭 스위치 동기화 확인
    await _goBottomTab(tester, '시험');
    await tester.ensureVisible(
      find.byKey(const Key('csat_include_exam_in_focus_switch')),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Switch>(
            find.byKey(const Key('csat_include_exam_in_focus_switch')),
          )
          .value,
      isFalse,
    );

    // 앱 재시작 후 영구 저장 확인
    await tester.pumpWidget(
      Grade5PlannerApp(
        key: UniqueKey(),
        enableMobileAds: false,
        clock: () => fixedNow,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('today_focus_time'))).data,
      '00:01:00',
    );
    expect(find.byKey(const Key('hero_separate_exam_time')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '시간표 월~일 7일 기본, AM/PM 시간 표기 및 한눈에 보기 압축 토글을 360px 4테마에서 검증한다',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final prefs = await SharedPreferences.getInstance();
    final storage = PlannerStorage(preferences: prefs);
    final seededStore = const WeeklyTimetableStore().upsertBlocks(
      <WeeklyTimetableBlock>[
        WeeklyTimetableBlock(
          id: 'wk_sat',
          dayOfWeek: 6,
          startMinute: 600,
          endMinute: 720,
          subjectName: '토요모의',
          colorIndex: 1,
        ),
        WeeklyTimetableBlock(
          id: 'wk_sun',
          dayOfWeek: 7,
          startMinute: 840,
          endMinute: 960,
          subjectName: '일요복습',
          colorIndex: 3,
        ),
      ],
    );
    await storage.saveWeeklyTimetable(seededStore);

    await tester.pumpWidget(
      const Grade5PlannerApp(enableMobileAds: false),
    );
    await tester.pumpAndSettle();
    await _goBottomTab(tester, '시간표');

    // 월~일 7일 헤더 및 요약 라벨 검증
    for (final day in const <String>['월', '화', '수', '목', '금', '토', '일']) {
      expect(
        find.descendant(
          of: find.byKey(const Key('weekly_timetable_grid')),
          matching: find.text(day),
        ),
        findsOneWidget,
      );
    }
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_grid_summary_label'))).data,
      '월~일 · AM 9 ~ PM 10',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_hour_label_9'))).data,
      'AM 9',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_hour_label_12'))).data,
      'PM 12',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_hour_label_13'))).data,
      'PM 1',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('tt_hour_label_21'))).data,
      'PM 9',
    );

    final normalHeight =
        tester.getSize(find.byKey(const Key('tt_grid_body_box'))).height;
    expect(find.byKey(const Key('tt_block_wk_sat')), findsOneWidget);
    expect(find.byKey(const Key('tt_block_wk_sun')), findsOneWidget);

    // 한눈에 보기 ON -> 높이 대폭 축소 & 뷰포트 내 수용 검증
    await tester.tap(find.byKey(const Key('tt_compact_view_button')));
    await tester.pumpAndSettle();
    final compactHeight =
        tester.getSize(find.byKey(const Key('tt_grid_body_box'))).height;
    expect(compactHeight, lessThan(normalHeight));
    expect(
      tester.getBottomRight(find.byKey(const Key('weekly_timetable_grid'))).dy,
      lessThanOrEqualTo(640),
    );
    expect(find.text('일반 뷰'), findsOneWidget);

    // 4개 테마 순회 무오버플로우 확인
    for (var i = 0; i < 4; i++) {
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('tt_toggle_theme_button')));
      await tester.pumpAndSettle();
    }
  });

  test('8·16·24 여백 시스템 토큰과 버튼 최소 높이(48)를 검증한다', () {
    expect(AppSpacing.innerGap, 8.0);
    expect(AppSpacing.buttonGap, 8.0);
    expect(AppSpacing.elementGap, 8.0);
    expect(AppSpacing.screenHorizontal, 16.0);
    expect(AppSpacing.cardPadding, 16.0);
    expect(AppSpacing.sectionGap, 24.0);
    expect(AppSpacing.buttonMinHeight, 48.0);
  });

  testWidgets(
      'AnimatedBottomNavBar(라벨 리빌·아이콘 모프), 48px+ 히어로 버튼, 8px 버튼 간격, 슬라이딩 세그먼트 및 도움말 툴팁을 360px 4테마에서 검증한다',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const Grade5PlannerApp(enableMobileAds: false),
    );
    await tester.pumpAndSettle();

    // 1) 초기 선택 탭('순공') 라벨만 하단 바에 노출(Label Reveal)
    final navFinder = find.byType(AnimatedBottomNavBar);
    expect(
      find.descendant(of: navFinder, matching: find.text('순공')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: navFinder, matching: find.text('시험')),
      findsNothing,
    );

    // 2) 히어로 주요 CTA 버튼 높이 >= 48px & 두 버튼 사이 간격 8px
    final startRect =
        tester.getRect(find.byKey(const Key('hero_quick_focus_button')));
    final shareRect =
        tester.getRect(find.byKey(const Key('hero_share_card_button')));
    expect(startRect.height, greaterThanOrEqualTo(48.0));
    expect(shareRect.height, greaterThanOrEqualTo(48.0));
    expect(shareRect.left - startRect.right, closeTo(8.0, 0.5));

    // 3) 하단 탭 전환 시 라벨 리빌 이동 및 4테마 무오버플로우
    for (final tab in const <(Key, String)>[
      (Key('nav_tab_exam'), '시험'),
      (Key('nav_tab_planner'), '플래너'),
      (Key('nav_tab_timetable'), '시간표'),
    ]) {
      await tester.tap(find.byKey(tab.$1));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: navFinder, matching: find.text(tab.$2)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }

    // 4) 플래너 Focus 서브탭 도움말 툴팁 & 4개 테마 순회 무오버플로우
    await _goPlannerSubTab(tester, const Key('planner_tab_focus'));
    expect(find.byKey(const Key('focus_help_tooltip_button')), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('planner_toggle_theme_button')));
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
      '월별/7일 막대 차트 인터랙티브 툴팁(전월·전일 대비)과 공부 기록 삭제 실행 취소 스낵바를 360px에서 검증한다',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fixedNow = DateTime(2026, 12, 20, 12, 0);
    final prefs = await SharedPreferences.getInstance();
    final storage = PlannerStorage(preferences: prefs);

    // 11월 1일, 12월 19일(1시간), 12월 20일(2시간) 시드
    await storage.saveJourneyStartDate(DateTime(2026, 1, 1));
    await storage.saveDailyFocusSeconds(const <String, int>{
      '2026-11-10': 1800,
      '2026-12-19': 3600,
      '2026-12-20': 7200,
    });
    await storage.saveStudyLogs(<StudyLogEntry>[
      StudyLogEntry(
        id: 'undo_log_1',
        sessionId: 'default_session',
        sessionTitle: '테스트 시험',
        subjectId: 'sub_1',
        subjectName: '수학',
        actionLabel: '집중',
        studyMinutes: 60,
        memo: '복원 테스트 메모',
        recordedAt: fixedNow,
      ),
    ]);

    await tester.pumpWidget(
      Grade5PlannerApp(
        enableMobileAds: false,
        clock: () => fixedNow,
      ),
    );
    await tester.pumpAndSettle();

    await _goPlannerSubTab(tester, const Key('planner_tab_stats'));

    // 1) 월별 막대 차트 툴팁 (전월 대비)
    final bar12 = find.byKey(const Key('monthly_bar_12'));
    await tester.ensureVisible(bar12);
    await tester.pumpAndSettle();
    await tester.tap(bar12);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('monthly_bar_tooltip')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('monthly_bar_tooltip')),
        matching: find.textContaining('전월 대비'),
      ),
      findsOneWidget,
    );

    // 2) 최근 7일 막대 차트 툴팁 (전일 대비)
    final barToday = find.byKey(const Key('stats_7day_bar_6'));
    await tester.ensureVisible(barToday);
    await tester.pumpAndSettle();
    await tester.tap(barToday);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('stats_7day_tooltip')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('stats_7day_tooltip')),
        matching: find.textContaining('전일 대비'),
      ),
      findsOneWidget,
    );

    // 3) 공부 기록 삭제(전체 기록 시트) -> 닫기 -> 플로팅 스낵바 '실행 취소' -> 복원 확인
    final viewAllBtn = find.byKey(const Key('view_all_logs_button'));
    await tester.ensureVisible(viewAllBtn);
    await tester.pumpAndSettle();
    await tester.tap(viewAllBtn);
    await tester.pumpAndSettle();

    final deleteBtn = find.byTooltip('기록 삭제').first;
    await tester.ensureVisible(deleteBtn);
    await tester.pumpAndSettle();
    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.text('공부 기록을 삭제했어요'), findsOneWidget);
    expect(find.text('실행 취소'), findsOneWidget);
    await tester.tap(find.text('실행 취소'));
    await tester.pumpAndSettle();

    expect(find.textContaining('복원 테스트 메모'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Lazy IndexedStack 탭 유지 및 PressableScale 스크롤 드래그 자동 취소를 검증한다', (
    WidgetTester tester,
  ) async {
    // 1) AppShell Lazy IndexedStack: 방문 전 미생성, 방문 후 상태 유지
    await tester.pumpWidget(const Grade5PlannerApp(enableMobileAds: false));
    await tester.pumpAndSettle();

    expect(find.byType(IndexedStack), findsOneWidget);
    expect(
      find.byKey(const Key('weekly_timetable_grid'), skipOffstage: false),
      findsNothing,
    );

    await _goBottomTab(tester, '시간표');
    expect(find.byKey(const Key('weekly_timetable_grid')), findsOneWidget);

    await _goBottomTab(tester, '순공');
    expect(
      find.byKey(const Key('weekly_timetable_grid'), skipOffstage: false),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    // 2) PressableScale: 터치 다운 시 축소, 8px 초과 드래그 시 즉시 1.0 복귀
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: PressableScale(
              pressedScale: 0.90,
              child: SizedBox(width: 120, height: 48),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PressableScale)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
      0.90,
    );

    await gesture.moveBy(const Offset(0, 20));
    await tester.pump(const Duration(milliseconds: 20));
    expect(
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
      1.0,
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('스크린샷 감지 시 중복 없이 다크 공유하기 시트가 열리고 6개 과목 전체를 렌더링한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fixedNow = DateTime(2026, 12, 21, 9, 0);
    final prefs = await SharedPreferences.getInstance();
    final storage = PlannerStorage(preferences: prefs);
    final subjects = <StudySubject>[
      for (var i = 0; i < 6; i++)
        StudySubject(
          id: 'cap_sub_$i',
          name: '캡처과목${i + 1}',
          credits: 3,
          targetGrade: 1,
          colorIndex: i,
          focusSeconds: (6 - i) * 1800,
        ),
    ];
    await storage.saveSessions(<ExamSession>[
      ExamSession(
        id: PlannerStorage.defaultSessionId,
        examInfo: ExamInfo(title: '수능 대비', examDate: DateTime(2027, 11, 18)),
        subjects: subjects,
      ),
    ]);
    await storage.saveDailyFocusSeconds(const <String, int>{
      '2026-12-21': 18000,
    });

    final fakeListener = _FakeScreenshotListenerService();
    addTearDown(fakeListener.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.natural,
        home: AppShell(
          storage: storage,
          enableMobileAds: false,
          clock: () => fixedNow,
          screenshotListener: fakeListener,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 스크린샷 이벤트 발생 -> 자동 팝업
    fakeListener.emit();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pure_study_screenshot_sheet')), findsOneWidget);
    expect(find.text('공유하기'), findsOneWidget);
    expect(find.textContaining('스크린샷 감지'), findsOneWidget);

    for (var i = 0; i < 6; i++) {
      expect(
        find.descendant(
          of: find.byKey(const Key('pure_study_full_capture_canvas')),
          matching: find.text('캡처과목${i + 1}'),
        ),
        findsOneWidget,
      );
    }

    expect(find.byKey(const Key('quick_share_system_button')), findsOneWidget);
    expect(find.byKey(const Key('quick_share_save_button')), findsOneWidget);
    expect(
      find.byKey(const Key('quick_share_instagram_story_button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('quick_share_templates_button')),
      findsOneWidget,
    );

    // 시트가 열린 상태에서 연속 스크린샷 이벤트가 와도 중복 시트가 쌓이지 않는다
    fakeListener.emit();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pure_study_screenshot_sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('screenshot_share_close_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pure_study_screenshot_sheet')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('전체 캡처 버튼으로 순공 전체 PNG를 추출하고 인스타 스토리·이미지 저장 및 카드 편집 전환을 검증한다', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fixedNow = DateTime(2026, 12, 21, 9, 0);
    final prefs = await SharedPreferences.getInstance();
    final storage = PlannerStorage(preferences: prefs);
    await storage.saveSessions(<ExamSession>[
      ExamSession(
        id: PlannerStorage.defaultSessionId,
        examInfo: ExamInfo(title: '기말 대비', examDate: DateTime(2027, 1, 10)),
        subjects: const <StudySubject>[
          StudySubject(
            id: 's1',
            name: '국어',
            credits: 4,
            targetGrade: 1,
            colorIndex: 0,
            focusSeconds: 3600,
          ),
          StudySubject(
            id: 's2',
            name: '수학',
            credits: 4,
            targetGrade: 1,
            colorIndex: 1,
            focusSeconds: 5400,
          ),
        ],
      ),
    ]);
    await storage.saveDailyFocusSeconds(const <String, int>{
      '2026-12-21': 9000,
    });

    final capturedBytes = <Uint8List>[];
    Future<ShareCardOutcome> fakeSharer(
      Uint8List bytes, {
      required String fileName,
      required String caption,
    }) async {
      capturedBytes.add(bytes);
      return ShareCardOutcome.sharedInstagramStory;
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.natural,
        home: AppShell(
          storage: storage,
          enableMobileAds: false,
          clock: () => fixedNow,
          studyCardPngSharer: fakeSharer,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1) 히어로 카드의 '전체 캡처' 버튼 -> 다크 공유하기 시트 열기
    await tester.tap(find.byKey(const Key('open_full_capture_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pure_study_screenshot_sheet')), findsOneWidget);

    // 2) Instagram 스토리 공유 버튼 탭 -> 실제 PNG 헤더 검증
    await tester.tap(find.byKey(const Key('quick_share_instagram_story_button')));
    await tester.pump();
    for (var attempt = 0; attempt < 15; attempt++) {
      if (capturedBytes.isNotEmpty) {
        break;
      }
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      });
      await tester.pumpAndSettle();
    }
    expect(capturedBytes.length, 1);
    expect(capturedBytes.first.length, greaterThan(100));
    expect(
      capturedBytes.first.sublist(0, 4),
      equals(<int>[0x89, 0x50, 0x4E, 0x47]),
    );

    // 3) 이미지 저장 버튼 탭 -> PNG 재추출 검증
    await tester.tap(find.byKey(const Key('quick_share_save_button')));
    await tester.pump();
    for (var attempt = 0; attempt < 15; attempt++) {
      if (capturedBytes.length >= 2) {
        break;
      }
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      });
      await tester.pumpAndSettle();
    }
    expect(capturedBytes.length, 2);

    // 4) '카드 편집' 버튼 탭 -> 기존 9:16 카드 스튜디오로 전환
    await tester.tap(find.byKey(const Key('quick_share_templates_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('study_share_card_sheet')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('iOS/미지원 환경에서 자동 방해금지 10초 설정 가이드 시트가 시험 탭과 순공 타이머에서 정상 열린다 (360px)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fakeDnd = _FakeDndService(DndAvailability.unsupported);
    await tester.pumpWidget(
      Grade5PlannerApp(enableMobileAds: false, dndService: fakeDnd),
    );
    await tester.pumpAndSettle();

    // 1) 시험 탭 설정 카드의 iOS 가이드 버튼
    await _goBottomTab(tester, '시험');
    final csatGuideBtn = find.byKey(const Key('csat_ios_dnd_guide_button'));
    await tester.ensureVisible(csatGuideBtn);
    await tester.pumpAndSettle();
    await tester.tap(csatGuideBtn);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ios_dnd_guide_sheet')), findsOneWidget);
    expect(find.text('아이폰(iOS) 자동 방해금지 10초 설정'), findsOneWidget);
    expect(find.textContaining('단축어'), findsWidgets);
    expect(find.textContaining('즉시 실행'), findsOneWidget);
    expect(find.textContaining('집중 모드 설정'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('ios_dnd_guide_confirm_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ios_dnd_guide_confirm_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ios_dnd_guide_sheet')), findsNothing);

    // 2) 순공 타이머 상단 배너의 iOS 가이드 버튼
    await _goBottomTab(tester, '순공');
    await tester.ensureVisible(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hero_quick_focus_button')));
    await tester.pumpAndSettle();

    final focusGuideBtn = find.byKey(const Key('focus_ios_dnd_guide_button'));
    expect(focusGuideBtn, findsOneWidget);
    await tester.tap(focusGuideBtn);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ios_dnd_guide_sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('ios_dnd_guide_close_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ios_dnd_guide_sheet')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _FakeScreenshotListenerService implements ScreenshotListenerService {
  final StreamController<void> _controller = StreamController<void>.broadcast();

  void emit() => _controller.add(null);

  @override
  Stream<void> get onScreenshot => _controller.stream;

  @override
  void dispose() {
    _controller.close();
  }
}

class _FakeFocusLockService implements FocusLockService {
  _FakeFocusLockService({required this.supported});

  final bool supported;
  bool pinned = false;
  int startCalls = 0;
  int stopCalls = 0;

  @override
  Future<bool> isPinningSupported() async => supported;

  @override
  Future<bool> isPinned() async => pinned;

  @override
  Future<bool> startPinning() async {
    startCalls += 1;
    if (!supported) return false;
    pinned = true;
    return true;
  }

  @override
  Future<bool> stopPinning() async {
    stopCalls += 1;
    pinned = false;
    return true;
  }
}

class _FakeScreenWakeService implements ScreenWakeService {
  final List<bool> calls = <bool>[];
  bool lastEnabled = false;

  @override
  Future<void> setKeepScreenOn(bool enabled) async {
    calls.add(enabled);
    lastEnabled = enabled;
  }
}

class _FakeTimetableImagePicker implements TimetableImagePicker {
  _FakeTimetableImagePicker(this._images);

  final List<String> _images;
  int _index = 0;

  @override
  Future<String?> pickImageBase64() async {
    if (_images.isEmpty) return null;
    final picked = _images[_index % _images.length];
    _index++;
    return picked;
  }
}

class _FakeDndService implements DndService {
  _FakeDndService(this.availability);

  DndAvailability availability;
  bool isDndActive = false;
  int enableCalls = 0;
  int restoreCalls = 0;
  int openSettingsCalls = 0;

  @override
  Future<DndAvailability> getAvailability() async => availability;

  @override
  Future<bool> enableDnd() async {
    enableCalls += 1;
    if (availability != DndAvailability.granted) {
      return false;
    }
    isDndActive = true;
    return true;
  }

  @override
  Future<bool> restoreDnd() async {
    restoreCalls += 1;
    final wasActive = isDndActive;
    isDndActive = false;
    return wasActive;
  }

  @override
  Future<bool> openPolicyAccessSettings() async {
    openSettingsCalls += 1;
    return true;
  }
}

Future<void> _goBottomTab(WidgetTester tester, String label) async {
  final Key tabKey;
  switch (label) {
    case '순공':
      tabKey = const Key('nav_tab_focus');
      break;
    case '시험':
      tabKey = const Key('nav_tab_exam');
      break;
    case '플래너':
      tabKey = const Key('nav_tab_planner');
      break;
    case '시간표':
      tabKey = const Key('nav_tab_timetable');
      break;
    default:
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      return;
  }
  await tester.tap(find.byKey(tabKey));
  await tester.pumpAndSettle();
}

Future<void> _goPlannerSubTab(WidgetTester tester, Key subTabKey) async {
  await _goBottomTab(tester, '플래너');
  await tester.ensureVisible(find.byKey(subTabKey));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(subTabKey));
  await tester.pumpAndSettle();
}

Future<void> _openCalculatorFromTimetable(
  WidgetTester tester, {
  required bool hsMode,
}) async {
  await _goBottomTab(tester, '시간표');
  final modeKey = Key(hsMode ? 'tt_gpa_mode_hs' : 'tt_gpa_mode_univ');
  await tester.ensureVisible(find.byKey(modeKey));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(modeKey));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const Key('tt_open_calculator_button')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('tt_open_calculator_button')));
  await tester.pumpAndSettle();
}

Future<void> _openTimetableListSheet(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('tt_open_list_button')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('tt_open_list_button')));
  await tester.pumpAndSettle();
}

Future<void> _openTimetableSettingsSheet(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('tt_settings_button')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('tt_settings_button')));
  await tester.pumpAndSettle();
}

Future<void> _openTimetableActionsSheet(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('tt_actions_button')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('tt_actions_button')));
  await tester.pumpAndSettle();
}
