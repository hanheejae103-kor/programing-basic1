/// Fallback stub for unsupported platforms.
Future<({bool success, String message})> postWebhookJson({
  required String url,
  required String jsonBody,
}) async {
  return (success: false, message: '현재 플랫폼에서는 웹훅 전송을 지원하지 않습니다.');
}
