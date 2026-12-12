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
  final Map<String, String>? checkoutFormFields;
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
    this.checkoutFormFields,
    this.externalId,
    this.currency,
    this.message,
  });

  bool get isSuccess => status.toLowerCase() == 'success';
  bool get isPending => status.toLowerCase() == 'pending';
  bool get isFailed => status.toLowerCase() == 'failed';
  bool get hasActionUrl => actionUrl != null && actionUrl!.trim().isNotEmpty;
  bool get hasCheckoutFormFields =>
      checkoutFormFields != null && checkoutFormFields!.isNotEmpty;

  factory GatewayCollectResult.fromJson(
    Map<String, dynamic> json, {
    required String providerCode,
    required int amount,
    String? externalId,
    String? currency,
    String? fallbackPaymentId,
  }) {
    String? extractMessage(Map<String, dynamic> map) {
      for (final key in ['failure_reason', 'reason', 'message', 'detail', 'error', 'description']) {
        final v = map[key];
        if (v is String && v.trim().isNotEmpty) return v.trim();
        if (v is Map && v['message'] is String && (v['message'] as String).trim().isNotEmpty) {
          return (v['message'] as String).trim();
        }
      }
      for (final nestedKey in ['data', 'result', 'payment', 'transaction']) {
        final nested = map[nestedKey];
        if (nested is Map<String, dynamic>) {
          for (final key in ['failure_reason', 'reason', 'message', 'detail', 'error', 'description']) {
            final v = nested[key];
            if (v is String && v.trim().isNotEmpty) return v.trim();
          }
        }
      }
      return null;
    }

    String normalizeGatewayStatus(dynamic rawStatus, dynamic rawProviderStatus, Map<String, dynamic> fullMap) {
      String? extractNestedStatus(Map<String, dynamic> map) {
        for (final key in ['status', 'state', 'transaction_status', 'payment_status']) {
          final v = map[key];
          if (v is String && v.trim().isNotEmpty) return v.trim();
        }
        for (final nestedKey in ['data', 'result', 'payment', 'transaction']) {
          final nested = map[nestedKey];
          if (nested is Map<String, dynamic>) {
            final found = extractNestedStatus(nested);
            if (found != null) return found;
          }
        }
        return null;
      }

      final candidates = <String>[
        if (rawProviderStatus != null) rawProviderStatus.toString().trim().toLowerCase(),
        if (rawStatus != null) rawStatus.toString().trim().toLowerCase(),
        ...?(() {
          final nested = extractNestedStatus(fullMap);
          return nested != null ? [nested.toLowerCase()] : null;
        })(),
      ].where((s) => s.isNotEmpty).toList();

      const successTokens = {
        'success',
        'succeeded',
        'successful',
        'paid',
        'approved',
        'completed',
        'done',
      };
      const failedExactTokens = {
        'failed',
        'failure',
        'error',
        'rejected',
        'cancelled',
        'canceled',
        'declined',
        'expired',
        'timeout',
        'timed_out',
        'timedout',
        'aborted',
        'voided',
        'reversed',
        'unsuccessful',
        'not_approved',
        'user_cancelled',
        'user_canceled',
        'insufficient_funds',
      };

      final rawBackendStatus = fullMap['backend_status']?.toString().trim().toLowerCase();
      final allowFrontendSuccess = fullMap['allow_frontend_success'];

      if (rawBackendStatus == 'failed') {
        return 'failed';
      }

      for (final c in candidates) {
        if (failedExactTokens.contains(c) ||
            c.contains('fail') ||
            c.contains('cancel') ||
            c.contains('reject') ||
            c.contains('declin') ||
            c.contains('expir') ||
            c.contains('timeout') ||
            c.contains('timed_out') ||
            c.contains('abort') ||
            c.contains('error')) {
          return 'failed';
        }
      }

      // If backend explicitly flags allow_frontend_success == false (e.g. initial /collect response),
      // keep status as pending until /status confirms backend_status == 'success'.
      if (allowFrontendSuccess == false) {
        return 'pending';
      }
      if (allowFrontendSuccess == true || rawBackendStatus == 'success') {
        return 'success';
      }

      for (final c in candidates) {
        if (successTokens.contains(c)) {
          return 'success';
        }
      }

      return 'pending';
    }

    Map<String, dynamic>? findCheckoutPayload(Map<String, dynamic> map) {
      const payloadKeys = [
        'checkout_payload',
        'checkoutPayload',
        'action_payload',
        'actionPayload',
      ];
      for (final key in payloadKeys) {
        final v = map[key];
        if (v is Map<String, dynamic>) return v;
        if (v is Map) return Map<String, dynamic>.from(v);
      }
      for (final nestedKey in ['data', 'result', 'payment', 'transaction']) {
        final nested = map[nestedKey];
        if (nested is Map<String, dynamic>) {
          final found = findCheckoutPayload(nested);
          if (found != null) return found;
        } else if (nested is Map) {
          final found = findCheckoutPayload(Map<String, dynamic>.from(nested));
          if (found != null) return found;
        }
      }
      return null;
    }

    Map<String, String>? extractCheckoutFormFields(
      Map<String, dynamic> map,
      Map<String, dynamic>? checkoutPayload,
    ) {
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
      if (checkoutPayload != null) {
        for (final key in fieldKeys) {
          final parsed = normalizeGatewayCheckoutFormFields(checkoutPayload[key]);
          if (parsed != null) return parsed;
        }
      }

      final method = (map['action_method'] ??
              map['method'] ??
              (map['data'] is Map ? (map['data'] as Map)['action_method'] : null) ??
              '')
          .toString()
          .toUpperCase();

      if (method.isEmpty || method == 'POST') {
        for (final key in fieldKeys) {
          final parsed = normalizeGatewayCheckoutFormFields(map[key]);
          if (parsed != null) return parsed;
        }
        for (final nestedKey in ['data', 'result', 'payment', 'transaction']) {
          final nested = map[nestedKey];
          if (nested is Map) {
            for (final key in fieldKeys) {
              final parsed = normalizeGatewayCheckoutFormFields(nested[key]);
              if (parsed != null) return parsed;
            }
          }
        }
      }
      return null;
    }

    String? extractActionUrl(Map<String, dynamic> map) {
      const urlKeys = [
        'action_url',
        'actionUrl',
        'checkout_url',
        'checkoutUrl',
        'payment_url',
        'paymentUrl',
        'redirect_url',
        'redirectUrl',
        'authorization_url',
        'authorizationUrl',
        'hosted_url',
        'payment_link',
        'paymentLink',
        'link',
        'url',
      ];
      for (final key in urlKeys) {
        final v = map[key];
        if (v is String && v.trim().isNotEmpty && v.trim().startsWith('http')) {
          return v.trim();
        }
      }
      for (final nestedKey in ['checkout_payload', 'checkoutPayload', 'data', 'result', 'payment', 'transaction']) {
        final nested = map[nestedKey];
        if (nested is Map<String, dynamic>) {
          final found = extractActionUrl(nested);
          if (found != null) return found;
        } else if (nested is Map) {
          final found = extractActionUrl(Map<String, dynamic>.from(nested));
          if (found != null) return found;
        }
      }
      for (final entry in map.entries) {
        final keyLower = entry.key.toString().toLowerCase();
        if (keyLower == 'base_url' ||
            keyLower == 'callback_url' ||
            keyLower == 'webhook_url' ||
            keyLower == 'image_url' ||
            keyLower == 'iconurl' ||
            keyLower == 'providericonurl' ||
            keyLower == 'fields' ||
            keyLower == 'form_fields' ||
            keyLower == 'form_data' ||
            keyLower == 'action_params' ||
            keyLower == 'checkout_params') {
          continue;
        }
        final value = entry.value;
        if (value is Map<String, dynamic>) {
          final found = extractActionUrl(value);
          if (found != null) return found;
        } else if (value is Map) {
          final found = extractActionUrl(Map<String, dynamic>.from(value));
          if (found != null) return found;
        }
      }
      return null;
    }

    final rawPaymentId = json['payment_id'];
    final checkoutPayload = findCheckoutPayload(json);
    final resolvedActionUrl =
        (checkoutPayload != null ? extractActionUrl(checkoutPayload) : null) ??
            extractActionUrl(json);
    final resolvedCheckoutFields = extractCheckoutFormFields(json, checkoutPayload);
    final rawProviderStatus = json['provider_status'];
    final rawHttpStatus = json['http_status'];

    final resolvedPaymentId = rawPaymentId != null && rawPaymentId.toString().trim().isNotEmpty
        ? rawPaymentId.toString().trim()
        : (fallbackPaymentId != null && fallbackPaymentId.trim().isNotEmpty
            ? fallbackPaymentId.trim()
            : null);

    return GatewayCollectResult(
      status: normalizeGatewayStatus(json['status'], rawProviderStatus, json),
      providerStatus: rawProviderStatus?.toString(),
      httpStatus: rawHttpStatus is int ? rawHttpStatus : int.tryParse(rawHttpStatus?.toString() ?? ''),
      paymentId: resolvedPaymentId,
      actionUrl: resolvedActionUrl,
      checkoutFormFields: resolvedCheckoutFields,
      providerCode: providerCode,
      externalId: externalId,
      amount: amount,
      currency: currency,
      message: extractMessage(json),
      rawResponse: json,
    );
  }

  GatewayCollectResult mergeWithStatus(GatewayCollectResult latest) {
    return GatewayCollectResult(
      status: latest.status,
      providerStatus: latest.providerStatus ?? providerStatus,
      httpStatus: latest.httpStatus ?? httpStatus,
      paymentId: latest.paymentId ?? paymentId,
      actionUrl: latest.actionUrl ?? actionUrl,
      checkoutFormFields: latest.hasCheckoutFormFields
          ? latest.checkoutFormFields
          : checkoutFormFields,
      providerCode: latest.providerCode.isNotEmpty ? latest.providerCode : providerCode,
      externalId: latest.externalId ?? externalId,
      amount: latest.amount > 0 ? latest.amount : amount,
      currency: latest.currency ?? currency,
      message: latest.message ?? message,
      rawResponse: latest.rawResponse,
    );
  }
}

/// Normalizes checkout form fields from `checkout_payload.fields` and divides
/// `amount` by 100 so hosted card checkout shows the customer-facing amount.
Map<String, String>? normalizeGatewayCheckoutFormFields(dynamic rawFields) {
  if (rawFields is! Map) return null;
  final out = <String, String>{};
  rawFields.forEach((k, v) {
    if (v == null) return;
    final key = k.toString();
    if (key.toLowerCase() == 'amount') {
      final parsed = v is num ? v : num.tryParse(v.toString().trim());
      if (parsed != null) {
        final majorAmount = parsed / 100;
        out[key] = majorAmount == majorAmount.truncateToDouble()
            ? majorAmount.toInt().toString()
            : majorAmount.toStringAsFixed(2);
        return;
      }
    }
    out[key] = v.toString();
  });
  return out.isNotEmpty ? out : null;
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

/// Detects card brand (`Visa` or `Mastercard`) from card digits.
String detectCardBrand(String rawNumber) {
  final digits = rawNumber.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('4')) return 'Visa';
  if (digits.length >= 2) {
    final prefix2 = int.tryParse(digits.substring(0, 2)) ?? 0;
    if (prefix2 >= 51 && prefix2 <= 55) return 'Mastercard';
  }
  if (digits.length >= 4) {
    final prefix4 = int.tryParse(digits.substring(0, 4)) ?? 0;
    if (prefix4 >= 2221 && prefix4 <= 2720) return 'Mastercard';
  }
  return 'Visa';
}

/// Validates a card number using length (13-19 digits) and the Luhn algorithm.
bool isValidLuhnCardNumber(String rawNumber) {
  final digits = rawNumber.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 13 || digits.length > 19) return false;
  int sum = 0;
  bool alternate = false;
  for (int i = digits.length - 1; i >= 0; i--) {
    int n = int.parse(digits[i]);
    if (alternate) {
      n *= 2;
      if (n > 9) n -= 9;
    }
    sum += n;
    alternate = !alternate;
  }
  return sum % 10 == 0;
}

/// Parses `MM/YY` or `MM/YYYY` into `(month, fullYear)` if valid and not expired.
(int, int)? parseCardExpiry(String rawExpiry, {DateTime? now}) {
  final cleaned = rawExpiry.trim();
  final match = RegExp(r'^(\d{1,2})\s*/\s*(\d{2}|\d{4})$').firstMatch(cleaned);
  if (match == null) return null;

  final month = int.tryParse(match.group(1)!) ?? 0;
  final rawYear = int.tryParse(match.group(2)!) ?? 0;
  if (month < 1 || month > 12) return null;

  final fullYear = rawYear < 100 ? 2000 + rawYear : rawYear;
  final current = now ?? DateTime.now();
  if (fullYear < current.year || (fullYear == current.year && month < current.month)) {
    return null;
  }
  return (month, fullYear);
}

bool isValidCardCvv(String rawCvv) {
  final digits = rawCvv.replaceAll(RegExp(r'\D'), '');
  return digits.length == 3 || digits.length == 4;
}

String maskCardNumber(String rawNumber) {
  final digits = rawNumber.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 4) return '**** **** **** ****';
  final last4 = digits.substring(digits.length - 4);
  return '**** **** **** $last4';
}
