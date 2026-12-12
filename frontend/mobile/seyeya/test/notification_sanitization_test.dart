import 'package:flutter_test/flutter_test.dart';
import 'package:seyeya/models/app_notification.dart';

void main() {
  group('AppNotification HTML sanitization', () {
    test('strips <!DOCTYPE html>, style blocks, and HTML tags cleanly', () {
      const rawHtml = '''
<!DOCTYPE html>
<html>
<head>
  <title>Order Confirmation</title>
  <style>body { font-family: Arial; color: #333; }</style>
</head>
<body>
  <div class="container">
    <h1>Order #ORD-123 Confirmed</h1>
    <p>Thank you for dining at <strong>Seyeya Courts</strong> &amp; Lounge.</p>
    <p>Total Paid: UGX 56,640</p>
  </div>
</body>
</html>
''';

      final notif = AppNotification.fromJson({
        'id': '42',
        'title': 'Order Confirmed',
        'message': rawHtml,
        'category': 'DINING',
        'is_read': false,
      });

      expect(notif.message, isNot(contains('DOCTYPE')));
      expect(notif.message, isNot(contains('<html')));
      expect(notif.message, isNot(contains('font-family')));
      expect(notif.message, contains('Order #ORD-123 Confirmed'));
      expect(notif.message, contains('Thank you for dining at Seyeya Courts & Lounge.'));
      expect(notif.message, contains('Total Paid: UGX 56,640'));
    });

    test('preserves plain text notifications unchanged', () {
      final notif = AppNotification.fromJson({
        'id': '43',
        'title': 'Welcome',
        'message': 'Your suite reservation is confirmed.',
      });

      expect(notif.message, 'Your suite reservation is confirmed.');
    });
  });
}
