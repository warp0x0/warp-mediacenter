import 'package:dpad/dpad.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/warp_tokens.dart';
import '../settings/plugin_common.dart' show kAccent;
import 'dpad_controls.dart';
import 'modal_focus_restore.dart';
import 'tv_modal_chrome_scale.dart';

// ─────────────────────────────────────────────────────────────────────────────
// WarpConfirmDialog — the yes/no gate in front of a destructive action.
//
// This exists because a Material `AlertDialog` with `TextButton` actions is not
// operable from a remote. Nothing in it registers with the dpad region that
// owns traversal, so opening one leaves `primaryFocus` null: Select does
// nothing, the arrow keys do nothing, and — because focus is now nowhere — the
// panel *behind* the dialog is dead too once it closes. That is how a broken
// confirmation makes an unrelated, working control look broken as well.
//
// So the buttons here are `WarpDpadButton`s inside a `DpadRegion`, the Cancel
// button autofocuses, and Back/Escape resolve to "no". Everything a remote
// needs, and nothing that assumes a pointer.
// ─────────────────────────────────────────────────────────────────────────────

class WarpConfirmDialog extends StatefulWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;

  /// Tints the confirm button red and keeps focus on Cancel. Off for a merely
  /// consequential action, on for one that destroys something.
  final bool destructive;

  final WarpTokens tokens;

  const WarpConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.tokens,
    this.confirmLabel = 'Continue',
    this.cancelLabel = 'Cancel',
    this.destructive = true,
  });

  /// Returns `true` only on an explicit confirm — a dismiss of any kind is
  /// `false`, never null, so callers cannot forget to handle the third case.
  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    required WarpTokens tokens,
    String confirmLabel = 'Continue',
    String cancelLabel = 'Cancel',
    bool destructive = true,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => WarpConfirmDialog(
        title: title,
        message: message,
        tokens: tokens,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        destructive: destructive,
      ),
    );
    return result == true;
  }

  @override
  State<WarpConfirmDialog> createState() => _WarpConfirmDialogState();
}

class _WarpConfirmDialogState extends State<WarpConfirmDialog>
    with WidgetsBindingObserver, ModalFocusRestore<WarpConfirmDialog> {
  final _cancelFocusNode = FocusNode(debugLabel: 'WarpConfirm/cancel');
  final _confirmFocusNode = FocusNode(debugLabel: 'WarpConfirm/confirm');

  @override
  void dispose() {
    _cancelFocusNode.dispose();
    _confirmFocusNode.dispose();
    super.dispose();
  }

  void _close(bool result) {
    if (!mounted) return;
    Navigator.of(context).pop(result);
  }

  /// Left/Right swap the two buttons; Up/Down stay put.
  ///
  /// Returning `true` for every direction is the point — this modal has two
  /// controls and nowhere else to be, so an unhandled direction must not fall
  /// through to the panel underneath.
  DpadDirectionCallback _directionFor({required bool isCancel}) {
    return (TraversalDirection direction) {
      if (direction == TraversalDirection.left && !isCancel) {
        _cancelFocusNode.requestFocus();
      } else if (direction == TraversalDirection.right && isCancel) {
        _confirmFocusNode.requestFocus();
      }
      return true;
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    final isTv = t.isTV;
    final size = MediaQuery.sizeOf(context);
    final gap = t.fontBody;
    final accent = widget.destructive ? Colors.redAccent : kAccent;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: ((size.width - 560) / 2).clamp(24.0, double.infinity),
        vertical: 40,
      ),
      child: TvModalChromeScale(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                _close(false),
            const SingleActivator(LogicalKeyboardKey.goBack): () =>
                _close(false),
            const SingleActivator(LogicalKeyboardKey.browserBack): () =>
                _close(false),
          },
          child: DpadRegion(
            memoryKey: 'warp-confirm',
            horizontalEdge: DpadEdgeBehavior.stop,
            verticalEdge: DpadEdgeBehavior.stop,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Container(
                padding: EdgeInsets.all(gap * 1.3),
                decoration: BoxDecoration(
                  color: const Color(0xFF15151E),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withAlpha(isTv ? 46 : 20),
                  ),
                  boxShadow: isTv
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withAlpha(180),
                            blurRadius: 40,
                            spreadRadius: 4,
                          ),
                        ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: t.fontSection,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: gap * 0.6),
                    Text(
                      widget.message,
                      style: TextStyle(
                        // white70 is below the contrast this needs at viewing
                        // distance; the body of a confirmation is the part the
                        // user has to actually read before committing.
                        color: Colors.white.withAlpha(isTv ? 216 : 179),
                        fontSize: t.fontBody,
                        height: 1.4,
                      ),
                    ),
                    SizedBox(height: gap * 1.4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        WarpDpadButton(
                          tokens: t,
                          focusNode: _cancelFocusNode,
                          // Cancel takes focus on a destructive prompt: the
                          // safe answer should be the one a stray Select hits.
                          autofocus: widget.destructive,
                          onDirection: _directionFor(isCancel: true),
                          onSelect: () => _close(false),
                          padding: EdgeInsets.symmetric(
                            horizontal: gap * 1.1,
                            vertical: gap * 0.55,
                          ),
                          child: Text(
                            widget.cancelLabel,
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
                          focusNode: _confirmFocusNode,
                          autofocus: !widget.destructive,
                          onDirection: _directionFor(isCancel: false),
                          onSelect: () => _close(true),
                          padding: EdgeInsets.symmetric(
                            horizontal: gap * 1.1,
                            vertical: gap * 0.55,
                          ),
                          backgroundColor: accent.withAlpha(30),
                          borderColor: accent.withAlpha(110),
                          focusBackgroundColor: accent.withAlpha(70),
                          focusBorderColor: accent,
                          child: Text(
                            widget.confirmLabel,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: t.fontBody,
                              fontWeight: FontWeight.w700,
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
