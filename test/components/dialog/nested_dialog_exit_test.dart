// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/overlay_entries.dart';
import '../../support/painted_opacity.dart';

enum _Kind { dialog, nonModalDialog, modal }

Widget _surface(
  _Kind kind, {
  required bool open,
  required String name,
  required Widget child,
}) => switch (kind) {
  _Kind.modal => CarbonModal(open: open, title: name, child: child),
  _ => CarbonDialog(
    open: open,
    modal: kind == _Kind.dialog,
    semanticLabel: name,
    children: <Widget>[Text(name), child],
  ),
};

void main() {
  // In Carbon a nested dialog is a DOM descendant of the dialog around it, so
  // the opacity of the outer one applies to it (#586).
  final FocusNode launcher = FocusNode(debugLabel: 'launcher');
  final FocusNode inside = FocusNode(debugLabel: 'inside');
  tearDownAll(launcher.dispose);
  tearDownAll(inside.dispose);

  late bool outerOpen;
  late bool innerOpen;
  late StateSetter set;

  double opacity(WidgetTester tester, String text) =>
      paintedOpacity(tester, find.text(text));

  /// A dialog starts its exit after the frame that closes it.
  Future<void> startExit(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  /// Opens [inner], with a popover in it, inside [outer].
  Future<void> show(
    WidgetTester tester, {
    _Kind outer = _Kind.dialog,
    _Kind inner = _Kind.modal,
    bool reducedMotion = false,
    Widget Function(Widget child)? between,
  }) async {
    outerOpen = false;
    innerOpen = false;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: reducedMotion),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: CarbonTheme(
            data: CarbonThemeData.white,
            child: Overlay(
              initialEntries: <OverlayEntry>[
                managedOverlayEntry(
                  builder: (_) => StatefulBuilder(
                    builder: (_, StateSetter setState) {
                      set = setState;
                      final Widget nested = _surface(
                        inner,
                        open: innerOpen,
                        name: 'Inner',
                        child: CarbonPopover(
                          open: true,
                          content: const Text('Popup'),
                          child: CarbonButton(
                            label: 'Trigger',
                            focusNode: inside,
                            onPressed: () {},
                          ),
                        ),
                      );
                      return Column(
                        children: <Widget>[
                          CarbonButton(
                            label: 'Launcher',
                            focusNode: launcher,
                            onPressed: () {},
                          ),
                          _surface(
                            outer,
                            open: outerOpen,
                            name: 'Outer',
                            child: between?.call(nested) ?? nested,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    launcher.requestFocus();
    await tester.pump();
    set(() => outerOpen = true);
    await tester.pumpAndSettle();
    set(() => innerOpen = true);
    await tester.pumpAndSettle();
    inside.requestFocus();
    await tester.pumpAndSettle();
    expect(opacity(tester, 'Inner'), 1);
    expect(opacity(tester, 'Popup'), 1);
  }

  for (final _Kind outer in _Kind.values) {
    for (final _Kind inner in _Kind.values) {
      final String nesting = '${inner.name} in a ${outer.name}';

      testWidgets('closing the outer surface fades a $nesting', (
        WidgetTester tester,
      ) async {
        await show(tester, outer: outer, inner: inner);
        set(() => outerOpen = false);
        await startExit(tester);
        for (int i = 0; i < 2; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          final double faded = opacity(tester, 'Outer');
          expect(faded, inExclusiveRange(0, 1));
          expect(opacity(tester, 'Inner'), closeTo(faded, 0.001));
          expect(opacity(tester, 'Popup'), closeTo(faded, 0.001));
          final Finder scrims = find.byWidgetPredicate(
            (Widget widget) =>
                widget is ColoredBox &&
                widget.color == CarbonThemeData.white.overlay,
          );
          for (final Element scrim in scrims.evaluate()) {
            expect(
              paintedOpacity(tester, find.byWidget(scrim.widget)),
              closeTo(faded, 0.001),
            );
          }
          expect(inside.hasPrimaryFocus, isTrue);
        }
        await tester.pumpAndSettle();
        for (final String text in <String>['Outer', 'Inner', 'Popup']) {
          expect(find.text(text), findsNothing);
        }
        if (outer != _Kind.nonModalDialog) {
          expect(launcher.hasPrimaryFocus, isTrue);
        }
      });

      testWidgets('closing only a $nesting keeps the outer surface opaque', (
        WidgetTester tester,
      ) async {
        await show(tester, outer: outer, inner: inner);
        set(() => innerOpen = false);
        await startExit(tester);
        await tester.pump(const Duration(milliseconds: 200));
        final double faded = opacity(tester, 'Inner');
        expect(faded, inExclusiveRange(0, 0.5));
        expect(opacity(tester, 'Popup'), closeTo(faded, 0.001));
        expect(opacity(tester, 'Outer'), 1);
        expect(inside.hasPrimaryFocus, isTrue);
        await tester.pumpAndSettle();
        expect(find.text('Inner'), findsNothing);
        expect(opacity(tester, 'Outer'), 1);
      });

      testWidgets('closing a $nesting together with the outer surface '
          'multiplies their opacities', (WidgetTester tester) async {
        await show(tester, outer: outer, inner: inner);
        set(() => outerOpen = innerOpen = false);
        await startExit(tester);
        await tester.pump(const Duration(milliseconds: 100));
        final double faded = opacity(tester, 'Outer');
        expect(faded, inExclusiveRange(0, 1));
        expect(opacity(tester, 'Inner'), closeTo(faded * faded, 0.001));
        expect(opacity(tester, 'Popup'), closeTo(faded * faded, 0.001));
        expect(inside.hasPrimaryFocus, isTrue);
        await tester.pumpAndSettle();
        expect(find.text('Inner'), findsNothing);
        expect(find.text('Outer'), findsNothing);
        if (outer != _Kind.nonModalDialog) {
          expect(launcher.hasPrimaryFocus, isTrue);
        }
      });
    }
  }

  testWidgets('reopening the outer surface restores the nested one', (
    WidgetTester tester,
  ) async {
    await show(tester);
    set(() => outerOpen = false);
    await startExit(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(opacity(tester, 'Inner'), lessThan(0.5));
    set(() => outerOpen = true);
    // Apply the reopening before time passes and the exit completes.
    await tester.pump();
    await tester.pumpAndSettle();
    expect(opacity(tester, 'Inner'), 1);
    expect(opacity(tester, 'Popup'), 1);
    expect(inside.hasPrimaryFocus, isTrue);
  });

  testWidgets('the fade reaches through a surface in between', (
    WidgetTester tester,
  ) async {
    await show(
      tester,
      between: (Widget child) =>
          _surface(_Kind.dialog, open: true, name: 'Middle', child: child),
    );
    set(() => outerOpen = false);
    await startExit(tester);
    await tester.pump(const Duration(milliseconds: 200));
    final double faded = opacity(tester, 'Outer');
    expect(faded, inExclusiveRange(0, 0.5));
    for (final String text in <String>['Middle', 'Inner', 'Popup']) {
      expect(opacity(tester, text), closeTo(faded, 0.001));
    }
    await tester.pumpAndSettle();
    expect(find.text('Inner'), findsNothing);
  });

  testWidgets('reduced motion removes the nested surface at once', (
    WidgetTester tester,
  ) async {
    await show(tester, reducedMotion: true);
    set(() => outerOpen = false);
    await startExit(tester);
    for (final String text in <String>['Outer', 'Inner', 'Popup']) {
      expect(find.text(text), findsNothing);
    }
  });
}
