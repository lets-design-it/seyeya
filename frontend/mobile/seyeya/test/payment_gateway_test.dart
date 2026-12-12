import 'package:flutter_test/flutter_test.dart';
import 'package:seyeya/models/food_item.dart';
import 'package:seyeya/models/payment_gateway.dart';
import 'package:seyeya/state/app_state.dart';
import 'package:seyeya/widgets/card_selection_section.dart';
import 'package:seyeya/widgets/gateway_card_webview_modal.dart';

void main() {
  group('PaymentGatewayMethodsResponse', () {
    test('parses GET /api/v1/payment-gateways/methods response', () {
      final response = PaymentGatewayMethodsResponse.fromJson({
        'environment': 'live',
        'base_url': 'https://api.tricsoftpay.com/api',
        'providers': ['mtn_ug', 'airtel_ug', 'card_collections'],
      });

      expect(response.environment, 'live');
      expect(response.baseUrl, 'https://api.tricsoftpay.com/api');
      expect(response.providers.length, 3);
      expect(response.providers[0].code, 'mtn_ug');
      expect(response.providers[0].isMobileMoney, isTrue);
      expect(response.providers[1].code, 'airtel_ug');
      expect(response.providers[1].isMobileMoney, isTrue);
      expect(response.providers[2].code, 'card_collections');
      expect(response.providers[2].isCard, isTrue);
    });
  });

  group('GatewayCollectResult', () {
    test('parses POST /api/v1/payment-gateways/collect response with action_url', () {
      final result = GatewayCollectResult.fromJson(
        {
          'status': 'pending',
          'provider_status': 'created',
          'http_status': 200,
          'payment_id': 'pay-uuid-123',
          'action_url': 'https://checkout.tricsoftpay.com/pay-uuid-123',
        },
        providerCode: 'card_collections',
        amount: 50000,
        externalId: 'SEYEYA-CARD-123',
        currency: 'UGX',
      );

      expect(result.isPending, isTrue);
      expect(result.isSuccess, isFalse);
      expect(result.isFailed, isFalse);
      expect(result.paymentId, 'pay-uuid-123');
      expect(result.hasActionUrl, isTrue);
      expect(result.actionUrl, 'https://checkout.tricsoftpay.com/pay-uuid-123');
    });

    test('extracts nested checkout/redirect action_url for card_collections', () {
      final result = GatewayCollectResult.fromJson(
        {
          'status': 'pending',
          'payment_id': 'card-nested-1',
          'next_action': {'redirect_url': 'https://checkout.tricsoftpay.com/card/1'},
        },
        providerCode: 'card_collections',
        amount: 50000,
      );
      expect(result.hasActionUrl, isTrue);
      expect(result.actionUrl, 'https://checkout.tricsoftpay.com/card/1');
      expect(PaymentGatewayMethod.fromProviderCode(result.providerCode).isCard, isTrue);

      // Merging with a status response whose action_url is null preserves the initial action_url
      final statusUpdate = GatewayCollectResult.fromJson(
        {
          'status': 'pending',
          'provider_status': 'processing',
          'payment_id': 'card-nested-1',
          'action_url': null,
        },
        providerCode: 'card_collections',
        amount: 50000,
      );
      final merged = result.mergeWithStatus(statusUpdate);
      expect(merged.hasActionUrl, isTrue);
      expect(merged.actionUrl, 'https://checkout.tricsoftpay.com/card/1');
    });

    test('merges POST /api/v1/payment-gateways/status success and failure updates', () {
      final initial = GatewayCollectResult.fromJson(
        {
          'status': 'pending',
          'provider_status': 'initiated',
          'http_status': 200,
          'payment_id': 'pay-momo-456',
        },
        providerCode: 'mtn_ug',
        amount: 56640,
        externalId: 'SEYEYA-FOOD-456',
        currency: 'UGX',
      );

      final successCheck = GatewayCollectResult.fromJson(
        {
          'status': 'success',
          'provider_status': 'successful',
          'http_status': 200,
          'payment_id': 'pay-momo-456',
        },
        providerCode: 'mtn_ug',
        amount: 56640,
        fallbackPaymentId: 'pay-momo-456',
      );

      final mergedSuccess = initial.mergeWithStatus(successCheck);
      expect(mergedSuccess.isSuccess, isTrue);
      expect(mergedSuccess.paymentId, 'pay-momo-456');
      expect(mergedSuccess.externalId, 'SEYEYA-FOOD-456');
      expect(mergedSuccess.amount, 56640);

      final failedCheck = GatewayCollectResult.fromJson(
        {
          'status': 'failed',
          'provider_status': 'declined',
          'http_status': 200,
          'data': {'failure_reason': 'Insufficient funds'},
        },
        providerCode: 'mtn_ug',
        amount: 56640,
        fallbackPaymentId: 'pay-momo-456',
      );

      final mergedFailed = initial.mergeWithStatus(failedCheck);
      expect(mergedFailed.isFailed, isTrue);
      expect(mergedFailed.paymentId, 'pay-momo-456');
      expect(mergedFailed.message, 'Insufficient funds');
    });

    test('treats canceled/timed_out/expired provider_status as failed even if backend returned pending', () {
      for (final rawProviderStatus in ['canceled', 'user_cancelled', 'timed_out', 'EXPIRED', 'rejected_by_user']) {
        final result = GatewayCollectResult.fromJson(
          {
            'status': 'pending',
            'provider_status': rawProviderStatus,
            'http_status': 200,
            'payment_id': 'pay-cancel-789',
          },
          providerCode: 'mtn_ug',
          amount: 10000,
        );
        expect(result.isFailed, isTrue, reason: 'Expected $rawProviderStatus to map to failed');
        expect(result.isPending, isFalse);
      }
    });

    test('honors allow_frontend_success=false on /collect until /status confirms success', () {
      final collectResp = GatewayCollectResult.fromJson(
        {
          'status': 'success',
          'provider_status': 'created',
          'payment_id': 'pay-backend-guard-1',
          'backend_status': 'pending',
          'confirmed_by_backend': false,
          'allow_frontend_success': false,
        },
        providerCode: 'mtn_ug',
        amount: 20000,
      );
      expect(collectResp.isPending, isTrue);
      expect(collectResp.isSuccess, isFalse);

      final statusResp = GatewayCollectResult.fromJson(
        {
          'status': 'success',
          'provider_status': 'successful',
          'payment_id': 'pay-backend-guard-1',
          'backend_status': 'success',
          'confirmed_by_backend': true,
          'allow_frontend_success': true,
        },
        providerCode: 'mtn_ug',
        amount: 20000,
      );
      expect(statusResp.isSuccess, isTrue);
    });

    test('extracts Quickteller checkout_payload action_url and POST fields and preserves them across status merges', () {
      const quicktellerUrl = 'https://gatewaybackend.quickteller.co.ke/ipg-backend/api/checkout';
      final result = GatewayCollectResult.fromJson(
        {
          'status': 'pending',
          'provider_status': 'processing',
          'payment_id': 'qt-card-001',
          'backend_status': 'pending',
          'confirmed_by_backend': false,
          'allow_frontend_success': false,
          'checkout_payload': {
            'action_url': quicktellerUrl,
            'fields': {
              'fee': '0',
              'reqId': 'PAY20261211090544TU2PKL',
              'amount': 10256500,
              'domain': 'ISWUG',
              'field1': '{"merchant_merchantDescriptorName": "TRICSOFTPAY", "merchant_merchantCategoryCode": ""}',
              'redirectUrl': 'https://api.tricsoftpay.com/api/payments/callbacks/interswitch/',
              'iconUrl': 'https://api.tricsoftpay.com/static/brand/tricsoftpay-logo-480.png',
              'merchantCode': 'TRICUG0001',
              'transactionReference': '30EE5074D4D',
            },
          },
        },
        providerCode: 'card_collections',
        amount: 102565,
      );

      expect(result.hasActionUrl, isTrue);
      expect(result.actionUrl, quicktellerUrl);
      expect(result.hasCheckoutFormFields, isTrue);
      expect(result.checkoutFormFields!['amount'], '102565');
      expect(result.checkoutFormFields!['merchantCode'], 'TRICUG0001');
      expect(result.checkoutFormFields!['transactionReference'], '30EE5074D4D');
      expect(result.isPending, isTrue);

      // Merging with a /status poll that omits checkout_payload preserves both actionUrl and checkoutFormFields
      final statusUpdate = GatewayCollectResult.fromJson(
        {
          'status': 'pending',
          'provider_status': 'processing',
          'payment_id': 'qt-card-001',
          'action_url': null,
        },
        providerCode: 'card_collections',
        amount: 102565,
      );
      final merged = result.mergeWithStatus(statusUpdate);
      expect(merged.actionUrl, quicktellerUrl);
      expect(merged.hasCheckoutFormFields, isTrue);
      expect(merged.checkoutFormFields!['amount'], '102565');
      expect(merged.checkoutFormFields!['reqId'], 'PAY20261211090544TU2PKL');

      final extracted = extractGatewayPostFormFields(result.rawResponse);
      expect(extracted, isNotNull);
      expect(extracted!['amount'], '102565');

      // Non-whole decimal amounts (e.g. 499 minor units -> 4.99) format cleanly
      final fractional = normalizeGatewayCheckoutFormFields({'amount': 499, 'currencyCode': 'USD'});
      expect(fractional!['amount'], '4.99');

      final html = buildGatewayAutoSubmitFormHtml(quicktellerUrl, result.checkoutFormFields!);
      expect(html, contains('method="POST"'));
      expect(html, contains('action="$quicktellerUrl"'));
      expect(html, contains('name="amount" value="102565"'));
      expect(html, contains('&quot;merchant_merchantDescriptorName&quot;'));
      expect(html, contains('form.submit()'));
    });
  });

  group('Phone and name helpers', () {
    test('normalizes Uganda mobile money phone formats to 256XXXXXXXXX', () {
      expect(normalizeUgandaPhone('0771234567'), '256771234567');
      expect(normalizeUgandaPhone('+256 771 234 567'), '256771234567');
      expect(normalizeUgandaPhone('771234567'), '256771234567');
      expect(normalizeUgandaPhone('256700123456'), '256700123456');

      expect(isValidUgandaMobileMoneyPhone('0771234567'), isTrue);
      expect(isValidUgandaMobileMoneyPhone('+256 771 234 567'), isTrue);
      expect(isValidUgandaMobileMoneyPhone('12345'), isFalse);
    });

    test('splits full names cleanly for card collections', () {
      expect(splitCustomerFullName('Jane Doe'), ('Jane', 'Doe'));
      expect(splitCustomerFullName('Jane Mary Doe'), ('Jane', 'Mary Doe'));
      expect(splitCustomerFullName('Jane'), ('Jane', 'Jane'));
      expect(splitCustomerFullName('   '), ('Guest', 'User'));
    });
  });

  group('VAT-inclusive FoodOrder pricing', () {
    test('extracts 18% inclusive VAT matching backend formula', () {
      final order = FoodOrder.fromJson(
        {
          'order_id': 101,
          'order_number': 'ORD-101',
          'sub_total': '48000.00',
          'tax_amount': '8640.00',
          'delivery_charge': '0.00',
          'total_amount': '56640.00',
          'amount_paid': '56640.00',
          'balance_due': '0.00',
          'payment_status': 'Paid',
          'items': [],
        },
        const [],
      );

      expect(order.subtotal, 48000.0);
      expect(order.taxAmount, 8640.0);
      expect(order.totalPrice, 56640.0);
      expect(order.amountPaid, 56640.0);
      expect(order.balanceDue, 0.0);
    });

    test('fallback calculation uses VAT-inclusive extraction without double-taxing', () {
      final menu = [
        const FoodItem(
          id: '1',
          name: 'Grilled Tilapia',
          description: '',
          price: 56640.0,
          imageUrl: '',
          categoryId: 1,
          prepTime: '15 min',
          rating: 4.8,
          isSpicy: false,
          isVegetarian: false,
        ),
      ];

      final order = FoodOrder.fromJson(
        {
          'order_id': 102,
          'order_number': 'ORD-102',
          'items': [
            {'menu_item_id': 1, 'quantity': 1, 'unit_price': 56640.0},
          ],
        },
        menu,
      );

      expect(order.subtotal, 48000.0);
      expect(order.taxAmount, 8640.0);
      expect(order.totalPrice, 56640.0);
    });
  });

  group('Card selection and validation helpers', () {
    test('detects Visa/Mastercard, validates Luhn, expiry, and CVV', () {
      expect(detectCardBrand('4242 4242 4242 4242'), 'Visa');
      expect(detectCardBrand('5555 5555 5555 4444'), 'Mastercard');
      expect(isValidLuhnCardNumber('4242 4242 4242 4242'), isTrue);
      expect(isValidLuhnCardNumber('4242 4242 4242 4243'), isFalse);
      expect(maskCardNumber('4242 4242 4242 4242'), '**** **** **** 4242');

      final refNow = DateTime(2026, 6, 1);
      expect(parseCardExpiry('12/28', now: refNow), (12, 2028));
      expect(parseCardExpiry('05/26', now: refNow), isNull);
      expect(parseCardExpiry('13/28', now: refNow), isNull);
      expect(isValidCardCvv('123'), isTrue);
      expect(isValidCardCvv('1234'), isTrue);
      expect(isValidCardCvv('12'), isFalse);
    });

    test('blocks card payment if neither saved card nor valid new card is provided', () {
      final errNoSaved = validateCardPaymentInputs(
        useNewCard: false,
        selectedSavedCard: null,
        cardholderName: '',
        cardNumber: '',
        expiryDate: '',
        cvv: '',
        billingCity: 'Kampala',
        billingState: 'Central',
        billingCountry: 'UG',
      );
      expect(errNoSaved, isNotNull);

      final errEmptyNew = validateCardPaymentInputs(
        useNewCard: true,
        selectedSavedCard: null,
        cardholderName: '',
        cardNumber: '',
        expiryDate: '',
        cvv: '',
        billingCity: 'Kampala',
        billingState: 'Central',
        billingCountry: 'UG',
      );
      expect(errEmptyNew, isNotNull);

      final savedCard = PaymentCard(
        id: 'pm_1',
        backendId: 1,
        cardholderName: 'Jane Doe',
        cardNumber: '**** **** **** 4242',
        expiryDate: '12/28',
        cardType: 'Visa',
      );
      final okSaved = validateCardPaymentInputs(
        useNewCard: false,
        selectedSavedCard: savedCard,
        cardholderName: '',
        cardNumber: '',
        expiryDate: '',
        cvv: '',
        billingCity: 'Kampala',
        billingState: 'Central',
        billingCountry: 'UG',
      );
      expect(okSaved, isNull);
    });
  });
}
