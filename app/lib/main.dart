import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app.dart';
import 'store/server.dart';
import 'store/store.dart';
import 'ui/body.dart';
import 'ui/kit.dart';

void main() async {
  final link = kIsWeb ? Uri.base : null; // read first: the app tidies the address once it starts
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['react-native-body-highlighter'], await rootBundle.loadString('assets/body/LICENSE-body-highlighter.txt'));
    yield LicenseEntryWithLineBreaks(['Archivo'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final store = Store(Supabase());
  await Future.wait([store.open(link), BodyArt.load()]);
  runApp(DeltoidApp(store, at: store.resetting ? '/new-password' : store.note.isEmpty ? null : '/login'));
}
