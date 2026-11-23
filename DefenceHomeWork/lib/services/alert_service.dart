import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/task_models.dart';
import 'webhook_client.dart';

/// 마감 경보 알림 설정 모델
class AlertSettings {
  final String webhookUrl;
  final bool dailyAlarmEnabled;
  final int alarmHour;
  final int alarmMinute;
  final bool streakWarningEnabled;

  const AlertSettings({
    this.webhookUrl = '',
    this.dailyAlarmEnabled = true,
    this.alarmHour = 19,
    this.alarmMinute = 0,
    this.streakWarningEnabled = true,
  });

  AlertSettings copyWith({
    String? webhookUrl,
    bool? dailyAlarmEnabled,
    int? alarmHour,
    int? alarmMinute,
    bool? streakWarningEnabled,
  }) {
    return AlertSettings(
      webhookUrl: webhookUrl ?? this.webhookUrl,
      dailyAlarmEnabled: dailyAlarmEnabled ?? this.dailyAlarmEnabled,
      alarmHour: alarmHour ?? this.alarmHour,
      alarmMinute: alarmMinute ?? this.alarmMinute,
      streakWarningEnabled: streakWarningEnabled ?? this.streakWarningEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'webhookUrl': webhookUrl,
        'dailyAlarmEnabled': dailyAlarmEnabled,
        'alarmHour': alarmHour,
        'alarmMinute': alarmMinute,
        'streakWarningEnabled': streakWarningEnabled,
      };

  factory AlertSettings.fromJson(Map<String, dynamic> json) {
    return AlertSettings(
      webhookUrl: json['webhookUrl'] as String? ?? '',
      dailyAlarmEnabled: json['dailyAlarmEnabled'] as bool? ?? true,
      alarmHour: json['alarmHour'] as int? ?? 19,
      alarmMinute: json['alarmMinute'] as int? ?? 0,
      streakWarningEnabled: json['streakWarningEnabled'] as bool? ?? true,
    );
  }
}

/// 카카오톡/디스코드/슬랙 마감 경보 메시지 생성 및 웹훅 발송 서비스
class AlertService {
  static const String _settingsKey = 'task_defense_alert_settings_v1';

  Future<AlertSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null) return const AlertSettings();
    try {
      return AlertSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AlertSettings();
    }
  }

  Future<void> saveSettings(AlertSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  /// 카카오톡 '나와의 채팅' 공유 및 알림 미리보기용 텍스트 생성
  static String buildKakaoAlertText(
    List<Task> tasks, {
    DateTime? currentTime,
    String appLink = 'http://localhost:8080',
    Set<int> excludedWeekdays = const {},
  }) {
    final now = currentTime ?? DateTime.now();
    final activeTasks = tasks.where((t) => !t.isDefenseSuccess).toList();

    if (activeTasks.isEmpty) {
      return '[🛡️ 과제 방어전 알림]\n'
          '현재 진행 중인 과제가 모두 방어 완료되었습니다! 🎉\n'
          '오늘 밤은 밤샘 걱정 없이 푹 쉬세요.';
    }

    final totalTodayMinutes = activeTasks.fold<int>(
      0,
      (sum, t) => sum + t.dailyRecommendedMinutes(now, excludedWeekdays),
    );
    final topTask = activeTasks.first;
    final topRisk = topTask.riskLevel(now, excludedWeekdays);
    final topDaily = topTask.dailyRecommendedMinutes(now, excludedWeekdays);

    final buffer = StringBuffer();
    buffer.writeln('[🚨 과제 방어전 마감 경보]');
    buffer.writeln('');
    buffer.writeln(
      '오늘 총 ${formatMinutesKorean(totalTodayMinutes)}($totalTodayMinutes분)만 방어하면 마감 전날 밤샘을 막을 수 있습니다!',
    );
    buffer.writeln('');
    buffer.writeln(
      '🔥 최우선 방어 과제: ${topTask.title}',
    );
    buffer.writeln(
      '   • 상태: ${topRisk.emoji} ${topRisk.label} (${topTask.dDayLabel(now)})',
    );
    buffer.writeln(
      '   • 오늘 권장 시간: ${formatMinutesKorean(topDaily)} ($topDaily분)',
    );

    if (activeTasks.length > 1) {
      buffer.writeln('');
      buffer.writeln('📋 외 진행 중인 과제 ${activeTasks.length - 1}건:');
      for (final t in activeTasks.skip(1).take(3)) {
        final r = t.riskLevel(now, excludedWeekdays);
        final d = t.dailyRecommendedMinutes(now, excludedWeekdays);
        buffer.writeln(
          '   - ${r.emoji} ${t.title} (${t.dDayLabel(now)}, 오늘 ${formatMinutesKorean(d)})',
        );
      }
    }

    buffer.writeln('');
    buffer.write('👉 지금 바로 25분 방어하러 가기: $appLink');
    return buffer.toString();
  }

  /// 디스코드 또는 슬랙 Webhook URL로 실제 경보 메시지 발송
  static Future<({bool success, String message})> sendWebhookAlert({
    required String webhookUrl,
    required List<Task> tasks,
    DateTime? currentTime,
    String appLink = 'http://localhost:8080',
    Set<int> excludedWeekdays = const {},
  }) async {
    final trimmed = webhookUrl.trim();
    if (trimmed.isEmpty) {
      return (success: false, message: '디스코드 또는 슬랙 Webhook URL을 입력해 주세요.');
    }

    final now = currentTime ?? DateTime.now();
    final activeTasks = tasks.where((t) => !t.isDefenseSuccess).toList();
    final isDiscord = trimmed.contains('discord.com/api/webhooks') ||
        trimmed.contains('discordapp.com/api/webhooks');

    String jsonBody;
    if (isDiscord) {
      final totalTodayMinutes = activeTasks.fold<int>(
        0,
        (sum, t) => sum + t.dailyRecommendedMinutes(now, excludedWeekdays),
      );
      final highestRisk = activeTasks.isEmpty
          ? RiskLevel.completed
          : activeTasks.first.riskLevel(now, excludedWeekdays);
      final embedColor = switch (highestRisk) {
        RiskLevel.danger => 0xE53935,
        RiskLevel.warning => 0xFB8C00,
        RiskLevel.safe => 0x43A047,
        RiskLevel.completed => 0x1E88E5,
      };

      final fields = activeTasks.take(5).map((t) {
        final r = t.riskLevel(now, excludedWeekdays);
        final d = t.dailyRecommendedMinutes(now, excludedWeekdays);
        return {
          'name': '${r.emoji} ${t.title} (${t.dDayLabel(now)})',
          'value':
              '오늘 권장: **${formatMinutesKorean(d)}** | 잔여: ${formatMinutesKorean(t.remainingMinutes)} | 등급: **${r.label}**',
          'inline': false,
        };
      }).toList();

      jsonBody = jsonEncode({
        'username': '과제 방어전 경보봇 🛡️',
        'embeds': [
          {
            'title': activeTasks.isEmpty
                ? '🛡️ 모든 과제 방어 성공!'
                : '🚨 오늘 방어해야 할 총 시간: ${formatMinutesKorean(totalTodayMinutes)} ($totalTodayMinutes분)',
            'description': activeTasks.isEmpty
                ? '현재 진행 중인 과제가 없습니다. 오늘 밤은 푹 쉬세요!'
                : '오늘 목표 시간만 채우면 마감 전날 밤샘을 막을 수 있습니다.\n👉 [지금 바로 방어하러 가기]($appLink)',
            'color': embedColor,
            'fields': fields,
            'footer': {
              'text': '과제 방어전 (Task Defense) • 마감일 기반 백워드 일정 역산',
            },
          },
        ],
      });
    } else {
      // Slack Webhook 또는 일반 JSON Webhook
      final plainText = buildKakaoAlertText(
        tasks,
        currentTime: now,
        appLink: appLink,
      );
      jsonBody = jsonEncode({'text': plainText});
    }

    return postWebhookJson(url: trimmed, jsonBody: jsonBody);
  }
}
