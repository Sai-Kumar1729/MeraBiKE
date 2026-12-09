import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app_state.dart';
import 'data/cloud_account.dart';
import 'data/database.dart';
import 'data/firebase_account.dart';
import 'data/phone_notifier.dart';
import 'data/repository.dart';
import 'engine/engine.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Barlow Semi Condensed (assets/fonts) is under the SIL Open Font
  // Licence, which travels with the app: Settings → About and licences.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ['Barlow Semi Condensed'],
      await rootBundle.loadString('assets/fonts/OFL.txt'),
    );
  });
  final catalog = parseBikeCatalog(
    await rootBundle.loadString('assets/bikes.json'),
  );
  final state = AppState(
    MileageRepository(AppDatabase.onDevice()),
    catalog,
    cloud: await _connectCloud(),
    notifier: await LocalNotifier.start() ?? const NoNotifier(),
  );
  await state.load();
  state.watchAccount();
  runApp(MeraBikeApp(state: state));
}

/// Firebase when this build is set up for it (android/app/google-services.json
/// present); otherwise everything simply stays on the phone.
Future<CloudAccount> _connectCloud() async {
  try {
    await Firebase.initializeApp();
    return FirebaseCloudAccount();
  } on Object {
    return const NoCloud();
  }
}
