import 'dart:io';
import 'package:path_provider/path_provider.dart';

const String _sessionFileName = 'seyeya_session_v1.json';

Future<File> _resolveSessionFile() async {
  try {
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}$_sessionFileName');
  } catch (_) {
    final dir = Directory.systemTemp;
    return File('${dir.path}${Platform.pathSeparator}$_sessionFileName');
  }
}

Future<void> writeSessionPayload(String payload) async {
  final file = await _resolveSessionFile();
  await file.writeAsString(payload, flush: true);
}

Future<String?> readSessionPayload() async {
  final file = await _resolveSessionFile();
  if (!await file.exists()) return null;
  return file.readAsString();
}

Future<void> clearSessionPayload() async {
  final file = await _resolveSessionFile();
  if (await file.exists()) {
    await file.delete();
  }
}
