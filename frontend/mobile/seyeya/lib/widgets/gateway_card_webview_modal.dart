import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../models/payment_gateway.dart';
import '../state/app_state.dart';
import '../theme/hotel_theme.dart';
import 'gateway_card_web_platform.dart';
import 'gateway_payment_dialogs.dart';

/// Returns true on mobile/macOS platforms where `webview_flutter` provides a native in-app WebView.
bool get isNativeInAppWebViewSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS);

/// Returns true on platforms that can embed the card `action_url` directly inside
/// the app — either via native `webview_flutter` (Android/iOS/macOS) or via an
/// embedded HTML `<iframe>` (Flutter Web).
bool get isInAppWebViewSupported => isWebIframeSupported || isNativeInAppWebViewSupported;

/// Extracts optional POST form fields if a gateway collect response returns them
/// alongside `action_url` (including Quickteller/TricsoftPay `checkout_payload.fields`,
/// with `amount` divided by 100 for customer-facing display).
Map<String, String>? extractGatewayPostFormFields(Map<String, dynamic> raw) {
  const payloadKeys = [
    'checkout_payload',
    'checkoutPayload',
    'action_payload',
    'actionPayload',
  ];
  const fieldKeys = [
    'fields',
    'form_fields',
    'formFields',
    'form_data',
    'formData',
    'action_params',
    'actionParams',
    'checkout_params',
    'checkoutParams',
    'params',
  ];

  Map<String, String>? searchMap(Map<dynamic, dynamic> map) {
    for (final pKey in payloadKeys) {
      final payload = map[pKey];
      if (payload is Map) {
        for (final fKey in fieldKeys) {
          final parsed = normalizeGatewayCheckoutFormFields(payload[fKey]);
          if (parsed != null) return parsed;
        }
      }
    }
    final method = (map['action_method'] ?? map['method'] ?? '').toString().toUpperCase();
    if (method.isEmpty || method == 'POST') {
      for (final fKey in fieldKeys) {
        final parsed = normalizeGatewayCheckoutFormFields(map[fKey]);
        if (parsed != null) return parsed;
      }
    }
    for (final nestedKey in ['data', 'result', 'payment', 'transaction']) {
      final nested = map[nestedKey];
      if (nested is Map) {
        final found = searchMap(nested);
        if (found != null) return found;
      }
    }
    return null;
  }

  return searchMap(raw);
}

/// Builds a self-submitting HTML POST form for hosted card checkouts that require
/// POST parameters alongside `action_url` (such as Quickteller `/ipg-backend/api/checkout`).
String buildGatewayAutoSubmitFormHtml(String actionUrl, Map<String, String> fields) {
  const esc = HtmlEscape(HtmlEscapeMode.attribute);
  final inputs = fields.entries
      .map((e) => '<input type="hidden" name="${esc.convert(e.key)}" value="${esc.convert(e.value)}" />')
      .join('\n    ');
  return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Seyeya Courts — Secure Card Checkout</title>
</head>
<body style="font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;background:#0b1120;color:#f8fafc;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0;padding:24px;text-align:center;">
  <div style="max-width:400px;">
    <h3 style="margin:0 0 8px;color:#d4af37;">Redirecting to Secure Card Checkout</h3>
    <p style="margin:0 0 20px;color:#94a3b8;font-size:14px;">Please wait while we securely connect you to the payment gateway...</p>
    <form id="seyeya-card-checkout-form" method="POST" action="${esc.convert(actionUrl)}">
    $inputs
      <noscript>
        <button type="submit" style="background:#d4af37;color:#000;border:none;padding:12px 20px;border-radius:10px;font-weight:700;cursor:pointer;">Continue to Payment</button>
      </noscript>
    </form>
  </div>
  <script>
    (function() {
      var form = document.getElementById('seyeya-card-checkout-form');
      if (form) form.submit();
    })();
  </script>
</body>
</html>
''';
}

/// Seamless full-screen modal that presents the hosted card `action_url` returned
/// by `POST /api/v1/payment-gateways/collect`:
/// - Android / iOS / macOS: embeds the page in an in-app `WebViewWidget`.
/// - Flutter Web: embeds the page in an in-app `<iframe>` (`HtmlElementView`) with
///   one-tap options to open in a new browser tab or redirect the current window.
/// Polls `POST /api/v1/payment-gateways/status` with `payment_id` automatically.
class GatewayCardWebViewModal extends StatefulWidget {
  final GatewayCollectResult initialResult;
  final String? cardSummary;

  const GatewayCardWebViewModal({
    super.key,
    required this.initialResult,
    this.cardSummary,
  });

  static Future<GatewayCollectResult?> show(
    BuildContext context, {
    required GatewayCollectResult initialResult,
    String? cardSummary,
  }) {
    return showModalBottomSheet<GatewayCollectResult>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => GatewayCardWebViewModal(
        initialResult: initialResult,
        cardSummary: cardSummary,
      ),
    );
  }

  @override
  State<GatewayCardWebViewModal> createState() => _GatewayCardWebViewModalState();
}

class _GatewayCardWebViewModalState extends State<GatewayCardWebViewModal>
    with WidgetsBindingObserver {
  WebViewController? _webViewController;
  late GatewayCollectResult _current;
  String? _autoSubmitHtml;
  double _loadProgress = 0.0;
  bool _isVerifying = false;
  bool _isCancelled = false;
  bool _startedPolling = false;
  bool _hasCompleted = false;
  bool _openedExternalTab = false;
  int _iframeReloadKey = 0;
  String? _pageError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _current = widget.initialResult;
    _prepareCheckoutView();
  }

  Map<String, String>? get _resolvedFormFields =>
      _current.checkoutFormFields ?? extractGatewayPostFormFields(_current.rawResponse);

  void _prepareCheckoutView() {
    final actionUrl = _current.actionUrl?.trim() ?? '';
    if (actionUrl.isEmpty) {
      _pageError = 'No checkout action URL was provided by the payment gateway.';
      return;
    }

    final formFields = _resolvedFormFields;
    if (formFields != null && formFields.isNotEmpty) {
      _autoSubmitHtml = buildGatewayAutoSubmitFormHtml(actionUrl, formFields);
    }

    if (isWebIframeSupported) {
      // Embedded HTML iframe renders via buildWebCheckoutIframe in build().
      _loadProgress = 0.25;
      return;
    }

    if (isNativeInAppWebViewSupported) {
      _initNativeWebView(actionUrl);
    }
  }

  void _initNativeWebView(String actionUrl) {
    try {
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.white)
        ..setNavigationDelegate(
          NavigationDelegate(
            onProgress: (progress) {
              if (!mounted) return;
              setState(() => _loadProgress = progress / 100.0);
            },
            onPageStarted: (_) {
              if (!mounted) return;
              setState(() => _pageError = null);
            },
            onPageFinished: (url) {
              if (!mounted) return;
              setState(() => _loadProgress = 1.0);
              _maybeTriggerImmediateCheckForUrl(url);
            },
            onNavigationRequest: (request) {
              _maybeTriggerImmediateCheckForUrl(request.url);
              return NavigationDecision.navigate;
            },
            onWebResourceError: (error) {
              if (!mounted) return;
              if (error.isForMainFrame == true) {
                setState(() {
                  _pageError = error.description.isNotEmpty
                      ? error.description
                      : 'Unable to load payment confirmation page.';
                });
              }
            },
          ),
        );

      if (_autoSubmitHtml != null) {
        controller.loadHtmlString(_autoSubmitHtml!);
      } else {
        controller.loadRequest(Uri.parse(actionUrl));
      }
      _webViewController = controller;
    } catch (_) {
      debugPrint('Failed to initialize in-app WebView');
      _pageError =
          'In-app checkout view is not available right now. Tap "Open in Browser" below to continue.';
    }
  }

  void _maybeTriggerImmediateCheckForUrl(String url) {
    final lower = url.toLowerCase();
    if (lower.contains('success') ||
        lower.contains('complete') ||
        lower.contains('callback') ||
        lower.contains('return') ||
        lower.contains('cancel') ||
        lower.contains('fail') ||
        lower.contains('decline')) {
      _checkStatusNow(closeOnTerminal: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_startedPolling) {
      _startedPolling = true;
      _beginPolling();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When returning from a new browser tab or external browser, immediately re-check status.
    if (state == AppLifecycleState.resumed &&
        mounted &&
        !_hasCompleted &&
        !_isCancelled &&
        _current.isPending) {
      _checkStatusNow(closeOnTerminal: true);
    }
  }

  @override
  void dispose() {
    _isCancelled = true;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _finishWithResult(GatewayCollectResult? result) {
    if (_hasCompleted || !mounted) return;
    _hasCompleted = true;
    _isCancelled = true;
    Navigator.of(context).pop(result);
  }

  Future<void> _beginPolling() async {
    final state = AppStateProvider.of(context);
    final paymentId = _current.paymentId?.trim();
    if (paymentId == null || paymentId.isEmpty) return;

    final finalResult = await state.pollGatewayTransactionStatus(
      initialResult: _current,
      initialDelay: const Duration(seconds: 6),
      pollInterval: const Duration(seconds: 5),
      maxDuration: const Duration(minutes: 5),
      isCancelled: () => _isCancelled || _hasCompleted || !mounted,
      onStatusUpdate: (latest, _) {
        if (!mounted || _hasCompleted) return;
        setState(() => _current = latest);
        if (latest.isSuccess || latest.isFailed) {
          _finishWithResult(latest);
        }
      },
    );

    if (!mounted || _hasCompleted) return;
    setState(() => _current = finalResult);
    if (finalResult.isSuccess || finalResult.isFailed) {
      _finishWithResult(finalResult);
    }
  }

  Future<void> _checkStatusNow({bool closeOnTerminal = true, bool showFeedbackIfPending = false}) async {
    final paymentId = _current.paymentId?.trim();
    if (paymentId == null || paymentId.isEmpty || _isVerifying || _hasCompleted) return;

    final state = AppStateProvider.of(context);
    setState(() => _isVerifying = true);
    try {
      final latest = await state.checkGatewayTransactionStatus(
        paymentId: paymentId,
        providerCode: _current.providerCode,
        amount: _current.amount,
        externalId: _current.externalId,
        currency: _current.currency,
        notifyOnTerminal: true,
      );
      if (!mounted || _hasCompleted) return;
      final merged = _current.mergeWithStatus(latest);
      setState(() {
        _current = merged;
        _isVerifying = false;
      });
      if (closeOnTerminal && (merged.isSuccess || merged.isFailed)) {
        _finishWithResult(merged);
      } else if (showFeedbackIfPending && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment is still processing. Complete confirmation on the checkout page.'),
            backgroundColor: LuxuryTheme.surface,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isVerifying = false);
      if (showFeedbackIfPending) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _openInNewTabOrBrowser() async {
    final actionUrl = _current.actionUrl?.trim() ?? '';
    if (actionUrl.isEmpty) return;
    final formFields = _resolvedFormFields;

    bool launched = false;
    if (isWebIframeSupported) {
      launched = openWebUrlInNewTab(actionUrl, postFormFields: formFields);
    }
    if (!launched) {
      launched = await launchGatewayActionUrl(actionUrl, postFormFields: formFields);
    }
    if (!mounted) return;
    if (launched) {
      setState(() => _openedExternalTab = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Checkout opened in a new browser tab. We are checking payment status automatically.'),
          backgroundColor: LuxuryTheme.surface,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your browser blocked opening a new tab. Try "Redirect Window" instead.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _redirectCurrentBrowserWindow() {
    final actionUrl = _current.actionUrl?.trim() ?? '';
    if (actionUrl.isEmpty) return;
    redirectWebCurrentWindow(actionUrl, postFormFields: _resolvedFormFields);
  }

  Future<void> _handleCloseTap() async {
    await _checkStatusNow(closeOnTerminal: true);
    if (_hasCompleted || !mounted) return;

    final shouldClose = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: LuxuryTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Cancel Card Confirmation?',
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Your card payment has not been confirmed yet. Closing now will cancel checkout without submitting your booking.',
          style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('STAY', style: TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('CLOSE'),
          ),
        ],
      ),
    );

    if (shouldClose == true && mounted) {
      _finishWithResult(null);
    }
  }

  Widget _buildBody() {
    if (_pageError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.credit_card_off_rounded, color: Colors.redAccent, size: 42),
              const SizedBox(height: 12),
              const Text(
                'Unable to Load Embedded Checkout',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _pageError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: _openInNewTabOrBrowser,
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: Text(
                      isWebIframeSupported ? 'OPEN IN NEW TAB' : 'OPEN IN BROWSER',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: LuxuryTheme.primaryGold,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  if (isWebIframeSupported)
                    OutlinedButton.icon(
                      onPressed: _redirectCurrentBrowserWindow,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      label: const Text('REDIRECT WINDOW', style: TextStyle(fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: LuxuryTheme.primaryGold,
                        side: const BorderSide(color: LuxuryTheme.primaryGold),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    )
                  else if (_webViewController != null)
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() => _pageError = null);
                        _webViewController!.reload();
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('RETRY PAGE', style: TextStyle(fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white24),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (isWebIframeSupported) {
      final actionUrl = _current.actionUrl!.trim();
      return KeyedSubtree(
        key: ValueKey('web-iframe-$_iframeReloadKey'),
        child: buildWebCheckoutIframe(
          url: actionUrl,
          srcDocHtml: _autoSubmitHtml,
          onLoaded: () {
            if (!mounted) return;
            setState(() => _loadProgress = 1.0);
          },
        ),
      );
    }

    if (_webViewController != null) {
      return WebViewWidget(controller: _webViewController!);
    }

    return const Center(
      child: CircularProgressIndicator(color: LuxuryTheme.primaryGold),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final height = MediaQuery.of(context).size.height * 0.92;
    final hasPaymentId = (_current.paymentId?.trim().isNotEmpty ?? false);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleCloseTap();
      },
      child: Container(
        height: height,
        decoration: const BoxDecoration(
          color: LuxuryTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              // Top Secure Checkout Bar
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                decoration: const BoxDecoration(
                  color: LuxuryTheme.background,
                  border: Border(bottom: BorderSide(color: Colors.white10)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: LuxuryTheme.primaryGold.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.lock_rounded, color: LuxuryTheme.primaryGold, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Secure Card Confirmation',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            [
                              if (_current.amount > 0) state.formatPrice(_current.amount.toDouble()),
                              if (widget.cardSummary != null && widget.cardSummary!.isNotEmpty)
                                widget.cardSummary!,
                            ].join(' • '),
                            style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (hasPaymentId)
                      TextButton(
                        onPressed: _isVerifying
                            ? null
                            : () => _checkStatusNow(
                                  closeOnTerminal: true,
                                  showFeedbackIfPending: true,
                                ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                        ),
                        child: _isVerifying
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: LuxuryTheme.primaryGold,
                                ),
                              )
                            : const Text(
                                'VERIFY',
                                style: TextStyle(
                                  color: LuxuryTheme.primaryGold,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    IconButton(
                      tooltip: isWebIframeSupported ? 'Open in New Tab' : 'Open in Browser',
                      icon: const Icon(Icons.open_in_new_rounded, color: Colors.white70, size: 19),
                      onPressed: _openInNewTabOrBrowser,
                    ),
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 22),
                      onPressed: _handleCloseTap,
                    ),
                  ],
                ),
              ),

              // Web-only helper bar: lets user switch seamlessly from embedded iframe
              // to a new browser tab or full-window redirect if the bank/gateway blocks framing.
              if (isWebIframeSupported)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: const BoxDecoration(
                    color: LuxuryTheme.surface,
                    border: Border(bottom: BorderSide(color: Colors.white10)),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        _openedExternalTab
                            ? 'Opened in a new tab — finish authorization there and return here.'
                            : 'Page not loading inside frame? Open in a new tab or redirect this window.',
                        style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton.icon(
                            onPressed: _openInNewTabOrBrowser,
                            icon: const Icon(Icons.open_in_new_rounded, size: 13, color: LuxuryTheme.primaryGold),
                            label: const Text(
                              'NEW TAB',
                              style: TextStyle(
                                color: LuxuryTheme.primaryGold,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: 4),
                          TextButton.icon(
                            onPressed: _redirectCurrentBrowserWindow,
                            icon: const Icon(Icons.arrow_forward_rounded, size: 13, color: Colors.white70),
                            label: const Text(
                              'REDIRECT',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'Reload frame',
                            icon: const Icon(Icons.refresh_rounded, size: 16, color: Colors.white60),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                            onPressed: () {
                              setState(() {
                                _loadProgress = 0.25;
                                _iframeReloadKey += 1;
                              });
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

              // Loading Progress Bar
              if (_loadProgress < 1.0 && _pageError == null)
                LinearProgressIndicator(
                  value: _loadProgress > 0 ? _loadProgress : null,
                  minHeight: 3,
                  backgroundColor: LuxuryTheme.background,
                  valueColor: const AlwaysStoppedAnimation<Color>(LuxuryTheme.primaryGold),
                ),

              // Embedded Card Checkout (WebView on mobile/macOS, iframe on Web)
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }
}
