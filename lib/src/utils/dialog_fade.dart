// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/dialog/_dialog.scss
//   styles/scss/components/modal/_modal.scss
// Both fade with moderate-02 and the expressive entrance and exit curves.
// Carbon's popups are DOM descendants of the dialog or modal, so its opacity
// applies to them too.

import 'package:flutter/widgets.dart';

import '../foundations/motion.dart';

/// Tells popups anchored in a dialog or modal whether it is entered.
///
/// Popups follow the nearest scope, so those in a nested modal follow the modal
/// and not the dialog around it.
///
/// Popups inherit from their trigger but paint in the surrounding `Overlay`,
/// outside the dialog's own opacity. See [CarbonDialogPopupFade].
class CarbonDialogFadeScope extends InheritedWidget {
  /// Creates a scope around the dialog content.
  const CarbonDialogFadeScope({
    required this.entered,
    required super.child,
    super.key,
  });

  /// Whether the dialog is open, as opposed to entering from or exiting to
  /// its hidden state.
  final bool entered;

  @override
  bool updateShouldNotify(CarbonDialogFadeScope oldWidget) =>
      entered != oldWidget.entered;
}

/// Fades [child] with the dialog transition.
///
/// Semantics stay intact throughout, because a closing dialog keeps its focus
/// until the exit completes.
class CarbonDialogFade extends StatelessWidget {
  /// Creates a fade that is opaque while [entered].
  const CarbonDialogFade({
    required this.entered,
    required this.child,
    super.key,
  });

  /// Whether the child is, or is becoming, opaque.
  final bool entered;

  /// The faded content.
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    alwaysIncludeSemantics: true,
    duration: carbonDuration(context, CarbonDuration.moderate02),
    curve: entered
        ? CarbonEasing.entranceExpressive
        : CarbonEasing.exitExpressive,
    opacity: entered ? 1 : 0,
    child: child,
  );
}

/// Fades a popup together with the dialog that contains its trigger.
///
/// Outside a dialog this is [child] alone.
class CarbonDialogPopupFade extends StatelessWidget {
  /// Creates a fade around a popup surface.
  const CarbonDialogPopupFade({required this.child, super.key});

  /// The popup surface.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final CarbonDialogFadeScope? scope = context
        .dependOnInheritedWidgetOfExactType<CarbonDialogFadeScope>();
    return scope == null
        ? child
        : CarbonDialogFade(entered: scope.entered, child: child);
  }
}
