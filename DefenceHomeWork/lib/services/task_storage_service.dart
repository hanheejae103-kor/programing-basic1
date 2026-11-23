import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/task_models.dart';

/// 로컬 저장소 및 과제 상태 관리 서비스 (shared_preferences + JSON 직렬화)
class TaskStorageService {
  static const String _tasksKey = 'task_defense_tasks_v1';
  static const String _seededKey = 'task_defense_seeded_v1';
  static const String _historyKey = 'task_defense_history_v1';
  static const String _scheduleSettingsKey =
      'task_defense_schedule_settings_v1';

  /// 방어 일정 설정(쉬는 날 제외 요일, 하루 최대 집중 한도) 불러오기
  Future<DefenseScheduleSettings> loadScheduleSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(_scheduleSettingsKey);
    if (rawJson == null) return const DefenseScheduleSettings();
    try {
      return DefenseScheduleSettings.fromJson(
        jsonDecode(rawJson) as Map<String, dynamic>,
      );
    } catch (_) {
      return const DefenseScheduleSettings();
    }
  }

  /// 방어 일정 설정 저장
  Future<void> saveScheduleSettings(DefenseScheduleSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_scheduleSettingsKey, jsonEncode(settings.toJson()));
  }

  /// 날짜별 방어 시간(분) 기록 조회 (최근 7일 잔디 통계용)
  Future<Map<String, int>> loadDailyDefenseHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(_historyKey);
    if (rawJson == null) {
      // 초기 시연용 기본 스트릭 데이터 (어제와 그저께 방어 기록이 있어 스트릭이 형성되도록 구성)
      final now = DateTime.now();
      final defaultHistory = <String, int>{
        _dateKey(now.subtract(const Duration(days: 3))): 50,
        _dateKey(now.subtract(const Duration(days: 2))): 75,
        _dateKey(now.subtract(const Duration(days: 1))): 60,
      };
      await saveDailyDefenseHistory(defaultHistory);
      return defaultHistory;
    }
    try {
      final Map<String, dynamic> decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      return decoded.map((key, value) => MapEntry(key, value as int));
    } catch (_) {
      return {};
    }
  }

  /// 날짜별 방어 시간 전체 저장
  Future<void> saveDailyDefenseHistory(Map<String, int> history) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_historyKey, jsonEncode(history));
  }

  /// 오늘 방어 시간 누적 추가
  Future<void> recordDefenseMinutes(int minutes) async {
    final history = await loadDailyDefenseHistory();
    final today = _dateKey(DateTime.now());
    history[today] = (history[today] ?? 0) + minutes;
    await saveDailyDefenseHistory(history);
  }

  static String _dateKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  /// 저장된 모든 과제 목록 불러오기 (초기 실행 시 시연용 샘플 데이터 제공 옵션 포함)
  Future<List<Task>> loadTasks({bool seedIfEmpty = true}) async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(_tasksKey);

    if (rawJson == null) {
      final alreadySeeded = prefs.getBool(_seededKey) ?? false;
      if (seedIfEmpty && !alreadySeeded) {
        final sampleTasks = createSampleTasks(DateTime.now());
        await saveTasks(sampleTasks);
        await prefs.setBool(_seededKey, true);
        return sortTasks(sampleTasks);
      }
      return [];
    }

    try {
      final List<dynamic> decoded = jsonDecode(rawJson) as List<dynamic>;
      final tasks = decoded
          .map((item) => Task.fromJson(item as Map<String, dynamic>))
          .toList();
      return sortTasks(tasks);
    } catch (_) {
      return [];
    }
  }

  /// 과제 목록을 로컬 저장소에 즉시 영구 저장 (8절 데이터 영속성)
  Future<void> saveTasks(List<Task> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(tasks.map((t) => t.toJson()).toList());
    await prefs.setString(_tasksKey, encoded);
  }

  /// 시연용 샘플 과제 데이터로 초기화 (발표 및 테스트 편의 기능)
  Future<List<Task>> resetToSampleTasks([DateTime? now]) async {
    final prefs = await SharedPreferences.getInstance();
    final sampleTasks = createSampleTasks(now ?? DateTime.now());
    await saveTasks(sampleTasks);
    await prefs.setBool(_seededKey, true);
    return sortTasks(sampleTasks);
  }

  /// F-04 & 12.2절 정렬 기준:
  /// 1순위: 위기 등급 (🔴 위험 -> 🟡 주의 -> 🟢 안전 -> 🛡️ 방어 성공(완료))
  /// 2순위: 마감 기한 초과(Overdue) 여부 (위험 등급 내에서 마감 초과 과제를 최상단 배치)
  /// 3순위: 마감일 임박순 (dueDate 오름차순)
  /// 4순위: 일일 권장 시간 내림차순 (부하량이 큰 과제 우선)
  static List<Task> sortTasks(
    List<Task> tasks, [
    DateTime? currentTime,
    Set<int> excludedWeekdays = const {},
  ]) {
    final now = currentTime ?? DateTime.now();
    final sorted = List<Task>.from(tasks);
    sorted.sort((a, b) {
      final riskA = a.riskLevel(now, excludedWeekdays);
      final riskB = b.riskLevel(now, excludedWeekdays);
      if (riskA.sortOrder != riskB.sortOrder) {
        return riskA.sortOrder.compareTo(riskB.sortOrder);
      }

      final overdueA = a.isOverdue(now);
      final overdueB = b.isOverdue(now);
      if (overdueA != overdueB) {
        return overdueA ? -1 : 1;
      }

      final dateCompare = a.dueDate.compareTo(b.dueDate);
      if (dateCompare != 0) return dateCompare;

      return b
          .dailyRecommendedMinutes(now, excludedWeekdays)
          .compareTo(a.dailyRecommendedMinutes(now, excludedWeekdays));
    });
    return sorted;
  }

  /// F-02 유형별 기본 체크리스트 자동 생성 헬퍼
  static List<SubTask> generateDefaultSubTasks(
    String taskId,
    TaskCategory category,
  ) {
    return List.generate(category.defaultSteps.length, (index) {
      return SubTask(
        id: '${taskId}_step_$index',
        taskId: taskId,
        title: category.defaultSteps[index],
        isChecked: false,
      );
    });
  }

  /// PRD 5.1절 & 10절(당일 마감 / 3~4일 후 마감 / 14일 후 마감) 시연 시나리오에 맞춘 초기 샘플 과제 생성
  static List<Task> createSampleTasks(DateTime now) {
    final today = DateTime(now.year, now.month, now.day, 23, 59);

    // 1. 🔴 위험 (당일 마감, 잔여 180분 >= 120분)
    const id1 = 'sample_danger_today';
    final task1 = Task(
      id: id1,
      title: '운영체제 프로세스 스케줄러 시뮬레이터 구현',
      category: TaskCategory.coding,
      dueDate: today,
      estimatedMinutes: 240,
      completedMinutes: 60, // 잔여 180분 (당일 마감 -> 일일 180분 -> 🔴 위험)
      subTasks: [
        const SubTask(
          id: '${id1}_0',
          taskId: id1,
          title: '요구사항 분석 및 설계',
          isChecked: true,
        ),
        const SubTask(
          id: '${id1}_1',
          taskId: id1,
          title: '핵심 기능 구현',
          isChecked: false,
        ),
        const SubTask(
          id: '${id1}_2',
          taskId: id1,
          title: '예외 케이스 테스트 및 디버깅',
          isChecked: false,
        ),
        const SubTask(
          id: '${id1}_3',
          taskId: id1,
          title: '주석 정리 및 최종 제출',
          isChecked: false,
        ),
      ],
      createdAt: now.subtract(const Duration(days: 2)),
    );

    // 2. 🟡 주의 (PRD 5.1절 대표 시나리오: 자료구조 코딩 과제, 4일 후 마감(총 5일), 예상 6시간(360분) -> 일일 72분(1시간 12분))
    const id2 = 'sample_warning_ds';
    final task2 = Task(
      id: id2,
      title: '자료구조 이진 탐색 트리(BST) 실습 과제',
      category: TaskCategory.coding,
      dueDate: today.add(const Duration(days: 4)),
      estimatedMinutes: 360,
      completedMinutes: 0,
      subTasks: generateDefaultSubTasks(id2, TaskCategory.coding),
      createdAt: now,
    );

    // 3. 🟢 안전 (14일 후 마감, 예상 300분 -> 일일 20분)
    const id3 = 'sample_safe_report';
    final task3 = Task(
      id: id3,
      title: '소프트웨어공학 요구사항 명세서(PRD) 레포트',
      category: TaskCategory.report,
      dueDate: today.add(const Duration(days: 13)),
      estimatedMinutes: 300,
      completedMinutes: 60,
      subTasks: [
        const SubTask(
          id: '${id3}_0',
          taskId: id3,
          title: '주제 선정 및 자료 조사',
          isChecked: true,
        ),
        const SubTask(
          id: '${id3}_1',
          taskId: id3,
          title: '목차 및 개요 작성',
          isChecked: false,
        ),
        const SubTask(
          id: '${id3}_2',
          taskId: id3,
          title: '본문 초안 작성',
          isChecked: false,
        ),
        const SubTask(
          id: '${id3}_3',
          taskId: id3,
          title: '오탈자 검수 및 형식 맞춤',
          isChecked: false,
        ),
      ],
      createdAt: now.subtract(const Duration(days: 1)),
    );

    return [task1, task2, task3];
  }
}
