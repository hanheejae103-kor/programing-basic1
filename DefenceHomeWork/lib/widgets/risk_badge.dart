import 'package:flutter/material.dart';
import '../models/task_models.dart';

/// 8절 비기능 요구사항: 색맹·색약 접근성을 위해 색상 + 아이콘 + 텍스트 배지를 병기하는 위기 등급 배지 위젯
class RiskBadge extends StatelessWidget {
  final RiskLevel riskLevel;
  final bool isOverdue;
  final bool large;

  const RiskBadge({
    super.key,
    required this.riskLevel,
    this.isOverdue = false,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final textLabel = isOverdue && riskLevel == RiskLevel.danger
        ? '${riskLevel.emoji} ${riskLevel.label} · 마감 초과'
        : '${riskLevel.emoji} ${riskLevel.label}';

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 10,
        vertical: large ? 6 : 4,
      ),
      decoration: BoxDecoration(
        color: riskLevel.backgroundColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: riskLevel.color.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            riskLevel.icon,
            size: large ? 18 : 15,
            color: riskLevel.color,
          ),
          const SizedBox(width: 5),
          Text(
            textLabel,
            style: TextStyle(
              color: riskLevel.color,
              fontWeight: FontWeight.w800,
              fontSize: large ? 13.5 : 12,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}
