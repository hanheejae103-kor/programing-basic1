import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/task_models.dart';
import '../services/alert_service.dart';

/// 카카오톡/디스코드/슬랙 마감 경보 알림 및 유입 유도 설정 화면
class AlertSettingsScreen extends StatefulWidget {
  final List<Task> tasks;
  final Set<int> excludedWeekdays;

  const AlertSettingsScreen({
    super.key,
    required this.tasks,
    this.excludedWeekdays = const {},
  });

  @override
  State<AlertSettingsScreen> createState() => _AlertSettingsScreenState();
}

class _AlertSettingsScreenState extends State<AlertSettingsScreen> {
  final AlertService _alertService = AlertService();
  final TextEditingController _webhookController = TextEditingController();

  AlertSettings _settings = const AlertSettings();
  bool _isLoading = true;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _webhookController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final loaded = await _alertService.loadSettings();
    if (!mounted) return;
    setState(() {
      _settings = loaded;
      _webhookController.text = loaded.webhookUrl;
      _isLoading = false;
    });
  }

  Future<void> _saveSettings(AlertSettings updated) async {
    setState(() {
      _settings = updated;
    });
    await _alertService.saveSettings(updated);
  }

  Future<void> _pickAlarmTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _settings.alarmHour,
        minute: _settings.alarmMinute,
      ),
      helpText: '매일 마감 경보를 받을 시각 선택',
    );
    if (picked != null) {
      await _saveSettings(
        _settings.copyWith(
          alarmHour: picked.hour,
          alarmMinute: picked.minute,
        ),
      );
    }
  }

  Future<void> _copyKakaoMessage() async {
    final text = AlertService.buildKakaoAlertText(
      widget.tasks,
      excludedWeekdays: widget.excludedWeekdays,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('💬 카카오톡용 마감 경보 메시지가 복사되었습니다! [나와의 채팅]에 붙여넣어 보세요.'),
        backgroundColor: Color(0xFF3C1E1E),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _sendWebhookTest() async {
    final url = _webhookController.text.trim();
    await _saveSettings(_settings.copyWith(webhookUrl: url));

    setState(() => _isSending = true);
    final result = await AlertService.sendWebhookAlert(
      webhookUrl: url,
      tasks: widget.tasks,
      excludedWeekdays: widget.excludedWeekdays,
    );
    if (!mounted) return;
    setState(() => _isSending = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor:
            result.success ? const Color(0xFF43A047) : const Color(0xFFE53935),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatAlarmTime() {
    final h = _settings.alarmHour;
    final m = _settings.alarmMinute.toString().padLeft(2, '0');
    final period = h < 12 ? '오전' : '오후';
    final displayHour = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '$period $displayHour:$m';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final activeTasks =
        widget.tasks.where((t) => !t.isDefenseSuccess).toList();
    final totalMinutes = activeTasks.fold<int>(
      0,
      (sum, t) => sum + t.dailyRecommendedMinutes(now, widget.excludedWeekdays),
    );
    final topTask = activeTasks.isNotEmpty ? activeTasks.first : null;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          '마감 경보 알림 & 외부 연동',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        surfaceTintColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                // 1. 카카오톡 나에게 보내기 미리보기 + 원클릭 복사 카드
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFBACCE0), // 카카오톡 채팅방 배경톤
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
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
                              color: const Color(0xFFFEE500),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.chat_bubble_rounded,
                                  size: 14,
                                  color: Color(0xFF3C1E1E),
                                ),
                                SizedBox(width: 5),
                                Text(
                                  '카카오톡 마감 경보 미리보기',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF3C1E1E),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _formatAlarmTime(),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // 카카오톡 알림톡 스타일 말풍선
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: double.infinity,
                              color: const Color(0xFFFEE500),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              child: const Text(
                                '🛡️ 과제 방어전 경보 도착',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF3C1E1E),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    topTask == null
                                        ? '모든 과제를 성공적으로 방어했습니다! 🎉'
                                        : '[🚨 밤샘 방지 경보]\n${topTask.title} (${topTask.dDayLabel(now)})',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    topTask == null
                                        ? '오늘 밤은 마음 편히 쉬셔도 좋습니다.'
                                        : '오늘 최소 ${formatMinutesKorean(totalMinutes)}($totalMinutes분)만 방어하면 마감 전날 밤샘을 막을 수 있습니다.',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF475569),
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFFF8FAFC),
                                        foregroundColor:
                                            const Color(0xFF0F172A),
                                        side: const BorderSide(
                                          color: Color(0xFFE2E8F0),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                      onPressed: () =>
                                          Navigator.of(context).pop(),
                                      child: const Text(
                                        '👉 지금 바로 25분 방어하러 가기',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFFEE500),
                            foregroundColor: const Color(0xFF3C1E1E),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _copyKakaoMessage,
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: const Text(
                            '카카오톡 [나와의 채팅]용 경보 메시지 복사',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 2. 디스코드 / 슬랙 실시간 웹훅(Webhook) 연동 카드
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.rocket_launch_rounded,
                            color: Color(0xFF4F46E5),
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            '디스코드 / 슬랙 실시간 경보 발송 (Webhook)',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        '앱을 켜지 않아도 디스코드나 슬랙 채널로 오늘의 권장 방어 시간과 위기 등급 카드를 바로 받아볼 수 있습니다.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF64748B),
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _webhookController,
                        onChanged: (val) => _saveSettings(
                          _settings.copyWith(webhookUrl: val.trim()),
                        ),
                        decoration: InputDecoration(
                          labelText: 'Discord 또는 Slack Webhook URL',
                          hintText: 'https://discord.com/api/webhooks/...',
                          prefixIcon: const Icon(Icons.link_rounded),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF4F46E5),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _isSending ? null : _sendWebhookTest,
                          icon: _isSending
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 18),
                          label: Text(
                            _isSending
                                ? '경보 발송 중...'
                                : '지금 바로 마감 경보 발송 테스트',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          '💡 디스코드 웹훅 URL 10초 만에 만드는 법',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF475569),
                          ),
                        ),
                        children: [
                          Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: Text(
                              '1. 디스코드에서 나만의 서버(또는 팀플 채널) → 채널 설정(톱니바퀴) 클릭\n'
                              '2. [연동] → [웹후크] → [새 웹후크] 생성\n'
                              '3. [웹후크 URL 복사] 후 위 입력창에 붙여넣고 발송 테스트 클릭!',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 3. 리텐션 유도 알림 스케줄 설정
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '⏰ 매일 자동 유입 경보 스케줄',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          '매일 마감 방어 리마인더',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          '매일 ${_formatAlarmTime()}에 오늘의 권장 방어 시간 경보',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        value: _settings.dailyAlarmEnabled,
                        onChanged: (val) => _saveSettings(
                          _settings.copyWith(dailyAlarmEnabled: val),
                        ),
                      ),
                      if (_settings.dailyAlarmEnabled)
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            onPressed: _pickAlarmTime,
                            icon: const Icon(Icons.access_time_rounded, size: 16),
                            label: Text('알림 시각 변경 (${_formatAlarmTime()})'),
                          ),
                        ),
                      const Divider(height: 20),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          '🔥 밤 9시 스트릭 파괴 방지 경보',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: const Text(
                          '오후 9시까지 오늘 방어 기록이 0분이면 연속 방어 실드 유지 경고 발송',
                          style: TextStyle(fontSize: 12.5),
                        ),
                        value: _settings.streakWarningEnabled,
                        onChanged: (val) => _saveSettings(
                          _settings.copyWith(streakWarningEnabled: val),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
