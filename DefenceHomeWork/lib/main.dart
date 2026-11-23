import 'package:flutter/material.dart';

void main() {
  runApp(const DefenceHomeworkApp());
}

class DefenceHomeworkApp extends StatelessWidget {
  const DefenceHomeworkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '과제 방어전',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E3A8A),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
        useMaterial3: true,
      ),
      home: const DashboardScreen(),
    );
  }
}

enum _RiskLevel {
  danger(
    label: '위험',
    color: Color(0xFFE53935),
    bgColor: Color(0xFFFFEBEE),
    icon: Icons.warning_rounded,
  ),
  warning(
    label: '주의',
    color: Color(0xFFFB8C00),
    bgColor: Color(0xFFFFF3E0),
    icon: Icons.schedule_rounded,
  ),
  safe(
    label: '안전',
    color: Color(0xFF43A047),
    bgColor: Color(0xFFE8F5E9),
    icon: Icons.verified_user_rounded,
  );

  const _RiskLevel({
    required this.label,
    required this.color,
    required this.bgColor,
    required this.icon,
  });

  final String label;
  final Color color;
  final Color bgColor;
  final IconData icon;
}

class _SampleTaskItem {
  const _SampleTaskItem({
    required this.title,
    required this.category,
    required this.dDayLabel,
    required this.dailyMinutesText,
    required this.completedSteps,
    required this.totalSteps,
    required this.riskLevel,
  });

  final String title;
  final String category;
  final String dDayLabel;
  final String dailyMinutesText;
  final int completedSteps;
  final int totalSteps;
  final _RiskLevel riskLevel;
}

const List<_SampleTaskItem> _sampleTasks = [
  _SampleTaskItem(
    title: '운영체제 프로세스 스케줄링 구현',
    category: '코딩/실습',
    dDayLabel: 'D-1',
    dailyMinutesText: '하루 2시간 40분',
    completedSteps: 1,
    totalSteps: 4,
    riskLevel: _RiskLevel.danger,
  ),
  _SampleTaskItem(
    title: '자료구조 코딩 과제 3',
    category: '코딩/실습',
    dDayLabel: 'D-3',
    dailyMinutesText: '하루 1시간 12분',
    completedSteps: 2,
    totalSteps: 4,
    riskLevel: _RiskLevel.warning,
  ),
  _SampleTaskItem(
    title: '소프트웨어공학 팀플 발표 PPT',
    category: '팀플/발표',
    dDayLabel: 'D-5',
    dailyMinutesText: '하루 45분',
    completedSteps: 2,
    totalSteps: 4,
    riskLevel: _RiskLevel.safe,
  ),
  _SampleTaskItem(
    title: '웹프로그래밍 기말 범위 1회독',
    category: '시험 공부',
    dDayLabel: 'D-9',
    dailyMinutesText: '하루 35분',
    completedSteps: 1,
    totalSteps: 4,
    riskLevel: _RiskLevel.safe,
  ),
];

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Row(
          children: [
            Icon(Icons.shield_rounded, color: Color(0xFF1E3A8A)),
            SizedBox(width: 8),
            Text(
              '과제 방어전',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              avatar: const Icon(
                Icons.today_rounded,
                size: 16,
                color: Color(0xFF1E3A8A),
              ),
              label: const Text(
                '오늘 방어 중 4건',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1E3A8A),
                ),
              ),
              backgroundColor: const Color(0xFFE0E7FF),
              side: BorderSide.none,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          const _TodaySummaryCard(),
          const SizedBox(height: 20),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '방어 중인 과제',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              Text(
                '위험 → 주의 → 안전 순',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final task in _sampleTasks) ...[
            _TaskCard(task: task),
            const SizedBox(height: 12),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {},
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          '새 과제 방어',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _TodaySummaryCard extends StatelessWidget {
  const _TodaySummaryCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E3A8A).withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '오늘 방어해야 할 총 시간',
            style: TextStyle(
              color: Color(0xFFDBEAFE),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '5시간 12분',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              SizedBox(width: 8),
              Text(
                '권장 투자',
                style: TextStyle(
                  color: Color(0xFFBFDBFE),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _SummaryCountPill(label: '위험', count: '1', dotColor: Color(0xFFFF8A80)),
                _SummaryCountPill(label: '주의', count: '1', dotColor: Color(0xFFFFCC80)),
                _SummaryCountPill(label: '안전', count: '2', dotColor: Color(0xFFA5D6A7)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCountPill extends StatelessWidget {
  const _SummaryCountPill({
    required this.label,
    required this.count,
    required this.dotColor,
  });

  final String label;
  final String count;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$label $count',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task});

  final _SampleTaskItem task;

  @override
  Widget build(BuildContext context) {
    final progress = task.completedSteps / task.totalSteps;
    final percent = (progress * 100).round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: task.riskLevel == _RiskLevel.danger
              ? task.riskLevel.color.withValues(alpha: 0.35)
              : const Color(0xFFE2E8F0),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _RiskBadge(level: task.riskLevel),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  task.category,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
              const Spacer(),
              Text(
                task.dDayLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: task.riskLevel.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            task.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.timer_outlined,
                size: 16,
                color: task.riskLevel.color,
              ),
              const SizedBox(width: 6),
              Text(
                '일일 권장: ${task.dailyMinutesText}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF334155),
                ),
              ),
              const Spacer(),
              Text(
                '${task.completedSteps}/${task.totalSteps}단계 ($percent%)',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor: AlwaysStoppedAnimation<Color>(task.riskLevel.color),
            ),
          ),
        ],
      ),
    );
  }
}

class _RiskBadge extends StatelessWidget {
  const _RiskBadge({required this.level});

  final _RiskLevel level;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: level.bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(level.icon, size: 14, color: level.color),
          const SizedBox(width: 4),
          Text(
            level.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: level.color,
            ),
          ),
        ],
      ),
    );
  }
}
