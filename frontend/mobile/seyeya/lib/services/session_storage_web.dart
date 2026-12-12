import 'package:web/web.dart' as web;

const String _webSessionStorageKey = 'seyeya_user_session_v1';

Future<void> writeSessionPayload(String payload) async {
  web.window.localStorage.setItem(_webSessionStorageKey, payload);
}

Future<String?> readSessionPayload() async {
  return web.window.localStorage.getItem(_webSessionStorageKey);
}

Future<void> clearSessionPayload() async {
  web.window.localStorage.removeItem(_webSessionStorageKey);
}
