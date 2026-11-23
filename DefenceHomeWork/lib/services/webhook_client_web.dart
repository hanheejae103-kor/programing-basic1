import 'dart:js_interop';
import 'package:web/web.dart' as web;

/// Flutter Web implementation using browser fetch API.
Future<({bool success, String message})> postWebhookJson({
  required String url,
  required String jsonBody,
}) async {
  final trimmed = url.trim();
  final uri = Uri.tryParse(trimmed);
  if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) {
    return (success: false, message: '올바른 Webhook URL(https://...)을 입력해 주세요.');
  }

  try {
    final isSlack = trimmed.contains('hooks.slack.com');
    final headers = web.Headers();
    // Slack Incoming Webhooks reject CORS preflight for application/json,
    // so text/plain avoids preflight while still being parsed as JSON by Slack.
    headers.set(
      'Content-Type',
      isSlack ? 'text/plain;charset=UTF-8' : 'application/json',
    );

    final init = web.RequestInit(
      method: 'POST',
      headers: headers,
      body: jsonBody.toJS,
      mode: isSlack ? 'no-cors' : 'cors',
    );

    final response = await web.window.fetch(trimmed.toJS, init).toDart;
    if (isSlack || (response.status >= 200 && response.status < 300)) {
      return (success: true, message: '경보 메시지가 성공적으로 발송되었습니다!');
    }
    return (
      success: false,
      message: '발송 실패 (HTTP ${response.status}). Webhook URL을 다시 확인해 주세요.',
    );
  } catch (e) {
    return (success: false, message: '웹훅 전송 중 오류가 발생했습니다: $e');
  }
}
