import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/food_item.dart';
import '../models/payment_gateway.dart';
import '../state/app_state.dart';
import '../theme/hotel_theme.dart';

/// Shows a dialog with the hosted checkout link returned by `POST /api/v1/payment-gateways/collect`
/// (e.g. for `card_collections` when `action_url` is present).
class GatewayActionUrlDialog extends StatelessWidget {
  final GatewayCollectResult result;

  const GatewayActionUrlDialog({
    super.key,
    required this.result,
  });

  static Future<void> show(BuildContext context, GatewayCollectResult result) {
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
            'Your card payment session has been created. Copy the secure checkout link below and open it in your browser to authorize payment.',
            style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
          ),
          if (result.paymentId != null) ...[
            const SizedBox(height: 12),
            Text(
              'Payment Reference: ${result.paymentId}',
              style: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: LuxuryTheme.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: SelectableText(
              actionUrl,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
      actions: [
        TextButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: actionUrl));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Checkout link copied to clipboard'),
                backgroundColor: LuxuryTheme.accentEmerald,
              ),
            );
          },
          icon: const Icon(Icons.copy_rounded, size: 16, color: LuxuryTheme.primaryGold),
          label: const Text('COPY LINK', style: TextStyle(color: LuxuryTheme.primaryGold, fontWeight: FontWeight.bold)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: ElevatedButton.styleFrom(
            backgroundColor: LuxuryTheme.primaryGold,
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: const Text('DONE', style: TextStyle(fontWeight: FontWeight.bold)),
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

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });
    HapticFeedback.mediumImpact();

    try {
      final int amountUgx = widget.order.balanceDue.round();
      final (firstName, secondName) = splitCustomerFullName(state.userProfile.name);
      final externalId = generateGatewayExternalId('BAL-${widget.order.id}');

      final result = await state.collectPaymentWithGateway(
        providerCode: _selectedProviderCode,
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

      await state.updateFoodOrderPayment(
        widget.order.id,
        widget.order.totalPrice,
        result.isSuccess ? 'Paid' : 'Pending Verification',
      );

      if (!mounted) return;
      Navigator.of(context).pop(result);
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
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _cityController,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: _inputDeco('City *'),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _stateController,
                              style: const TextStyle(color: Colors.white, fontSize: 13),
                              decoration: _inputDeco('Region / State *'),
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _countryController,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: _inputDeco('Country (ISO Code or Name) *', hint: 'UG or Uganda'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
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
