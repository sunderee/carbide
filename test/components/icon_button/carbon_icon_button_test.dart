// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/overlay_entries.dart';
import '../../support/popover_surface.dart';
import '../../support/tab_traversal.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: TapRegionSurface(
    child: CarbonTheme(
      data: CarbonThemeData.white,
      child: Overlay(
        initialEntries: <OverlayEntry>[
          managedOverlayEntry(
            builder: (BuildContext context) => Center(child: child),
          ),
        ],
      ),
    ),
  ),
);

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('composition / spec-lock', () {
    testWidgets('wraps an icon-only button in a tooltip', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonIconButton(
            icon: CarbonIcons.add,
            label: 'Add item',
            kind: CarbonButtonKind.ghost,
            size: CarbonButtonSize.sm,
            isSelected: true,
            onPressed: () {},
          ),
        ),
      );
      final CarbonTooltip tooltip = tester.widget<CarbonTooltip>(
        find.byType(CarbonTooltip),
      );
      expect(tooltip.label, 'Add item');
      final CarbonButton button = tester.widget<CarbonButton>(
        find.byType(CarbonButton),
      );
      expect(button.icon, CarbonIcons.add);
      expect(button.label, 'Add item');
      expect(button.kind, CarbonButtonKind.ghost);
      expect(button.size, CarbonButtonSize.sm);
      expect(button.isSelected, isTrue);
    });

    testWidgets('a null onPressed disables the button', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(const CarbonIconButton(icon: CarbonIcons.add, label: 'Add')),
      );
      expect(
        tester.widget<CarbonButton>(find.byType(CarbonButton)).onPressed,
        isNull,
      );
    });
  });

  group('behaviour', () {
    testWidgets('tap fires onPressed', (WidgetTester tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        _host(
          CarbonIconButton(
            icon: CarbonIcons.add,
            label: 'Add',
            onPressed: () => tapped = true,
          ),
        ),
      );
      await tester.tap(find.byType(CarbonButton));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });

    testWidgets('hover reveals the tooltip label', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CarbonIconButton(
            icon: CarbonIcons.add,
            label: 'Add item',
            onPressed: () {},
          ),
        ),
      );
      expect(find.text('Add item'), findsNothing);
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.byType(CarbonButton)));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(find.text('Add item'), findsOneWidget);
    });
  });

  group('tooltip', () {
    final Finder label = find.text('Add item');

    Future<FocusNode> pump(WidgetTester tester, VoidCallback onPressed) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _host(
          CarbonIconButton(
            icon: CarbonIcons.add,
            label: 'Add item',
            focusNode: node,
            onPressed: onPressed,
          ),
        ),
      );
      return node;
    }

    testWidgets('is the compact icon tooltip (#535)', (
      WidgetTester tester,
    ) async {
      final FocusNode node = await pump(tester, () {});
      node.requestFocus();
      await tester.pumpAndSettle();
      expectIconTooltip(
        tester,
        bubble: label,
        trigger: find.byType(CarbonButton),
      );
    });

    testWidgets('a click hides it until the pointer returns (#599)', (
      WidgetTester tester,
    ) async {
      int presses = 0;
      await pump(tester, () => presses++);
      final Offset center = tester.getCenter(find.byType(CarbonButton));
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(center);
      await tester.pumpAndSettle(const Duration(milliseconds: 150));
      expect(label, findsOneWidget);

      await mouse.down(center);
      await mouse.up();
      await tester.pumpAndSettle(const Duration(milliseconds: 150));
      expect(presses, 1);
      expect(label, findsNothing);

      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle(const Duration(milliseconds: 150));
      await mouse.moveTo(center);
      await tester.pumpAndSettle(const Duration(milliseconds: 150));
      expect(label, findsOneWidget);
    });

    for (final LogicalKeyboardKey key in <LogicalKeyboardKey>[
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.space,
    ]) {
      testWidgets('${key.debugName} hides it and keeps focus (#599)', (
        WidgetTester tester,
      ) async {
        int presses = 0;
        final FocusNode node = await pump(tester, () => presses++);
        node.requestFocus();
        await tester.pumpAndSettle();
        expect(label, findsOneWidget);
        await pressKey(tester, key);
        expect(presses, 1);
        expect(label, findsNothing);
        expect(node.hasPrimaryFocus, isTrue);
      });
    }
  });

  group('keyboard', () {
    testWidgets('Enter and Space activate the focused button', (
      WidgetTester tester,
    ) async {
      int presses = 0;
      await tester.pumpWidget(
        _host(
          tabTraversal(
            CarbonIconButton(
              icon: CarbonIcons.add,
              label: 'Add',
              onPressed: () => presses++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.tab);
      await pressKey(tester, LogicalKeyboardKey.enter);
      expect(presses, 1);
      await pressKey(tester, LogicalKeyboardKey.space);
      expect(presses, 2);
    });

    testWidgets('a disabled button is not a Tab stop', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          tabTraversal(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const CarbonIconButton(icon: CarbonIcons.add, label: 'Add'),
                CarbonIconButton(
                  icon: CarbonIcons.edit,
                  label: 'Edit',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.tab);
      expect(find.text('Add'), findsNothing);
      expect(find.text('Edit'), findsOneWidget);
    });

    testWidgets('Escape dismisses the focus tooltip and keeps focus', (
      WidgetTester tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      int presses = 0;
      await tester.pumpWidget(
        _host(
          CarbonIconButton(
            icon: CarbonIcons.add,
            label: 'Add item',
            focusNode: node,
            onPressed: () => presses++,
          ),
        ),
      );
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(find.text('Add item'), findsOneWidget);
      await pressKey(tester, LogicalKeyboardKey.escape);
      expect(find.text('Add item'), findsNothing);
      expect(node.hasPrimaryFocus, isTrue);
      // The dismissed button is still operable.
      await pressKey(tester, LogicalKeyboardKey.enter);
      expect(presses, 1);
      expect(find.text('Add item'), findsNothing);
    });
  });

  group('semantics', () {
    testWidgets('is a button carrying the label', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonIconButton(
            icon: CarbonIcons.add,
            label: 'Add item',
            onPressed: () {},
          ),
        ),
      );
      expect(find.bySemanticsLabel('Add item'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonIconButton(
            icon: CarbonIcons.add,
            label: 'Add item',
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The default lg icon button is a 48px square (CarbonButton.iconOnly).
      await expectA11y(tester);
      handle.dispose();
    });
  });

  group('goldens', () {
    Widget overlaid(Widget child) => Overlay(
      initialEntries: <OverlayEntry>[
        managedOverlayEntry(
          builder: (BuildContext context) => Center(child: child),
        ),
      ],
    );

    testWidgets('kinds', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'icon_button_kinds',
        size: const Size(320, 96),
        builder: (BuildContext context) => overlaid(
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              for (final CarbonButtonKind kind in <CarbonButtonKind>[
                CarbonButtonKind.primary,
                CarbonButtonKind.secondary,
                CarbonButtonKind.tertiary,
                CarbonButtonKind.ghost,
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: CarbonIconButton(
                    icon: CarbonIcons.add,
                    label: 'Add',
                    kind: kind,
                    onPressed: () {},
                  ),
                ),
            ],
          ),
        ),
      );
    });

    testWidgets('focus ring and tooltip', (WidgetTester tester) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await expectThemeGoldens(
        tester,
        name: 'icon_button_focus',
        containsText: true,
        size: const Size(96, 128),
        builder: (BuildContext context) => overlaid(
          CarbonIconButton(
            icon: CarbonIcons.add,
            label: 'Add',
            focusNode: node,
            onPressed: () {},
          ),
        ),
        afterPump: (WidgetTester tester) async {
          // The node keeps its focus from the previous theme, whose button is
          // gone; only a new focus change reaches this one.
          node.unfocus();
          await tester.pumpAndSettle();
          node.requestFocus();
          await tester.pumpAndSettle();
        },
      );
    });
  });
}
