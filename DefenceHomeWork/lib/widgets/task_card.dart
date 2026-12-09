import 'package:flutter/material.dart';
import '../models/task_models.dart';
import '../theme/neo_pop_theme.dart';
import 'risk_badge.dart';

/// 메인 대시보드에 표시되는 개별 과제 방어 카드 위젯
class TaskCard extends StatelessWidget {
  final Task task;
  final DateTime currentTime;
  final Set<int> excludedWeekdays;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const TaskCard({
    super.key,
    required this.task,
    required this.currentTime,
    this.excludedWeekdays = const {},
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final risk = task.riskLevel(currentTime, excludedWeekdays);
    final overdue = task.isOverdue(currentTime);
    final dailyMinutes = task.dailyRecommendedMinutes(
      currentTime,
      excludedWeekdays,
    );
    final checklistPercent = (task.checklistProgress * 100).round();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: NeoPopTheme.cardDecoration(
        isDark: isDark,
        radius: 22,
        borderColor: risk == RiskLevel.danger
            ? NeoPopTheme.popCoral
            : NeoPopTheme.border(isDark),
        borderWidth: risk == RiskLevel.danger ? 2.0 : 1.5,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 상단: 위기 등급 배지 + 카테고리 태그 + D-Day + 더보기 메뉴
              Row(
                children: [
                  RiskBadge(riskLevel: risk, isOverdue: overdue),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          task.category.icon,
                          size: 13,
                          color: const Color(0xFF475569),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          task.category.label,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: overdue
                          ? const Color(0xFFFFEBEE)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      task.dDayLabel(currentTime),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: overdue
                            ? const Color(0xFFE53935)
                            : const Color(0xFF334155),
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(
                      Icons.more_vert_rounded,
                      size: 20,
                      color: Color(0xFF64748B),
                    ),
                    padding: EdgeInsets.zero,
                    onSelected: (value) {
                      if (value == 'edit') {
                        onEdit();
                      } else if (value == 'delete') {
                        onDelete();
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('과제 수정'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: Color(0xFFE53935),
                            ),
                            SizedBox(width: 8),
                            Text(
                              '과제 삭제',
                              style: TextStyle(color: Color(0xFFE53935)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 과제 제목
              Text(
                task.title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: task.isDefenseSuccess
                      ? const Color(0xFF94A3B8)
                      : (isDark
                          ? const Color(0xFFF1F5F9)
                          : const Color(0xFF0F172A)),
                  decoration: task.isDefenseSuccess
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              const SizedBox(height: 6),

              // 마감일 및 잔여 시간 안내 (좁은 모바일 화면에서도 카드 밖으로 넘치지 않도록 Wrap 처리)
              Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 13,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '마감: ${formatDueDateKorean(task.dueDate)} (${task.remainingDays(currentTime, excludedWeekdays)}일 가용)',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark
                              ? const Color(0xFFCBD5E1)
                              : const Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.timelapse_rounded,
                        size: 14,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '누적 ${formatMinutesKorean(task.completedMinutes)} / 총 ${formatMinutesKorean(task.estimatedMinutes)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark
                              ? const Color(0xFFCBD5E1)
                              : const Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 핵심 역산 결과 박스: 오늘의 권장 투자 시간 (다크/라이트 모드 모두 고대비 가독성 확보)
              Builder(
                builder: (context) {
                  final bannerFg = isDark
                      ? switch (risk) {
                          RiskLevel.danger => const Color(0xFFFF8A80),
                          RiskLevel.warning => const Color(0xFFFFD54F),
                          RiskLevel.safe => const Color(0xFF69F0AE),
                          RiskLevel.completed => const Color(0xFF80D8FF),
                        }
                      : risk.color;
                  final bannerBg = isDark
                      ? risk.color.withValues(alpha: 0.22)
                      : risk.backgroundColor;

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: bannerBg,
                      borderRadius: BorderRadius.circular(12),
                      border: isDark
                          ? Border.all(
                              color: bannerFg.withValues(alpha: 0.45),
                              width: 1.2,
                            )
                          : null,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          task.isDefenseSuccess
                              ? Icons.workspace_premium_rounded
                              : Icons.bolt_rounded,
                          color: bannerFg,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            task.isDefenseSuccess
                                ? '방어 성공! 모든 목표를 완수했습니다'
                                : '오늘 권장 방어 시간: ${formatMinutesKorean(dailyMinutes)} ($dailyMinutes분)',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: bannerFg,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 13,
                          color: bannerFg,
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),

              // 하단 체크리스트 진행률 프로그레스 바
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '단계별 체크리스트 (${task.checkedSubTaskCount}/${task.subTasks.length})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? const Color(0xFFCBD5E1)
                          : const Color(0xFF475569),
                    ),
                  ),
                  Text(
                    '$checklistPercent%',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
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
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: task.checklistProgress,
                  minHeight: 7,
                  backgroundColor: isDark
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFE2E8F0),
                  valueColor: AlwaysStoppedAnimation<Color>(risk.color),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
