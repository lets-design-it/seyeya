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

Future<bool> launchDesktopBrowserFallback(Uri uri) async => false;

Future<bool> launchDesktopPostFormInBrowser(String htmlContent) async => false;
