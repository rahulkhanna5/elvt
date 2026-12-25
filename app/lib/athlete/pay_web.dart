import 'dart:js_interop';

import '../store/store.dart';

@JS('deltoidPay')
external JSPromise<JSString> _window(JSString key, JSString id);

/// The website takes cards and UPI through Razorpay. See web/pay.js.
const till = 'web';
Future<String?> price() async => null;
Future<void> catchUp(Store s) async {}

/// Null when paid, empty when the person closed the window, or what went wrong.
Future<String?> buy(Store s) async {
  final order = await s.pay({'do': 'start'});
  final how = (await _window((order['key'] as String).toJS, (order['id'] as String).toJS).toDart).toDart;
  if (how == 'closed') return '';
  if (how != 'paid') return 'The payment window did not open. Check your connection and try again.';
  for (var i = 0; i < 6; i++) {
    if ((await s.pay({'do': 'check', 'id': order['id']}))['until'] != null) return null;
    await Future.delayed(const Duration(seconds: 2));
  }
  return 'Your payment is being confirmed. Premium turns on by itself in a few minutes.';
}
