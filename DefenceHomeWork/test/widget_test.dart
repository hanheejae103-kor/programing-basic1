import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_defense/main.dart';
import 'package:task_defense/models/task_models.dart';
import 'package:task_defense/screens/task_detail_screen.dart';
import 'package:task_defense/services/task_storage_service.dart';
import 'package:task_defense/services/timer_notifier.dart';

void main() {
  group('F-01 & 10절 & 12절 백워드 일정 역산 알고리즘 검증', () {
    test('PRD 5.1 대표 시나리오: 월요일 오후 등록, 금요일 마감(5일), 6시간(360분) -> 일일 72분(1시간 12분) 🟡 주의', () {
      final mondayAfternoon = DateTime(2026, 11, 16, 14, 0); // 월요일 14:00
      final fridayDue = DateTime(2026, 11, 20, 23, 59); // 금요일 마감

      final task = Task(
        id: 'test_1',
        title: '자료구조 코딩 과제',
        category: TaskCategory.coding,
        dueDate: fridayDue,
        estimatedMinutes: 360,
        completedMinutes: 0,
        subTasks: TaskStorageService.generateDefaultSubTasks(
          'test_1',
          TaskCategory.coding,
        ),
        createdAt: mondayAfternoon,
      );

      expect(task.remainingDays(mondayAfternoon), 5);
      expect(task.dailyRecommendedMinutes(mondayAfternoon), 72);
      expect(formatMinutesKorean(72), '1시간 12분');
      expect(task.riskLevel(mondayAfternoon), RiskLevel.warning);
    });

    test('10절 알고리즘 검증: 당일 마감 / 3일 후 마감 / 14일 후 마감 케이스', () {
      final now = DateTime(2026, 11, 16, 13, 0);
      final todayDue = DateTime(2026, 11, 16, 23, 59);

      // 1) 당일 마감 (잔여 120분 이상 -> 🔴 위험)
      final dueTodayTask = Task(
        id: 'c1',
        title: '당일 마감 과제',
        category: TaskCategory.coding,
        dueDate: todayDue,
        estimatedMinutes: 120,
        subTasks: const [],
        createdAt: now,
      );
      expect(dueTodayTask.remainingDays(now), 1);
      expect(dueTodayTask.dailyRecommendedMinutes(now), 120);
      expect(dueTodayTask.riskLevel(now), RiskLevel.danger);

      // 2) 3일 후 마감 (총 4일 가용, 예상 400분 -> 일일 100분 -> 🟡 주의)
      final threeDaysLaterTask = Task(
        id: 'c2',
        title: '3일 후 마감 과제',
        category: TaskCategory.report,
        dueDate: todayDue.add(const Duration(days: 3)),
        estimatedMinutes: 400,
        subTasks: const [],
        createdAt: now,
      );
      expect(threeDaysLaterTask.remainingDays(now), 4);
      expect(threeDaysLaterTask.dailyRecommendedMinutes(now), 100);
      expect(threeDaysLaterTask.riskLevel(now), RiskLevel.warning);

      // 3) 14일 후 마감 (총 15일 가용, 예상 300분 -> 일일 20분 -> 🟢 안전)
      final twoWeeksLaterTask = Task(
        id: 'c3',
        title: '14일 후 마감 과제',
        category: TaskCategory.exam,
        dueDate: todayDue.add(const Duration(days: 14)),
        estimatedMinutes: 300,
        subTasks: const [],
        createdAt: now,
      );
      expect(twoWeeksLaterTask.remainingDays(now), 15);
      expect(twoWeeksLaterTask.dailyRecommendedMinutes(now), 20);
      expect(twoWeeksLaterTask.riskLevel(now), RiskLevel.safe);
    });

    test('12.2절 & 12.3절 정책 검증: 마감 초과 과제 🔴 위험 통합 및 심야(22시 이후) 익일 기준 계산', () {
      // 심야 22:30 등록 시 익일 기준으로 계산
      final mondayLateNight = DateTime(2026, 11, 16, 22, 30);
      final fridayDue = DateTime(2026, 11, 20, 23, 59);

      final lateNightTask = Task(
        id: 'late_1',
        title: '심야 등록 과제',
        category: TaskCategory.coding,
        dueDate: fridayDue,
        estimatedMinutes: 240,
        subTasks: const [],
        createdAt: mondayLateNight,
      );

      // 월요일 22:30이므로 화~금 4일로 계산 -> 240 / 4 = 60분 (🟢 안전)
      expect(lateNightTask.remainingDays(mondayLateNight), 4);
      expect(lateNightTask.dailyRecommendedMinutes(mondayLateNight), 60);
      expect(lateNightTask.riskLevel(mondayLateNight), RiskLevel.safe);

      // 마감 기한 초과 과제는 잔여 시간이 적더라도 무조건 🔴 위험 등급으로 통합
      final overdueTask = Task(
        id: 'overdue_1',
        title: '어제 마감된 과제',
        category: TaskCategory.report,
        dueDate: DateTime(2026, 11, 15, 23, 59),
        estimatedMinutes: 30,
        subTasks: const [],
        createdAt: DateTime(2026, 11, 10),
      );
      expect(overdueTask.isOverdue(mondayLateNight), isTrue);
      expect(overdueTask.riskLevel(mondayLateNight), RiskLevel.danger);
    });

    test('쉬는 날(제외 요일) 반영 역산 및 하루 과부하 한도 계산 검증', () {
      // 2026-11-16(월) ~ 2026-11-22(일): 총 7일 중 토·일(2일) 제외 -> 가용 5일
      final monday = DateTime(2026, 11, 16, 14, 0);
      final sundayDue = DateTime(2026, 11, 22, 23, 59);
      const weekendOff = {DateTime.saturday, DateTime.sunday};

      final task = Task(
        id: 'rest_1',
        title: '주말 휴식 제외 테스트 과제',
        category: TaskCategory.coding,
        dueDate: sundayDue,
        estimatedMinutes: 350,
        subTasks: const [],
        createdAt: monday,
      );

      // 쉬는 날 없을 때: 7일 -> 일일 50분 (🟢 안전)
      expect(task.remainingDays(monday), 7);
      expect(task.dailyRecommendedMinutes(monday), 50);
      expect(task.riskLevel(monday), RiskLevel.safe);

      // 토·일 제외 시: 5일 -> 일일 70분 (🟡 주의)
      expect(task.remainingDays(monday, weekendOff), 5);
      expect(task.dailyRecommendedMinutes(monday, weekendOff), 70);
      expect(task.riskLevel(monday, weekendOff), RiskLevel.warning);

      // 모든 요일을 제외해도 0으로 나누지 않고 최소 1일 보장
      const allDays = {1, 2, 3, 4, 5, 6, 7};
      expect(task.remainingDays(monday, allDays), 1);

      // 하루 최대 집중 한도(180분) 초과 과부하 판정
      const settings = DefenseScheduleSettings(
        excludedWeekdays: weekendOff,
        dailyMaxMinutes: 180,
      );
      expect(settings.isOverloaded(180), isFalse);
      expect(settings.overloadMinutes(180), 0);
      expect(settings.isOverloaded(250), isTrue);
      expect(settings.overloadMinutes(250), 70);
      expect(settings.excludedWeekdaysLabel, '토, 일');
    });

    test('25분 방어 스탬프: 누적 시간 증가 시 슬롯 축소 방지 및 초과 달성 스탬프 유지 검증', () {
      final now = DateTime(2026, 11, 16, 14, 0);
      final due = DateTime(2026, 11, 18, 23, 59); // 3일 가용

      // 예상 180분 / 3일 = 일일 60분 -> 목표 슬롯 3개 고정
      final initial = Task(
        id: 'stamp_1',
        title: '스탬프 테스트 과제',
        category: TaskCategory.coding,
        dueDate: due,
        estimatedMinutes: 180,
        completedMinutes: 0,
        subTasks: const [],
        createdAt: now,
      );
      expect(initial.dailyTargetStampSlots(now), 3);
      expect(initial.completedStampCount, 0);

      // 75분(3슬롯) 달성 후에도 목표 슬롯은 여전히 3개로 유지
      final afterThree = initial.copyWith(completedMinutes: 75);
      expect(afterThree.dailyTargetStampSlots(now), 3);
      expect(afterThree.completedStampCount, 3);

      // 100분(4슬롯) 초과 달성 시에도 스탬프가 잘리지 않고 4개(초과 +1) 유지
      final afterFour = initial.copyWith(completedMinutes: 100);
      expect(afterFour.dailyTargetStampSlots(now), 3);
      expect(afterFour.completedStampCount, 4);
    });

    test('구체적 체크리스트 자동 생성: 유형별 6단계 + 제목 키워드·장시간 과제 맞춤 단계 검증', () {
      for (final category in TaskCategory.values) {
        expect(category.defaultSteps.length, 6);
      }

      final smartCoding = TaskStorageService.buildSmartStepTitles(
        category: TaskCategory.coding,
        title: '자료구조 BST 구현 및 Flutter 앱 UI 시연',
        estimatedMinutes: 300,
      );
      expect(
        smartCoding,
        contains('시간·공간 복잡도 분석 및 반례 테스트 케이스 점검'),
      );
      expect(
        smartCoding,
        contains('모바일·웹 화면 레이아웃 및 버튼·입력 동작 테스트'),
      );
      expect(
        smartCoding,
        contains('시연 데모 환경·백업 영상 및 파일 호환성 사전 점검'),
      );
      expect(
        smartCoding,
        contains('중간 점검: 전체 진행률 50% 확인 및 남은 일정 재조정'),
      );
    });

    test('25분 주기 타이머 알림 블록 계산 검증 (25분, 50분, 75분)', () {
      expect(TimerNotifier.completedBlocks(0), 0);
      expect(TimerNotifier.completedBlocks(25 * 60 - 1), 0);
      expect(TimerNotifier.completedBlocks(25 * 60), 1);
      expect(TimerNotifier.completedBlocks(50 * 60), 2);
      expect(TimerNotifier.completedBlocks(75 * 60 + 10), 3);
    });

    test('향후 7일 방어 부하 계산: 쉬는 날 휴무 처리, 과부하 판정 및 마감일 카운트 검증', () {
      // 2026-11-16(월) 기준, 2026-11-22(일) 마감 과제 1건 (토·일 휴무 -> 5일 가용, 350분 -> 일일 70분)
      final monday = DateTime(2026, 11, 16, 14, 0);
      final sundayDue = DateTime(2026, 11, 22, 23, 59);
      const settings = DefenseScheduleSettings(
        excludedWeekdays: {DateTime.saturday, DateTime.sunday},
        dailyMaxMinutes: 60,
      );

      final task = Task(
        id: 'weekly_1',
        title: '주간 부하 테스트 과제',
        category: TaskCategory.coding,
        dueDate: sundayDue,
        estimatedMinutes: 350,
        subTasks: const [],
        createdAt: monday,
      );

      final loads = buildWeeklyDefenseLoads(
        [task],
        currentTime: monday,
        settings: settings,
      );
      expect(loads.length, 7);
      // 월~금(index 0..4): 일일 70분 (> 한도 60분 -> 과부하)
      expect(loads[0].recommendedMinutes, 70);
      expect(loads[0].isRestDay, isFalse);
      expect(loads[0].isOverloaded, isTrue);
      // 토·일(index 5, 6): 휴무 -> 0분, 과부하 아님, 일요일 마감일 카운트 1
      expect(loads[5].isRestDay, isTrue);
      expect(loads[5].recommendedMinutes, 0);
      expect(loads[6].isRestDay, isTrue);
      expect(loads[6].dueTaskCount, 1);
    });
  });

  testWidgets('메인 대시보드 렌더링 및 샘플 과제 표시 테스트', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TaskDefenseApp());
    await tester.pumpAndSettle();

    expect(find.text('과제 방어전'), findsOneWidget);
    expect(find.text('오늘 방어해야 할 총 권장 시간'), findsOneWidget);
    expect(find.text('향후 7일 방어 부하'), findsOneWidget);
    expect(find.text('새 과제 방어'), findsOneWidget);

    // 심야 방어 모드(다크 모드) 토글 동작 확인
    final darkToggle = find.byIcon(Icons.dark_mode_rounded);
    expect(darkToggle, findsOneWidget);
    await tester.tap(darkToggle);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);
  });

  testWidgets('집중 타이머: 시연용 +25분 빨리감기 시 연장 집중(+MM:SS) 유지 및 전체 시간 합산 테스트',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime(2026, 12, 9, 14, 0);
    Task? savedTask;
    final task = Task(
      id: 'timer_test_1',
      title: '타이머 연장 테스트 과제',
      category: TaskCategory.coding,
      dueDate: now.add(const Duration(days: 3)),
      estimatedMinutes: 180,
      subTasks: TaskStorageService.generateDefaultSubTasks(
        'timer_test_1',
        TaskCategory.coding,
      ),
      createdAt: now,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: TaskDetailScreen(
          task: task,
          onTaskUpdated: (updated) => savedTask = updated,
          onTaskDeleted: () {},
        ),
      ),
    );

    final startButton = find.text('25분 시작');
    await tester.ensureVisible(startButton);
    await tester.tap(startButton);
    await tester.pump();

    expect(find.text('🔥 집중 방어 중'), findsOneWidget);

    // 1차 +25분 빨리감기 -> 초기화되지 않고 연장 집중 모드 전환
    final fastForwardBtn = find.text('시연용: 타이머 +25분 빨리감기 (연장·알림)');
    await tester.tap(fastForwardBtn);
    await tester.pump();
    expect(find.text('🔥 목표 달성 · 연장 집중 중'), findsOneWidget);
    expect(find.text('+00:00'), findsOneWidget);

    // 2차 +25분 빨리감기 -> +25:00 연장 집중 계속 유지
    await tester.tap(fastForwardBtn);
    await tester.pump();
    expect(find.text('+25:00'), findsOneWidget);

    // 기록 후 종료 -> 전체 50분이 누적 진행 시간에 합산됨
    await tester.tap(find.text('기록 후 종료'));
    await tester.pumpAndSettle();
    expect(find.text('대기 중'), findsOneWidget);
    expect(savedTask?.completedMinutes, 50);
  });
}
