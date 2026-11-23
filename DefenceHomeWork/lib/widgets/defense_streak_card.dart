import 'package:flutter/material.dart';

/// 7일간의 방어 시간 및 연속 방어 스트릭(Streak) 잔디 위젯
class DefenseStreakCard extends StatelessWidget {
  final Map<String, int> history;
  final DateTime currentTime;

  const DefenseStreakCard({
    super.key,
    required this.history,
    required this.currentTime,
  });

  int get currentStreak {
    int streak = 0;
    // 오늘부터 과거로 거슬러 올라가며 연속 방어 일수 카운트
    DateTime checkDate = currentTime;
    while (true) {
      final key = _formatKey(checkDate);
      final minutes = history[key] ?? 0;
      if (minutes > 0) {
        streak++;
        checkDate = checkDate.subtract(const Duration(days: 1));
      } else {
        // 만약 오늘 아직 안 했더라도 어제까지 연속이었으면 유지
        if (checkDate.year == currentTime.year &&
            checkDate.month == currentTime.month &&
            checkDate.day == currentTime.day) {
          checkDate = checkDate.subtract(const Duration(days: 1));
          continue;
        }
        break;
      }
    }
    return streak;
  }

  static String _formatKey(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  @override
  Widget build(BuildContext context) {
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    // 최근 7일 날짜 목록
    final recentDays = List.generate(7, (i) {
      return currentTime.subtract(Duration(days: 6 - i));
    });

    final totalWeekMinutes = recentDays.fold<int>(0, (sum, d) {
      return sum + (history[_formatKey(d)] ?? 0);
    });

    final streak = currentStreak;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.local_fire_department_rounded,
                        color: Color(0xFFD97706), size: 16),
                    const SizedBox(width: 4),
                    Text(
                      streak > 0 ? '$streak일 연속 방어 중!' : '오늘의 방어를 시작하세요!',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                '이번 주 총 ${totalWeekMinutes ~/ 60}시간 ${totalWeekMinutes % 60}분 집중',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 7일 잔디 그리드
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: recentDays.map((date) {
              final key = _formatKey(date);
              final minutes = history[key] ?? 0;
              final isToday = date.year == currentTime.year &&
                  date.month == currentTime.month &&
                  date.day == currentTime.day;

              Color cellColor;
              if (minutes == 0) {
                cellColor = const Color(0xFFF1F5F9);
              } else if (minutes < 30) {
                cellColor = const Color(0xFFC7D2FE);
              } else if (minutes < 60) {
                cellColor = const Color(0xFF818CF8);
              } else {
                cellColor = const Color(0xFF4F46E5);
              }

              return Column(
                children: [
                  Text(
                    weekdays[date.weekday - 1],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                      color: isToday
                          ? const Color(0xFF4F46E5)
                          : const Color(0xFF94A3B8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: cellColor,
                      borderRadius: BorderRadius.circular(10),
                      border: isToday
                          ? Border.all(color: const Color(0xFF4F46E5), width: 2)
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: minutes > 0
                        ? Text(
                            '$minutes',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: minutes >= 30 ? Colors.white : const Color(0xFF312E81),
                            ),
                          )
                        : const SizedBox(),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${date.day}일',
                    style: TextStyle(
                      fontSize: 10,
                      color: isToday ? const Color(0xFF4F46E5) : const Color(0xFF94A3B8),
                      fontWeight: isToday ? FontWeight.w700 : FontWeight.normal,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
