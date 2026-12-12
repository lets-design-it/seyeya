import 'dart:async';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/food_item.dart';
import '../models/payment_gateway.dart';
import '../state/app_state.dart';
import '../theme/hotel_theme.dart';
import 'card_selection_section.dart';
import 'gateway_card_web_platform.dart';
import 'gateway_card_webview_modal.dart';

/// Opens the hosted payment confirmation `action_url` returned by `/api/v1/payment-gateways/collect`.
/// When [postFormFields] are present (e.g., Quickteller `checkout_payload.fields`),
/// submits them via HTTP POST so POST-only checkout endpoints do not return HTTP 405.
/// - On Web: submits a POST form into a new browser tab (or `window.open` for GET).
/// - On Desktop (Windows/macOS/Linux): launches a local auto-submitting POST HTML form
///   in the browser when [postFormFields] are present, or opens the URL directly for GET.
/// - On Android/iOS: uses in-app browser view with external fallback (note: mobile
///   normally embeds POST checkouts directly in `GatewayCardWebViewModal`).
Future<bool> launchGatewayActionUrl(
  String rawUrl, {
  Map<String, String>? postFormFields,
}) async {
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
    return false;
  }

  final hasPostFields = postFormFields != null && postFormFields.isNotEmpty;

  if (kIsWeb) {
    if (openWebUrlInNewTab(uri.toString(), postFormFields: postFormFields)) {
      return true;
    }
    if (hasPostFields) {
      return false;
    }
    try {
      return await launchUrl(
        uri,
        mode: LaunchMode.platformDefault,
        webOnlyWindowName: '_blank',
      );
    } catch (e) {
      debugPrint('Failed to launch gateway checkout on web');
      return false;
    }
  }

  final isMobile = defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  if (!isMobile && hasPostFields) {
    final html = buildGatewayAutoSubmitFormHtml(uri.toString(), postFormFields);
    final launchedPost = await launchDesktopPostFormInBrowser(html);
    if (launchedPost) return true;
  }

  try {
    if (isMobile) {
      final launchedInApp = await launchUrl(
        uri,
        mode: LaunchMode.inAppBrowserView,
      );
      if (launchedInApp) return true;
    }
    final launchedExternal = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (launchedExternal) return true;
  } catch (_) {
    debugPrint('Failed to launch gateway checkout');
  }

  if (!isMobile) {
    return launchDesktopBrowserFallback(uri);
  }
  return false;
}

/// Interactive modal that polls `POST /api/v1/payment-gateways/status` with `payment_id`
/// right after `POST /api/v1/payment-gateways/collect` and notifies the user whether
/// their transaction succeeded or failed.
class GatewayPaymentStatusDialog extends StatefulWidget {
  final GatewayCollectResult initialResult;
  final String? cardSummary;

  const GatewayPaymentStatusDialog({
    super.key,
    required this.initialResult,
    this.cardSummary,
  });

  static Future<GatewayCollectResult?> show(
    BuildContext context, {
    required GatewayCollectResult initialResult,
    String? cardSummary,
  }) {
    if (initialResult.hasActionUrl && isInAppWebViewSupported) {
      return GatewayCardWebViewModal.show(
        context,
        initialResult: initialResult,
        cardSummary: cardSummary,
      );
    }
    return showDialog<GatewayCollectResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => GatewayPaymentStatusDialog(
        initialResult: initialResult,
        cardSummary: cardSummary,
      ),
    );
  }

  @override
  State<GatewayPaymentStatusDialog> createState() => _GatewayPaymentStatusDialogState();
}

class _GatewayPaymentStatusDialogState extends State<GatewayPaymentStatusDialog>
    with WidgetsBindingObserver {
  late GatewayCollectResult _current;
  bool _isChecking = false;
  bool _isCancelled = false;
  bool _timedOut = false;
  bool _startedPolling = false;
  bool _hasLaunchedActionUrl = false;
  bool _isLaunchingUrl = false;
  int _checkCount = 0;
  String? _lastError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _current = widget.initialResult;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_startedPolling) {
      _startedPolling = true;
      if (_current.hasActionUrl && !_hasLaunchedActionUrl) {
        _hasLaunchedActionUrl = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _current.hasActionUrl) {
            _openActionUrl(autoLaunched: true);
          }
        });
      }
      _beginPolling();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When user finishes confirming payment on the hosted action_url page and returns
    // to the app, immediately check status so confirmation is instant.
    if (state == AppLifecycleState.resumed &&
        mounted &&
        _current.isPending &&
        !_isCancelled) {
      _checkStatusManually(allowDuringPolling: true);
    }
  }

  @override
  void dispose() {
    _isCancelled = true;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _openActionUrl({bool autoLaunched = false}) async {
    final url = _current.actionUrl;
    if (url == null || url.trim().isEmpty || _isLaunchingUrl) return;

    if (isInAppWebViewSupported && mounted) {
      final webResult = await GatewayCardWebViewModal.show(
        context,
        initialResult: _current,
        cardSummary: widget.cardSummary,
      );
      if (!mounted) return;
      if (webResult != null && (webResult.isSuccess || webResult.isFailed)) {
        _isCancelled = true;
        Navigator.of(context).pop(webResult);
      }
      return;
    }

    setState(() {
      _isLaunchingUrl = true;
      _lastError = null;
    });

    final formFields = _current.checkoutFormFields ??
        extractGatewayPostFormFields(_current.rawResponse);
    final launched = await launchGatewayActionUrl(url, postFormFields: formFields);
    if (!mounted) return;
    setState(() => _isLaunchingUrl = false);

    if (!launched && !autoLaunched) {
      setState(() {
        _lastError = 'Could not open your browser automatically. Please try tapping "Open Checkout Window" again.';
      });
    }
  }

  Future<void> _beginPolling() async {
    final state = AppStateProvider.of(context);
    final paymentId = _current.paymentId?.trim();
    if (paymentId == null || paymentId.isEmpty) {
      return;
    }

    if (_current.isSuccess || _current.isFailed) {
      state.notifyGatewayTerminalStatus(_current);
      return;
    }

    setState(() {
      _isChecking = true;
      _timedOut = false;
      _lastError = null;
    });

    final isCard = PaymentGatewayMethod.fromProviderCode(_current.providerCode).isCard;
    final finalResult = await state.pollGatewayTransactionStatus(
      initialResult: _current,
      initialDelay: const Duration(seconds: 5),
      pollInterval: const Duration(seconds: 5),
      maxDuration: isCard ? const Duration(minutes: 3) : const Duration(seconds: 45),
      isCancelled: () => _isCancelled || !mounted,
      onStatusUpdate: (latest, attempt) {
        if (!mounted) return;
        final shouldLaunch = latest.hasActionUrl && !_hasLaunchedActionUrl;
        setState(() {
          _current = latest;
          _checkCount = attempt;
          _lastError = null;
        });
        if (shouldLaunch) {
          _hasLaunchedActionUrl = true;
          _openActionUrl(autoLaunched: true);
        }
      },
    );

    if (!mounted) return;
    setState(() {
      _current = finalResult;
      _isChecking = false;
      _timedOut = finalResult.isPending && !_isCancelled;
    });
  }

  Future<void> _checkStatusManually({bool allowDuringPolling = false}) async {
    final paymentId = _current.paymentId?.trim();
    if (paymentId == null || paymentId.isEmpty) return;
    if (_isChecking && !allowDuringPolling) return;

    final state = AppStateProvider.of(context);
    if (!_isChecking) {
      setState(() {
        _isChecking = true;
        _timedOut = false;
        _lastError = null;
      });
    }

    try {
      final latest = await state.checkGatewayTransactionStatus(
        paymentId: paymentId,
        providerCode: _current.providerCode,
        amount: _current.amount,
        externalId: _current.externalId,
        currency: _current.currency,
        notifyOnTerminal: true,
      );
      if (!mounted) return;
      final merged = _current.mergeWithStatus(latest);
      final shouldLaunch = merged.hasActionUrl && !_hasLaunchedActionUrl;
      setState(() {
        _current = merged;
        _checkCount += 1;
        if (!allowDuringPolling || merged.isSuccess || merged.isFailed) {
          _isChecking = false;
        }
        if (!allowDuringPolling) {
          _timedOut = _current.isPending;
        }
      });
      if (shouldLaunch) {
        _hasLaunchedActionUrl = true;
        _openActionUrl(autoLaunched: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (!allowDuringPolling) _isChecking = false;
        _lastError = e.toString().replaceAll('Exception: ', '').trim();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final providerMeta = PaymentGatewayMethod.fromProviderCode(_current.providerCode);
    final bool isSuccess = _current.isSuccess;
    final bool isFailed = _current.isFailed;
    final bool isPending = _current.isPending;

    final Color accentColor = isSuccess
        ? LuxuryTheme.accentEmerald
        : (isFailed ? Colors.redAccent : LuxuryTheme.primaryGold);

    final bool isCardPayment = providerMeta.isCard;

    final String titleText = isSuccess
        ? (isCardPayment ? 'Card Payment Successful' : 'Payment Successful')
        : (isFailed
            ? (isCardPayment ? 'Card Payment Failed' : 'Payment Failed')
            : (_timedOut
                ? (isCardPayment ? 'Card Payment Not Confirmed' : 'Payment Not Confirmed')
                : (isCardPayment ? 'Confirming Card Payment' : 'Confirming Mobile Money')));

    final String subtitleText;
    if (isSuccess) {
      subtitleText = isCardPayment
          ? 'Your card payment has been confirmed successfully.'
          : 'Your ${providerMeta.displayName} transaction has been confirmed successfully.';
    } else if (isFailed) {
      subtitleText = _current.message ??
          (isCardPayment
              ? 'Your card payment could not be completed. Please check your card details and try again.'
              : 'Your ${providerMeta.displayName} transaction could not be completed. Please try again.');
    } else if (isCardPayment) {
      if (_current.hasActionUrl) {
        subtitleText = _timedOut
            ? 'Your card payment has not been confirmed yet. Complete authorization in the secure card checkout window, then tap "Check Status Now".'
            : 'Complete card authorization in the secure checkout window that opened. Checking payment status automatically...';
      } else {
        subtitleText = _timedOut
            ? 'Your card payment was not confirmed within the expected time. Your booking has not been submitted. Tap "Check Status Now" to re-check or close to return.'
            : 'Processing your card payment through the Seyeya Pay gateway. Checking card transaction status automatically...';
      }
    } else {
      subtitleText = _timedOut
          ? 'Payment was not confirmed within the expected time (it may have been cancelled or timed out on your phone). Your booking has not been submitted. Tap "Check Status Now" if you already approved the prompt, or close to return.'
          : 'Approve the Mobile Money PIN prompt on your phone. Checking transaction status automatically without resending the prompt...';
    }

    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: LuxuryTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: accentColor.withOpacity(0.45)),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 6),
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.14),
                  shape: BoxShape.circle,
                  border: Border.all(color: accentColor.withOpacity(0.5), width: 1.5),
                ),
                child: Center(
                  child: isSuccess
                      ? const Icon(Icons.check_rounded, color: LuxuryTheme.accentEmerald, size: 38)
                      : (isFailed
                          ? const Icon(Icons.close_rounded, color: Colors.redAccent, size: 38)
                          : SizedBox(
                              width: 30,
                              height: 30,
                              child: _isChecking
                                  ? const CircularProgressIndicator(
                                      strokeWidth: 3,
                                      color: LuxuryTheme.primaryGold,
                                    )
                                  : Icon(
                                      isCardPayment
                                          ? Icons.credit_card_rounded
                                          : Icons.hourglass_top_rounded,
                                      color: LuxuryTheme.primaryGold,
                                      size: 32,
                                    ),
                            )),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                titleText,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: accentColor,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitleText,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: LuxuryTheme.background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  children: [
                    _buildSummaryRow(
                      isCardPayment ? 'Payment Method' : 'Provider',
                      providerMeta.displayName,
                    ),
                    if (isCardPayment && widget.cardSummary != null && widget.cardSummary!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _buildSummaryRow('Card', widget.cardSummary!),
                    ],
                    if (_current.amount > 0) ...[
                      const SizedBox(height: 6),
                      _buildSummaryRow('Amount', state.formatPrice(_current.amount.toDouble()), highlight: true),
                    ],
                    if (_current.paymentId != null) ...[
                      const SizedBox(height: 6),
                      _buildSummaryRow('Payment ID', _current.paymentId!),
                    ],
                    const SizedBox(height: 6),
                    _buildSummaryRow(
                      'Status',
                      _current.status.toUpperCase(),
                      valueColor: accentColor,
                    ),
                    if (isPending && _checkCount > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        _isChecking
                            ? 'Checking status....'
                            : 'Last checked (attempt #$_checkCount)',
                        style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 10),
                      ),
                    ],
                  ],
                ),
              ),
              if (isPending && _current.hasActionUrl) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: LuxuryTheme.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'CONFIRM CARD PAYMENT',
                        style: TextStyle(
                          color: LuxuryTheme.primaryGold,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 40,
                        child: ElevatedButton.icon(
                          onPressed: _isLaunchingUrl ? null : () => _openActionUrl(),
                          icon: _isLaunchingUrl
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                                )
                              : const Icon(Icons.open_in_browser_rounded, size: 16),
                          label: const Text(
                            'OPEN CHECKOUT WINDOW',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: LuxuryTheme.primaryGold,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_lastError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _lastError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 11),
                ),
              ],
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        actions: [
          if (isSuccess)
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(_current),
                style: ElevatedButton.styleFrom(
                  backgroundColor: LuxuryTheme.accentEmerald,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('CONTINUE', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            )
          else if (isFailed)
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(_current),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('CLOSE & TRY AGAIN', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_isChecking)
                  SizedBox(
                    height: 42,
                    child: ElevatedButton.icon(
                      onPressed: _checkStatusManually,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('CHECK STATUS NOW', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: LuxuryTheme.primaryGold,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                OutlinedButton(
                  onPressed: () {
                    _isCancelled = true;
                    Navigator.of(context).pop(null);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: const BorderSide(color: Colors.white24),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    _timedOut ? 'CLOSE & RETURN' : 'CANCEL',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool highlight = false, Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: valueColor ?? (highlight ? LuxuryTheme.primaryGold : Colors.white),
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }
}

/// Shows a dialog with the hosted checkout link returned by `POST /api/v1/payment-gateways/collect`
/// (e.g. for `card_collections` when `action_url` is present).
class GatewayActionUrlDialog extends StatelessWidget {
  final GatewayCollectResult result;

  const GatewayActionUrlDialog({
    super.key,
    required this.result,
  });

  static Future<void> show(BuildContext context, GatewayCollectResult result) async {
    if (result.hasActionUrl && isInAppWebViewSupported) {
      await GatewayCardWebViewModal.show(
        context,
        initialResult: result,
      );
      return;
    }
    return showDialog<void>(
      context: context,
      builder: (_) => GatewayActionUrlDialog(result: result),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actionUrl = result.actionUrl ?? '';
    return AlertDialog(
      backgroundColor: LuxuryTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: LuxuryTheme.primaryGold.withOpacity(0.35)),
      ),
      title: Row(
        children: const [
          Icon(Icons.credit_card_rounded, color: LuxuryTheme.primaryGold, size: 22),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Complete Card Checkout',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your secure card payment session is ready. Tap below to open the payment page and complete authorization.',
            style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
          ),
          if (result.paymentId != null) ...[
            const SizedBox(height: 12),
            Text(
              'Payment Reference: ${result.paymentId}',
              style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ],
        ],
      ),
      actions: [
        ElevatedButton.icon(
          onPressed: () => launchGatewayActionUrl(
            actionUrl,
            postFormFields: result.checkoutFormFields ??
                extractGatewayPostFormFields(result.rawResponse),
          ),
          icon: const Icon(Icons.open_in_browser_rounded, size: 16),
          label: const Text('OPEN PAYMENT PAGE', style: TextStyle(fontWeight: FontWeight.bold)),
          style: ElevatedButton.styleFrom(
            backgroundColor: LuxuryTheme.primaryGold,
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('DONE', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}

/// Reusable bottom sheet for settling an outstanding food order balance through
/// `GET /api/v1/payment-gateways/methods` and `POST /api/v1/payment-gateways/collect`.
class GatewayBalancePaymentSheet extends StatefulWidget {
  final FoodOrder order;

  const GatewayBalancePaymentSheet({
    super.key,
    required this.order,
  });

  static Future<GatewayCollectResult?> show(BuildContext context, FoodOrder order) {
    return showModalBottomSheet<GatewayCollectResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => GatewayBalancePaymentSheet(order: order),
    );
  }

  @override
  State<GatewayBalancePaymentSheet> createState() => _GatewayBalancePaymentSheetState();
}

class _GatewayBalancePaymentSheetState extends State<GatewayBalancePaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _cityController = TextEditingController(text: 'Kampala');
  final _stateController = TextEditingController(text: 'Central');
  final _countryController = TextEditingController(text: 'UG');

  String _selectedProviderCode = '';
  bool _isProcessing = false;
  bool _hasRequestedMethods = false;
  String? _errorMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateProvider.of(context);
    if (_phoneController.text.isEmpty && state.userProfile.phone.isNotEmpty) {
      _phoneController.text = state.userProfile.phone;
    }
    if (_emailController.text.isEmpty && state.userProfile.email.isNotEmpty) {
      _emailController.text = state.userProfile.email;
    }
    if (!_hasRequestedMethods) {
      _hasRequestedMethods = true;
      if (state.gatewayPaymentMethods.isEmpty && !state.isLoadingGatewayMethods) {
        state.fetchGatewayPaymentMethods(showLoadingSpinner: true);
      }
    }
    if (_selectedProviderCode.isEmpty && state.gatewayPaymentMethods.isNotEmpty) {
      _selectedProviderCode = state.gatewayPaymentMethods.first.code;
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _emailController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _countryController.dispose();
    super.dispose();
  }

  Future<void> _submitPayment(AppState state) async {
    if (_selectedProviderCode.isEmpty) {
      setState(() => _errorMessage = 'Please select a payment method.');
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final isCardMethod = PaymentGatewayMethod.fromProviderCode(_selectedProviderCode).isCard;
    if (isCardMethod) {
      final billingError = validateHostedCardBillingInputs(
        billingCity: _cityController.text,
        billingState: _stateController.text,
        billingCountry: _countryController.text,
      );
      if (billingError != null) {
        setState(() => _errorMessage = billingError);
        return;
      }
    }

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });
    HapticFeedback.mediumImpact();

    try {
      final int amountUgx = widget.order.balanceDue.round();
      final (firstName, secondName) = splitCustomerFullName(state.userProfile.name);
      final externalId = generateGatewayExternalId('BAL-${widget.order.id}');

      final effectiveProviderCode = isCardMethod ? 'card_collections' : _selectedProviderCode;
      final initialResult = await state.collectPaymentWithGateway(
        providerCode: effectiveProviderCode,
        amount: amountUgx > 0 ? amountUgx : 1,
        externalId: externalId,
        customerPhone: _phoneController.text.trim(),
        customerEmail: _emailController.text.trim(),
        customerFirstName: firstName,
        customerSecondName: secondName,
        customerCity: _cityController.text.trim(),
        customerCountry: _countryController.text.trim(),
        customerState: _stateController.text.trim(),
        currency: 'UGX',
        description: 'Balance settlement for order ${widget.order.orderReference}',
      );

      GatewayCollectResult finalResult = initialResult;
      if (mounted &&
          (initialResult.hasActionUrl ||
              (initialResult.isPending && initialResult.paymentId != null))) {
        final checked = await GatewayPaymentStatusDialog.show(
          context,
          initialResult: initialResult,
        );
        if (!mounted) return;
        if (checked == null) {
          setState(() {
            _isProcessing = false;
            _errorMessage = 'Payment was not confirmed. Balance was not settled.';
          });
          return;
        }
        finalResult = checked;
      }

      if (!finalResult.isSuccess) {
        if (!mounted) return;
        setState(() {
          _isProcessing = false;
          _errorMessage = finalResult.isFailed
              ? (finalResult.message ?? 'Payment failed. Balance was not settled.')
              : 'Payment has not been completed yet. Balance was not settled.';
        });
        return;
      }

      await state.updateFoodOrderPayment(
        widget.order.id,
        widget.order.totalPrice,
        'Paid',
      );

      if (!mounted) return;
      Navigator.of(context).pop(finalResult);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '').trim();
      });
    }
  }

  InputDecoration _inputDeco(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
      hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
      filled: true,
      fillColor: LuxuryTheme.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: LuxuryTheme.borderLight),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: LuxuryTheme.primaryGold),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    final methods = state.gatewayPaymentMethods;

    if (_selectedProviderCode.isEmpty && methods.isNotEmpty) {
      _selectedProviderCode = methods.first.code;
    }

    final selectedMethod = methods.where((m) => m.code == _selectedProviderCode).isNotEmpty
        ? methods.firstWhere((m) => m.code == _selectedProviderCode)
        : null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: LuxuryTheme.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: const [
                      Icon(Icons.account_balance_wallet_rounded, color: LuxuryTheme.primaryGold, size: 22),
                      SizedBox(width: 10),
                      Text(
                        'Settle Order Balance',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Order Ref: ${widget.order.orderReference}',
                    style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
                  ),
                  const Divider(color: Colors.white10, height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total Order Price', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      Text(
                        state.formatPrice(widget.order.totalPrice),
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Deposit Already Paid', style: TextStyle(color: LuxuryTheme.primaryGold, fontSize: 13)),
                      Text(
                        state.formatPrice(widget.order.amountPaid),
                        style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const Divider(color: Colors.white10, height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('REMAINING BALANCE DUE', style: TextStyle(color: HotelTheme.accentOrange, fontWeight: FontWeight.bold, fontSize: 13)),
                      Text(
                        state.formatPrice(widget.order.balanceDue),
                        style: TextStyle(color: HotelTheme.accentOrange, fontWeight: FontWeight.w900, fontSize: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Payment Gateway Method', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                      if (state.isLoadingGatewayMethods)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: LuxuryTheme.primaryGold),
                        )
                      else
                        TextButton.icon(
                          onPressed: () => state.fetchGatewayPaymentMethods(showLoadingSpinner: true),
                          icon: const Icon(Icons.refresh_rounded, size: 14, color: LuxuryTheme.primaryGold),
                          label: const Text('Refresh', style: TextStyle(color: LuxuryTheme.primaryGold, fontSize: 11)),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (methods.isEmpty && state.isLoadingGatewayMethods)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: Text(
                          'Loading available payment methods...',
                          style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
                        ),
                      ),
                    )
                  else if (methods.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.redAccent.withOpacity(0.35)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              state.gatewayMethodsError ?? 'Unable to load payment gateway methods.',
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...methods.map((method) {
                      final isSelected = _selectedProviderCode == method.code;
                      return GestureDetector(
                        onTap: _isProcessing
                            ? null
                            : () => setState(() {
                                  _selectedProviderCode = method.code;
                                  _errorMessage = null;
                                }),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? LuxuryTheme.primaryGold.withOpacity(0.14)
                                : LuxuryTheme.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? LuxuryTheme.primaryGold : LuxuryTheme.borderLight,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                method.isCard ? Icons.credit_card_rounded : Icons.phone_android_rounded,
                                color: isSelected ? LuxuryTheme.primaryGold : Colors.white60,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      method.displayName,
                                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      method.subtitle,
                                      style: const TextStyle(color: Colors.white54, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                                color: isSelected ? LuxuryTheme.primaryGold : Colors.white38,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  if (selectedMethod != null) ...[
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _phoneController,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      keyboardType: TextInputType.phone,
                      decoration: _inputDeco(
                        selectedMethod.isMobileMoney
                            ? '${selectedMethod.displayName} Phone *'
                            : 'Customer Phone *',
                        hint: 'e.g. 0771234567 or 256771234567',
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Phone number is required';
                        if (selectedMethod.isMobileMoney && !isValidUgandaMobileMoneyPhone(v)) {
                          return 'Enter a valid UG number (e.g. 0771234567)';
                        }
                        return null;
                      },
                    ),
                    if (selectedMethod.isCard) ...[
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _emailController,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        keyboardType: TextInputType.emailAddress,
                        decoration: _inputDeco('Billing Email *', hint: 'you@example.com'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Email is required' : null,
                      ),
                      const SizedBox(height: 12),
                      HostedCardCheckoutSection(
                        billingCityController: _cityController,
                        billingStateController: _stateController,
                        billingCountryController: _countryController,
                      ),
                    ],
                  ],
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.redAccent.withOpacity(0.5)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(color: Colors.white, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: (_isProcessing || methods.isEmpty) ? null : () => _submitPayment(state),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: LuxuryTheme.primaryGold,
                        disabledBackgroundColor: LuxuryTheme.primaryGold.withOpacity(0.4),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: _isProcessing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                            )
                          : Text(
                              'PAY ${state.formatPrice(widget.order.balanceDue)} NOW',
                              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
