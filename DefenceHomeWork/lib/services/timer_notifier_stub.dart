/// 비웹 환경(테스트·모바일)용 25분 타이머 알림 스텁
class TimerNotifier {
  static const int blockSeconds = 25 * 60;

  /// 경과 초(elapsedSeconds) 기준 완료된 25분 블록 수 계산 (25분=1, 50분=2, 75분=3...)
  static int completedBlocks(int elapsedSeconds) {
    if (elapsedSeconds < blockSeconds) return 0;
    return elapsedSeconds ~/ blockSeconds;
  }

  static Future<void> requestPermission() async {}

  static void notify25MinMilestone({
    required String taskTitle,
    required int blockIndex,
    required int totalMinutes,
  }) {}
}
