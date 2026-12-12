import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

bool get isWebIframeSupported => true;

int _iframeViewCounter = 0;

Widget buildWebCheckoutIframe({
  required String url,
  String? srcDocHtml,
  VoidCallback? onLoaded,
}) {
  return _GatewayWebCheckoutIframe(
    url: url,
    srcDocHtml: srcDocHtml,
    onLoaded: onLoaded,
  );
}

bool _submitWebPostForm(
  String url,
  Map<String, String> fields, {
  required String target,
}) {
  final body = web.document.body;
  if (body == null) return false;

  final form = web.HTMLFormElement()
    ..method = 'POST'
    ..action = url
    ..target = target
    ..style.display = 'none';

  fields.forEach((name, value) {
    final input = web.HTMLInputElement()
      ..type = 'hidden'
      ..name = name
      ..value = value;
    form.appendChild(input);
  });

  body.appendChild(form);
  form.submit();
  form.remove();
  return true;
}

bool openWebUrlInNewTab(String url, {Map<String, String>? postFormFields}) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
    return false;
  }
  if (postFormFields != null && postFormFields.isNotEmpty) {
    return _submitWebPostForm(uri.toString(), postFormFields, target: '_blank');
  }
  final opened = web.window.open(uri.toString(), '_blank', 'noopener,noreferrer');
  return opened != null;
}

bool redirectWebCurrentWindow(String url, {Map<String, String>? postFormFields}) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
    return false;
  }
  if (postFormFields != null && postFormFields.isNotEmpty) {
    return _submitWebPostForm(uri.toString(), postFormFields, target: '_self');
  }
  web.window.location.assign(uri.toString());
  return true;
}

Future<bool> launchDesktopBrowserFallback(Uri uri) async => false;

Future<bool> launchDesktopPostFormInBrowser(String htmlContent) async => false;

class _GatewayWebCheckoutIframe extends StatefulWidget {
  final String url;
  final String? srcDocHtml;
  final VoidCallback? onLoaded;

  const _GatewayWebCheckoutIframe({
    required this.url,
    this.srcDocHtml,
    this.onLoaded,
  });

  @override
  State<_GatewayWebCheckoutIframe> createState() => _GatewayWebCheckoutIframeState();
}

class _GatewayWebCheckoutIframeState extends State<_GatewayWebCheckoutIframe> {
  late String _viewType;

  @override
  void initState() {
    super.initState();
    _registerIframe();
  }

  @override
  void didUpdateWidget(covariant _GatewayWebCheckoutIframe oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.srcDocHtml != widget.srcDocHtml) {
      _registerIframe();
    }
  }

  void _registerIframe() {
    _viewType = 'seyeya-card-checkout-iframe-${++_iframeViewCounter}';
    final url = widget.url.trim();
    final srcDoc = widget.srcDocHtml;

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = web.HTMLIFrameElement()
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.backgroundColor = '#ffffff'
        ..allow = 'payment *; fullscreen *';

      iframe.onload = ((web.Event _) {
        widget.onLoaded?.call();
      }).toJS;

      if (srcDoc != null && srcDoc.isNotEmpty) {
        iframe.srcdoc = srcDoc.toJS;
      } else {
        iframe.src = url;
      }
      return iframe;
    });
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
