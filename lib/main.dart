import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/services.dart';

import 'ads/ads.dart';
import 'battle/battle_service.dart';
import 'battle/online_presence.dart';
import 'premium/premium_service.dart';

import 'core/app_config.dart';
import 'core/app_state.dart';
import 'core/theme.dart';
import 'screens/premium_screen.dart';
import 'screens/splash_screen.dart';
import 'widgets/common.dart' show fadeRoute;
import 'core/sound.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  await _startCrashReporting();

  final state = AppState();
  await state.load();
  state.startTracking();
  // Store subscriptions (Premium). Safe if billing isn't available.
  PremiumService.instance.init(state);
  Ads.isPremium = () => state.isPremium;
  Ads.init();
  // The "Go Premium" card in the ad space opens the Premium page.
  Ads.onHouseAdTap = () => appNavigator.currentState
      ?.push(fadeRoute(const PremiumScreen()));
  // Background music + sound effects (follows the Music / Sound Fx settings).
  Sound.instance.init(music: state.music, sfx: state.soundFx);

  runApp(AppScope(state: state, child: const DrawApp()));

  // Online multiplayer: uses Firebase if it is configured (see README),
  // otherwise Art Battle keeps working offline with computer players.
  _initOnline();
}

/// Reports a crash from any screen. Firebase emails project members after
/// the next launch uploads the report.
Future<void> _startCrashReporting() async {
  try {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    final crashlytics = FirebaseCrashlytics.instance;
    // recordFlutterFatalError already shows the Flutter error, then reports it.
    FlutterError.onError = crashlytics.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (e) {
    debugPrint('Crashlytics unavailable: $e');
  }
}

Future<void> _initOnline() async {
  try {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp();
    BattleService.instance = await FirebaseBattleService.create()
        .timeout(const Duration(seconds: 10));
  } catch (e) {
    debugPrint('Art Battle running offline: $e');
  }
}

/// Lets things above the pages (like the bottom ad bar) open a page.
final GlobalKey<NavigatorState> appNavigator = GlobalKey<NavigatorState>();

class DrawApp extends StatelessWidget {
  const DrawApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: appNavigator,
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      navigatorObservers: [AdRoutes()],
      builder: (context, child) {
        return OnlinePlayers(
          navigatorKey: appNavigator,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const SplashScreen(),
    );
  }
}
