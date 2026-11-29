import 'dart:async';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dpad/dpad.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:window_manager/window_manager.dart';

import 'api/api_client.dart';
import 'navigation/router.dart';
import 'player/external_video_player.dart';
import 'providers/subtitle_preferences_provider.dart';
import 'theme/warp_theme.dart';
import 'theme/warp_tokens.dart';
import 'widgets/media/mx_player_install_dialog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize window manager for desktop fullscreen support
  if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(const WindowOptions(), () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  // media_kit (libmpv) is the desktop player; Android plays through Media3,
  // and libmpv isn't bundled in the APK.
  if (!Platform.isAndroid) MediaKit.ensureInitialized();

  // Load persisted settings before first frame
  final savedBaseUrl = await loadSavedBaseUrl();
  final savedSubtitleLanguage = await loadSavedSubtitleLanguage();
  final density = await _detectUiDensity();

  // Lock to landscape — media center is landscape-first on all platforms
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // Full-screen immersive on Android TV
  if (Platform.isAndroid) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  runApp(
    ProviderScope(
      retry: _retryPolicy,
      overrides: [
        apiBaseUrlProvider.overrideWith(() => ApiBaseUrlNotifier(savedBaseUrl)),
        subtitleLanguageProvider.overrideWith(
          () => SubtitleLanguageNotifier(savedSubtitleLanguage),
        ),
        uiDensityProvider.overrideWith(() => UiDensityNotifier(density)),
      ],
      child: const WarpApp(),
    ),
  );
}

/// Riverpod 3 retries every failed provider by default: 10 times over ~38 s of
/// backoff, silently, with the widget still showing "loading". An answer the
/// server already gave (a 4xx) will not change by asking again, so that is
/// never retried; anything else gets three quick tries before the error shows.
/// Each retry is logged, so a screen that is slow to fill is traceable.
Duration? _retryPolicy(int retryCount, Object error) {
  if (error is ApiError && error.statusCode < 500) return null;
  final delay = ProviderContainer.defaultRetry(
    retryCount,
    error,
    maxRetries: 3,
  );
  if (delay != null) {
    debugPrint('[retry] #${retryCount + 1} in ${delay.inMilliseconds}ms: $error');
  }
  return delay;
}

// Auto-detect Android TV via the leanback system feature flag
Future<UiDensity> _detectUiDensity() async {
  if (!Platform.isAndroid) return UiDensity.desktop;
  try {
    final android = await DeviceInfoPlugin().androidInfo;
    if (android.systemFeatures.contains('android.software.leanback')) {
      return UiDensity.tv;
    }
  } catch (_) {}
  return UiDensity.desktop;
}

// ─────────────────────────────────────────────────────────────────────────────
// WarpApp — root widget
// ─────────────────────────────────────────────────────────────────────────────

class WarpApp extends ConsumerWidget {
  const WarpApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(warpRouterProvider);
    final density = ref.watch(uiDensityProvider);

    // Build theme with a default screen size — widgets use WarpTokens.of(ctx)
    // internally for accurate fluid sizing at their own layout context.
    final tokens = WarpTokens(density, const Size(1280, 720));

    return MaterialApp.router(
      title: 'Warp MediaCenter',
      debugShowCheckedModeBanner: false,
      theme: WarpTheme.build(tokens),
      routerConfig: router,
      builder: (context, child) {
        final isTv = density == UiDensity.tv;
        final dpadWrapped = Dpad.wrap(
          // Page/dialog-level handlers own Back/Escape. The root dpad has no
          // onBack callback, so mapping these keys here can preempt focused
          // text fields and route-specific shortcuts.
          keySet: const DpadKeySet(back: []),
          // dpad runs its own `ensureVisible` on every focus change, and several
          // of our screens run one too. On TV that is two animated scrolls
          // competing on every single press — the grid in the catalog picker
          // made it obvious. Zero here leaves exactly one instant reveal.
          theme: isTv
              ? const DpadThemeData(
                  scrollDuration: Duration.zero,
                  scrollCurve: Curves.linear,
                )
              : null,
        )(context, child);
        if (!isTv) return dpadWrapped;
        return _TvViewportScale(
          child: _MxPlayerStartupGate(child: dpadWrapped),
        );
      },
    );
  }
}

class _MxPlayerStartupGate extends ConsumerStatefulWidget {
  final Widget child;

  const _MxPlayerStartupGate({required this.child});

  @override
  ConsumerState<_MxPlayerStartupGate> createState() =>
      _MxPlayerStartupGateState();
}

class _MxPlayerStartupGateState extends ConsumerState<_MxPlayerStartupGate> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_checkMxPlayer());
    });
  }

  Future<void> _checkMxPlayer() async {
    if (_checked || !mounted || !Platform.isAndroid) return;
    _checked = true;
    if (ref.read(uiDensityProvider) != UiDensity.tv) return;
    if (await ExternalVideoPlayer.isInstalled()) return;
    if (!mounted) return;
    final dialogContext = rootNavigatorKey.currentContext;
    if (dialogContext == null || !dialogContext.mounted) return;
    final tokens = WarpTokens(
      ref.read(uiDensityProvider),
      MediaQuery.sizeOf(dialogContext),
    );
    await MxPlayerInstallDialog.show(
      dialogContext,
      promptContext: MxPlayerInstallPromptContext.startup,
      tokens: tokens,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _TvViewportScale extends StatelessWidget {
  static const _scale = 0.4;
  static const _chromeScale = 1.5;

  final Widget child;

  const _TvViewportScale({required this.child});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    if (size.width <= 0 || size.height <= 0) return child;

    final virtualSize = Size(size.width / _scale, size.height / _scale);
    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: virtualSize.width,
        maxWidth: virtualSize.width,
        minHeight: virtualSize.height,
        maxHeight: virtualSize.height,
        child: Transform.scale(
          scale: _scale,
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: virtualSize.width,
            height: virtualSize.height,
            child: MediaQuery(
              data: media.copyWith(
                size: virtualSize,
                textScaler: TextScaler.linear(_chromeScale),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
