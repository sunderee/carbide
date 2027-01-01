// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/dialog/_dialog.scss
//   styles/scss/components/modal/_modal.scss
// Both fade with moderate-02 and the expressive entrance and exit curves.
// Carbon's popups and nested modals are DOM descendants of the dialog or modal,
// so its opacity applies to them too.

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

import '../foundations/motion.dart';

/// Publishes whether a dialog or modal is entered to everything opened in it.
///
/// Popups and nested dialogs inherit from the place that opens them but paint
/// in the surrounding `Overlay`, outside the opacity of the dialog around them.
/// [CarbonDialogFade] reads this scope to apply that opacity.
class CarbonDialogFadeScope extends StatelessWidget {
  /// Creates a scope around the dialog, including its own surface.
  const CarbonDialogFadeScope({
    required this.entered,
    required this.child,
    super.key,
  });

  /// Whether the dialog is open, as opposed to entering from or exiting to
  /// its hidden state.
  final bool entered;

  /// The dialog.
  final Widget child;

  @override
  Widget build(BuildContext context) => _EnteredDialogs(
    entered: <bool>[entered, ..._EnteredDialogs.of(context)],
    child: child,
  );
}

/// The state of every dialog around a context, from the innermost outwards.
class _EnteredDialogs extends InheritedWidget {
  const _EnteredDialogs({required this.entered, required super.child});

  final List<bool> entered;

  static List<bool> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_EnteredDialogs>()?.entered ??
      const <bool>[];

  @override
  bool updateShouldNotify(_EnteredDialogs oldWidget) =>
      !listEquals(entered, oldWidget.entered);
}

/// Fades [child] with the transition of every dialog and modal around it.
///
/// Use it once around each surface that paints in an `Overlay`: the dialog
/// itself and popups. The opacities multiply, as those of nested elements do in
/// CSS. Outside a dialog this is [child] alone.
///
/// Semantics stay intact throughout, because a closing dialog keeps its focus
/// until the exit completes.
class CarbonDialogFade extends StatelessWidget {
  /// Creates a fade around an overlay surface.
  const CarbonDialogFade({required this.child, super.key});

  /// The faded surface.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Duration duration = carbonDuration(
      context,
      CarbonDuration.moderate02,
    );
    return _EnteredDialogs.of(context).fold(
      child,
      (Widget child, bool entered) => AnimatedOpacity(
        alwaysIncludeSemantics: true,
        duration: duration,
        curve: entered
            ? CarbonEasing.entranceExpressive
            : CarbonEasing.exitExpressive,
        opacity: entered ? 1 : 0,
        child: child,
      ),
    );
  }
}
