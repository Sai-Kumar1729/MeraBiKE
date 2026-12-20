import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app_state.dart';
import 'data/cloud_account.dart';
import 'data/community.dart';
import 'data/database.dart';
import 'data/firebase_account.dart';
import 'data/firebase_community.dart';
import 'data/phone_notifier.dart';
import 'data/repository.dart';
import 'engine/engine.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Barlow Semi Condensed (assets/fonts) is under the SIL Open Font
  // Licence, which travels with the app: Settings → About and licences.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Barlow Semi Condensed',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final catalog = parseBikeCatalog(
    await rootBundle.loadString('assets/bikes.json'),
  );
  final prices = parseCityPrices(
    await rootBundle.loadString('assets/fuel_prices.json'),
  );
  final firebase = await _startFirebase();
  final state = AppState(
    MileageRepository(AppDatabase.onDevice()),
    catalog,
    cloud: firebase ? FirebaseCloudAccount() : const NoCloud(),
    community: firebase ? FirebaseCommunity() : const NoCommunity(),
    usage: firebase ? FirebaseUsageStats() : const NoUsageStats(),
    notifier: await LocalNotifier.start() ?? const NoNotifier(),
    prices: prices,
  );
  await state.load();
  state.watchAccount();
  unawaited(state.startSharing());
  _reportProblems(state);
  runApp(MeraBikeApp(state: state));
}

/// Firebase when this build is set up for it (android/app/google-services.json
/// present); otherwise everything simply stays on the phone, and sign-in,
/// sharing and usage stats are hidden.
Future<bool> _startFirebase() async {
  try {
    await Firebase.initializeApp();
    return true;
  } on Object {
    return false;
  }
}

/// App problems become a usage event, for riders who agreed to usage stats:
/// only the kind of problem, never its message (it could hold their data).
void _reportProblems(AppState state) {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    state.track('app_problem', {
      'where': 'screen',
      'kind': details.exception.runtimeType.toString(),
    });
    previous?.call(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    state.track('app_problem', {
      'where': 'background',
      'kind': error.runtimeType.toString(),
    });
    return false; // still reported as usual
  };
}
