import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/planner_storage.dart';
import '../../models/user_study_profile.dart';
import '../../services/timetable_exporter.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_tokens.dart';
import '../../utils/focus_time_formatter.dart';

/// 학습 트랙 변경 · 타이머 집중 옵션(엄격/절전/화면유지) · JSON 전체 백업/복원 바텀시트를 연다.
Future<void> showStudySettingsBackupSheet(
  BuildContext context, {
  required UserStudyProfile profile,
  required int subjectCount,
  required int plannerDayCount,
  required int focusDayCount,
  required int totalFocusSeconds,
  AppThemeMode themeMode = AppThemeMode.natural,
  ValueChanged<AppThemeMode>? onSelectThemeMode,
  required VoidCallback onReopenOnboarding,
  required Future<void> Function(bool strict) onToggleStrictExitPause,
  required Future<void> Function(bool keepOn) onToggleKeepScreenOn,
  required Future<String> Function() onExportBackupJson,
  required Future<BackupRestoreResult> Function(String rawJson)
      onImportBackupJson,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _StudySettingsBackupSheet(
      profile: profile,
      subjectCount: subjectCount,
      plannerDayCount: plannerDayCount,
      focusDayCount: focusDayCount,
      totalFocusSeconds: totalFocusSeconds,
      themeMode: themeMode,
      onSelectThemeMode: onSelectThemeMode,
      onReopenOnboarding: onReopenOnboarding,
      onToggleStrictExitPause: onToggleStrictExitPause,
      onToggleKeepScreenOn: onToggleKeepScreenOn,
      onExportBackupJson: onExportBackupJson,
      onImportBackupJson: onImportBackupJson,
    ),
  );
}

class _StudySettingsBackupSheet extends StatefulWidget {
  const _StudySettingsBackupSheet({
    required this.profile,
    required this.subjectCount,
    required this.plannerDayCount,
    required this.focusDayCount,
    required this.totalFocusSeconds,
    required this.themeMode,
    this.onSelectThemeMode,
    required this.onReopenOnboarding,
    required this.onToggleStrictExitPause,
    required this.onToggleKeepScreenOn,
    required this.onExportBackupJson,
    required this.onImportBackupJson,
  });

  final UserStudyProfile profile;
  final int subjectCount;
  final int plannerDayCount;
  final int focusDayCount;
  final int totalFocusSeconds;
  final AppThemeMode themeMode;
  final ValueChanged<AppThemeMode>? onSelectThemeMode;
  final VoidCallback onReopenOnboarding;
  final Future<void> Function(bool strict) onToggleStrictExitPause;
  final Future<void> Function(bool keepOn) onToggleKeepScreenOn;
  final Future<String> Function() onExportBackupJson;
  final Future<BackupRestoreResult> Function(String rawJson) onImportBackupJson;

  @override
  State<_StudySettingsBackupSheet> createState() =>
      _StudySettingsBackupSheetState();
}

class _StudySettingsBackupSheetState extends State<_StudySettingsBackupSheet> {
  late AppThemeMode _themeMode;
  late bool _strictExitPause;
  late bool _keepScreenOn;
  DateTime? _lastBackupAt;
  bool _showRestoreEditor = false;
  bool _isBusy = false;
  String? _statusMessage;
  String? _restoreError;
  final TextEditingController _restoreController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _themeMode = widget.themeMode;
    _strictExitPause = widget.profile.strictExitPause;
    _keepScreenOn = widget.profile.keepScreenOn;
    _lastBackupAt = widget.profile.lastBackupAt;
  }

  @override
  void dispose() {
    _restoreController.dispose();
    super.dispose();
  }

  String _formatDateTime(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}.$m.$d $hh:$mm';
  }

  Future<void> _downloadBackupFile() async {
    if (_isBusy) return;
    HapticFeedback.lightImpact();
    setState(() {
      _isBusy = true;
      _statusMessage = null;
      _restoreError = null;
    });
    try {
      final jsonStr = await widget.onExportBackupJson();
      final now = DateTime.now();
      final dateKey = focusDateKey(now);
      final downloaded = await downloadJsonText(
        jsonStr,
        'modu_exam_backup_$dateKey.json',
      );
      if (!downloaded) {
        try {
          await Clipboard.setData(
            ClipboardData(text: jsonStr),
          ).timeout(const Duration(milliseconds: 250));
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _lastBackupAt = now;
        _statusMessage = downloaded
            ? 'JSON 백업 파일이 다운로드되었어요!'
            : '백업 JSON 코드를 클립보드에 복사했어요! 안전한 메모장/드라이브에 붙여넣어 보관하세요.';
      });
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _copyBackupCode() async {
    if (_isBusy) return;
    HapticFeedback.lightImpact();
    setState(() {
      _isBusy = true;
      _statusMessage = null;
      _restoreError = null;
    });
    try {
      final jsonStr = await widget.onExportBackupJson();
      try {
        await Clipboard.setData(
          ClipboardData(text: jsonStr),
        ).timeout(const Duration(milliseconds: 250));
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _lastBackupAt = DateTime.now();
        _statusMessage = '백업 JSON 코드를 클립보드에 복사했어요!';
      });
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _pasteFromClipboard() async {
    HapticFeedback.selectionClick();
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (!mounted) return;
    if (text != null && text.trim().isNotEmpty) {
      setState(() {
        _restoreController.text = text;
        _restoreError = null;
      });
    }
  }

  Future<void> _applyRestore() async {
    if (_isBusy) return;
    HapticFeedback.lightImpact();
    setState(() {
      _isBusy = true;
      _restoreError = null;
      _statusMessage = null;
    });
    try {
      final result = await widget.onImportBackupJson(_restoreController.text);
      if (!mounted) return;
      final navigator = Navigator.of(context);
      final messenger = ScaffoldMessenger.maybeOf(context);
      navigator.pop();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            '기록 복원 완료! 과목 ${result.subjectCount}개 · 플래너 ${result.plannerDayCount}일 · 순공 ${formatFocusKoreanDuration(result.totalFocusSeconds)}',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _restoreError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _restoreError = '백업 데이터를 복원하는 중 오류가 발생했습니다.';
      });
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final backupLabel = _lastBackupAt != null
        ? '마지막 백업: ${_formatDateTime(_lastBackupAt!)}'
        : '아직 백업하지 않았어요 (기기 변경 전 백업 권장)';

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        key: const Key('study_settings_backup_sheet'),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '맞춤 설정 · 기록 백업',
                      style: AppTextStyles.title(context),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: palette.textSecondary),
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // 1. 맞춤 공부 트랙
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(color: palette.border, width: 1),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '내 공부 트랙 · ${widget.profile.track.label}',
                            style: AppTextStyles.bodySemiBold(context).copyWith(
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '목표 시험: ${widget.profile.goalExamPreset.fullTitle}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      key: const Key('settings_change_track_button'),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        Navigator.of(context).pop();
                        widget.onReopenOnboarding();
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: const Text('트랙 변경'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              // 1.5. 4종 앱 테마 직접 선택
              if (widget.onSelectThemeMode != null) ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    border: Border.all(color: palette.border, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '화면 테마 (4종)',
                        style: AppTextStyles.bodySemiBold(context).copyWith(
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          for (var i = 0; i < 4; i++) ...<Widget>[
                            if (i > 0) const SizedBox(width: 6),
                            Expanded(
                              child: _SettingsThemeChip(
                                mode: const <AppThemeMode>[
                                  AppThemeMode.natural,
                                  AppThemeMode.mint,
                                  AppThemeMode.light,
                                  AppThemeMode.dark,
                                ][i],
                                selected: _themeMode ==
                                    const <AppThemeMode>[
                                      AppThemeMode.natural,
                                      AppThemeMode.mint,
                                      AppThemeMode.light,
                                      AppThemeMode.dark,
                                    ][i],
                                onTap: () {
                                  final chosen = const <AppThemeMode>[
                                    AppThemeMode.natural,
                                    AppThemeMode.mint,
                                    AppThemeMode.light,
                                    AppThemeMode.dark,
                                  ][i];
                                  HapticFeedback.selectionClick();
                                  setState(() => _themeMode = chosen);
                                  widget.onSelectThemeMode!(chosen);
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              // 2. 타이머 집중 환경 설정
              Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(color: palette.border, width: 1),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: <Widget>[
                      SwitchListTile(
                        key: const Key('settings_strict_mode_switch'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '엄격 집중 모드 (앱 이탈 자동 일시정지)',
                          style: AppTextStyles.bodySemiBold(context).copyWith(
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          '끄면 화면 잠금·백그라운드 상태에서도 시간이 계속 측정돼요',
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 11,
                          ),
                        ),
                        value: _strictExitPause,
                        onChanged: (value) async {
                          setState(() => _strictExitPause = value);
                          await widget.onToggleStrictExitPause(value);
                        },
                      ),
                      Divider(height: 1, color: palette.border),
                      SwitchListTile(
                        key: const Key('settings_wakelock_switch'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '타이머 중 화면 꺼짐 방지 (Wakelock)',
                          style: AppTextStyles.bodySemiBold(context).copyWith(
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          '공부·시험 타이머가 도는 동안 화면이 자동으로 꺼지지 않아요',
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 11,
                          ),
                        ),
                        value: _keepScreenOn,
                        onChanged: (value) async {
                          setState(() => _keepScreenOn = value);
                          await widget.onToggleKeepScreenOn(value);
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // 3. 전체 기록 JSON 백업 & 복원
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(color: palette.border, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      '데이터 백업 및 복원 (JSON)',
                      style: AppTextStyles.bodySemiBold(context).copyWith(
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '현재 보관 중: 과목 ${widget.subjectCount}개 · 플래너 ${widget.plannerDayCount}일 · 순공일 ${widget.focusDayCount}일 (${formatFocusKoreanDuration(widget.totalFocusSeconds)})',
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context).copyWith(fontSize: 11),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      backupLabel,
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context).copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _lastBackupAt == null
                              ? palette.primary
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: FilledButton.icon(
                            key: const Key('backup_download_button'),
                            onPressed: _isBusy ? null : _downloadBackupFile,
                            icon: const Icon(Icons.download_rounded, size: 17),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('JSON 파일 저장'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('backup_copy_button'),
                            onPressed: _isBusy ? null : _copyBackupCode,
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('백업 코드 복사'),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_statusMessage != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        _statusMessage!,
                        style: AppTextStyles.caption(context).copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: palette.primary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    OutlinedButton(
                      key: const Key('backup_restore_open_button'),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _showRestoreEditor = !_showRestoreEditor;
                          _restoreError = null;
                        });
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                      ),
                      child: Text(
                        _showRestoreEditor ? '복원 창 닫기' : '백업 코드로 기록 복원하기',
                      ),
                    ),
                    if (_showRestoreEditor) ...<Widget>[
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('backup_restore_input'),
                        controller: _restoreController,
                        maxLines: 4,
                        style: AppTextStyles.caption(context).copyWith(
                          fontSize: 11.5,
                          color: palette.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          hintText: '복사해 둔 JSON 백업 코드를 붙여넣으세요',
                        ),
                      ),
                      if (_restoreError != null) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          _restoreError!,
                          key: const Key('backup_restore_error'),
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: palette.primary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              key: const Key('backup_restore_paste_button'),
                              onPressed: _isBusy ? null : _pasteFromClipboard,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 42),
                              ),
                              child: const Text('붙여넣기'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton(
                              key: const Key('backup_restore_confirm_button'),
                              onPressed: _isBusy ? null : _applyRestore,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 42),
                              ),
                              child: const Text('복원 적용'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsThemeChip extends StatelessWidget {
  const _SettingsThemeChip({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final AppThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: selected ? palette.primary : palette.surface,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('settings_theme_${mode.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? palette.primary : palette.border,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: mode.previewSwatch,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? palette.onPrimary.withValues(alpha: 0.7)
                        : palette.textPrimary.withValues(alpha: 0.4),
                    width: 1,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    mode.label,
                    maxLines: 1,
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? palette.onPrimary : palette.textBody,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
