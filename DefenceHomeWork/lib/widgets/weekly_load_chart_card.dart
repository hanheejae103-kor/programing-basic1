import 'dart:math';
import 'package:flutter/material.dart';
import '../models/task_models.dart';
import '../theme/neo_pop_theme.dart';

/// 향후 7일간 요일별 예상 방어 부하량 막대그래프 카드
class WeeklyLoadChartCard extends StatelessWidget {
  final List<DailyDefenseLoad> loads;
  final int dailyMaxMinutes;
  final VoidCallback? onTapSettings;

  const WeeklyLoadChartCard({
    super.key,
    required this.loads,
    required this.dailyMaxMinutes,
    this.onTapSettings,
  });

  static String _formatCompact(int minutes) {
    if (minutes <= 0) return '0m';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h > 0 && m > 0) return '${h}h${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final maxMinutes = loads.fold<int>(
      max(60, dailyMaxMinutes),
      (prev, item) => max(prev, item.recommendedMinutes),
    );
    final overloadedDays = loads.where((d) => d.isOverloaded).length;

    const titleColor = Colors.white;
    const mutedTextColor = Color(0xFFB4B1C8);
    const trackColor = Color(0xFF29273D);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: NeoPopTheme.darkInkCardDecoration(
        radius: 24,
        borderColor: isDark ? const Color(0xFF3A3752) : NeoPopTheme.ink,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bar_chart_rounded,
                color: NeoPopTheme.peach,
                size: 20,
              ),
              const SizedBox(width: 6),
              const Text(
                '향후 7일 방어 부하',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: titleColor,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: onTapSettings,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: overloadedDays > 0
                        ? NeoPopTheme.popCoral
                        : NeoPopTheme.peach,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    overloadedDays > 0
                        ? '🔥 과부하 $overloadedDays일'
                        : '한도 ${formatMinutesKorean(dailyMaxMinutes)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: overloadedDays > 0
                          ? Colors.white
                          : NeoPopTheme.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 98,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(loads.length, (idx) {
                final item = loads[idx];
                final isToday = idx == 0;
                final ratio = maxMinutes > 0
                    ? (item.recommendedMinutes / maxMinutes).clamp(0.0, 1.0)
                    : 0.0;
                final barHeight = item.isRestDay
                    ? 8.0
                    : (item.recommendedMinutes == 0
                        ? 6.0
                        : max(12.0, ratio * 52.0));
                final weekdayLabel = weekdays[item.date.weekday - 1];

                final List<Color> barColors = item.isRestDay
                    ? const [Color(0xFF474463), Color(0xFF3B3854)]
                    : item.isOverloaded
                        ? const [Color(0xFFFF6B6B), Color(0xFFFF9F68)]
                        : const [NeoPopTheme.peachDeep, NeoPopTheme.peach];

                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        item.isRestDay
                            ? '휴무'
                            : _formatCompact(item.recommendedMinutes),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: item.isOverloaded
                              ? const Color(0xFFEA580C)
                              : mutedTextColor,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        width: 22,
                        height: 54,
                        alignment: Alignment.bottomCenter,
                        decoration: BoxDecoration(
                          color: trackColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          width: 22,
                          height: barHeight,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: barColors,
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isToday ? '오늘' : weekdayLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  isToday ? FontWeight.w900 : FontWeight.w600,
                              color: isToday
                                  ? const Color(0xFF6366F1)
                                  : mutedTextColor,
                            ),
                          ),
                          if (item.dueTaskCount > 0) ...[
                            const SizedBox(width: 2),
                            Container(
                              width: 5,
                              height: 5,
                              decoration: const BoxDecoration(
                                color: Color(0xFFEF4444),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const _LegendDot(
                color: NeoPopTheme.peach,
                label: '정상',
                textColor: mutedTextColor,
              ),
              const SizedBox(width: 10),
              const _LegendDot(
                color: NeoPopTheme.popCoral,
                label: '한도 초과',
                textColor: mutedTextColor,
              ),
              const SizedBox(width: 10),
              const _LegendDot(
                color: Color(0xFF474463),
                label: '쉬는 날',
                textColor: mutedTextColor,
              ),
              const Spacer(),
              const _LegendDot(
                color: Color(0xFFEF4444),
                label: '마감일',
                textColor: mutedTextColor,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  final Color textColor;

  const _LegendDot({
    required this.color,
    required this.label,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ],
    );
  }
}
