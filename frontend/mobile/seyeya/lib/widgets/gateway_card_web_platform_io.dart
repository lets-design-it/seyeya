import 'dart:io' show Directory, File, Platform, Process;
import 'package:flutter/widgets.dart';

bool get isWebIframeSupported => false;

Widget buildWebCheckoutIframe({
  required String url,
  String? srcDocHtml,
  VoidCallback? onLoaded,
}) {
  return const SizedBox.shrink();
}

bool openWebUrlInNewTab(String url, {Map<String, String>? postFormFields}) => false;

bool redirectWebCurrentWindow(String url, {Map<String, String>? postFormFields}) => false;

/// Desktop OS fallback when `url_launcher` is unavailable (e.g., before a full
/// native rebuild on Windows/macOS/Linux). Only accepts validated HTTP(S) URIs.
Future<bool> launchDesktopBrowserFallback(Uri uri) async {
  if (!(uri.scheme == 'http' || uri.scheme == 'https')) return false;
  return _openTargetWithDesktopOs(uri.toString());
}

/// Writes an auto-submitting HTML POST checkout form to a temporary `.html` file
/// and opens it in the system browser on Windows/macOS/Linux so POST-only card
/// endpoints (such as Quickteller `/ipg-backend/api/checkout`) receive a genuine
/// HTTP POST instead of HTTP GET (which returns 405 Method Not Allowed).
Future<bool> launchDesktopPostFormInBrowser(String htmlContent) async {
  if (!(Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
    return false;
  }
  try {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final tempFile = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}seyeya_card_checkout_$ts.html',
    );
    await tempFile.writeAsString(htmlContent, flush: true);
    return _openTargetWithDesktopOs(tempFile.uri.toString());
  } catch (e) {
    debugPrint('Desktop POST form launch failed: $e');
    return false;
  }
}

Future<bool> _openTargetWithDesktopOs(String target) async {
  try {
    if (Platform.isWindows) {
      await Process.start('rundll32', ['url.dll,FileProtocolHandler', target]);
      return true;
    }
    if (Platform.isMacOS) {
      await Process.start('open', [target]);
      return true;
    }
    if (Platform.isLinux) {
      await Process.start('xdg-open', [target]);
      return true;
    }
  } catch (_) {
    debugPrint('Desktop browser launch failed');
  }
  return false;
}
