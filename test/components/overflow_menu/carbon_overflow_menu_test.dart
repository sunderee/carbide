// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/overlay_entries.dart';
import '../../support/tab_traversal.dart';

/// OverlayPortal needs an Overlay ancestor; TapRegion needs a surface + a
/// hittable backdrop.
Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: TapRegionSurface(
    child: CarbonTheme(
      data: CarbonThemeData.white,
      child: Overlay(
        initialEntries: <OverlayEntry>[
          managedOverlayEntry(
            builder: (BuildContext context) => Stack(
              children: <Widget>[
                // The backdrop is a hit-test aid, not UI: keep it out of the
                // semantics tree so a11y sweeps only see the component.
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {},
                    ),
                  ),
                ),
                Center(child: child),
              ],
            ),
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

  List<Widget> items(void Function(String) sink) => <Widget>[
    CarbonMenuItem(label: 'Edit', onPressed: () => sink('edit')),
    CarbonMenuItem(label: 'Duplicate', onPressed: () => sink('dup')),
    CarbonMenuItem(
      label: 'Delete',
      kind: CarbonMenuItemKind.danger,
      onPressed: () => sink('del'),
    ),
  ];

  group('expanded state (#608)', () {
    for (final (String label, Widget control) in <(String, Widget)>[
      ('Options', CarbonOverflowMenu(items: items((_) {}))),
      ('Actions', CarbonMenuButton(label: 'Actions', items: items((_) {}))),
      (
        'Additional actions',
        CarbonComboButton(
          label: 'Save',
          onPressed: () {},
          items: items((_) {}),
        ),
      ),
    ]) {
      testWidgets(
        '${control.runtimeType} names, opens and describes one node',
        (WidgetTester tester) async {
          final SemanticsHandle handle = tester.ensureSemantics();
          await tester.pumpWidget(_host(control));
          Matcher trigger({required bool open}) => isSemantics(
            label: label,
            isButton: true,
            hasTapAction: true,
            hasExpandedState: true,
            isExpanded: open,
          );
          final Finder node = find.bySemanticsLabel(label);
          expect(tester.getSemantics(node), trigger(open: false));
          tester.semantics.tap(find.semantics.byLabel(label));
          await tester.pumpAndSettle();
          expect(tester.getSemantics(node), trigger(open: true));
          await pressKey(tester, LogicalKeyboardKey.escape);
          expect(tester.getSemantics(node), trigger(open: false));
          handle.dispose();
        },
      );
    }
  });

  group('CarbonOverflowMenu', () {
    testWidgets('icon trigger opens the menu; an item runs + closes', (
      WidgetTester tester,
    ) async {
      String? ran;
      await tester.pumpWidget(
        _host(CarbonOverflowMenu(items: items((String s) => ran = s))),
      );
      expect(find.byType(CarbonMenu), findsNothing);
      await tester.tap(find.byType(CarbonButton));
      await tester.pumpAndSettle();
      expect(find.byType(CarbonMenu), findsOneWidget);
      await tester.tap(find.text('Duplicate'));
      await tester.pumpAndSettle();
      expect(ran, 'dup');
      expect(find.byType(CarbonMenu), findsNothing);
    });

    testWidgets('outside tap closes the menu', (WidgetTester tester) async {
      await tester.pumpWidget(_host(CarbonOverflowMenu(items: items((_) {}))));
      await tester.tap(find.byType(CarbonButton));
      await tester.pumpAndSettle();
      expect(find.byType(CarbonMenu), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(CarbonMenu), findsNothing);
    });

    testWidgets('trigger has an accessible label', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonOverflowMenu(
            items: items((_) {}),
            iconDescription: 'Row actions',
          ),
        ),
      );
      expect(find.bySemanticsLabel('Row actions'), findsOneWidget);
      handle.dispose();
    });
  });

  group('CarbonMenuButton', () {
    testWidgets('labelled button opens the menu', (WidgetTester tester) async {
      String? ran;
      await tester.pumpWidget(
        _host(
          CarbonMenuButton(
            label: 'Actions',
            items: items((String s) => ran = s),
          ),
        ),
      );
      expect(find.text('Actions'), findsOneWidget);
      await tester.tap(find.text('Actions'));
      await tester.pumpAndSettle();
      expect(find.byType(CarbonMenu), findsOneWidget);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(ran, 'edit');
    });
  });

  group('CarbonComboButton', () {
    testWidgets('primary action fires; chevron opens the menu', (
      WidgetTester tester,
    ) async {
      int primary = 0;
      String? ran;
      await tester.pumpWidget(
        _host(
          CarbonComboButton(
            label: 'Save',
            onPressed: () => primary++,
            items: items((String s) => ran = s),
          ),
        ),
      );
      // The primary half runs its own action.
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(primary, 1);
      expect(find.byType(CarbonMenu), findsNothing);
      // The chevron half opens the secondary menu.
      await tester.tap(find.bySemanticsLabel('Additional actions'));
      await tester.pumpAndSettle();
      expect(find.byType(CarbonMenu), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(ran, 'del');
    });
  });

  group('keyboard (#231)', () {
    // Upstream spec: documentation/carbon-website/src/pages/components/
    // overflow-menu/accessibility.mdx — each overflow menu is in the tab
    // order and is activated by Space or Enter; when open, the first item
    // takes focus; Esc collapses the menu and puts focus onto the menu
    // button. Focus return after an item selection closes the menu is the
    // Menu primitive's behavior upstream (documentation/carbon/packages/
    // react/src/components/Menu/Menu.tsx, `focusReturn`).

    FocusNode trigger(WidgetTester tester) => Focus.of(
      tester.element(
        find.byWidgetPredicate(
          (Widget w) =>
              w is CarbonIcon && w.icon == CarbonIcons.overflowMenuVertical,
        ),
      ),
    );

    Widget tabHost(Widget child) => _host(
      FocusTraversalGroup(
        child: Shortcuts(
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.tab): NextFocusIntent(),
          },
          child: Actions(
            actions: <Type, Action<Intent>>{NextFocusIntent: NextFocusAction()},
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // A focus anchor before the component, so the first Tab
                // press moves focus onto the trigger.
                const Focus(autofocus: true, child: SizedBox.shrink()),
                child,
              ],
            ),
          ),
        ),
      ),
    );

    testWidgets('Tab reaches the trigger; Enter opens with the first item '
        'focused', (WidgetTester tester) async {
      await tester.pumpWidget(
        tabHost(CarbonOverflowMenu(items: items((_) {}))),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(trigger(tester).hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(CarbonMenu), findsOneWidget);
      expect(
        Focus.of(tester.element(find.text('Edit'))).hasPrimaryFocus,
        isTrue,
      );
    });

    testWidgets('Space on the focused trigger opens the menu', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(CarbonOverflowMenu(items: items((_) {}))));
      trigger(tester).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.byType(CarbonMenu), findsOneWidget);
    });

    testWidgets('Escape closes the menu and focus returns to the trigger', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(CarbonOverflowMenu(items: items((_) {}))));
      trigger(tester).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(CarbonMenu), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(CarbonMenu), findsNothing);
      expect(trigger(tester).hasPrimaryFocus, isTrue);
    });

    testWidgets('selecting an item closes the menu and focus returns to the '
        'trigger', (WidgetTester tester) async {
      String? ran;
      await tester.pumpWidget(
        _host(CarbonOverflowMenu(items: items((String s) => ran = s))),
      );
      trigger(tester).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      // The first item (Edit) holds focus; Enter activates it.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(ran, 'edit');
      expect(find.byType(CarbonMenu), findsNothing);
      expect(trigger(tester).hasPrimaryFocus, isTrue);
    });
  });

  group('Tab in an open menu (#597)', () {
    final Map<String, (Widget, CarbonIconData)> triggers =
        <String, (Widget, CarbonIconData)>{
          'CarbonOverflowMenu': (
            CarbonOverflowMenu(items: items((_) {})),
            CarbonIcons.overflowMenuVertical,
          ),
          'CarbonMenuButton': (
            CarbonMenuButton(label: 'Actions', items: items((_) {})),
            CarbonIcons.chevronDown,
          ),
          'CarbonComboButton': (
            CarbonComboButton(
              label: 'Save',
              onPressed: () {},
              items: items((_) {}),
            ),
            CarbonIcons.chevronDown,
          ),
        };
    for (final MapEntry<String, (Widget, CarbonIconData)> entry
        in triggers.entries) {
      testWidgets('closes ${entry.key} and stops at its trigger', (
        WidgetTester tester,
      ) async {
        final (Widget child, CarbonIconData glyph) = entry.value;
        final Finder icon = find.byWidgetPredicate(
          (Widget w) => w is CarbonIcon && w.icon == glyph,
        );
        final FocusNode next = FocusNode(debugLabel: 'next');
        addTearDown(next.dispose);
        await tester.pumpWidget(
          _host(
            tabTraversal(
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  child,
                  Focus(
                    focusNode: next,
                    child: const SizedBox(width: 40, height: 40),
                  ),
                ],
              ),
            ),
          ),
        );

        for (final bool shift in <bool>[true, false]) {
          await tester.tap(icon);
          await tester.pumpAndSettle();
          expect(find.byType(CarbonMenu), findsOneWidget);
          if (shift) {
            await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          }
          await pressKey(tester, LogicalKeyboardKey.tab);
          if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pumpAndSettle();
          expect(find.byType(CarbonMenu), findsNothing);
          expect(focusNodeOf(tester, icon).hasPrimaryFocus, isTrue);
        }

        await pressKey(tester, LogicalKeyboardKey.tab);
        expect(next.hasPrimaryFocus, isTrue);
      });
    }
  });

  group('disabled items', () {
    testWidgets('open, arrows, Home and End all skip them', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonOverflowMenu(
            items: <Widget>[
              const CarbonMenuItem(label: 'Locked first', disabled: true),
              CarbonMenuItem(label: 'Edit', onPressed: () {}),
              const CarbonMenuItem(label: 'Locked middle', disabled: true),
              CarbonMenuItem(label: 'Rename', onPressed: () {}),
              const CarbonMenuItem(label: 'Locked last', disabled: true),
            ],
          ),
        ),
      );
      focusNodeOf(tester, find.byType(CarbonIcon)).requestFocus();
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.enter);
      bool focused(String label) =>
          focusNodeOf(tester, find.text(label)).hasPrimaryFocus;
      expect(focused('Edit'), isTrue);
      await pressKey(tester, LogicalKeyboardKey.arrowDown);
      expect(focused('Rename'), isTrue);
      await pressKey(tester, LogicalKeyboardKey.arrowDown);
      expect(focused('Edit'), isTrue);
      await pressKey(tester, LogicalKeyboardKey.arrowUp);
      expect(focused('Rename'), isTrue);
      await pressKey(tester, LogicalKeyboardKey.home);
      expect(focused('Edit'), isTrue);
      await pressKey(tester, LogicalKeyboardKey.end);
      expect(focused('Rename'), isTrue);
    });
  });

  group('CarbonComboButton keyboard', () {
    Finder chevron() => find.byWidgetPredicate(
      (Widget w) => w is CarbonIcon && w.icon == CarbonIcons.chevronDown,
    );

    Widget combo(List<String> ran) => _host(
      tabTraversal(
        CarbonComboButton(
          label: 'Save',
          onPressed: () => ran.add('save'),
          items: items(ran.add),
        ),
      ),
    );

    testWidgets('Tab visits both halves; each has its own action', (
      WidgetTester tester,
    ) async {
      final List<String> ran = <String>[];
      await tester.pumpWidget(combo(ran));
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.tab);
      expect(focusNodeOf(tester, find.text('Save')).hasPrimaryFocus, isTrue);
      await pressKey(tester, LogicalKeyboardKey.enter);
      expect(ran, <String>['save']);
      expect(find.byType(CarbonMenu), findsNothing);
      await pressKey(tester, LogicalKeyboardKey.tab);
      expect(focusNodeOf(tester, chevron()).hasPrimaryFocus, isTrue);
      await pressKey(tester, LogicalKeyboardKey.space);
      expect(find.byType(CarbonMenu), findsOneWidget);
      expect(focusNodeOf(tester, find.text('Edit')).hasPrimaryFocus, isTrue);
      expect(ran, <String>['save']);
    });

    for (final bool select in <bool>[true, false]) {
      testWidgets(
        '${select ? 'an item' : 'Escape'} returns focus to the chevron',
        (WidgetTester tester) async {
          final List<String> ran = <String>[];
          await tester.pumpWidget(combo(ran));
          focusNodeOf(tester, chevron()).requestFocus();
          await tester.pumpAndSettle();
          await pressKey(tester, LogicalKeyboardKey.enter);
          await pressKey(tester, LogicalKeyboardKey.arrowDown);
          await pressKey(
            tester,
            select ? LogicalKeyboardKey.enter : LogicalKeyboardKey.escape,
          );
          expect(ran, select ? <String>['dup'] : isEmpty);
          expect(find.byType(CarbonMenu), findsNothing);
          expect(focusNodeOf(tester, chevron()).hasPrimaryFocus, isTrue);
        },
      );
    }
  });

  group('a11y (#226)', () {
    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(CarbonOverflowMenu(items: items((_) {}))));
      await tester.tap(find.byType(CarbonButton));
      await tester.pumpAndSettle();
      // Tap targets are off: upstream sizes the trigger 40px
      // (`.cds--overflow-menu { block-size: $spacing-08 }` in
      // documentation/carbon/packages/styles/scss/components/
      // overflow-menu/_overflow-menu.scss) and the open menu rows 32px
      // (`_menu.scss` `block-size: 2rem`), so 48dp is unattainable.
      // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/overflow-menu/_overflow-menu.scss
      await expectA11y(tester, tapTargets: false);
      handle.dispose();
    });
  });

  group('motion (#235)', () {
    // Spec source: `_overflow-menu.scss` transitions only the trigger's
    // background/outline (fast-02 — owned by CarbonButton, which honors
    // reduced motion); the menu itself has no open transition and appears
    // instantly.
    testWidgets('the menu opens instantly under reduced motion', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _host(CarbonOverflowMenu(items: items((_) {}))),
        ),
      );
      await tester.tap(find.byType(CarbonButton));
      await tester.pump();
      await tester.pump(); // the deferred overlay show renders next frame.
      expect(find.byType(CarbonMenu), findsOneWidget);
      expect(find.byType(FadeTransition), findsNothing);
      // Nothing left animating once shown.
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('goldens', () {
    testWidgets('open overflow menu across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'overflow_menu_open',
        containsText: true,
        size: const Size(220, 180),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => Padding(
                padding: const EdgeInsets.all(8),
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: CarbonOverflowMenu(
                    menuAlignment: CarbonMenuAlignment.start,
                    items: <Widget>[
                      CarbonMenuItem(label: 'Edit', onPressed: () {}),
                      CarbonMenuItem(label: 'Duplicate', onPressed: () {}),
                      const CarbonMenuItemDivider(),
                      CarbonMenuItem(
                        label: 'Delete',
                        kind: CarbonMenuItemKind.danger,
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        afterPump: (WidgetTester tester) async {
          await tester.tap(find.byType(CarbonButton));
          await tester.pumpAndSettle();
        },
      );
    });
  });
}
