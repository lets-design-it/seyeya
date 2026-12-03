import 'package:flutter_test/flutter_test.dart';
import 'package:seyeya/models/food_item.dart';
import 'package:seyeya/models/payment_gateway.dart';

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
}
