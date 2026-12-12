import 'package:flutter/material.dart';
import '../models/payment_gateway.dart';
import '../state/app_state.dart';
import '../theme/hotel_theme.dart';

/// Holds validated card selection details ready for gateway collection (and optional saving).
class SelectedCardPayload {
  final bool isNewCard;
  final PaymentCard? savedCard;
  final String cardholderName;
  final String? rawCardNumber;
  final int? expiryMonth;
  final int? expiryYear;
  final String? cvv;
  final String cardBrand;
  final String maskedCardNumber;
  final bool saveForFuture;
  final String billingCity;
  final String billingState;
  final String billingCountry;

  const SelectedCardPayload({
    required this.isNewCard,
    this.savedCard,
    required this.cardholderName,
    this.rawCardNumber,
    this.expiryMonth,
    this.expiryYear,
    this.cvv,
    required this.cardBrand,
    required this.maskedCardNumber,
    required this.saveForFuture,
    required this.billingCity,
    required this.billingState,
    required this.billingCountry,
  });

  String get displaySummary => '$cardBrand ($maskedCardNumber)';
}

/// Validates either a selected saved card or new card fields + billing address.
/// Returns an error string if invalid, or `null` if valid.
String? validateCardPaymentInputs({
  required bool useNewCard,
  required PaymentCard? selectedSavedCard,
  required String cardholderName,
  required String cardNumber,
  required String expiryDate,
  required String cvv,
  required String billingCity,
  required String billingState,
  required String billingCountry,
}) {
  if (!useNewCard) {
    if (selectedSavedCard == null) {
      return 'Please select a saved card or choose "Use a New Card".';
    }
  } else {
    if (cardholderName.trim().isEmpty) {
      return 'Please enter the cardholder full name.';
    }
    if (!isValidLuhnCardNumber(cardNumber)) {
      return 'Please enter a valid 13–19 digit Visa or Mastercard number.';
    }
    if (parseCardExpiry(expiryDate) == null) {
      return 'Please enter a valid future expiry date (MM/YY).';
    }
    if (!isValidCardCvv(cvv)) {
      return 'Please enter a valid 3 or 4 digit CVV.';
    }
  }

  if (billingCity.trim().isEmpty ||
      billingState.trim().isEmpty ||
      billingCountry.trim().isEmpty) {
    return 'Please complete billing city, region/state, and country.';
  }
  return null;
}

/// Builds a [SelectedCardPayload] from validated card inputs.
SelectedCardPayload buildSelectedCardPayload({
  required bool useNewCard,
  required PaymentCard? selectedSavedCard,
  required String cardholderName,
  required String cardNumber,
  required String expiryDate,
  required String cvv,
  required bool saveForFuture,
  required String billingCity,
  required String billingState,
  required String billingCountry,
}) {
  if (!useNewCard && selectedSavedCard != null) {
    return SelectedCardPayload(
      isNewCard: false,
      savedCard: selectedSavedCard,
      cardholderName: selectedSavedCard.cardholderName,
      cardBrand: selectedSavedCard.cardType,
      maskedCardNumber: selectedSavedCard.cardNumber,
      saveForFuture: false,
      billingCity: billingCity.trim(),
      billingState: billingState.trim(),
      billingCountry: billingCountry.trim(),
    );
  }

  final parsedExpiry = parseCardExpiry(expiryDate);
  final brand = detectCardBrand(cardNumber);
  return SelectedCardPayload(
    isNewCard: true,
    cardholderName: cardholderName.trim(),
    rawCardNumber: cardNumber.replaceAll(RegExp(r'\D'), ''),
    expiryMonth: parsedExpiry?.$1,
    expiryYear: parsedExpiry?.$2,
    cvv: cvv.replaceAll(RegExp(r'\D'), ''),
    cardBrand: brand,
    maskedCardNumber: maskCardNumber(cardNumber),
    saveForFuture: saveForFuture,
    billingCity: billingCity.trim(),
    billingState: billingState.trim(),
    billingCountry: billingCountry.trim(),
  );
}

/// Reusable UI section displayed whenever a Card payment method is chosen.
/// Lists saved cards to pick from, or lets the user enter a new card and choose
/// whether to save it for future transactions.
class CardSelectionSection extends StatelessWidget {
  final List<PaymentCard> savedCards;
  final bool isLoadingSavedCards;
  final bool useNewCard;
  final PaymentCard? selectedSavedCard;
  final bool saveCardForFuture;
  final ValueChanged<PaymentCard> onSelectSavedCard;
  final VoidCallback onSelectNewCard;
  final ValueChanged<bool> onToggleSaveCard;
  final TextEditingController cardholderController;
  final TextEditingController cardNumberController;
  final TextEditingController expiryController;
  final TextEditingController cvvController;
  final TextEditingController billingCityController;
  final TextEditingController billingStateController;
  final TextEditingController billingCountryController;
  final bool enableFormValidation;

  const CardSelectionSection({
    super.key,
    required this.savedCards,
    required this.isLoadingSavedCards,
    required this.useNewCard,
    required this.selectedSavedCard,
    required this.saveCardForFuture,
    required this.onSelectSavedCard,
    required this.onSelectNewCard,
    required this.onToggleSaveCard,
    required this.cardholderController,
    required this.cardNumberController,
    required this.expiryController,
    required this.cvvController,
    required this.billingCityController,
    required this.billingStateController,
    required this.billingCountryController,
    this.enableFormValidation = true,
  });

  InputDecoration _inputDeco(String label, {String? hint, Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixIcon: suffix,
      labelStyle: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
      hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
      filled: true,
      fillColor: Colors.white.withOpacity(0.03),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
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
    final bool effectiveUseNewCard = savedCards.isEmpty || useNewCard;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isLoadingSavedCards)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: LuxuryTheme.primaryGold),
                ),
                SizedBox(width: 8),
                Text(
                  'Loading your saved cards...',
                  style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                ),
              ],
            ),
          ),

        // 1. Saved Cards List (when user has saved cards)
        if (savedCards.isNotEmpty) ...[
          const Text(
            'CHOOSE A SAVED CARD',
            style: TextStyle(
              color: LuxuryTheme.primaryGold,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 8),
          ...savedCards.map((card) {
            final isSelected = !effectiveUseNewCard && selectedSavedCard?.id == card.id;
            return GestureDetector(
              onTap: () => onSelectSavedCard(card),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? LuxuryTheme.primaryGold.withOpacity(0.14)
                      : Colors.white.withOpacity(0.03),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? LuxuryTheme.primaryGold : Colors.white12,
                    width: isSelected ? 1.4 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: isSelected ? LuxuryTheme.primaryGold : Colors.white38,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: LuxuryTheme.primaryGold.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.credit_card_rounded,
                        color: LuxuryTheme.primaryGold,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  '${card.cardType}  ${card.cardNumber}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (card.isDefault) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: LuxuryTheme.primaryGold.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'DEFAULT',
                                    style: TextStyle(
                                      color: LuxuryTheme.primaryGold,
                                      fontSize: 8,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${card.cardholderName} • Exp ${card.expiryDate}',
                            style: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),

          // Option to enter a new card instead of a saved card
          GestureDetector(
            onTap: onSelectNewCard,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: effectiveUseNewCard
                    ? LuxuryTheme.primaryGold.withOpacity(0.14)
                    : Colors.white.withOpacity(0.03),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: effectiveUseNewCard ? LuxuryTheme.primaryGold : Colors.white12,
                  width: effectiveUseNewCard ? 1.4 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    effectiveUseNewCard ? Icons.radio_button_checked : Icons.radio_button_off,
                    color: effectiveUseNewCard ? LuxuryTheme.primaryGold : Colors.white38,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  const Icon(Icons.add_card_rounded, color: LuxuryTheme.primaryGold, size: 18),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Use a New Credit / Debit Card',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.03),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white10),
            ),
            child: const Row(
              children: [
                Icon(Icons.add_card_rounded, color: LuxuryTheme.primaryGold, size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'No saved cards yet. Enter your card details below for this transaction.',
                    style: TextStyle(color: LuxuryTheme.textMuted, fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ],

        // 2. New Card Entry Form + "Save this card" toggle
        if (effectiveUseNewCard) ...[
          TextFormField(
            controller: cardholderController,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            textCapitalization: TextCapitalization.words,
            decoration: _inputDeco('Cardholder Full Name *', hint: 'As printed on card'),
            validator: enableFormValidation
                ? (v) => (v == null || v.trim().isEmpty) ? 'Enter cardholder name' : null
                : null,
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: cardNumberController,
            builder: (context, val, _) {
              final digits = val.text.replaceAll(RegExp(r'\D'), '');
              final brand = digits.isNotEmpty ? detectCardBrand(digits) : null;
              return TextFormField(
                controller: cardNumberController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                keyboardType: TextInputType.number,
                decoration: _inputDeco(
                  'Card Number *',
                  hint: '16-digit Visa or Mastercard',
                  suffix: brand != null
                      ? Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          child: Text(
                            brand.toUpperCase(),
                            style: const TextStyle(
                              color: LuxuryTheme.primaryGold,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        )
                      : null,
                ),
                validator: enableFormValidation
                    ? (v) {
                        if (v == null || v.trim().isEmpty) return 'Enter card number';
                        if (!isValidLuhnCardNumber(v)) return 'Enter a valid card number';
                        return null;
                      }
                    : null,
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: expiryController,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  keyboardType: TextInputType.datetime,
                  decoration: _inputDeco('Expiry (MM/YY) *', hint: '12/28'),
                  validator: enableFormValidation
                      ? (v) {
                          if (v == null || v.trim().isEmpty) return 'Required';
                          if (parseCardExpiry(v) == null) return 'Invalid MM/YY';
                          return null;
                        }
                      : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: cvvController,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  decoration: _inputDeco('CVV *', hint: '3-4 digits'),
                  validator: enableFormValidation
                      ? (v) {
                          if (v == null || v.trim().isEmpty) return 'Required';
                          if (!isValidCardCvv(v)) return '3-4 digits';
                          return null;
                        }
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => onToggleSaveCard(!saveCardForFuture),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: saveCardForFuture,
                      onChanged: (val) => onToggleSaveCard(val ?? false),
                      activeColor: LuxuryTheme.primaryGold,
                      checkColor: Colors.black,
                      side: const BorderSide(color: Colors.white38),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Save this card securely for future transactions',
                      style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],

        // 3. Billing Details (required by TricsoftPay card_collections)
        const Text(
          'BILLING DETAILS',
          style: TextStyle(
            color: LuxuryTheme.primaryGold,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: billingCityController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: _inputDeco('Billing City *'),
                validator: enableFormValidation
                    ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: billingStateController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: _inputDeco('Region / State *'),
                validator: enableFormValidation
                    ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: billingCountryController,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration: _inputDeco('Billing Country (e.g. UG or Uganda) *'),
          validator: enableFormValidation
              ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
              : null,
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: LuxuryTheme.primaryGold.withOpacity(0.10),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: LuxuryTheme.primaryGold.withOpacity(0.28)),
          ),
          child: const Row(
            children: [
              Icon(Icons.lock_outline, color: LuxuryTheme.primaryGold, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Encrypted card verification processed securely via Seyeya Pay gateway.',
                  style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.3),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Validates only the billing location fields required by `POST /api/v1/payment-gateways/collect`
/// for hosted `card_collections` checkout (card details are entered on the hosted gateway page).
String? validateHostedCardBillingInputs({
  required String billingCity,
  required String billingState,
  required String billingCountry,
}) {
  if (billingCity.trim().isEmpty) {
    return 'Please enter your billing city.';
  }
  if (billingState.trim().isEmpty) {
    return 'Please enter your billing state / region.';
  }
  if (billingCountry.trim().isEmpty) {
    return 'Please enter your billing country (e.g. UG).';
  }
  return null;
}

/// Lightweight hosted card checkout section used when `card_collections` redirects
/// the customer to the payment gateway (e.g. Quickteller) where card details are entered.
class HostedCardCheckoutSection extends StatelessWidget {
  final TextEditingController billingCityController;
  final TextEditingController billingStateController;
  final TextEditingController billingCountryController;
  final bool enableFormValidation;

  const HostedCardCheckoutSection({
    super.key,
    required this.billingCityController,
    required this.billingStateController,
    required this.billingCountryController,
    this.enableFormValidation = true,
  });

  InputDecoration _inputDeco(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: LuxuryTheme.textMuted, fontSize: 12),
      filled: true,
      fillColor: LuxuryTheme.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: LuxuryTheme.primaryGold.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: LuxuryTheme.primaryGold.withValues(alpha: 0.28)),
          ),
          child: const Row(
            children: [
              Icon(Icons.lock_outline, color: LuxuryTheme.primaryGold, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'You will enter your Visa / Mastercard details securely on the hosted payment gateway page after continuing.',
                  style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.35),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: billingCityController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: _inputDeco('Billing City *'),
                validator: enableFormValidation
                    ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: billingStateController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: _inputDeco('Region / State *'),
                validator: enableFormValidation
                    ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: billingCountryController,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration: _inputDeco('Billing Country (e.g. UG or Uganda) *'),
          validator: enableFormValidation
              ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
              : null,
        ),
      ],
    );
  }
}
