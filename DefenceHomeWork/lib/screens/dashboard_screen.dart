import 'package:flutter/material.dart';
import '../models/task_models.dart';
import '../services/task_storage_service.dart';
import '../widgets/task_card.dart';
import '../widgets/defense_streak_card.dart';
import '../widgets/weekly_load_chart_card.dart';
import '../theme/neo_pop_theme.dart';
import 'task_detail_screen.dart';
import 'task_form_screen.dart';
import 'alert_settings_screen.dart';

/// 메인 대시보드 화면 (F-04: 오늘 방어해야 할 총 시간 요약 + 위기 등급순 정렬 리스트 + CRUD)
class DashboardScreen extends StatefulWidget {
  final TaskStorageService storageService;
  final bool isDarkMode;
  final VoidCallback? onToggleDarkMode;

  const DashboardScreen({
    super.key,
    required this.storageService,
    this.isDarkMode = false,
    this.onToggleDarkMode,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  List<Task> _tasks = [];
  Map<String, int> _history = {};
  DefenseScheduleSettings _scheduleSettings = const DefenseScheduleSettings();
  bool _isLoading = true;
  RiskLevel? _selectedFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadTasks();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 날짜가 바뀌거나 앱으로 다시 돌아왔을 때 실시간 역산 재계산 반영
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {
        _tasks = TaskStorageService.sortTasks(
          _tasks,
          null,
          _scheduleSettings.excludedWeekdays,
        );
      });
    }
  }

  Future<void> _loadTasks() async {
    final settings = await widget.storageService.loadScheduleSettings();
    final loaded = await widget.storageService.loadTasks();
    final hist = await widget.storageService.loadDailyDefenseHistory();
    if (!mounted) return;
    setState(() {
      _scheduleSettings = settings;
      _tasks = TaskStorageService.sortTasks(
        loaded,
        null,
        settings.excludedWeekdays,
      );
      _history = hist;
      _isLoading = false;
    });
  }

  Future<void> _persistAndSort(List<Task> updatedList) async {
    final sorted = TaskStorageService.sortTasks(
      updatedList,
      null,
      _scheduleSettings.excludedWeekdays,
    );
    final hist = await widget.storageService.loadDailyDefenseHistory();
    setState(() {
      _tasks = sorted;
      _history = hist;
    });
    await widget.storageService.saveTasks(sorted);
  }

  Future<void> _updateScheduleSettings(DefenseScheduleSettings updated) async {
    await widget.storageService.saveScheduleSettings(updated);
    if (!mounted) return;
    setState(() {
      _scheduleSettings = updated;
      _tasks = TaskStorageService.sortTasks(
        _tasks,
        null,
        updated.excludedWeekdays,
      );
    });
  }

  Future<void> _openCreateTask() async {
    final created = await Navigator.of(context).push<Task>(
      MaterialPageRoute(
        builder: (_) => TaskFormScreen(
          excludedWeekdays: _scheduleSettings.excludedWeekdays,
        ),
      ),
    );
    if (created != null) {
      await _persistAndSort([..._tasks, created]);
    }
  }

  Future<void> _openEditTask(Task task) async {
    final edited = await Navigator.of(context).push<Task>(
      MaterialPageRoute(
        builder: (_) => TaskFormScreen(
          existingTask: task,
          excludedWeekdays: _scheduleSettings.excludedWeekdays,
        ),
      ),
    );
    if (edited != null) {
      final updatedList =
          _tasks.map((t) => t.id == edited.id ? edited : t).toList();
      await _persistAndSort(updatedList);
    }
  }

  Future<void> _deleteTask(Task task) async {
    final updatedList = _tasks.where((t) => t.id != task.id).toList();
    await _persistAndSort(updatedList);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("'${task.title}' 과제가 삭제되었습니다.")),
    );
  }

  Future<void> _openTaskDetail(Task task) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TaskDetailScreen(
          task: task,
          excludedWeekdays: _scheduleSettings.excludedWeekdays,
          onTaskUpdated: (updatedTask) {
            final updatedList = _tasks
                .map((t) => t.id == updatedTask.id ? updatedTask : t)
                .toList();
            _persistAndSort(updatedList);
          },
          onTaskDeleted: () {
            final updatedList = _tasks.where((t) => t.id != task.id).toList();
            _persistAndSort(updatedList);
          },
        ),
      ),
    );
  }

  Future<void> _openScheduleSettingsSheet() async {
    final tempDays = Set<int>.from(_scheduleSettings.excludedWeekdays);
    int tempMaxMinutes = _scheduleSettings.dailyMaxMinutes;
    const weekdayEntries = [
      (DateTime.monday, '월'),
      (DateTime.tuesday, '화'),
      (DateTime.wednesday, '수'),
      (DateTime.thursday, '목'),
      (DateTime.friday, '금'),
      (DateTime.saturday, '토'),
      (DateTime.sunday, '일'),
    ];

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final result = await showModalBottomSheet<DefenseScheduleSettings>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final sheetTitleColor =
                isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
            final sheetSubColor =
                isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(
                        Icons.tune_rounded,
                        color: Color(0xFF6366F1),
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '방어 일정 설정',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: sheetTitleColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '알바·주말 등 공부 못 하는 요일을 빼고 실제 가용 일수로 역산합니다.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: sheetSubColor,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    '🏖️ 쉬는 날(제외할 요일)',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: sheetTitleColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: weekdayEntries.map((entry) {
                      final (dayInt, label) = entry;
                      final selected = tempDays.contains(dayInt);
                      return FilterChip(
                        label: Text(
                          label,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: selected
                                ? Colors.white
                                : const Color(0xFF334155),
                          ),
                        ),
                        selected: selected,
                        selectedColor: const Color(0xFF4F46E5),
                        checkmarkColor: Colors.white,
                        backgroundColor: const Color(0xFFF1F5F9),
                        side: BorderSide(
                          color: selected
                              ? const Color(0xFF4F46E5)
                              : const Color(0xFFCBD5E1),
                        ),
                        onSelected: (isNowSelected) {
                          setModalState(() {
                            if (isNowSelected) {
                              if (tempDays.length < 6) {
                                tempDays.add(dayInt);
                              }
                            } else {
                              tempDays.remove(dayInt);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '⚡ 하루 최대 집중 한도',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          formatMinutesKorean(tempMaxMinutes),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF4F46E5),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: tempMaxMinutes.toDouble(),
                    min: 60,
                    max: 480,
                    divisions: 14,
                    activeColor: const Color(0xFF4F46E5),
                    label: formatMinutesKorean(tempMaxMinutes),
                    onChanged: (value) {
                      setModalState(() {
                        tempMaxMinutes = (value / 30).round() * 30;
                      });
                    },
                  ),
                  const Text(
                    '오늘 예정된 총 권장 시간이 이 한도보다 많으면 대시보드에 일정 과부하 안내가 표시됩니다.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: () {
                          setModalState(() {
                            tempDays.clear();
                            tempMaxMinutes = 180;
                          });
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text('초기화'),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(ctx).pop(
                              DefenseScheduleSettings(
                                excludedWeekdays: tempDays,
                                dailyMaxMinutes: tempMaxMinutes,
                              ),
                            );
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF4F46E5),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            '저장 및 역산 적용',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (result != null) {
      await _updateScheduleSettings(result);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '방어 일정 설정 적용 완료! (제외 요일: ${result.excludedWeekdaysLabel}, 하루 한도: ${formatMinutesKorean(result.dailyMaxMinutes)})',
          ),
        ),
      );
    }
  }

  Future<void> _resetDemoData() async {
    final reset = await widget.storageService.resetToSampleTasks();
    if (!mounted) return;
    setState(() {
      _tasks = reset;
      _selectedFilter = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('시연용 샘플 과제 3종(위험/주의/안전)으로 초기화되었습니다.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final excludedWeekdays = _scheduleSettings.excludedWeekdays;
    final activeTasks = _tasks.where((t) => !t.isDefenseSuccess).toList();

    // F-04: 진행 중인 모든 과제의 일일 권장 시간 합계 (쉬는 날 제외 반영)
    final totalTodayRecommendedMinutes = activeTasks.fold<int>(
      0,
      (sum, t) => sum + t.dailyRecommendedMinutes(now, excludedWeekdays),
    );
    final overloadMinutes =
        _scheduleSettings.overloadMinutes(totalTodayRecommendedMinutes);

    final dangerCount = _tasks
        .where((t) => t.riskLevel(now, excludedWeekdays) == RiskLevel.danger)
        .length;
    final warningCount = _tasks
        .where((t) => t.riskLevel(now, excludedWeekdays) == RiskLevel.warning)
        .length;
    final safeCount = _tasks
        .where((t) => t.riskLevel(now, excludedWeekdays) == RiskLevel.safe)
        .length;
    final completedCount = _tasks
        .where((t) => t.riskLevel(now, excludedWeekdays) == RiskLevel.completed)
        .length;

    final filteredTasks = _selectedFilter == null
        ? _tasks
        : _tasks
            .where((t) => t.riskLevel(now, excludedWeekdays) == _selectedFilter)
            .toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final weeklyLoads = buildWeeklyDefenseLoads(
      _tasks,
      currentTime: now,
      settings: _scheduleSettings,
    );

    return Scaffold(
      backgroundColor: NeoPopTheme.canvas(isDark),
      appBar: AppBar(
        backgroundColor: NeoPopTheme.ink,
        surfaceTintColor: NeoPopTheme.ink,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: NeoPopTheme.peach, width: 1.8),
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/icon/app_icon.png',
                  width: 28,
                  height: 28,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              '과제 방어전',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 19,
                color: Colors.white,
              ),
            ),
          ],
        ),
        actions: [
          if (widget.onToggleDarkMode != null)
            IconButton(
              tooltip: widget.isDarkMode ? '라이트 모드로 전환' : '심야 방어 모드(다크)',
              onPressed: widget.onToggleDarkMode,
              icon: Icon(
                widget.isDarkMode
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded,
                color: widget.isDarkMode ? NeoPopTheme.peach : Colors.white,
              ),
            ),
          IconButton(
            tooltip: '방어 일정 설정 (쉬는 날·하루 한도)',
            onPressed: _openScheduleSettingsSheet,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.tune_rounded,
                  color: Colors.white,
                ),
                if (excludedWeekdays.isNotEmpty)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: NeoPopTheme.peach,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: '마감 경보 알림 (카톡/디스코드/슬랙)',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AlertSettingsScreen(
                    tasks: _tasks,
                    excludedWeekdays: excludedWeekdays,
                  ),
                ),
              );
            },
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.notifications_active_outlined,
                  color: Colors.white,
                ),
                if (dangerCount > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE53935),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: '시연 및 설정 메뉴',
            onSelected: (value) {
              if (value == 'reset_demo') {
                _resetDemoData();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'reset_demo',
                child: Row(
                  children: [
                    Icon(Icons.restore_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('시연용 샘플 데이터 초기화'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadTasks,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 88),
                children: [
                  // 1번 레퍼런스 감성: 딥 잉크(#191825) 오가닉 웨이브 상단 히어로 헤더
                  ClipPath(
                    clipper: WaveBottomClipper(),
                    child: Container(
                      color: NeoPopTheme.ink,
                      padding: const EdgeInsets.fromLTRB(18, 6, 18, 36),
                      child: _buildTodayDefenseSummaryBanner(
                        now: now,
                        totalMinutes: totalTodayRecommendedMinutes,
                        activeCount: activeTasks.length,
                        dangerCount: dangerCount,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (overloadMinutes > 0) ...[
                          _buildOverloadWarningBanner(
                            totalRecommendedMinutes:
                                totalTodayRecommendedMinutes,
                            overloadMinutes: overloadMinutes,
                            dailyMaxMinutes: _scheduleSettings.dailyMaxMinutes,
                          ),
                          const SizedBox(height: 12),
                        ],

                        // 향후 7일 방어 부하 막대그래프 카드 (딥 잉크 다크 블록)
                        WeeklyLoadChartCard(
                          loads: weeklyLoads,
                          dailyMaxMinutes: _scheduleSettings.dailyMaxMinutes,
                          onTapSettings: _openScheduleSettingsSheet,
                        ),
                        const SizedBox(height: 12),

                        // 7일 연속 방어 스트릭 & 잔디 카드
                        DefenseStreakCard(
                          history: _history,
                          currentTime: now,
                        ),
                        const SizedBox(height: 14),

                        // 위기 등급별 필터 칩
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildFilterChip(
                                label: '전체 (${_tasks.length})',
                                selected: _selectedFilter == null,
                                color: isDark
                                    ? NeoPopTheme.peach
                                    : NeoPopTheme.ink,
                                onTap: () =>
                                    setState(() => _selectedFilter = null),
                              ),
                              const SizedBox(width: 8),
                              _buildFilterChip(
                                label: '🔴 위험 ($dangerCount)',
                                selected: _selectedFilter == RiskLevel.danger,
                                color: RiskLevel.danger.color,
                                onTap: () => setState(
                                  () => _selectedFilter = RiskLevel.danger,
                                ),
                              ),
                              const SizedBox(width: 8),
                              _buildFilterChip(
                                label: '🟡 주의 ($warningCount)',
                                selected: _selectedFilter == RiskLevel.warning,
                                color: RiskLevel.warning.color,
                                onTap: () => setState(
                                  () => _selectedFilter = RiskLevel.warning,
                                ),
                              ),
                              const SizedBox(width: 8),
                              _buildFilterChip(
                                label: '🟢 안전 ($safeCount)',
                                selected: _selectedFilter == RiskLevel.safe,
                                color: RiskLevel.safe.color,
                                onTap: () => setState(
                                  () => _selectedFilter = RiskLevel.safe,
                                ),
                              ),
                              const SizedBox(width: 8),
                              _buildFilterChip(
                                label: '🛡️ 완료 ($completedCount)',
                                selected:
                                    _selectedFilter == RiskLevel.completed,
                                color: RiskLevel.completed.color,
                                onTap: () => setState(
                                  () => _selectedFilter = RiskLevel.completed,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 과제 리스트
                        if (filteredTasks.isEmpty)
                          _buildEmptyState()
                        else
                          ...filteredTasks.map(
                            (task) => TaskCard(
                              task: task,
                              currentTime: now,
                              excludedWeekdays: excludedWeekdays,
                              onTap: () => _openTaskDetail(task),
                              onEdit: () => _openEditTask(task),
                              onDelete: () => _deleteTask(task),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateTask,
        elevation: 2,
        backgroundColor: isDark ? NeoPopTheme.peach : NeoPopTheme.ink,
        foregroundColor: isDark ? NeoPopTheme.ink : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(
            color: isDark ? NeoPopTheme.ink : NeoPopTheme.peach,
            width: 1.5,
          ),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          '새 과제 방어',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
    );
  }

  Widget _buildTodayDefenseSummaryBanner({
    required DateTime now,
    required int totalMinutes,
    required int activeCount,
    required int dangerCount,
  }) {
    final isLateNight = Task.isLateNight(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: dangerCount > 0
                    ? NeoPopTheme.popCoral
                    : NeoPopTheme.peach,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                dangerCount > 0
                    ? '🚨 밤샘 위기 과제 $dangerCount건'
                    : '🛡️ 진행 중인 방어전 $activeCount건',
                style: TextStyle(
                  color: dangerCount > 0 ? Colors.white : NeoPopTheme.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const Spacer(),
            Text(
              formatDueDateKorean(now),
              style: const TextStyle(
                color: Color(0xFFB4B1C8),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '오늘 방어해야 할 총 권장 시간',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        Text(
                          formatMinutesKorean(totalMinutes),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Text(
                            '(총 $totalMinutes분)',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    'assets/icon/app_icon.png',
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            totalMinutes == 0
                ? '모든 과제를 성공적으로 방어했습니다! 오늘 밤은 푹 쉬세요.'
                : '오늘 목표 시간만 채우면 마감 전날 밤샘 없이 안전하게 완수할 수 있습니다.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 12.5,
            ),
          ),
          if (isLateNight) ...[
            const SizedBox(height: 8),
            Text(
              '🌙 심야(22시 이후) 기준 적용 중: 익일 기준으로 일일 권장 시간을 산출합니다.',
              style: TextStyle(
                color: Colors.amber.shade200,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          InkWell(
            onTap: _openScheduleSettingsSheet,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: NeoPopTheme.peach.withValues(alpha: 0.55),
                  width: 1.2,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.event_busy_rounded,
                    color: NeoPopTheme.peach,
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '쉬는 날: ${_scheduleSettings.excludedWeekdaysLabel} · 하루 한도: ${formatMinutesKorean(_scheduleSettings.dailyMaxMinutes)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: NeoPopTheme.peach,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
  }

  Widget _buildOverloadWarningBanner({
    required int totalRecommendedMinutes,
    required int overloadMinutes,
    required int dailyMaxMinutes,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: NeoPopTheme.cardDecoration(
        isDark: isDark,
        color: isDark ? const Color(0xFF422006) : NeoPopTheme.popYellow,
        borderColor: isDark ? const Color(0xFFF59E0B) : NeoPopTheme.lightInk,
        radius: 16,
        borderWidth: 2.0,
        shadowOffset: 3.0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: Color(0xFFFFEDD5),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.bolt_rounded,
              color: Color(0xFFEA580C),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '⚠️ 오늘 권장량이 하루 한도보다 ${formatMinutesKorean(overloadMinutes)} 많아요',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF9A3412),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '오늘 예정된 권장 시간(${formatMinutesKorean(totalRecommendedMinutes)})이 설정한 하루 한도(${formatMinutesKorean(dailyMaxMinutes)})보다 많습니다. 쉬는 날을 조정하거나 급한 과제부터 우선순위를 정해 보세요.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFC2410C),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _openScheduleSettingsSheet,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFEA580C),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              '조정',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? color : NeoPopTheme.card(isDark),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? color
                : NeoPopTheme.border(isDark).withValues(alpha: isDark ? 0.8 : 0.7),
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? (color == NeoPopTheme.peach ? NeoPopTheme.ink : Colors.white)
                : (isDark ? const Color(0xFFE2E0F0) : NeoPopTheme.ink),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      decoration: NeoPopTheme.cardDecoration(
        isDark: isDark,
        radius: 18,
      ),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.2),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset(
                'assets/icon/app_icon.png',
                width: 88,
                height: 88,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '표시할 과제가 없습니다',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '우측 하단의 [+ 새 과제 방어] 버튼을 눌러\n마감일과 예상 시간을 입력하고 일일 권장 시간을 역산해 보세요!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}
