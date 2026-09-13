import 'dart:async';

import 'package:dpad/dpad.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../player/external_video_player.dart';
import '../../theme/warp_tokens.dart';
import '../shared/dpad_controls.dart';
import '../shared/modal_focus_restore.dart';
import '../shared/tv_modal_chrome_scale.dart';

enum MxPlayerInstallPromptContext { startup, playbackRequired }

class MxPlayerInstallDialog extends StatefulWidget {
  final MxPlayerInstallPromptContext promptContext;
  final WarpTokens tokens;

  const MxPlayerInstallDialog({
    super.key,
    required this.promptContext,
    required this.tokens,
  });

  static Future<bool> show(
    BuildContext context, {
    required MxPlayerInstallPromptContext promptContext,
    required WarpTokens tokens,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          MxPlayerInstallDialog(promptContext: promptContext, tokens: tokens),
    );
    return result == true;
  }

  @override
  State<MxPlayerInstallDialog> createState() => _MxPlayerInstallDialogState();
}

class _MxPlayerInstallDialogState extends State<MxPlayerInstallDialog>
    with WidgetsBindingObserver, ModalFocusRestore<MxPlayerInstallDialog> {
  final _cancelFocusNode = FocusNode(debugLabel: 'MxInstall/cancel');
  final _downloadFocusNode = FocusNode(debugLabel: 'MxInstall/download');
  final _dialogKey = GlobalKey(debugLabel: 'MxInstall/dialog');
  StreamSubscription<MxPlayerInstallEvent>? _installSub;
  Timer? _installedPollTimer;
  String _phase = 'prompt';
  double? _progress;
  String? _error;
  bool _closing = false;
  bool _restoringFocus = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_trapFocusInDialog);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusDialogButton());
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_trapFocusInDialog);
    WidgetsBinding.instance.removeObserver(this);
    _installSub?.cancel();
    _installedPollTimer?.cancel();
    _cancelFocusNode.dispose();
    _downloadFocusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_closeIfInstalled());
    }
  }

  Future<void> _startDownload() async {
    if (_phase == 'downloading' || _phase == 'installing') return;
    await _installSub?.cancel();
    _installSub = ExternalVideoPlayer.installEvents.listen(_handleInstallEvent);
    setState(() {
      _phase = 'downloading';
      _progress = 0;
      _error = null;
    });
    _startInstalledPolling();
    final started = await ExternalVideoPlayer.downloadAndInstallMxPlayer();
    if (!mounted || started) return;
    setState(() {
      _phase = 'failed';
      _error = 'Could not start MX Player download.';
    });
  }

  void _handleInstallEvent(MxPlayerInstallEvent event) {
    if (!mounted || _closing) return;
    if (event.phase == 'installed') {
      _close(true);
      return;
    }
    if (event.phase == 'failed' || event.phase == 'cancelled') {
      setState(() {
        _phase = event.phase;
        _progress = event.progress;
        _error = event.message;
      });
      return;
    }
    setState(() {
      _phase = event.phase.isEmpty ? _phase : event.phase;
      _progress = event.progress ?? _progress;
      _error = null;
    });
  }

  void _trapFocusInDialog() {
    if (!mounted || _closing || _restoringFocus) return;
    final node = FocusManager.instance.primaryFocus;
    final nodeContext = node?.context;
    if (node == null || node is FocusScopeNode || nodeContext == null) {
      _scheduleDialogFocusRestore();
      return;
    }
    if (_focusIsInsideDialog(nodeContext)) return;
    _scheduleDialogFocusRestore();
  }

  bool _focusIsInsideDialog(BuildContext nodeContext) {
    final dialogBox = _dialogKey.currentContext?.findRenderObject();
    final focusBox = nodeContext.findRenderObject();
    if (dialogBox == null || focusBox == null) return false;

    var current = focusBox;
    while (current.parent != null) {
      if (identical(current, dialogBox)) return true;
      current = current.parent!;
    }
    return identical(current, dialogBox);
  }

  void _scheduleDialogFocusRestore() {
    if (_restoringFocus) return;
    _restoringFocus = true;
    scheduleMicrotask(() {
      _restoringFocus = false;
      _focusDialogButton();
    });
  }

  void _focusDialogButton() {
    if (!mounted || _closing) return;
    final node = _downloadEnabled ? _downloadFocusNode : _cancelFocusNode;
    if (node.context == null) return;
    if (!Dpad.of(context).requestFocus(node)) {
      node.requestFocus();
    }
  }

  void _startInstalledPolling() {
    _installedPollTimer?.cancel();
    _installedPollTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_closeIfInstalled());
    });
  }

  Future<void> _closeIfInstalled() async {
    if (!mounted || _closing) return;
    if (await ExternalVideoPlayer.isInstalled()) _close(true);
  }

  void _close(bool result) {
    if (!mounted || _closing) return;
    _closing = true;
    _installedPollTimer?.cancel();
    _installedPollTimer = null;
    _installSub?.cancel();
    _installSub = null;
    final navigator = Navigator.maybeOf(context);
    if (navigator?.canPop() == true) {
      navigator!.pop(result);
    }
  }

  Future<void> _cancel() async {
    if (_phase == 'downloading' || _phase == 'installPage') {
      await ExternalVideoPlayer.cancelMxPlayerDownload();
    }
    _close(false);
  }

  DpadDirectionCallback _directionFor({required bool isCancel}) {
    return (TraversalDirection direction) {
      if (_downloadEnabled) {
        if (direction == TraversalDirection.left && !isCancel) {
          _cancelFocusNode.requestFocus();
        } else if (direction == TraversalDirection.right && isCancel) {
          _downloadFocusNode.requestFocus();
        }
      }
      return true;
    };
  }

  bool get _downloadEnabled =>
      _phase == 'prompt' || _phase == 'failed' || _phase == 'cancelled';

  String get _title =>
      widget.promptContext == MxPlayerInstallPromptContext.playbackRequired
      ? 'This video playback requires MX Player to be installed on the system'
      : 'Some playback features needs MX Player to be installed on this device';

  String get _message =>
      'Native Player does not support advanced codecs like HEVC, 10bit HDR, x265, etc; this needs MX Player to be installed on the system for seamless playback';

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    final isTv = t.isTV;
    final size = MediaQuery.sizeOf(context);
    final gap = t.fontBody;

    return Dialog(
      backgroundColor: Colors.transparent,
      key: _dialogKey,
      insetPadding: EdgeInsets.symmetric(
        horizontal: ((size.width - 640) / 2).clamp(24.0, double.infinity),
        vertical: 40,
      ),
      child: TvModalChromeScale(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                unawaited(_cancel()),
            const SingleActivator(LogicalKeyboardKey.goBack): () =>
                unawaited(_cancel()),
            const SingleActivator(LogicalKeyboardKey.browserBack): () =>
                unawaited(_cancel()),
          },
          child: DpadRegion(
            memoryKey: 'mx-player-install',
            horizontalEdge: DpadEdgeBehavior.stop,
            verticalEdge: DpadEdgeBehavior.stop,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Container(
                padding: EdgeInsets.all(gap * 1.35),
                decoration: BoxDecoration(
                  color: const Color(0xFF15151E),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withAlpha(isTv ? 48 : 22),
                  ),
                  boxShadow: isTv
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withAlpha(180),
                            blurRadius: 42,
                            spreadRadius: 4,
                          ),
                        ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: t.fontSection,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: gap * 0.7),
                    Text(
                      _message,
                      style: TextStyle(
                        color: Colors.white.withAlpha(isTv ? 216 : 179),
                        fontSize: t.fontBody,
                        height: 1.4,
                      ),
                    ),
                    if (_phase != 'prompt') ...[
                      SizedBox(height: gap * 1.2),
                      _InstallProgress(
                        phase: _phase,
                        progress: _progress,
                        error: _error,
                        tokens: t,
                      ),
                    ],
                    SizedBox(height: gap * 1.45),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        WarpDpadButton(
                          tokens: t,
                          focusNode: _cancelFocusNode,
                          autofocus: true,
                          onDirection: _directionFor(isCancel: true),
                          onSelect: () => unawaited(_cancel()),
                          padding: EdgeInsets.symmetric(
                            horizontal: gap * 1.1,
                            vertical: gap * 0.55,
                          ),
                          child: Text(
                            'Cancel',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: t.fontBody,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        SizedBox(width: gap * 0.6),
                        WarpDpadButton(
                          tokens: t,
                          focusNode: _downloadFocusNode,
                          enabled: _downloadEnabled,
                          onDirection: _directionFor(isCancel: false),
                          onSelect: () => unawaited(_startDownload()),
                          padding: EdgeInsets.symmetric(
                            horizontal: gap * 1.1,
                            vertical: gap * 0.55,
                          ),
                          backgroundColor: const Color(
                            0xFF0DB2E2,
                          ).withAlpha(30),
                          borderColor: const Color(0xFF0DB2E2).withAlpha(110),
                          focusBackgroundColor: const Color(
                            0xFF0DB2E2,
                          ).withAlpha(70),
                          focusBorderColor: const Color(0xFF78F4FF),
                          child: Text(
                            'Download MX Player',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: t.fontBody,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InstallProgress extends StatelessWidget {
  final String phase;
  final double? progress;
  final String? error;
  final WarpTokens tokens;

  const _InstallProgress({
    required this.phase,
    required this.progress,
    required this.error,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    final label = switch (phase) {
      'downloading' => 'Downloading MX Player...',
      'downloaded' => 'Download complete. Opening package installer...',
      'permissionRequired' =>
        'Allow Warp MediaCenter to install unknown apps, then return here.',
      'installing' =>
        'Package installer is open. Complete installation to continue.',
      'installPage' =>
        'MX Player download page is open. Install it there, then return here.',
      'cancelled' => 'MX Player installation was cancelled.',
      'failed' => error ?? 'MX Player installation failed.',
      _ => 'Preparing MX Player installation...',
    };
    final isError = phase == 'failed' || phase == 'cancelled';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withAlpha(22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: isError ? Colors.redAccent : Colors.white,
              fontSize: tokens.fontSubtitle,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (phase == 'downloading') ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: progress != null && progress! > 0 ? progress : null,
              minHeight: 6,
              color: const Color(0xFF78F4FF),
              backgroundColor: Colors.white.withAlpha(18),
            ),
            if (progress != null) ...[
              const SizedBox(height: 8),
              Text(
                '${(progress!.clamp(0.0, 1.0) * 100).round()}%',
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: tokens.fontSubtitle,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
