// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:flutter/foundation.dart' show ObserverList;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Internal implementation helper, not exported from carbide.dart.
///
/// Remembers which node took focus from a pointer, so its control can leave
/// the keyboard focus ring off.
///
/// Flutter turns focus highlights off for touch but not for a mouse, so a
/// click would otherwise draw the ring. This follows the browser's
/// `:focus-visible`: the ring stays off until a key is pressed or focus moves.
/// Listeners are told when the answer of [holds] changes.
///
/// This is not a [ChangeNotifier], because it lives as long as the app and an
/// undisposed notifier fails leak-tracked tests, including those of consumers.
class PointerFocus implements Listenable {
  PointerFocus._();

  /// The shared tracker; at most one node has primary focus at a time.
  static final PointerFocus instance = PointerFocus._();

  final ObserverList<VoidCallback> _listeners = ObserverList<VoidCallback>();

  FocusNode? _node;

  /// The manager being observed, kept because a binding can replace its own.
  FocusManager? _manager;

  static final Set<LogicalKeyboardKey> _modifiers = <LogicalKeyboardKey>{
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
  };

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  /// Whether [node] has focus from a pointer, with no key pressed since.
  bool holds(FocusNode? node) => node != null && node == _node;

  /// Requests focus for [node] on behalf of a pointer tap.
  void request(FocusNode node) {
    if (node.canRequestFocus) {
      _track(node);
    }
    node.requestFocus();
  }

  void _track(FocusNode? node) {
    if (node == _node) return;
    _manager
      ?..removeListener(_onFocusMoved)
      ..removeEarlyKeyEventHandler(_onKey);
    _node = node;
    _manager = node == null ? null : FocusManager.instance;
    _manager
      ?..addListener(_onFocusMoved)
      ..addEarlyKeyEventHandler(_onKey);
    for (final VoidCallback listener in _listeners.toList()) {
      listener();
    }
  }

  void _onFocusMoved() {
    if (_manager?.primaryFocus == _node) return;
    // Leaving the window suspends focus, and returning restores it to the same
    // node. That round trip must not turn the ring on.
    final AppLifecycleState? lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    _track(null);
  }

  KeyEventResult _onKey(KeyEvent event) {
    // A modifier alone is not keyboard navigation: it may belong to a
    // modified click or to a window-switching shortcut.
    if (event is KeyDownEvent && !_modifiers.contains(event.logicalKey)) {
      _track(null);
    }
    return KeyEventResult.ignored;
  }
}
