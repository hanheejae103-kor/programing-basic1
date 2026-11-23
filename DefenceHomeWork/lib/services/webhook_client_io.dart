import 'dart:convert';
import 'dart:io';

/// Mobile / Desktop VM implementation using dart:io HttpClient.
Future<({bool success, String message})> postWebhookJson({
  required String url,
  required String jsonBody,
}) async {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) {
    return (success: false, message: '올바른 Webhook URL(https://...)을 입력해 주세요.');
  }

  final client = HttpClient();
  try {
    final request = await client.postUrl(uri);
    request.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
    request.add(utf8.encode(jsonBody));
    final response = await request.close();
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return (success: true, message: '경보 메시지가 성공적으로 발송되었습니다!');
    }
    return (
      success: false,
      message: '발송 실패 (HTTP ${response.statusCode}). Webhook URL을 다시 확인해 주세요.',
    );
  } catch (e) {
    return (success: false, message: '네트워크 오류가 발생했습니다: $e');
  } finally {
    client.close();
  }
}
