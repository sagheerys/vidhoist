import 'dart:async';

import 'package:flutter/material.dart';

import '../tokens/tokens.dart';

/// **Whether the folded player is peeking out**, and the wait before it
/// folds again: one for the phone's floating bar and the tablet's card.
///
/// Kept apart from either, by the screen around them, so the peek survives
/// the window changing shape: an 8-inch tablet turned on its side swaps
/// the phone's bar for the rail, and a player peeking out before the turn
/// is still peeking after it, with the time it had left.
///
/// The screen also folds the player back through it, as a scroll of the
/// content does.
class VhFloatingBarController extends ChangeNotifier {
  bool _peeking = false;
  Timer? _timer;

  bool get peeking => _peeking;

  /// Folds the player back if it is peeking out; nothing otherwise.
  void fold() {
    if (!_peeking) return;
    drop();
    notifyListeners();
  }

  /// Lets the player peek out, for [VhDock.peekTime] unless [hold].
  void peek({required bool hold}) {
    _peeking = true;
    arm(hold: hold);
    notifyListeners();
  }

  /// Starts the wait before the player folds again, from the beginning:
  /// any touch on it does. None while [hold] says it must stay, as while
  /// the full player is out of it or a screen reader is on, which needs
  /// the time.
  void arm({required bool hold}) {
    _timer?.cancel();
    if (!_peeking || hold) return;
    _timer = Timer(VhDock.peekTime, fold);
  }

  /// Holds the peek where it is until [arm] is called again.
  void pause() => _timer?.cancel();

  /// Ends the peek without telling anyone, for the widget that decides it
  /// while it is being rebuilt: the player then takes the shape its new
  /// place gives it.
  void drop() {
    _timer?.cancel();
    _peeking = false;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// What folds a peeking player back besides the wait: a tap outside it,
/// and Back, which folds it rather than leaving the screen. A touch on it
/// starts the wait again ([onTouch]).
///
/// The same wrappers whether peeking or not, only switched on and off:
/// adding them for a peek rebuilt the whole card beneath, and its cover
/// came back blank before its picture loaded again.
class VhPeekGuard extends StatelessWidget {
  const VhPeekGuard({
    super.key,
    required this.peeking,
    required this.onFold,
    required this.onTouch,
    required this.child,
  });

  /// Whether a tap outside or Back should fold it now.
  final bool peeking;
  final VoidCallback onFold;
  final VoidCallback onTouch;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final guarded = TapRegion(
      enabled: peeking,
      onTapOutside: (_) => onFold(),
      child: Listener(onPointerDown: (_) => onTouch(), child: child),
    );
    if (Router.maybeOf(context) == null) {
      return PopScope(
        canPop: !peeking,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) onFold();
        },
        child: guarded,
      );
    }
    return BackButtonListener(
      onBackButtonPressed: () async {
        if (!peeking) return false;
        onFold();
        return true;
      },
      child: guarded,
    );
  }
}
