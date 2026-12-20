import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../data/android_bridge.dart';
import '../data/phone_notifier.dart';
import 'first_run.dart';
import 'format.dart';
import 'coach_marks.dart';
import 'garage_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'insights_screen.dart';
import 'loading_screen.dart';
import 'refuel_form_screen.dart';
import 'settings_screen.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';
import 'tour_screen.dart';

class MeraBikeApp extends StatelessWidget {
  const MeraBikeApp({super.key, required this.state, this.loading = true});

  final AppState state;

  /// The 1.5 s loading screen with a tip (v4.1.4). Tests turn it off.
  final bool loading;

  static final _light = buildTheme(Brightness.light);
  static final _dark = buildTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) => AppScope(
    state: state,
    child: ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'MeraBiKE',
        debugShowCheckedModeBanner: false,
        theme: _light,
        darkTheme: _dark,
        themeMode: state.themeMode,
        home: _Root(loading: loading),
      ),
    ),
  );
}

class _Root extends StatefulWidget {
  const _Root({required this.loading});

  final bool loading;

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  late bool _loading = widget.loading;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    // Only the loading screen fades; setup gives way to Home at once, as
    // before (two screens at the same time would share their snackbars).
    return AnimatedSwitcher(
      duration: Motion.of(context, Motion.enter),
      child: _loading
          ? LoadingScreen(
              key: const ValueKey('loading'),
              onDone: () => setState(() => _loading = false),
            )
          : KeyedSubtree(
              key: const ValueKey('app'),
              child: state.onboardingDone
                  ? const HomeShell()
                  : const FirstRunFlow(),
            ),
    );
  }
}

/// Opens a screen with the app's standard transition.
Future<T?> openScreen<T>(BuildContext context, Widget screen) =>
    Navigator.push<T>(context, MaterialPageRoute<T>(builder: (_) => screen));

/// Home, History, Insights and Garage, with "Log refuel" one tap away (or
/// one long-press on the app icon, or the home-screen widget).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _historyTab = 1;
  static const _insightsTab = 2;
  static const _garageTab = 3;
  int _tab = 0;
  AppState? _state;
  final _fabKey = GlobalKey();
  final _navKey = GlobalKey();
  final _odometerKey = GlobalKey();
  (String, String, int?)? _widgetShown;
  List<ScheduledNotice>? _noticesScheduled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _listenForShortcut();
      _state = AppScope.read(context)
        ..addListener(_updateWidget)
        ..addListener(_updateNotices);
      _updateWidget();
      _updateNotices();
      _welcome();
    });
  }

  /// A new rider, just past "Your bike": the short tour, once, then the
  /// pointers at Home's buttons (v4.1.4; riders who had the tour before
  /// see only the pointers, once).
  Future<void> _welcome() async {
    final state = _state!;
    if (state.shouldOfferTour) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => const TourScreen(),
        ),
      );
    }
    if (!mounted || state.pointersSeen || _tab != 0) return;
    await showCoachMarks(context, [
      CoachStep(
        target: _fabKey,
        title: 'Log every refuel',
        body:
            'Tap here after each fill. Long-pressing the MeraBiKE icon on '
            'your home screen works too.',
      ),
      CoachStep(
        target: _odometerKey,
        title: 'Odometer, any time',
        body:
            "No refuel today? Add the bike's reading here. It keeps your "
            'range left right.',
      ),
      CoachStep(
        target: _navKey,
        part: const Rect.fromLTWH(0.75, 0, 0.25, 1),
        title: 'Your Garage',
        body: 'Bike care, papers and your milestones live here.',
      ),
    ]);
    await state.markPointersSeen();
  }

  @override
  void dispose() {
    _state
      ?..removeListener(_updateWidget)
      ..removeListener(_updateNotices);
    super.dispose();
  }

  /// Keeps the phone's scheduled notifications in step with the reminders,
  /// in the rider's words. Rescheduled only when they change.
  void _updateNotices() {
    final state = _state;
    if (state == null || !state.notifier.available) return;
    final notices = [
      for (final n in state.noticePlan)
        ScheduledNotice(
          id: n.id,
          at: n.at,
          title: noticeTitle(n),
          body: noticeBody(n, state.bikeName),
        ),
    ];
    if (_noticesScheduled != null && listEquals(notices, _noticesScheduled)) {
      return;
    }
    _noticesScheduled = notices;
    state.notifier.replaceAll(notices).catchError((Object _) {
      // The plugin failed: the reminders still show inside the app.
    });
  }

  /// Keeps the home-screen widget in step with the app, in the rider's
  /// words. Sent only when the summary changes.
  void _updateWidget() {
    final state = _state;
    final analysis = state?.analysis;
    if (state == null || analysis == null) return;
    final current = analysis.current;
    final open = analysis.openChain;
    final summary = current != null
        ? (
            estimateMileage(current),
            isSingleFigure(current.confidence)
                ? '${bandText(current.band)} · Very good'
                : 'Accuracy: ${accuracyLabel(current.confidence)} · log more '
                      'for one number',
            accuracyColor(current.confidence).toARGB32(),
          )
        : open != null
        ? (
            'Measuring…',
            '${open.litres.toStringAsFixed(1)} L logged so far',
            null,
          )
        : (
            'Log a refuel',
            'Add the odometer and gauge to start measuring.',
            null,
          );
    if (summary == _widgetShown) return;
    _widgetShown = summary;
    state.bridge
        .updateWidget(value: summary.$1, detail: summary.$2, color: summary.$3)
        .catchError((Object _) {
          // No widget support here (tests, other platforms).
        });
  }

  Future<void> _listenForShortcut() async {
    final bridge = AppScope.read(context).bridge;
    bridge.onShortcut((action) {
      if (action == AndroidBridge.logRefuelAction) _logRefuel();
    });
    try {
      if (await bridge.takeLaunchAction() == AndroidBridge.logRefuelAction) {
        _logRefuel();
      }
    } on MissingPluginException {
      // Not running on Android (tests): no shortcut.
    }
  }

  void _logRefuel() {
    if (!mounted) return;
    openScreen<void>(context, const RefuelFormScreen());
  }

  void _openSettings() => openScreen<void>(context, const SettingsScreen());

  @override
  Widget build(BuildContext context) {
    // History has its own Log refuel button at the top (v4.1.4).
    final showFab = _tab != _garageTab && _tab != _historyTab;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _tab,
          children: [
            HomeScreen(
              onLogRefuel: _logRefuel,
              onOpenHistory: () => setState(() => _tab = _historyTab),
              onOpenGarage: () => setState(() => _tab = _garageTab),
              onOpenInsights: () => setState(() => _tab = _insightsTab),
              odometerKey: _odometerKey,
              onOpenSettings: _openSettings,
            ),
            HistoryScreen(onLogRefuel: _logRefuel),
            const InsightsScreen(),
            GarageScreen(onOpenSettings: _openSettings),
          ],
        ),
      ),
      floatingActionButton: showFab
          ? FloatingActionButton.extended(
              key: _fabKey,
              heroTag: 'log-refuel',
              onPressed: () {
                HapticFeedback.lightImpact();
                _logRefuel();
              },
              icon: const Icon(Icons.local_gas_station_rounded),
              label: const Text('Log refuel'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        key: _navKey,
        selectedIndex: _tab,
        onDestinationSelected: (tab) {
          HapticFeedback.selectionClick();
          setState(() => _tab = tab);
          AppScope.read(context).track('tab_opened', {
            'tab': const ['home', 'history', 'insights', 'garage'][tab],
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.speed_outlined),
            selectedIcon: Icon(Icons.speed_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded),
            label: 'Insights',
          ),
          NavigationDestination(
            icon: Icon(Icons.two_wheeler_outlined),
            selectedIcon: Icon(Icons.two_wheeler_rounded),
            label: 'Garage',
          ),
        ],
      ),
    );
  }
}
