import 'dart:async';
import 'dart:io';

import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';

import '../store/store.dart';

/// The Android app takes payment through Google Play, as its rules require. There is nothing to buy on an iPhone yet.
String get till => Platform.isAndroid ? 'google' : '';

const _id = 'premium';
InAppPurchasePlatform? _shop;
ProductDetails? _product;

Future<InAppPurchasePlatform?> _open() async {
  if (!Platform.isAndroid) return null;
  if (_shop == null) InAppPurchaseAndroidPlatform.registerPlatform();
  final shop = _shop ??= InAppPurchasePlatform.instance;
  return await shop.isAvailable() ? shop : null;
}

/// What Google Play charges here, in the person's own currency. Null when it cannot be bought on this phone.
Future<String?> price() async {
  final found = await (await _open())?.queryProductDetails({_id});
  return (_product = found?.productDetails.firstOrNull)?.price;
}

/// Shows the server a purchase. Google gives the money back after three days if nobody confirms it, so confirm once it counts.
Future<bool> _take(Store s, PurchaseDetails p) async {
  final until = (await s.pay({'do': 'google', 'token': p.verificationData.serverVerificationData}))['until'];
  if (until == null) return false;
  if (p.pendingCompletePurchase) await _shop!.completePurchase(p);
  return true;
}

/// Picks up a purchase that was paid for but never reached us, such as when the app closed halfway or on a new phone.
Future<void> catchUp(Store s) async {
  final shop = await _open();
  if (shop == null) return;
  final sub = shop.purchaseStream.listen((list) async {
    for (final p in list) {
      if (p.productID != _id || p.status != PurchaseStatus.restored) continue;
      try {
        if (await _take(s, p)) await s.paid();
      } catch (_) {} // someone else's purchase on this phone, or no connection. The next visit tries again.
    }
  });
  await shop.restorePurchases(applicationUserName: s.myId);
  await Future.delayed(const Duration(seconds: 5));
  await sub.cancel();
}

/// Null when paid, empty when the person closed Google's window, or what went wrong.
Future<String?> buy(Store s) async {
  final shop = await _open(), product = _product;
  if (shop == null || product == null) return 'Google Play is not available on this phone right now.';
  final done = Completer<String?>();
  final sub = shop.purchaseStream.listen((list) async {
    for (final p in list) {
      if (done.isCompleted || p.productID.isNotEmpty && p.productID != _id) continue;
      switch (p.status) {
        case PurchaseStatus.canceled: done.complete('');
        case PurchaseStatus.error: done.complete('Google Play could not finish the payment. Nothing was charged.');
        case PurchaseStatus.pending: done.complete('Google Play is waiting for your payment. Premium turns on once it goes through.');
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          try {
            done.complete(await _take(s, p) ? null : 'Your payment is being confirmed. Open this page again in a few minutes.');
          } catch (e) {
            if (!done.isCompleted) done.complete('Google took the payment, but we could not confirm it yet. Open this page again in a few minutes.');
          }
      }
    }
  });
  try {
    final offer = product is GooglePlayProductDetails ? product.offerToken : null;
    if (!await shop.buyNonConsumable(purchaseParam: GooglePlayPurchaseParam(productDetails: product, applicationUserName: s.myId, offerToken: offer))) return 'Google Play did not open. Try again.';
    return await done.future;
  } finally {
    await sub.cancel();
  }
}
