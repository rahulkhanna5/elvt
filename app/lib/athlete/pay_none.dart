import '../store/store.dart';

// Where there is nothing to pay with. See pay_web.dart and pay_phone.dart.
String get till => '';
Future<String?> price() async => null;
Future<void> catchUp(Store s) async {}
Future<String?> buy(Store s) async => 'Payments are not switched on yet.';
