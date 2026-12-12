import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/payment_gateway.dart';
import '../../theme/hotel_theme.dart';
import '../../widgets/glass_widgets.dart';
import '../../state/app_state.dart';


// ============================================================================
// PAYMENT METHODS SCREEN
// ============================================================================
class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key});

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _holderController = TextEditingController();
  final _numberController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvvController = TextEditingController();
  String _selectedCardType = "Visa Premium";
  bool _hasRequestedGatewayMethods = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasRequestedGatewayMethods) {
      _hasRequestedGatewayMethods = true;
      final state = AppStateProvider.of(context);
      if (state.gatewayPaymentMethods.isEmpty && !state.isLoadingGatewayMethods) {
        state.fetchGatewayPaymentMethods(showLoadingSpinner: true);
      }
      if (state.isLoggedIn) {
        state.fetchSavedPaymentCards(showLoading: state.paymentCards.isEmpty);
      }
    }
  }

  @override
  void dispose() {
    _holderController.dispose();
    _numberController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    super.dispose();
  }

  void _showAddCardModal(BuildContext context, AppState state) {
    _holderController.clear();
    _numberController.clear();
    _expiryController.clear();
    _cvvController.clear();
    _selectedCardType = "Visa Premium";

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: LuxuryTheme.surface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 44,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: const [
                            Text(
                              "Add Payment Method",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Icon(Icons.credit_card_rounded, color: LuxuryTheme.primaryGold, size: 22),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          "Encrypted & stored securely for instant checkouts",
                          style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
                        ),
                        const SizedBox(height: 16),
                        const Divider(color: Colors.white10),
                        const SizedBox(height: 8),

                        // Cardholder Name
                        _buildInputField(
                          label: "CARDHOLDER FULL NAME",
                          controller: _holderController,
                          hint: "Cardholder full name",
                          icon: Icons.person_outline_rounded,
                          validator: (v) => v == null || v.isEmpty ? 'Enter cardholder name' : null,
                        ),
                        const SizedBox(height: 12),

                        // Card Number
                        _buildInputField(
                          label: "CARD NUMBER",
                          controller: _numberController,
                          hint: "16-digit card number",
                          icon: Icons.credit_card_rounded,
                          keyboard: TextInputType.number,
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Enter card number';
                            if (v.replaceAll(RegExp(r'\s+'), '').length < 16) return 'Enter full 16 digits';
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),

                        // Expiry & CVV
                        Row(
                          children: [
                            Expanded(
                              child: _buildInputField(
                                label: "EXPIRY DATE",
                                controller: _expiryController,
                                hint: "MM/YY",
                                icon: Icons.calendar_today_rounded,
                                keyboard: TextInputType.datetime,
                                validator: (v) {
                                  if (v == null || v.isEmpty) return 'Required';
                                  if (!v.contains('/')) return 'MM/YY';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildInputField(
                                label: "SECURITY CVV",
                                controller: _cvvController,
                                hint: "3 digits",
                                icon: Icons.lock_outline_rounded,
                                obscure: true,
                                keyboard: TextInputType.number,
                                validator: (v) {
                                  if (v == null || v.isEmpty) return 'Required';
                                  if (v.length < 3) return '3 digits min';
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Card Type Selector
                        const Text(
                          "CARD TIER / NETWORK",
                          style: TextStyle(color: LuxuryTheme.primaryGold, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: LuxuryTheme.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: LuxuryTheme.borderLight),
                          ),
                          child: DropdownButton<String>(
                            value: _selectedCardType,
                            dropdownColor: LuxuryTheme.surface,
                            isExpanded: true,
                            underline: const SizedBox(),
                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: LuxuryTheme.primaryGold),
                            items: const [
                              DropdownMenuItem(value: "Visa Premium", child: Text("Visa Premium")),
                              DropdownMenuItem(value: "Mastercard Elite", child: Text("Mastercard Elite")),
                              DropdownMenuItem(value: "American Express Black", child: Text("American Express Black")),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setModalState(() => _selectedCardType = val);
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Actions
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: () async {
                              if (_formKey.currentState!.validate()) {
                                final numberRaw = _numberController.text.replaceAll(RegExp(r'\D'), '');
                                if (!isValidLuhnCardNumber(numberRaw)) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("Please enter a valid Visa or Mastercard number."),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                  return;
                                }
                                final parsedExp = parseCardExpiry(_expiryController.text);
                                if (parsedExp == null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("Please enter a valid future expiry date (MM/YY)."),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                  return;
                                }

                                try {
                                  await state.savePaymentCard(
                                    cardholderName: _holderController.text.trim(),
                                    cardNumber: numberRaw,
                                    expiryMonth: parsedExp.$1,
                                    expiryYear: parsedExp.$2,
                                    cvv: _cvvController.text.trim(),
                                    provider: _selectedCardType,
                                  );
                                  if (!context.mounted) return;
                                  Navigator.of(context).pop();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("Payment card saved securely!"),
                                      backgroundColor: LuxuryTheme.accentEmerald,
                                    ),
                                  );
                                } catch (e) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(e.toString().replaceAll('Exception: ', '')),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: LuxuryTheme.primaryGold,
                              foregroundColor: Colors.black,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            child: const Text("SAVE CARD TO FOLIO", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  static Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required String hint,
    IconData? icon,
    bool obscure = false,
    TextInputType keyboard = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: LuxuryTheme.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: LuxuryTheme.borderLight),
      ),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        obscureText: obscure,
        style: const TextStyle(color: Colors.white, fontSize: 13),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: LuxuryTheme.primaryGold, fontSize: 10, fontWeight: FontWeight.bold),
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
          prefixIcon: icon != null ? Icon(icon, color: LuxuryTheme.textMuted, size: 18) : null,
          border: InputBorder.none,
        ),
        validator: validator,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);

    return Scaffold(
      backgroundColor: LuxuryTheme.background,
      appBar: AppBar(
        backgroundColor: LuxuryTheme.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 18),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          "Payment Methods",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Refresh gateway payment methods',
            icon: state.isLoadingGatewayMethods
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: LuxuryTheme.primaryGold),
                  )
                : const Icon(Icons.refresh_rounded, color: LuxuryTheme.primaryGold, size: 20),
            onPressed: state.isLoadingGatewayMethods
                ? null
                : () => state.fetchGatewayPaymentMethods(showLoadingSpinner: true),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
              children: [
                _buildGatewayMethodsSection(state),
                const SizedBox(height: 24),
                const Text(
                  "SAVED CARDS",
                  style: TextStyle(
                    color: LuxuryTheme.primaryGold,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),
                if (state.paymentCards.isEmpty)
                  _buildEmptyState()
                else
                  ...state.paymentCards.map((card) => _buildCreditCard(context, card, state)),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: () => _showAddCardModal(context, state),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text("ADD NEW CARD", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.5)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: LuxuryTheme.primaryGold,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGatewayMethodsSection(AppState state) {
    final methods = state.gatewayPaymentMethods;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: const [
            Text(
              "AVAILABLE PAYMENT METHODS",
              style: TextStyle(
                color: LuxuryTheme.primaryGold,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (state.isLoadingGatewayMethods && methods.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: LuxuryTheme.borderLight),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: LuxuryTheme.primaryGold),
                ),
                SizedBox(width: 10),
                Text(
                  "Loading available payment methods...",
                  style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
                ),
              ],
            ),
          )
        else if (methods.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: LuxuryTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.redAccent.withOpacity(0.35)),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_off_rounded, color: Colors.redAccent, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    state.gatewayMethodsError ?? "No payment gateway methods returned.",
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
                TextButton(
                  onPressed: () => state.fetchGatewayPaymentMethods(showLoadingSpinner: true),
                  child: const Text("RETRY", style: TextStyle(color: LuxuryTheme.primaryGold, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          )
        else
          ...methods.map((PaymentGatewayMethod method) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: LuxuryTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: LuxuryTheme.borderLight),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: LuxuryTheme.primaryGold.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      method.isCard ? Icons.credit_card_rounded : Icons.phone_android_rounded,
                      color: LuxuryTheme.primaryGold,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          method.displayName,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          method.subtitle,
                          style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: LuxuryTheme.accentEmerald.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      "ACTIVE",
                      style: TextStyle(
                        color: LuxuryTheme.accentEmerald,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: LuxuryTheme.surface,
                border: Border.all(color: LuxuryTheme.borderLight),
              ),
              child: const Icon(Icons.credit_card_off_outlined, size: 44, color: LuxuryTheme.primaryGold),
            ),
            const SizedBox(height: 18),
            const Text(
              "No Payment Cards Saved",
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 8),
            const Text(
              "Add a payment card to enable instant contactless checkouts for suites, gastronomy orders, and conference halls.",
              style: TextStyle(fontSize: 12, color: LuxuryTheme.textMuted, height: 1.4),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreditCard(BuildContext context, PaymentCard card, AppState state) {
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      height: 180,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            LuxuryTheme.surfaceLight,
            LuxuryTheme.surface,
            const Color(0xFF020617),
          ],
        ),
        border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Background Watermark Texture
          Positioned(
            right: -20,
            bottom: -20,
            child: Icon(
              Icons.credit_card_rounded,
              size: 150,
              color: Colors.white.withOpacity(0.025),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top: Chip + Card Brand
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Gold EMV Chip Simulation
                    Container(
                      width: 38,
                      height: 28,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFF9D976), Color(0xFFE9B646), Color(0xFFC1932E)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.white24, width: 0.5),
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.contactless_rounded, color: Colors.white38, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          card.cardType.toUpperCase(),
                          style: const TextStyle(
                            color: LuxuryTheme.primaryGold,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                // Card Number (Monospace)
                Text(
                  card.cardNumber,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 3.0,
                    fontFamily: 'monospace',
                  ),
                ),

                // Bottom: Cardholder + Expiry
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "CARDHOLDER",
                          style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 8, letterSpacing: 1.0, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          card.cardholderName.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          "EXPIRES",
                          style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 8, letterSpacing: 1.0, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          card.expiryDate,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Delete Action Icon Button
          Positioned(
            top: 10,
            right: 10,
            child: GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                state.removePaymentCard(card.id);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Payment card removed"),
                    backgroundColor: Color(0xFFEF4444),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  color: Colors.white60,
                  size: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}