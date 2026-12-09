import 'package:flutter/material.dart' show DefaultMaterialLocalizations;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/text_styles.dart';
import 'core/theme/themes.dart';
import 'core/theme/token_scope.dart';
import 'data/models/prefs.dart';
import 'state/app_actions.dart';
import 'state/clock_providers.dart';
import 'state/providers.dart';
import 'state/sync_state.dart';
import 'ui/alarm/alarm_ring_screen.dart';
import 'ui/shell/app_shell.dart';
import 'ui/shell/splash_screen.dart';
import 'ui/transitions/theme_reveal.dart';
import 'ui/widgets/theme_card.dart';

/// Root widget: the token scope, a plain [Navigator] (so the themed date and
/// time pickers work), the Android back handling and the full-screen theme
/// reveal overlay. There is no MaterialApp chrome anywhere.
class CalyxApp extends ConsumerStatefulWidget {
  const CalyxApp({super.key});

  @override
  ConsumerState<CalyxApp> createState() => _CalyxAppState();
}

class _CalyxAppState extends ConsumerState<CalyxApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();
  final GlobalKey _captureKey = GlobalKey();
  late final AppLifecycleListener lifecycle = AppLifecycleListener(onResume: _onResume);
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    lifecycle.hashCode;
    // The capture hook is app state, not provider state; registering it inside
    // initState must not touch Riverpod.
    themeCaptureHook = _captureNow;
  }

  @override
  void dispose() {
    if (identical(themeCaptureHook, _captureNow)) themeCaptureHook = null;
    lifecycle.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onResume() => ref.read(dayProvider.notifier).fire();

  @override
  Future<bool> didPopRoute() async {
    final nav = navKey.currentState;
    if (nav != null && await nav.maybePop()) return true;
    return false;
  }

  Future<RevealSnapshot?> _captureNow(Offset globalPosition) async {
    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
    final image = await ThemeRevealOverlay.capture(_captureKey, ratio);
    if (image == null) return null;
    return RevealSnapshot(image: image, globalPosition: globalPosition);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _onResume();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(prefsProvider).value ?? const Prefs();
    final tokens = themeById(prefs.theme);
    final reveal = ref.watch(themeRevealProvider);
    return SystemUi(
      dark: tokens.bg.computeLuminance() < .4,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: TokenScope(
          tokens: tokens,
          density: prefs.density,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: RepaintBoundary(
                  key: _captureKey,
                  // Rings loud alarms above everything else.
                  child: AlarmHost(child: _RootView(navKey: navKey)),
                ),
              ),
              if (_showSplash)
                Positioned.fill(
                  child: IgnorePointer(
                    child: SplashScreen(
                      onDone: () {
                        if (mounted) setState(() => _showSplash = false);
                      },
                    ),
                  ),
                ),
              if (reveal != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ThemeRevealOverlay(
                      snapshot: reveal.image,
                      origin: reveal.globalPosition,
                      onDone: () => ref.read(themeRevealProvider.notifier).show(null),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Set by [CalyxApp] so any screen can snapshot the app root before switching
/// themes. A plain top-level hook (not a provider) because it is registered
/// from `initState`, where Riverpod state must not be modified.
Future<RevealSnapshot?> Function(Offset globalPosition)? themeCaptureHook;

/// Switches theme with the circular reveal when possible, instantly otherwise
/// (reduced motion, first frame not painted yet, or a failed capture).
Future<void> revealToTheme(WidgetRef ref, String id, Offset globalPosition) async {
  final actions = ref.read(appActionsProvider);
  final prefs = ref.read(prefsProvider).value ?? const Prefs();
  if (id == prefs.theme) return;
  final capture = themeCaptureHook;
  final snap = capture == null ? null : await capture(globalPosition);
  await actions.setTheme(id);
  if (snap != null && ref.context.mounted) ref.read(themeRevealProvider.notifier).show(snap);
}

class _RootView extends StatefulWidget {
  const _RootView({required this.navKey});

  final GlobalKey<NavigatorState> navKey;

  @override
  State<_RootView> createState() => _RootViewState();
}

class _RootViewState extends State<_RootView> {
  final GlobalKey<AppShellState> shellKey = GlobalKey<AppShellState>();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return DefaultTextStyle(
      style: CalyxText(t).body(16, color: t.text),
      child: ColoredBox(
        color: t.bg,
        child: Shortcuts(
          shortcuts: WidgetsApp.defaultShortcuts,
          child: DefaultTextEditingShortcuts(
            child: Actions(
              actions: WidgetsApp.defaultActions,
              child: Localizations(
                locale: const Locale('en', 'US'),
                delegates: const <LocalizationsDelegate<dynamic>>[
                  DefaultMaterialLocalizations.delegate,
                  DefaultWidgetsLocalizations.delegate,
                ],
                child: NotificationListener<NavigationNotification>(
                  onNotification: (notification) {
                    if (SchedulerBinding.instance.lifecycleState != AppLifecycleState.detached) {
                      SystemNavigator.setFrameworkHandlesBack(notification.canHandlePop);
                    }
                    return true;
                  },
                  child: Navigator(
                    key: widget.navKey,
                    onGenerateRoute: (settings) => PageRouteBuilder<void>(
                      settings: settings,
                      pageBuilder: (context, animation, secondary) => PopScope(
                        canPop: false,
                        onPopInvokedWithResult: (didPop, _) {
                          if (didPop) return;
                          final handled = shellKey.currentState?.handleBack() ?? false;
                          if (!handled) SystemNavigator.pop();
                        },
                        child: AppShell(key: shellKey),
                      ),
                      transitionsBuilder: (context, animation, secondary, child) => child,
                      transitionDuration: Duration.zero,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Edge-to-edge system bars with icon brightness following the theme.
class SystemUi extends StatefulWidget {
  const SystemUi({super.key, required this.dark, required this.child});

  final bool dark;
  final Widget child;

  @override
  State<SystemUi> createState() => _SystemUiState();
}

class _SystemUiState extends State<SystemUi> {
  @override
  void initState() {
    super.initState();
    _apply();
  }

  @override
  void didUpdateWidget(covariant SystemUi old) {
    super.didUpdateWidget(old);
    _apply();
  }

  void _apply() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        systemNavigationBarColor: const Color(0x00000000),
        statusBarIconBrightness: widget.dark ? Brightness.light : Brightness.dark,
        systemNavigationBarIconBrightness: widget.dark ? Brightness.light : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
