/// Models and helpers for Seyeya Pay / TricsoftPay payment gateway endpoints:
/// - GET /api/v1/payment-gateways/methods
/// - POST /api/v1/payment-gateways/collect

class PaymentGatewayMethod {
  final String code;
  final String displayName;
  final String subtitle;
  final String category; // 'mobile_money', 'card', 'other'

  const PaymentGatewayMethod({
    required this.code,
    required this.displayName,
    required this.subtitle,
    required this.category,
  });

  bool get isMobileMoney => category == 'mobile_money';
  bool get isCard => category == 'card';

  factory PaymentGatewayMethod.fromProviderCode(String rawCode) {
    final code = rawCode.trim().toLowerCase();
    switch (code) {
      case 'mtn_ug':
        return const PaymentGatewayMethod(
          code: 'mtn_ug',
          displayName: 'MTN Mobile Money',
          subtitle: 'Pay instantly via MTN MoMo USSD prompt',
          category: 'mobile_money',
        );
      case 'airtel_ug':
        return const PaymentGatewayMethod(
          code: 'airtel_ug',
          displayName: 'Airtel Money',
          subtitle: 'Pay instantly via Airtel Money USSD prompt',
          category: 'mobile_money',
        );
      case 'card_collections':
        return const PaymentGatewayMethod(
          code: 'card_collections',
          displayName: 'Credit / Debit Card',
          subtitle: 'Pay securely via hosted Visa/Mastercard checkout',
          category: 'card',
        );
      default:
        final formatted = code
            .split('_')
            .where((part) => part.isNotEmpty)
            .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
            .join(' ');
        return PaymentGatewayMethod(
          code: code,
          displayName: formatted.isNotEmpty ? formatted : rawCode,
          subtitle: 'Pay via Seyeya Pay gateway',
          category: code.contains('card') ? 'card' : 'other',
        );
    }
  }
}

class PaymentGatewayMethodsResponse {
  final String environment;
  final String baseUrl;
  final List<PaymentGatewayMethod> providers;

  const PaymentGatewayMethodsResponse({
    required this.environment,
    required this.baseUrl,
    required this.providers,
  });

  factory PaymentGatewayMethodsResponse.fromJson(Map<String, dynamic> json) {
    final rawProviders = json['providers'];
    final List<PaymentGatewayMethod> methods = [];
    if (rawProviders is List) {
      for (final item in rawProviders) {
        if (item is String && item.trim().isNotEmpty) {
          methods.add(PaymentGatewayMethod.fromProviderCode(item));
        } else if (item is Map) {
          final code = (item['provider_code'] ?? item['code'] ?? item['id'] ?? '').toString();
          if (code.trim().isNotEmpty) {
            methods.add(PaymentGatewayMethod.fromProviderCode(code));
          }
        }
      }
    }

    return PaymentGatewayMethodsResponse(
      environment: (json['environment'] ?? '').toString(),
      baseUrl: (json['base_url'] ?? '').toString(),
      providers: methods,
    );
  }
}

class GatewayCollectResult {
  final String status; // 'pending', 'success', 'failed'
  final String? providerStatus;
  final int? httpStatus;
  final String? paymentId;
  final String? actionUrl;
  final String providerCode;
  final String? externalId;
  final int amount;
  final String? currency;
  final String? message;
  final Map<String, dynamic> rawResponse;

  const GatewayCollectResult({
    required this.status,
    required this.providerCode,
    required this.amount,
    required this.rawResponse,
    this.providerStatus,
    this.httpStatus,
    this.paymentId,
    this.actionUrl,
    this.externalId,
    this.currency,
    this.message,
  });

  bool get isSuccess => status.toLowerCase() == 'success';
  bool get isPending => status.toLowerCase() == 'pending';
  bool get isFailed => status.toLowerCase() == 'failed';
  bool get hasActionUrl => actionUrl != null && actionUrl!.trim().isNotEmpty;

  factory GatewayCollectResult.fromJson(
    Map<String, dynamic> json, {
    required String providerCode,
    required int amount,
    String? externalId,
    String? currency,
  }) {
    String? extractMessage(Map<String, dynamic> map) {
      for (final key in ['message', 'detail', 'description']) {
        final v = map[key];
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
      final data = map['data'];
      if (data is Map<String, dynamic>) {
        for (final key in ['message', 'detail', 'description']) {
          final v = data[key];
          if (v is String && v.trim().isNotEmpty) return v.trim();
        }
      }
      return null;
    }

    final rawPaymentId = json['payment_id'];
    final rawActionUrl = json['action_url'];
    final rawProviderStatus = json['provider_status'];
    final rawHttpStatus = json['http_status'];

    return GatewayCollectResult(
      status: (json['status'] ?? 'pending').toString().toLowerCase(),
      providerStatus: rawProviderStatus?.toString(),
      httpStatus: rawHttpStatus is int ? rawHttpStatus : int.tryParse(rawHttpStatus?.toString() ?? ''),
      paymentId: rawPaymentId != null && rawPaymentId.toString().trim().isNotEmpty
          ? rawPaymentId.toString().trim()
          : null,
      actionUrl: rawActionUrl != null && rawActionUrl.toString().trim().isNotEmpty
          ? rawActionUrl.toString().trim()
          : null,
      providerCode: providerCode,
      externalId: externalId,
      amount: amount,
      currency: currency,
      message: extractMessage(json),
      rawResponse: json,
    );
  }
}

/// Normalizes a Ugandan mobile phone number into backend-required digits starting with `256`.
/// Examples:
/// - `+256 771 234 567` -> `256771234567`
/// - `0771234567` -> `256771234567`
/// - `771234567` -> `256771234567`
/// - `256771234567` -> `256771234567`
String normalizeUgandaPhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return '';
  if (digits.startsWith('256')) {
    return digits;
  }
  if (digits.startsWith('0') && digits.length >= 10) {
    return '256${digits.substring(1)}';
  }
  if (digits.length == 9 && digits.startsWith('7')) {
    return '256$digits';
  }
  return digits;
}

bool isValidUgandaMobileMoneyPhone(String raw) {
  final normalized = normalizeUgandaPhone(raw);
  return RegExp(r'^256\d{9}$').hasMatch(normalized);
}

/// Splits a full name into (firstName, secondName) for gateway card collections.
(String, String) splitCustomerFullName(String fullName) {
  final parts = fullName
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) {
    return ('Guest', 'User');
  }
  if (parts.length == 1) {
    return (parts.first, parts.first);
  }
  return (parts.first, parts.sublist(1).join(' '));
}

String generateGatewayExternalId(String prefix) {
  final cleanPrefix = prefix.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '').toUpperCase();
  final ts = DateTime.now().millisecondsSinceEpoch;
  return 'SEYEYA-${cleanPrefix.isEmpty ? 'PAY' : cleanPrefix}-$ts';
}
