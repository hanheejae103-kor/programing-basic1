import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// 웹 브라우저 환경용 25분 타이머 알림 (Web Notification API + Web Audio 알림음)
class TimerNotifier {
  static const int blockSeconds = 25 * 60;

  /// 경과 초(elapsedSeconds) 기준 완료된 25분 블록 수 계산 (25분=1, 50분=2, 75분=3...)
  static int completedBlocks(int elapsedSeconds) {
    if (elapsedSeconds < blockSeconds) return 0;
    return elapsedSeconds ~/ blockSeconds;
  }

  /// 사용자 버튼 클릭 시점에 브라우저 알림 권한 요청
  static Future<void> requestPermission() async {
    try {
      final notifCtor = globalContext['Notification'];
      if (notifCtor == null || notifCtor.isUndefinedOrNull) return;
      final ctorObj = notifCtor as JSObject;
      final perm = (ctorObj['permission'] as JSString?)?.toDart;
      if (perm == 'default') {
        final promise = ctorObj.callMethod<JSPromise?>('requestPermission'.toJS);
        if (promise != null) {
          await promise.toDart;
        }
      }
    } catch (_) {
      // 알림 미지원 브라우저에서는 조용히 무시
    }
  }

  /// 매 25분 도달 시 알림음 재생 + 브라우저 팝업 알림 발송
  static void notify25MinMilestone({
    required String taskTitle,
    required int blockIndex,
    required int totalMinutes,
  }) {
    _playChime();
    _showBrowserNotification(
      title: '🛡️ 과제 방어전 · $totalMinutes분 집중 달성!',
      body: '$taskTitle ($blockIndex번째 25분 블록 완료! 계속 이어서 집중할 수 있습니다)',
    );
  }

  /// Web Audio API로 경쾌한 2음("띵-동") 차임 재생 (외부 오디오 파일 불필요)
  static void _playChime() {
    try {
      final ctor = globalContext['AudioContext'] ??
          globalContext['webkitAudioContext'];
      if (ctor == null || ctor.isUndefinedOrNull) return;
      final ctx = (ctor as JSFunction).callAsConstructor<JSObject>();
      final now = (ctx['currentTime'] as JSNumber).toDartDouble;

      _playTone(ctx, frequency: 880.0, startTime: now, duration: 0.18);
      _playTone(ctx, frequency: 1174.66, startTime: now + 0.16, duration: 0.28);
    } catch (_) {
      // 오디오 재생 차단 시 무시
    }
  }

  static void _playTone(
    JSObject ctx, {
    required double frequency,
    required double startTime,
    required double duration,
  }) {
    final osc = ctx.callMethod<JSObject>('createOscillator'.toJS);
    final gain = ctx.callMethod<JSObject>('createGain'.toJS);
    final destination = ctx['destination'] as JSObject;

    osc['type'] = 'sine'.toJS;
    final freqParam = osc['frequency'] as JSObject;
    freqParam.callMethod<JSAny?>(
      'setValueAtTime'.toJS,
      frequency.toJS,
      startTime.toJS,
    );

    final gainParam = gain['gain'] as JSObject;
    gainParam.callMethod<JSAny?>(
      'setValueAtTime'.toJS,
      0.001.toJS,
      startTime.toJS,
    );
    gainParam.callMethod<JSAny?>(
      'exponentialRampToValueAtTime'.toJS,
      0.22.toJS,
      (startTime + 0.02).toJS,
    );
    gainParam.callMethod<JSAny?>(
      'exponentialRampToValueAtTime'.toJS,
      0.001.toJS,
      (startTime + duration).toJS,
    );

    osc.callMethod<JSAny?>('connect'.toJS, gain);
    gain.callMethod<JSAny?>('connect'.toJS, destination);
    osc.callMethod<JSAny?>('start'.toJS, startTime.toJS);
    osc.callMethod<JSAny?>('stop'.toJS, (startTime + duration + 0.02).toJS);
  }

  static void _showBrowserNotification({
    required String title,
    required String body,
  }) {
    try {
      final notifCtor = globalContext['Notification'];
      if (notifCtor == null || notifCtor.isUndefinedOrNull) return;
      final ctorObj = notifCtor as JSObject;
      final perm = (ctorObj['permission'] as JSString?)?.toDart;
      if (perm != 'granted') return;

      final options = JSObject();
      options['body'] = body.toJS;
      options['icon'] = 'icons/Icon-192.png'.toJS;
      (notifCtor as JSFunction).callAsConstructor<JSObject>(
        title.toJS,
        options,
      );
    } catch (_) {
      // 브라우저 알림 제한 시 무시
    }
  }
}
