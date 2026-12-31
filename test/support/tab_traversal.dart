// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wires Tab and Shift+Tab to focus traversal around [child].
///
/// Bare test hosts have no `WidgetsApp`, which normally supplies this map. An
/// invisible anchor takes the initial focus, so the first Tab press lands on
/// the first control of [child].
Widget tabTraversal(Widget child) => Shortcuts(
  shortcuts: const <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.tab): NextFocusIntent(),
    SingleActivator(LogicalKeyboardKey.tab, shift: true): PreviousFocusIntent(),
  },
  child: Actions(
    actions: <Type, Action<Intent>>{
      NextFocusIntent: NextFocusAction(),
      PreviousFocusIntent: PreviousFocusAction(),
    },
    child: FocusTraversalGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Focus(autofocus: true, child: SizedBox.shrink()),
          child,
        ],
      ),
    ),
  ),
);

/// Sends [key] and settles the frames it causes.
Future<void> pressKey(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// The focus node of the control that contains [finder].
FocusNode focusNodeOf(WidgetTester tester, Finder finder) =>
    Focus.of(tester.element(finder));
