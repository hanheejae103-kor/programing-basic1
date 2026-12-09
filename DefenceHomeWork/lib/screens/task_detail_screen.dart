import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models/task_models.dart';
import '../services/timer_notifier.dart';
import '../theme/neo_pop_theme.dart';
import '../widgets/risk_badge.dart';
import '../widgets/defense_celebration_dialog.dart';
import 'task_form_screen.dart';

/// 과제 상세 및 방어 화면 (F-01 역산 현황 + F-02 단계별 체크리스트 + F-03 내장 집중 타이머)
class TaskDetailScreen extends StatefulWidget {
  final Task task;
  final Set<int> excludedWeekdays;
  final ValueChanged<Task> onTaskUpdated;
  final VoidCallback onTaskDeleted;

  const TaskDetailScreen({
    super.key,
    required this.task,
    this.excludedWeekdays = const {},
    required this.onTaskUpdated,
    required this.onTaskDeleted,
  });

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen>
    with WidgetsBindingObserver {
  late Task _task;
  final TextEditingController _subTaskInputController = TextEditingController();

  // F-03 & 12.1절: 타임스탬프 기반 오차 없는 집중 타이머 상태
  Timer? _uiTicker;
  int _targetSeconds = 25 * 60;
  int _accumulatedElapsedSeconds = 0;
  DateTime? _lastResumedAt;
  bool _isRunning = false;
  bool _hasStartedSession = false;
  bool _hasReachedTarget = false;
  int _lastNotified25MinBlock = 0;
  String _selectedPresetLabel = '25분 집중 (뽀모도로)';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _task = widget.task;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _uiTicker?.cancel();
    _subTaskInputController.dispose();
    super.dispose();
  }

  /// 12.1절 대응: 앱이 백그라운드에서 복귀할 때 즉시 UI 갱신 (DateTime.now() 타임스탬프 차이로 정확한 경과 시간 반영)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isRunning) {
      _checkTimerCompletionOrTick();
    }
  }

  /// 현재 세션의 총 경과 초(seconds) 계산 (DateTime.now() 차이 기반)
  int get _currentElapsedSeconds {
    if (!_isRunning || _lastResumedAt == null) {
      return _accumulatedElapsedSeconds;
    }
    final diff = DateTime.now().difference(_lastResumedAt!).inSeconds;
    return _accumulatedElapsedSeconds + max(0, diff);
  }

  int get _remainingSeconds => max(0, _targetSeconds - _currentElapsedSeconds);

  int get _overtimeSeconds => max(0, _currentElapsedSeconds - _targetSeconds);

  bool get _isOvertime =>
      _hasStartedSession && _currentElapsedSeconds >= _targetSeconds;

  void _startTimerWithPreset({
    required int minutes,
    required String presetLabel,
  }) {
    final validMinutes = max(1, minutes);
    _uiTicker?.cancel();
    // 사용자 클릭 시점에 브라우저 알림 권한 요청 (외부 연동 없이 로컬 브라우저 알림만 사용)
    TimerNotifier.requestPermission();
    setState(() {
      _targetSeconds = validMinutes * 60;
      _accumulatedElapsedSeconds = 0;
      _lastResumedAt = DateTime.now();
      _isRunning = true;
      _hasStartedSession = true;
      _hasReachedTarget = false;
      _lastNotified25MinBlock = 0;
      _selectedPresetLabel = presetLabel;
    });
    _startTicker();
  }

  void _startTicker() {
    _uiTicker?.cancel();
    _uiTicker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      _checkTimerCompletionOrTick();
    });
  }

  void _checkTimerCompletionOrTick() {
    if (!mounted) return;
    if (_isRunning) {
      final elapsed = _currentElapsedSeconds;
      final completedBlocks = TimerNotifier.completedBlocks(elapsed);
      final isNew25MinBlock = completedBlocks > _lastNotified25MinBlock;
      final isFirstTargetHit =
          elapsed >= _targetSeconds && !_hasReachedTarget;

      if (isNew25MinBlock || isFirstTargetHit) {
        setState(() {
          if (isNew25MinBlock) {
            _lastNotified25MinBlock = completedBlocks;
          }
          if (isFirstTargetHit) {
            _hasReachedTarget = true;
          }
        });

        final messenger = ScaffoldMessenger.of(context);
        if (isNew25MinBlock) {
          final reachedMinutes = completedBlocks * 25;
          TimerNotifier.notify25MinMilestone(
            taskTitle: _task.title,
            blockIndex: completedBlocks,
            totalMinutes: reachedMinutes,
          );
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  '🔔 $completedBlocks번째 25분 집중 달성! (누적 $reachedMinutes분) 계속 이어서 집중할 수 있습니다.',
                ),
                duration: const Duration(seconds: 4),
                backgroundColor: const Color(0xFF4F46E5),
                behavior: SnackBarBehavior.floating,
              ),
            );
        } else if (isFirstTargetHit) {
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  '🎉 $_selectedPresetLabel 목표 달성! 타이머가 초기화되지 않고 계속 이어집니다.',
                ),
                duration: const Duration(seconds: 4),
                backgroundColor: const Color(0xFF4F46E5),
                behavior: SnackBarBehavior.floating,
              ),
            );
        }
        return;
      }
    }
    setState(() {});
  }

  void _pauseTimer() {
    if (!_isRunning) return;
    _uiTicker?.cancel();
    setState(() {
      _accumulatedElapsedSeconds = _currentElapsedSeconds;
      _lastResumedAt = null;
      _isRunning = false;
    });
  }

  void _resumeTimer() {
    if (_isRunning || !_hasStartedSession) return;
    setState(() {
      _lastResumedAt = DateTime.now();
      _isRunning = true;
    });
    _startTicker();
  }

  /// 시연용: 진행 중인 타이머 경과 시간을 +25분(1500초) 빨리감기하여 연장 집중·25분 주기 알림 즉시 시연
  void _fastForwardTimer25Min() {
    if (!_hasStartedSession) return;
    setState(() {
      _accumulatedElapsedSeconds += TimerNotifier.blockSeconds;
    });
    _checkTimerCompletionOrTick();
  }

  /// [기록 후 종료] 시 목표 시간 및 초과 연장 시간을 포함한 전체 경과 분(minutes)을 누적 진행 시간에 합산
  void _completeTimerSession({bool autoCompleted = false}) {
    final elapsedSec = _currentElapsedSeconds;
    final wasOvertime = _isOvertime;
    _uiTicker?.cancel();

    // 최소 1분 이상 경과했거나, 10초 이상 측정 후 기록 종료 시 올림/분 단위 반영
    final recordedMinutes = elapsedSec >= 60
        ? (elapsedSec / 60).round()
        : (elapsedSec >= 10 ? 1 : 0);

    setState(() {
      _isRunning = false;
      _hasStartedSession = false;
      _hasReachedTarget = false;
      _lastNotified25MinBlock = 0;
      _accumulatedElapsedSeconds = 0;
      _lastResumedAt = null;
    });

    if (recordedMinutes > 0) {
      _addCompletedMinutes(
        recordedMinutes,
        reason: wasOvertime
            ? '$_selectedPresetLabel + 연장 집중 완료! 총 +$recordedMinutes분 방어 기록됨'
            : autoCompleted
                ? '$_selectedPresetLabel 완료! +$recordedMinutes분 방어 기록됨'
                : '집중 타이머 기록 완료! +$recordedMinutes분 누적됨',
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('10초 미만 측정은 누적 시간에 합산되지 않고 종료되었습니다.'),
        ),
      );
    }
  }

  void _addCompletedMinutes(int addMinutes, {required String reason}) {
    final prevRisk = _task.riskLevel(null, widget.excludedWeekdays);
    final newCompleted = _task.completedMinutes + addMinutes;
    final newRemaining = max(0, _task.estimatedMinutes - newCompleted);
    final isNowDone = newRemaining == 0;
    final updated = _task.copyWith(
      completedMinutes: newCompleted,
      isDone: isNowDone ? true : _task.isDone,
    );
    final nextRisk = updated.riskLevel(null, widget.excludedWeekdays);

    _updateTaskState(updated);

    if (isNowDone && mounted) {
      DefenseCelebrationDialog.show(context, _task.title);
      return;
    }

    final riskChangedMessage = prevRisk != nextRisk
        ? ' (위기 등급 ${prevRisk.emoji}${prevRisk.label} → ${nextRisk.emoji}${nextRisk.label} 변경!)'
        : '';

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$reason$riskChangedMessage'),
          duration: const Duration(seconds: 4),
          backgroundColor: nextRisk.color,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _updateTaskState(Task updated) {
    setState(() {
      _task = updated;
    });
    widget.onTaskUpdated(updated);
  }

  void _toggleSubTask(SubTask subTask) {
    final updatedSubTasks = _task.subTasks.map((s) {
      if (s.id == subTask.id) {
        return s.copyWith(isChecked: !s.isChecked);
      }
      return s;
    }).toList();

    final allChecked = updatedSubTasks.isNotEmpty &&
        updatedSubTasks.every((s) => s.isChecked);

    final updated = _task.copyWith(
      subTasks: updatedSubTasks,
      isDone: allChecked,
    );
    _updateTaskState(updated);

    if (allChecked && mounted) {
      DefenseCelebrationDialog.show(context, _task.title);
    }
  }

  void _addSubTask() {
    final text = _subTaskInputController.text.trim();
    if (text.isEmpty) return;

    final newSubTask = SubTask(
      id: '${_task.id}_sub_${DateTime.now().millisecondsSinceEpoch}',
      taskId: _task.id,
      title: text,
      isChecked: false,
    );

    final updated = _task.copyWith(
      subTasks: [..._task.subTasks, newSubTask],
      isDone: false,
    );
    _subTaskInputController.clear();
    _updateTaskState(updated);
  }

  void _deleteSubTask(SubTask subTask) {
    final updatedSubTasks =
        _task.subTasks.where((s) => s.id != subTask.id).toList();
    final allChecked = updatedSubTasks.isNotEmpty &&
        updatedSubTasks.every((s) => s.isChecked);
    final updated = _task.copyWith(
      subTasks: updatedSubTasks,
      isDone: allChecked ? true : _task.isDone,
    );
    _updateTaskState(updated);
  }

  void _toggleManualComplete() {
    final targetDone = !_task.isDefenseSuccess;
    final updatedSubTasks = _task.subTasks
        .map((s) => s.copyWith(isChecked: targetDone))
        .toList();
    final updated = _task.copyWith(
      isDone: targetDone,
      subTasks: updatedSubTasks,
    );
    _updateTaskState(updated);

    if (targetDone && mounted) {
      DefenseCelebrationDialog.show(context, _task.title);
    }
  }

  Future<void> _editTask() async {
    final edited = await Navigator.of(context).push<Task>(
      MaterialPageRoute(
        builder: (_) => TaskFormScreen(
          existingTask: _task,
          excludedWeekdays: widget.excludedWeekdays,
        ),
      ),
    );
    if (edited != null) {
      _updateTaskState(edited);
    }
  }

  /// 8절 비기능 요구사항: 타이머 동작 중 뒤로가기 시 확인 다이얼로그 표시
  Future<bool> _confirmExitIfTimerActive() async {
    if (!_hasStartedSession) return true;

    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          '집중 타이머가 실행 중입니다',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          '지금 화면을 나가면 측정 중인 시간이 취소될 수 있습니다.\n현재까지 측정한 시간을 기록하고 나가시겠습니까?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop('stay'),
            child: const Text('계속 방어하기'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop('discard'),
            child: const Text(
              '기록 없이 나가기',
              style: TextStyle(color: Color(0xFFE53935)),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop('save_exit'),
            child: const Text('기록 후 나가기'),
          ),
        ],
      ),
    );

    if (action == 'save_exit') {
      _completeTimerSession(autoCompleted: false);
      return true;
    } else if (action == 'discard') {
      _uiTicker?.cancel();
      return true;
    }
    return false;
  }

  String _formatCountdown(int totalSeconds) {
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    final mStr = mins.toString().padLeft(2, '0');
    final sStr = secs.toString().padLeft(2, '0');
    return '$mStr:$sStr';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = NeoPopTheme.card(isDark);
    final cardBorder = NeoPopTheme.border(isDark);
    final primaryText =
        isDark ? const Color(0xFFF1F5F9) : NeoPopTheme.lightInk;
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);

    final now = DateTime.now();
    final risk = _task.riskLevel(now, widget.excludedWeekdays);
    final overdue = _task.isOverdue(now);
    final dailyMinutes = _task.dailyRecommendedMinutes(
      now,
      widget.excludedWeekdays,
    );
    final checklistPercent = (_task.checklistProgress * 100).round();
    final timePercent = (_task.timeProgress * 100).round();

    return PopScope(
      canPop: !_hasStartedSession,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldExit = await _confirmExitIfTimerActive();
        if (shouldExit && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: NeoPopTheme.canvas(isDark),
        appBar: AppBar(
          title: Text(
            '과제 상세 및 방어전',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: primaryText,
            ),
          ),
          backgroundColor: cardBg,
          surfaceTintColor: cardBg,
          actions: [
            IconButton(
              tooltip: '과제 수정',
              onPressed: _editTask,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: '과제 삭제',
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('과제 삭제'),
                    content: Text("'${_task.title}' 과제를 삭제하시겠습니까?"),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('취소'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFE53935),
                        ),
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: const Text('삭제'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true && context.mounted) {
                  widget.onTaskDeleted();
                  Navigator.of(context).pop();
                }
              },
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Color(0xFFE53935),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // 1. 상단 백워드 역산 요약 & 위기 등급 카드
            Container(
              padding: const EdgeInsets.all(18),
              decoration: NeoPopTheme.cardDecoration(
                isDark: isDark,
                borderColor: risk == RiskLevel.danger
                    ? NeoPopTheme.popCoral
                    : cardBorder,
                radius: 22,
                borderWidth: 1.6,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      RiskBadge(
                        riskLevel: risk,
                        isOverdue: overdue,
                        large: true,
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${_task.category.label} · ${_task.dDayLabel(now)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: _toggleManualComplete,
                        icon: Icon(
                          _task.isDefenseSuccess
                              ? Icons.replay_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 18,
                        ),
                        label: Text(
                          _task.isDefenseSuccess ? '진행 중 복원' : '방어 완료 처리',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _task.title,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    risk.description,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? switch (risk) {
                              RiskLevel.danger => const Color(0xFFFF8A80),
                              RiskLevel.warning => const Color(0xFFFFD54F),
                              RiskLevel.safe => const Color(0xFF69F0AE),
                              RiskLevel.completed => const Color(0xFF80D8FF),
                            }
                          : risk.color,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 핵심 수치 3분할 그리드
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF101223)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: isDark
                          ? Border.all(color: const Color(0xFF334155))
                          : null,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildMetricColumn(
                            label: '오늘 권장 시간',
                            value: _task.isDefenseSuccess
                                ? '완료'
                                : formatMinutesKorean(dailyMinutes),
                            subValue: _task.isDefenseSuccess
                                ? '0분'
                                : '일일 $dailyMinutes분',
                            valueColor: isDark
                                ? switch (risk) {
                                    RiskLevel.danger => const Color(0xFFFF8A80),
                                    RiskLevel.warning =>
                                      const Color(0xFFFFD54F),
                                    RiskLevel.safe => const Color(0xFF69F0AE),
                                    RiskLevel.completed =>
                                      const Color(0xFF80D8FF),
                                  }
                                : risk.color,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 36,
                          color: isDark
                              ? const Color(0xFF334155)
                              : const Color(0xFFE2E8F0),
                        ),
                        Expanded(
                          child: _buildMetricColumn(
                            label: '잔여 필요 시간',
                            value: formatMinutesKorean(_task.remainingMinutes),
                            subValue:
                                '총 ${formatMinutesKorean(_task.estimatedMinutes)} 중',
                            valueColor: isDark
                                ? Colors.white
                                : const Color(0xFF0F172A),
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 36,
                          color: isDark
                              ? const Color(0xFF334155)
                              : const Color(0xFFE2E8F0),
                        ),
                        Expanded(
                          child: _buildMetricColumn(
                            label: '누적 방어 시간',
                            value: formatMinutesKorean(_task.completedMinutes),
                            subValue: '시간 달성률 $timePercent%',
                            valueColor: isDark
                                ? const Color(0xFF818CF8)
                                : const Color(0xFF4F46E5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // [신규] What-If 미루기 경고 시뮬레이터 카드
                  if (!_task.isDefenseSuccess)
                    _buildWhatIfPostponeCard(now, dailyMinutes, risk),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. 내장 집중 타이머 섹션 (F-03)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E1B4B), Color(0xFF312E81)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.timer_rounded,
                            color: Colors.amberAccent,
                            size: 20,
                          ),
                          SizedBox(width: 6),
                          Text(
                            '내장 집중 방어 타이머',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _isOvertime
                              ? Colors.amber.withValues(alpha: 0.25)
                              : Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _hasStartedSession
                              ? (_isRunning
                                  ? (_isOvertime
                                      ? '🔥 목표 달성 · 연장 집중 중'
                                      : '🔥 집중 방어 중')
                                  : '⏸ 일시정지됨')
                              : '대기 중',
                          style: TextStyle(
                            color: _isOvertime
                                ? Colors.amberAccent
                                : Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // 카운트다운(목표 달성 후에는 +MM:SS 연장 집중 카운트업) 디지털 시계
                  Text(
                    _isOvertime
                        ? '+${_formatCountdown(_overtimeSeconds)}'
                        : _formatCountdown(_remainingSeconds),
                    style: TextStyle(
                      color: _isOvertime ? Colors.amberAccent : Colors.white,
                      fontSize: 54,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _hasStartedSession
                        ? (_isOvertime
                            ? '🎉 $_selectedPresetLabel 달성! 총 경과 ${(_currentElapsedSeconds ~/ 60)}분 ${(_currentElapsedSeconds % 60)}초 (이어서 측정 중)'
                            : '$_selectedPresetLabel · 현재 경과 ${(_currentElapsedSeconds ~/ 60)}분 ${(_currentElapsedSeconds % 60)}초')
                        : '프리셋 버튼을 눌러 지금 바로 과제 방어를 시작하세요!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _isOvertime
                          ? Colors.amber.shade100
                          : Colors.white.withValues(alpha: 0.8),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // [신규] 동기부여 명언 배너
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.format_quote_rounded, color: Colors.amberAccent, size: 16),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            _getMotivationalQuote(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 타이머 시작 전: 2가지 프리셋 버튼 (25분 시작 / 목표 시간 시작)
                  if (!_hasStartedSession) ...[
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: NeoPopTheme.ink,
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            onPressed: () => _startTimerWithPreset(
                              minutes: 25,
                              presetLabel: '25분 집중(뽀모도로)',
                            ),
                            icon: const Icon(Icons.play_arrow_rounded, size: 18),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '25분 시작',
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: NeoPopTheme.peach,
                              foregroundColor: NeoPopTheme.ink,
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            onPressed: () {
                              final target =
                                  dailyMinutes > 0 ? dailyMinutes : 30;
                              _startTimerWithPreset(
                                minutes: target,
                                presetLabel: '오늘 목표 시간($target분)',
                              );
                            },
                            icon: const Icon(Icons.flag_rounded, size: 17),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '목표 ${dailyMinutes > 0 ? dailyMinutes : 30}분 시작',
                                maxLines: 1,
                                softWrap: false,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // 오늘의 권장 시간 스탬프 슬롯 (25분 단위 블록 - 초과 달성 및 완료 시에도 유지)
                    _buildDailyStampSlots(now),
                    const SizedBox(height: 10),
                    // 15주차 라이브 시연 편의 버튼 (타이머 즉시 누적 시연)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () {
                        final nextBlocks =
                            ((_task.completedMinutes + 25) / 25).floor();
                        TimerNotifier.notify25MinMilestone(
                          taskTitle: _task.title,
                          blockIndex: max(1, nextBlocks),
                          totalMinutes: _task.completedMinutes + 25,
                        );
                        _addCompletedMinutes(
                          25,
                          reason: '[시연 모드] 25분 집중 완료 즉시 반영! (+25분)',
                        );
                      },
                      icon: const Icon(Icons.fast_forward_rounded, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '시연용: +25분 즉시 합산 (등급·스탬프)',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ),
                  ] else ...[
                    // 타이머 동작 중: [일시정지] / [재개] / [기록 후 종료]
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _isRunning
                                  ? Colors.orange.shade600
                                  : const Color(0xFF43A047),
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _isRunning ? _pauseTimer : _resumeTimer,
                            icon: Icon(
                              _isRunning
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 18,
                            ),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _isRunning ? '일시정지' : '재개',
                                maxLines: 1,
                                softWrap: false,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF1E1B4B),
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () =>
                                _completeTimerSession(autoCompleted: false),
                            icon: const Icon(Icons.stop_circle_outlined, size: 18),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '기록 후 종료',
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // 시연용: 타이머 진행 중 +25분 빨리감기 (연장 집중·25분 알림 즉시 테스트)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.amberAccent,
                        side: BorderSide(
                          color: Colors.amberAccent.withValues(alpha: 0.45),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _fastForwardTimer25Min,
                      icon: const Icon(Icons.fast_forward_rounded, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '시연용: 타이머 +25분 빨리감기 (연장·알림)',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 3. 단계별 체크리스트 섹션 (F-02)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '단계별 방어 체크리스트',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        '${_task.checkedSubTaskCount}/${_task.subTasks.length} 완료 ($checklistPercent%)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: risk.color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: _task.checklistProgress,
                      minHeight: 9,
                      backgroundColor: const Color(0xFFE2E8F0),
                      valueColor: AlwaysStoppedAnimation<Color>(risk.color),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 체크리스트 아이템 목록
                  ..._task.subTasks.map((subTask) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: subTask.isChecked
                            ? (isDark
                                ? const Color(0xFF0F172A)
                                : const Color(0xFFF8FAFC))
                            : cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: subTask.isChecked
                              ? cardBorder
                              : (isDark
                                  ? const Color(0xFF475569)
                                  : const Color(0xFFE2E8F0)),
                        ),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        borderRadius: BorderRadius.circular(12),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 2,
                          ),
                          leading: Checkbox(
                            value: subTask.isChecked,
                            activeColor: const Color(0xFF4F46E5),
                            onChanged: (_) => _toggleSubTask(subTask),
                          ),
                          title: Text(
                            subTask.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: subTask.isChecked
                                  ? secondaryText
                                  : primaryText,
                              decoration: subTask.isChecked
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: '항목 삭제',
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: Color(0xFF94A3B8),
                            ),
                            onPressed: () => _deleteSubTask(subTask),
                          ),
                          onTap: () => _toggleSubTask(subTask),
                        ),
                      ),
                    );
                  }),

                  const SizedBox(height: 8),
                  // 새 세부 할 일 추가 입력창
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _subTaskInputController,
                          onSubmitted: (_) => _addSubTask(),
                          decoration: InputDecoration(
                            hintText: '새로운 세부 단계 추가...',
                            isDense: true,
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFFCBD5E1),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF4F46E5),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _addSubTask,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('추가'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDailyStampSlots(DateTime now) {
    final targetSlots = _task.dailyTargetStampSlots(
      now,
      widget.excludedWeekdays,
    );
    final completedStamps = _task.completedStampCount;
    final bonusStamps = max(0, completedStamps - targetSlots);
    final totalDisplaySlots = max(targetSlots, completedStamps);
    const maxVisibleIcons = 12;
    final visibleCount = min(totalDisplaySlots, maxVisibleIcons);
    final hiddenCount = max(0, totalDisplaySlots - maxVisibleIcons);

    final statusLabel = _task.isDefenseSuccess
        ? '🏆 $completedStamps개 방어 완료'
        : bonusStamps > 0
            ? '$targetSlots / $targetSlots 달성 (+$bonusStamps 초과 🔥)'
            : '$completedStamps / $targetSlots 슬롯 달성';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '🎯 오늘 목표 25분 방어 스탬프',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                statusLabel,
                style: TextStyle(
                  color: bonusStamps > 0
                      ? const Color(0xFFFDE047)
                      : Colors.amberAccent,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ...List.generate(visibleCount, (idx) {
                final isBonus = idx >= targetSlots && idx < completedStamps;
                final isFilled = idx < completedStamps;
                return Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isBonus
                        ? const Color(0xFFFF7043)
                        : isFilled
                            ? Colors.amberAccent
                            : Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isBonus
                          ? const Color(0xFFFFCCBC)
                          : isFilled
                              ? Colors.amber
                              : Colors.white30,
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    isBonus
                        ? Icons.local_fire_department_rounded
                        : isFilled
                            ? Icons.shield_rounded
                            : Icons.lock_outline_rounded,
                    size: 16,
                    color: isBonus
                        ? Colors.white
                        : isFilled
                            ? const Color(0xFF1E1B4B)
                            : Colors.white54,
                  ),
                );
              }),
              if (hiddenCount > 0)
                Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white30, width: 1.2),
                  ),
                  child: Text(
                    '+$hiddenCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _getMotivationalQuote() {
    final quotes = [
      '오늘의 25분 투자는 마감 전날 3시간의 밤샘을 막아줍니다.',
      '방어는 시작할 때가 가장 어렵습니다. 첫 줄만 써보세요!',
      '완벽함보다 완료가 낫다. 일단 실행하고 다듬으세요.',
      '작은 집중 블록들이 모여 위기 등급을 🔴에서 🟢으로 바꿉니다.',
      '미루면 내일의 내가 2배로 고통받습니다. 지금 끝내버리세요!',
    ];
    // 과제 id 기반 고유 명언 할당 (마침표 뒤 자동 줄바꿈으로 어색한 단어 끊김 방지)
    final idx = _task.id.hashCode.abs() % quotes.length;
    return quotes[idx].replaceAll('. ', '.\n');
  }

  Widget _buildWhatIfPostponeCard(
    DateTime now,
    int currentDaily,
    RiskLevel currentRisk,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final nextDaily = _task.simulatedPostponedDailyMinutes(
      now,
      widget.excludedWeekdays,
    );
    final nextRisk = _task.simulatedPostponedRiskLevel(
      now,
      widget.excludedWeekdays,
    );
    final diff = nextDaily - currentDaily;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: NeoPopTheme.cardDecoration(
        isDark: isDark,
        color: isDark ? const Color(0xFF422006) : NeoPopTheme.popYellow,
        borderColor: isDark ? const Color(0xFFF59E0B) : NeoPopTheme.lightInk,
        radius: 12,
        borderWidth: 1.8,
        shadowOffset: 2.5,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.trending_up_rounded,
            color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFFFEF3C7)
                        : const Color(0xFF78350F),
                  ),
                  children: [
                    const TextSpan(text: '미루면 '),
                    TextSpan(
                      text: formatMinutesKorean(currentDaily),
                      style: TextStyle(
                        color: isDark
                            ? const Color(0xFFFDE68A)
                            : const Color(0xFF92400E),
                      ),
                    ),
                    const TextSpan(text: ' → '),
                    TextSpan(
                      text: '${formatMinutesKorean(nextDaily)} (+$diff분)',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: isDark
                            ? const Color(0xFFFCA5A5)
                            : const Color(0xFFDC2626),
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ),
          const SizedBox(width: 8),
          RiskBadge(riskLevel: nextRisk),
        ],
      ),
    );
  }

  Widget _buildMetricColumn({
    required String label,
    required String value,
    required String subValue,
    required Color valueColor,
  }) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w900,
            color: valueColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subValue,
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF94A3B8),
          ),
        ),
      ],
    );
  }
}
