import 'dart:math';
import 'package:flutter/material.dart';

/// 과제 유형 (F-02)
enum TaskCategory {
  coding(
    code: 'CODING',
    label: '코딩/실습',
    icon: Icons.code_rounded,
    defaultSteps: [
      '과제 명세서·입출력 조건 및 제약사항 파악',
      '자료구조·핵심 알고리즘 및 파일 구조 설계',
      '개발 환경 세팅 및 기본 뼈대 코드 작성',
      '핵심 기능 구현 및 정상 케이스 동작 확인',
      '경계값·예외 케이스 테스트 및 디버깅',
      '코드 정리·주석 작성·실행 캡처 후 최종 제출',
    ],
  ),
  report(
    code: 'REPORT',
    label: '레포트/글쓰기',
    icon: Icons.description_outlined,
    defaultSteps: [
      '과제 주제·분량·참고문헌 형식(APA 등) 확인',
      '논문·기사 등 핵심 자료 수집 및 출처 기록',
      '서론-본론-결론 목차 및 핵심 주장 흐름 설계',
      '본문 초안 작성 (근거·표·예시 삽입)',
      '인용·참고문헌 정리 및 표절률 자가 점검',
      '맞춤법·문장 다듬기 및 제출 파일(PDF/HWP) 변환',
    ],
  ),
  presentation(
    code: 'PRESENTATION',
    label: '팀플/발표',
    icon: Icons.co_present_rounded,
    defaultSteps: [
      '발표 목적·청중·제한 시간 및 역할 분담 확정',
      '핵심 근거 자료·사례 리서치 및 팀 자료 취합',
      '스토리라인 구성 및 슬라이드별 핵심 메시지 정리',
      'PPT 슬라이드 디자인 및 도표·시각 자료 제작',
      '발표 대본 작성 및 예상 Q&A 답변 준비',
      '타이머 켜고 2회 이상 리허설 및 최종 파일 점검',
    ],
  ),
  exam(
    code: 'EXAM',
    label: '시험 공부',
    icon: Icons.menu_book_rounded,
    defaultSteps: [
      '시험 범위·출제 유형(객관식/서술형)·배점 비중 확인',
      '강의록·교재 1회독하며 핵심 키워드 표시',
      '단원별 핵심 개념·공식 한 장 요약 노트 작성',
      '예제·연습문제 직접 풀이 및 풀이 과정 점검',
      '기출문제·모의고사 시간 재고 실전 풀이',
      '틀린 문제·헷갈린 개념 오답 노트 집중 복습',
    ],
  );

  final String code;
  final String label;
  final IconData icon;
  final List<String> defaultSteps;

  const TaskCategory({
    required this.code,
    required this.label,
    required this.icon,
    required this.defaultSteps,
  });

  static TaskCategory fromCode(String code) {
    return TaskCategory.values.firstWhere(
      (e) => e.code == code,
      orElse: () => TaskCategory.coding,
    );
  }
}

/// 위기 등급 (F-01 & 8절 비기능 요구사항: 색상 + 텍스트 배지 + 아이콘 병기)
enum RiskLevel {
  danger(
    label: '위험',
    emoji: '🔴',
    description: '밤샘 경보! 지금 바로 방어를 시작하세요',
    color: Color(0xFFE53935),
    backgroundColor: Color(0xFFFFEBEE),
    icon: Icons.warning_amber_rounded,
    sortOrder: 0,
  ),
  warning(
    label: '주의',
    emoji: '🟡',
    description: '오늘 시작 권장! 미루면 위험 단계로 진입합니다',
    color: Color(0xFFFB8C00),
    backgroundColor: Color(0xFFFFF3E0),
    icon: Icons.error_outline_rounded,
    sortOrder: 1,
  ),
  safe(
    label: '안전',
    emoji: '🟢',
    description: '여유 있음! 일일 권장 시간만 꾸준히 채우세요',
    color: Color(0xFF43A047),
    backgroundColor: Color(0xFFE8F5E9),
    icon: Icons.check_circle_outline_rounded,
    sortOrder: 2,
  ),
  completed(
    label: '방어 성공',
    emoji: '🛡️',
    description: '모든 목표를 달성하여 방어에 성공했습니다!',
    color: Color(0xFF1E88E5),
    backgroundColor: Color(0xFFE3F2FD),
    icon: Icons.verified_rounded,
    sortOrder: 3,
  );

  final String label;
  final String emoji;
  final String description;
  final Color color;
  final Color backgroundColor;
  final IconData icon;
  final int sortOrder;

  const RiskLevel({
    required this.label,
    required this.emoji,
    required this.description,
    required this.color,
    required this.backgroundColor,
    required this.icon,
    required this.sortOrder,
  });
}

/// 방어 일정 설정 (쉬는 날 제외 요일 + 하루 최대 집중 한도)
class DefenseScheduleSettings {
  /// 제외할 요일 (DateTime.monday=1 ~ DateTime.sunday=7)
  final Set<int> excludedWeekdays;

  /// 하루 최대 집중 가능 한도 (분, 기본 180분 = 3시간)
  final int dailyMaxMinutes;

  const DefenseScheduleSettings({
    this.excludedWeekdays = const {},
    this.dailyMaxMinutes = 180,
  });

  /// 하루 최대 한도 초과 시간(분). 한도 이내이면 0
  int overloadMinutes(int totalTodayMinutes) =>
      max(0, totalTodayMinutes - dailyMaxMinutes);

  /// 오늘 과부하 여부
  bool isOverloaded(int totalTodayMinutes) =>
      overloadMinutes(totalTodayMinutes) > 0;

  /// 제외된 요일 한글 요약 (예: "토, 일")
  String get excludedWeekdaysLabel {
    if (excludedWeekdays.isEmpty) return '없음';
    const labels = ['월', '화', '수', '목', '금', '토', '일'];
    final sorted = excludedWeekdays.where((d) => d >= 1 && d <= 7).toList()
      ..sort();
    return sorted.map((d) => labels[d - 1]).join(', ');
  }

  DefenseScheduleSettings copyWith({
    Set<int>? excludedWeekdays,
    int? dailyMaxMinutes,
  }) {
    return DefenseScheduleSettings(
      excludedWeekdays: excludedWeekdays ?? this.excludedWeekdays,
      dailyMaxMinutes: dailyMaxMinutes ?? this.dailyMaxMinutes,
    );
  }

  Map<String, dynamic> toJson() => {
        'excludedWeekdays': excludedWeekdays.toList()..sort(),
        'dailyMaxMinutes': dailyMaxMinutes,
      };

  factory DefenseScheduleSettings.fromJson(Map<String, dynamic> json) {
    final rawDays = json['excludedWeekdays'] as List<dynamic>? ?? const [];
    return DefenseScheduleSettings(
      excludedWeekdays: rawDays
          .map((e) => e as int)
          .where((d) => d >= 1 && d <= 7)
          .toSet(),
      dailyMaxMinutes: (json['dailyMaxMinutes'] as int? ?? 180).clamp(30, 720),
    );
  }
}

/// 단계별 체크리스트 항목 (SubTask)
class SubTask {
  final String id;
  final String taskId;
  final String title;
  final bool isChecked;

  const SubTask({
    required this.id,
    required this.taskId,
    required this.title,
    this.isChecked = false,
  });

  SubTask copyWith({
    String? id,
    String? taskId,
    String? title,
    bool? isChecked,
  }) {
    return SubTask(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      title: title ?? this.title,
      isChecked: isChecked ?? this.isChecked,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'taskId': taskId,
        'title': title,
        'isChecked': isChecked,
      };

  factory SubTask.fromJson(Map<String, dynamic> json) {
    return SubTask(
      id: json['id'] as String,
      taskId: json['taskId'] as String,
      title: json['title'] as String,
      isChecked: json['isChecked'] as bool? ?? false,
    );
  }
}

/// 과제 데이터 모델 및 백워드 역산 알고리즘 (Task)
class Task {
  final String id;
  final String title;
  final TaskCategory category;
  final DateTime dueDate;
  final int estimatedMinutes;
  final int completedMinutes;
  final bool isDone;
  final List<SubTask> subTasks;
  final DateTime createdAt;

  const Task({
    required this.id,
    required this.title,
    required this.category,
    required this.dueDate,
    required this.estimatedMinutes,
    this.completedMinutes = 0,
    this.isDone = false,
    required this.subTasks,
    required this.createdAt,
  });

  /// 잔여 필요 시간(분) = max(0, 총 예상 소요 시간 - 누적 진행 시간)
  int get remainingMinutes => max(0, estimatedMinutes - completedMinutes);

  /// 모든 체크리스트 완료 여부
  bool get isAllSubTasksChecked =>
      subTasks.isNotEmpty && subTasks.every((s) => s.isChecked);

  /// 방어 성공(완료) 여부:
  /// 수동 완료 처리되었거나, 남은 필요 시간이 0분이 되거나, 모든 체크리스트가 완료된 경우
  bool get isDefenseSuccess =>
      isDone || remainingMinutes == 0 || isAllSubTasksChecked;

  /// 체크리스트 진행률 (0.0 ~ 1.0)
  double get checklistProgress {
    if (subTasks.isEmpty) return isDefenseSuccess ? 1.0 : 0.0;
    final checkedCount = subTasks.where((s) => s.isChecked).length;
    return checkedCount / subTasks.length;
  }

  /// 완료된 체크리스트 수
  int get checkedSubTaskCount => subTasks.where((s) => s.isChecked).length;

  /// 시간 투자 진행률 (0.0 ~ 1.0)
  double get timeProgress {
    if (estimatedMinutes <= 0) return 1.0;
    return (completedMinutes / estimatedMinutes).clamp(0.0, 1.0);
  }

  /// 마감 기한 초과 여부 (12.2절: 미완료 상태이면서 마감일 날짜가 오늘보다 과거인 경우)
  bool isOverdue([DateTime? currentTime]) {
    if (isDefenseSuccess) return false;
    final now = currentTime ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return dueDay.isBefore(today);
  }

  /// 당일 마감 여부
  bool isDueToday([DateTime? currentTime]) {
    final now = currentTime ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return dueDay.isAtSameMomentAs(today);
  }

  /// 심야(22시 이후) 여부 확인 (12.3절 정책)
  static bool isLateNight([DateTime? currentTime]) {
    final now = currentTime ?? DateTime.now();
    return now.hour >= 22;
  }

  /// 12.3절 정책 및 쉬는 날(제외 요일) 반영:
  /// 심야(22:00 이후)에는 익일(오늘 + 1일) 기준으로 남은 일수를 계산,
  /// 그 외에는 오늘 날짜 기준으로 계산.
  /// 제외 요일(`excludedWeekdays`)이 설정된 경우 해당 요일을 뺀 실제 가용 일수를 반환 (최소 1일 보장).
  int remainingDays([
    DateTime? currentTime,
    Set<int> excludedWeekdays = const {},
  ]) {
    final now = currentTime ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final baseDay =
        now.hour >= 22 ? today.add(const Duration(days: 1)) : today;
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final diffDays = dueDay.difference(baseDay).inDays + 1;
    if (diffDays <= 1) return 1;
    if (excludedWeekdays.isEmpty) return diffDays;

    int availableDays = 0;
    for (int i = 0; i < diffDays; i++) {
      final day = baseDay.add(Duration(days: i));
      if (!excludedWeekdays.contains(day.weekday)) {
        availableDays++;
      }
    }
    return max(1, availableDays);
  }

  /// D-Day 표기용 일수 차이 (오늘 날짜 기준)
  int dDayCount([DateTime? currentTime]) {
    final now = currentTime ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return dueDay.difference(today).inDays;
  }

  /// D-Day 라벨 (예: D-4, D-Day, D+2(마감 초과))
  String dDayLabel([DateTime? currentTime]) {
    final diff = dDayCount(currentTime);
    if (diff == 0) return 'D-Day';
    if (diff > 0) return 'D-$diff';
    return 'D+${diff.abs()} (마감 초과)';
  }

  /// 일일 권장 시간(분) = ceil(잔여 필요 시간 / 남은 가용 일수)
  int dailyRecommendedMinutes([
    DateTime? currentTime,
    Set<int> excludedWeekdays = const {},
  ]) {
    if (isDefenseSuccess) return 0;
    final days = remainingDays(currentTime, excludedWeekdays);
    return (remainingMinutes / days).ceil();
  }

  /// 25분 집중 단위 획득 스탬프 수 (누적 진행 시간 기준, 절대 줄어들지 않음)
  int get completedStampCount => (completedMinutes / 25).floor();

  /// 오늘 목표 25분 방어 스탬프 슬롯 수 (총 예상 시간 기준 고정: 집중할수록 슬롯이 줄어들지 않음)
  int dailyTargetStampSlots([
    DateTime? currentTime,
    Set<int> excludedWeekdays = const {},
  ]) {
    final days = remainingDays(currentTime, excludedWeekdays);
    final baseDailyMinutes = (estimatedMinutes / days).ceil();
    return max(1, (baseDailyMinutes / 25).ceil());
  }

  /// [신규] What-if 미루기 시뮬레이터:
  /// 만약 오늘 아무것도 안 하고 내일로 미뤘을 때(가용 일수가 1일 줄어듦) 일일 권장 시간 계산
  int simulatedPostponedDailyMinutes([
    DateTime? currentTime,
    Set<int> excludedWeekdays = const {},
  ]) {
    if (isDefenseSuccess) return 0;
    final currentDays = remainingDays(currentTime, excludedWeekdays);
    final postponedDays = max(1, currentDays - 1);
    return (remainingMinutes / postponedDays).ceil();
  }

  /// [신규] What-if 미루기 시뮬레이터 적용 시 예상 위기 등급
  RiskLevel simulatedPostponedRiskLevel([
    DateTime? currentTime,
    Set<int> excludedWeekdays = const {},
  ]) {
    if (isDefenseSuccess) return RiskLevel.completed;
    final currentDays = remainingDays(currentTime, excludedWeekdays);
    if (currentDays <= 1) {
      // 이미 오늘이 마감일인데 미루면 내일은 무조건 마감 초과(🔴 위험)
      return RiskLevel.danger;
    }
    final postponedDays = max(1, currentDays - 1);
    final daily = (remainingMinutes / postponedDays).ceil();
    if (daily > 150 || (postponedDays == 1 && remainingMinutes >= 120)) {
      return RiskLevel.danger;
    }
    if (daily >= 61) {
      return RiskLevel.warning;
    }
    return RiskLevel.safe;
  }

  /// 위기 등급 판정 (F-01 & 12.2절 마감 초과 통합 정책)
  /// - 방어 성공(완료): RiskLevel.completed
  /// - 🔴 위험: 마감 기한 초과(Overdue) OR 일일 권장 시간 > 150분 OR (당일 마감 && 잔여 필요 시간 >= 120분)
  /// - 🟡 주의: 일일 권장 시간 61분 ~ 150분 이하
  /// - 🟢 안전: 일일 권장 시간 60분 이하
  RiskLevel riskLevel([
    DateTime? currentTime,
    Set<int> excludedWeekdays = const {},
  ]) {
    if (isDefenseSuccess) return RiskLevel.completed;
    if (isOverdue(currentTime)) return RiskLevel.danger;

    final daily = dailyRecommendedMinutes(currentTime, excludedWeekdays);
    if (daily > 150 || (isDueToday(currentTime) && remainingMinutes >= 120)) {
      return RiskLevel.danger;
    }
    if (daily >= 61) {
      return RiskLevel.warning;
    }
    return RiskLevel.safe;
  }

  Task copyWith({
    String? id,
    String? title,
    TaskCategory? category,
    DateTime? dueDate,
    int? estimatedMinutes,
    int? completedMinutes,
    bool? isDone,
    List<SubTask>? subTasks,
    DateTime? createdAt,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      dueDate: dueDate ?? this.dueDate,
      estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
      completedMinutes: completedMinutes ?? this.completedMinutes,
      isDone: isDone ?? this.isDone,
      subTasks: subTasks ?? this.subTasks,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category.code,
        'dueDate': dueDate.toIso8601String(),
        'estimatedMinutes': estimatedMinutes,
        'completedMinutes': completedMinutes,
        'isDone': isDone,
        'subTasks': subTasks.map((s) => s.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory Task.fromJson(Map<String, dynamic> json) {
    final rawSubTasks = json['subTasks'] as List<dynamic>? ?? [];
    return Task(
      id: json['id'] as String,
      title: json['title'] as String,
      category: TaskCategory.fromCode(json['category'] as String? ?? 'CODING'),
      dueDate: DateTime.parse(json['dueDate'] as String),
      estimatedMinutes: json['estimatedMinutes'] as int? ?? 60,
      completedMinutes: json['completedMinutes'] as int? ?? 0,
      isDone: json['isDone'] as bool? ?? false,
      subTasks: rawSubTasks
          .map((e) => SubTask.fromJson(e as Map<String, dynamic>))
          .toList(),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : DateTime.now(),
    );
  }
}

/// 분(minutes)을 읽기 좋은 한국어 시간 포맷으로 변환 (예: 72 -> "1시간 12분", 45 -> "45분")
String formatMinutesKorean(int minutes) {
  if (minutes <= 0) return '0분';
  final hours = minutes ~/ 60;
  final mins = minutes % 60;
  if (hours > 0 && mins > 0) {
    return '$hours시간 $mins분';
  } else if (hours > 0) {
    return '$hours시간';
  } else {
    return '$mins분';
  }
}

/// 날짜 포맷팅 헬퍼 (예: "11월 20일 (금)")
String formatDueDateKorean(DateTime date) {
  const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
  final weekday = weekdays[date.weekday - 1];
  return '${date.month}월 ${date.day}일 ($weekday)';
}

/// 향후 7일 방어 부하 타임라인의 일별 데이터 모델
class DailyDefenseLoad {
  final DateTime date;
  final int recommendedMinutes;
  final bool isRestDay;
  final bool isOverloaded;
  final int dueTaskCount;

  const DailyDefenseLoad({
    required this.date,
    required this.recommendedMinutes,
    required this.isRestDay,
    required this.isOverloaded,
    required this.dueTaskCount,
  });
}

/// 향후 [days]일(기본 7일)간의 일별 예상 방어 부하량 계산 (쉬는 날·하루 한도 반영)
List<DailyDefenseLoad> buildWeeklyDefenseLoads(
  List<Task> tasks, {
  DateTime? currentTime,
  DefenseScheduleSettings settings = const DefenseScheduleSettings(),
  int days = 7,
}) {
  final now = currentTime ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final activeTasks = tasks.where((t) => !t.isDefenseSuccess).toList();
  final excluded = settings.excludedWeekdays;

  return List.generate(days, (i) {
    final day = today.add(Duration(days: i));
    final isRestDay = excluded.contains(day.weekday);

    int minutes = 0;
    int dueCount = 0;

    for (final task in activeTasks) {
      final dueDay = DateTime(
        task.dueDate.year,
        task.dueDate.month,
        task.dueDate.day,
      );
      if (dueDay.isAtSameMomentAs(day)) {
        dueCount++;
      }
      if (!isRestDay) {
        // 마감일이 해당 날짜 이후이거나, 이미 마감 초과된 과제는 오늘(i == 0) 부하에 반영
        final appliesToDay =
            !day.isAfter(dueDay) || (i == 0 && dueDay.isBefore(today));
        if (appliesToDay) {
          minutes += task.dailyRecommendedMinutes(now, excluded);
        }
      }
    }

    return DailyDefenseLoad(
      date: day,
      recommendedMinutes: minutes,
      isRestDay: isRestDay,
      isOverloaded: !isRestDay && settings.isOverloaded(minutes),
      dueTaskCount: dueCount,
    );
  });
}
