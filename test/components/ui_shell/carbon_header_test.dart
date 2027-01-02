// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'dart:ui' show Tristate;

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/golden.dart';
import '../../support/overlay_entries.dart';
import '../../support/popover_surface.dart';

/// CarbonHeaderMenu's dropdown needs an Overlay + TapRegionSurface + backdrop.
///
/// The key makes each pump build a new overlay, which otherwise keeps the
/// entry, and so the child, of the first one.
Widget _host(Widget child) => Directionality(
  key: UniqueKey(),
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(size: Size(1200, 800)),
    child: TapRegionSurface(
      child: CarbonTheme(
        data: CarbonThemeData.white,
        child: Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {},
                    ),
                  ),
                  Align(alignment: Alignment.topCenter, child: child),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

/// Adds the Tab → next-focus wiring a WidgetsApp would normally provide, so
/// tests can drive real Tab key traversal without one.
Widget _tabTraversal(Widget child) => Shortcuts(
  shortcuts: const <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.tab): NextFocusIntent(),
  },
  child: Actions(
    actions: <Type, Action<Intent>>{NextFocusIntent: NextFocusAction()},
    child: FocusScope(autofocus: true, child: child),
  ),
);

void main() {
  final CarbonThemeData theme = CarbonThemeData.white;

  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('structure', () {
    testWidgets('48px bar with name, nav and global actions', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonHeader(
            name: const CarbonHeaderName(prefix: 'IBM', name: 'Carbide'),
            navigation: <Widget>[
              CarbonHeaderMenuItem(label: 'Catalog', onPressed: () {}),
            ],
            globalActions: <Widget>[
              CarbonHeaderGlobalAction(
                icon: CarbonIcons.notification,
                label: 'Notifications',
                onPressed: () {},
              ),
            ],
          ),
        ),
      );
      expect(find.text('IBM'), findsOneWidget);
      expect(find.text('Carbide'), findsOneWidget);
      expect(find.text('Catalog'), findsOneWidget);
      expect(tester.getSize(find.byType(CarbonHeader)).height, 48);
      expect(find.bySemanticsLabel('Notifications'), findsOneWidget);
    });

    testWidgets('selected nav item has the 3px interactive underline', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonHeader(
            name: const CarbonHeaderName(name: 'App'),
            navigation: <Widget>[
              CarbonHeaderMenuItem(
                label: 'Home',
                selected: true,
                onPressed: () {},
              ),
            ],
          ),
        ),
      );
      final Border border =
          (tester
                          .widget<DecoratedBox>(
                            find
                                .ancestor(
                                  of: find.text('Home'),
                                  matching: find.byType(DecoratedBox),
                                )
                                .first,
                          )
                          .decoration
                      as BoxDecoration)
                  .border!
              as Border;
      expect(border.bottom.width, 3);
      expect(border.bottom.color, theme.borderInteractive);
    });
  });

  group('Carbon fidelity (#534)', () {
    Widget header({
      bool selected = false,
      bool menuSelected = false,
      String name = 'App',
      List<Widget>? navigation,
    }) => CarbonHeader(
      menuButton: CarbonHeaderMenuButton(label: 'Open menu', onPressed: () {}),
      name: CarbonHeaderName(name: name),
      navigation:
          navigation ??
          <Widget>[
            CarbonHeaderMenuItem(
              label: 'Docs',
              selected: selected,
              onPressed: () {},
            ),
            CarbonHeaderMenu(
              label: 'Products',
              selected: menuSelected,
              items: <Widget>[CarbonMenuItem(label: 'Cloud', onPressed: () {})],
            ),
          ],
      globalActions: <Widget>[
        CarbonHeaderGlobalAction(
          icon: CarbonIcons.search,
          label: 'Search',
          onPressed: () {},
        ),
      ],
    );

    final Finder chevron = find.byWidgetPredicate(
      (Widget widget) =>
          widget is CarbonIcon && widget.icon == CarbonIcons.chevronDown,
    );
    final Finder divider = find.byWidgetPredicate(
      (Widget widget) =>
          widget is SizedBox && widget.width == 1 && widget.height == 24,
    );
    Color? labelColor(WidgetTester tester, String label) =>
        tester.widget<Text>(find.text(label)).style!.color;
    Color? chevronColor(WidgetTester tester) =>
        tester.widget<CarbonIcon>(chevron).color;
    double chevronTurns(WidgetTester tester) => tester
        .widget<AnimatedRotation>(
          find.ancestor(of: chevron, matching: find.byType(AnimatedRotation)),
        )
        .turns;

    Future<TestGesture> hover(WidgetTester tester, Finder target) async {
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(target));
      await tester.pump();
      return gesture;
    }

    testWidgets('only menus show a 16px chevron, 8px after the label', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(header()));
      expect(chevron, findsOneWidget);
      expect(tester.getSize(chevron), const Size.square(16));
      final Rect label = tester.getRect(find.text('Products'));
      final Rect icon = tester.getRect(chevron);
      expect(icon.left - label.right, moreOrLessEquals(8));
      expect(icon.center.dy, moreOrLessEquals(label.center.dy, epsilon: 1));
    });

    testWidgets('the chevron turns over while the menu is open', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(header()));
      expect(chevronTurns(tester), 0);
      await tester.tap(find.text('Products'));
      await tester.pumpAndSettle();
      expect(chevronTurns(tester), 0.5);
      await tester.tapAt(const Offset(700, 500));
      await tester.pumpAndSettle();
      expect(chevronTurns(tester), 0);
    });

    testWidgets('the divider sits between the name and the links', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(header()));
      final Rect line = tester.getRect(divider);
      final Color color = tester
          .widget<ColoredBox>(
            find.descendant(of: divider, matching: find.byType(ColoredBox)),
          )
          .color;
      expect(color, theme.borderSubtle00);
      expect(line.size, const Size(1, 24));
      expect(
        line.center.dy,
        tester.getRect(find.byType(CarbonHeader)).center.dy,
      );
      expect(
        line.left - tester.getRect(find.text('App')).right,
        moreOrLessEquals(34),
      );
      expect(
        tester.getRect(find.byType(CarbonHeaderMenuItem).first).left -
            line.left,
        moreOrLessEquals(16),
      );
    });

    testWidgets('the divider and chevron mirror in RTL', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          Directionality(textDirection: TextDirection.rtl, child: header()),
        ),
      );
      final Rect line = tester.getRect(divider);
      expect(line.right, lessThan(tester.getRect(find.text('App')).left));
      expect(line.left, greaterThan(tester.getRect(find.text('Docs')).right));
      expect(
        tester.getRect(chevron).right,
        lessThan(tester.getRect(find.text('Products')).left),
      );
    });

    testWidgets('no divider without navigation', (WidgetTester tester) async {
      await tester.pumpWidget(_host(header(navigation: const <Widget>[])));
      expect(divider, findsNothing);
    });

    testWidgets('links are text-secondary until hovered', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(header()));
      expect(labelColor(tester, 'Docs'), theme.textSecondary);
      expect(labelColor(tester, 'Products'), theme.textSecondary);
      expect(chevronColor(tester), theme.iconSecondary);

      final TestGesture gesture = await hover(tester, find.text('Docs'));
      expect(labelColor(tester, 'Docs'), theme.textPrimary);
      expect(labelColor(tester, 'Products'), theme.textSecondary);

      await gesture.moveTo(tester.getCenter(find.text('Products')));
      await tester.pump();
      expect(labelColor(tester, 'Docs'), theme.textSecondary);
      expect(labelColor(tester, 'Products'), theme.textPrimary);
      expect(chevronColor(tester), theme.iconPrimary);
    });

    testWidgets('the current page is text-primary, a current menu is not', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(header(selected: true, menuSelected: true)),
      );
      expect(labelColor(tester, 'Docs'), theme.textPrimary);
      expect(labelColor(tester, 'Products'), theme.textSecondary);
    });

    testWidgets('global action and menu button icons are 20px', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(header()));
      for (final CarbonIconData icon in <CarbonIconData>[
        CarbonIcons.search,
        CarbonIcons.menu,
      ]) {
        final Finder finder = find.byWidgetPredicate(
          (Widget widget) => widget is CarbonIcon && widget.icon == icon,
        );
        expect(tester.getSize(finder), const Size.square(20));
      }
    });

    testWidgets('a name that fills the bar does not overflow the menu', (
      WidgetTester tester,
    ) async {
      for (final int length in <int>[40, 60, 80, 100, 120, 200]) {
        await tester.pumpWidget(_host(header(name: 'N' * length)));
        expect(tester.takeException(), isNull, reason: '$length characters');
      }
    });
  });

  group('Carbon fidelity (#589)', () {
    Widget header({
      bool menuSelected = false,
      bool actionActive = false,
      bool menuOpenButton = false,
      bool withMenuButton = true,
      bool enabled = true,
      VoidCallback? onName,
      VoidCallback? onCloud,
    }) => CarbonHeader(
      menuButton: withMenuButton
          ? CarbonHeaderMenuButton(
              label: 'Open menu',
              isOpen: menuOpenButton,
              onPressed: () {},
            )
          : null,
      name: CarbonHeaderName(prefix: 'IBM', name: 'App', onPressed: onName),
      navigation: <Widget>[
        CarbonHeaderMenu(
          label: 'Products',
          selected: menuSelected,
          items: <Widget>[
            CarbonMenuItem(label: 'Cloud', onPressed: onCloud ?? () {}),
            CarbonMenuItem(label: 'AI', onPressed: () {}),
          ],
        ),
        CarbonHeaderMenuItem(label: 'Docs', onPressed: enabled ? () {} : null),
      ],
      globalActions: <Widget>[
        CarbonHeaderGlobalAction(
          icon: CarbonIcons.search,
          label: 'Search',
          isActive: actionActive,
          onPressed: enabled ? () {} : null,
        ),
      ],
    );

    Finder icon(CarbonIconData data) => find.byWidgetPredicate(
      (Widget widget) => widget is CarbonIcon && widget.icon == data,
    );
    Color? iconColor(WidgetTester tester, CarbonIconData data) =>
        tester.widget<CarbonIcon>(icon(data)).color;
    BoxDecoration chrome(WidgetTester tester, Finder content) =>
        tester
                .widget<DecoratedBox>(
                  find
                      .ancestor(
                        of: content,
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration;
    Color? labelColor(WidgetTester tester, String label) =>
        tester.widget<Text>(find.text(label)).style!.color;
    FocusNode nodeOf(WidgetTester tester, String label) =>
        Focus.of(tester.element(find.text(label)));

    Future<TestGesture> hover(WidgetTester tester, Finder target) async {
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: const Offset(700, 500));
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(target));
      await tester.pump();
      return gesture;
    }

    testWidgets('global action icons are icon-secondary at rest only', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(header()));
      expect(iconColor(tester, CarbonIcons.search), theme.iconSecondary);
      // Carbon's menu button is a plain button with an icon-primary icon.
      expect(iconColor(tester, CarbonIcons.menu), theme.iconPrimary);

      final TestGesture gesture = await hover(tester, icon(CarbonIcons.search));
      expect(iconColor(tester, CarbonIcons.search), theme.iconPrimary);
      await gesture.moveTo(const Offset(700, 500));
      await tester.pump();
      expect(iconColor(tester, CarbonIcons.search), theme.iconSecondary);

      await tester.pumpWidget(_host(header(actionActive: true)));
      expect(iconColor(tester, CarbonIcons.search), theme.iconPrimary);
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
    });

    testWidgets('active actions use layer with subtle inline borders', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(header(actionActive: true, menuOpenButton: true)),
      );
      for (final CarbonIconData data in <CarbonIconData>[
        CarbonIcons.search,
        CarbonIcons.close,
      ]) {
        final BoxDecoration decoration = chrome(tester, icon(data));
        final Border border = decoration.border! as Border;
        expect(decoration.color, theme.layer01);
        expect(border.left, BorderSide(color: theme.borderSubtle00));
        expect(border.right, BorderSide(color: theme.borderSubtle00));
        expect(border.top, BorderSide.none);
        expect(border.bottom, BorderSide.none);
      }
      await tester.pumpWidget(
        _host(CarbonLayer(level: 1, child: header(actionActive: true))),
      );
      expect(chrome(tester, icon(CarbonIcons.search)).color, theme.layer02);
    });

    testWidgets('links and actions are background-active while pressed', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(header(actionActive: true)));
      for (final Finder target in <Finder>[
        find.text('Docs'),
        find.text('Products'),
        icon(CarbonIcons.search),
        icon(CarbonIcons.menu),
      ]) {
        final TestGesture gesture = await tester.startGesture(
          tester.getCenter(target),
        );
        await tester.pump(const Duration(milliseconds: 120));
        expect(chrome(tester, target).color, theme.backgroundActive);
        await gesture.cancel();
        await tester.pump();
        expect(chrome(tester, target).color, isNot(theme.backgroundActive));
      }
      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.text('Docs')),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(labelColor(tester, 'Docs'), theme.textPrimary);
      await gesture.up();
      await tester.pump();
      expect(labelColor(tester, 'Docs'), theme.textSecondary);
    });

    testWidgets('links and actions without a callback have no pressed state', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(header(enabled: false)));
      for (final Finder target in <Finder>[
        find.text('Docs'),
        icon(CarbonIcons.search),
      ]) {
        final TestGesture gesture = await tester.startGesture(
          tester.getCenter(target),
        );
        await tester.pump(const Duration(milliseconds: 120));
        expect(chrome(tester, target).color, const Color(0x00000000));
        await gesture.up();
        await tester.pump();
      }
    });

    testWidgets('the name and links reserve a 2px border', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(header(withMenuButton: false)));
      final Rect link = tester.getRect(
        find.widgetWithText(CarbonHeaderMenuItem, 'Docs'),
      );
      final Rect label = tester.getRect(find.text('Docs'));
      expect(label.left - link.left, moreOrLessEquals(18));
      expect(link.right - label.right, moreOrLessEquals(18));
      final Rect name = tester.getRect(find.byType(CarbonHeaderName));
      expect(tester.getRect(find.text('IBM')).left - name.left, 18);
      expect(
        name.right - tester.getRect(find.text('App')).right,
        moreOrLessEquals(34),
      );
    });

    testWidgets('the name starts 8px after a menu button (#596)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(header()));
      final Rect name = tester.getRect(find.byType(CarbonHeaderName));
      expect(name.left, 48);
      expect(tester.getRect(find.text('IBM')).left - name.left, 10);
    });

    testWidgets('the name and links use their Carbon letter spacing and share '
        'a baseline (#591)', (WidgetTester tester) async {
      await tester.pumpWidget(_host(header()));
      double? spacing(String label) =>
          tester.widget<Text>(find.text(label)).style!.letterSpacing;
      expect(spacing('Docs'), 0);
      expect(spacing('Products'), 0);
      expect(spacing('IBM'), 0.1);
      expect(spacing('App'), 0.1);
      final double top = tester.getRect(find.text('Docs')).top;
      for (final String label in <String>['IBM', 'App', 'Products']) {
        expect(tester.getRect(find.text(label)).top, top);
      }
    });

    testWidgets('the header border stays visible below the name and links, '
        'which keep 48px targets (#592)', (WidgetTester tester) async {
      await tester.pumpWidget(_host(header(onName: () {})));
      final double bottom = tester.getRect(find.byType(CarbonHeader)).bottom;
      for (final (String label, Type type) in <(String, Type)>[
        ('App', CarbonHeaderName),
        ('Docs', CarbonHeaderMenuItem),
      ]) {
        expect(tester.getSize(find.widgetWithText(type, label)).height, 48);
        final Rect ring = tester.getRect(
          find
              .ancestor(
                of: find.text(label),
                matching: find.byType(CarbonFocusRing),
              )
              .first,
        );
        expect(ring.top, 0);
        expect(ring.bottom, bottom - 1);
      }
    });

    testWidgets('an open menu has a layer background and is underlined only '
        'when selected', (WidgetTester tester) async {
      for (final bool selected in <bool>[false, true]) {
        await tester.pumpWidget(_host(header(menuSelected: selected)));
        final Finder trigger = find.text('Products');
        final Color underline = selected
            ? theme.borderInteractive
            : const Color(0x00000000);
        Color bottom() =>
            (chrome(tester, trigger).border! as Border).bottom.color;
        expect(chrome(tester, trigger).color, const Color(0x00000000));
        expect(bottom(), underline);

        await tester.tap(trigger);
        await tester.pumpAndSettle();
        expect(chrome(tester, trigger).color, theme.layer01);
        expect(bottom(), underline);
        expect(labelColor(tester, 'Products'), theme.textSecondary);

        await tester.tap(trigger);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a menu trigger reports expanded, not selected', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(header()));
      SemanticsNode node(String label) =>
          tester.getSemantics(find.bySemanticsLabel(label));
      expect(node('Products').flagsCollection.isExpanded, Tristate.isFalse);
      expect(node('Docs').flagsCollection.isExpanded, Tristate.none);

      await tester.tap(find.text('Products'));
      await tester.pumpAndSettle();
      expect(node('Products').flagsCollection.isExpanded, Tristate.isTrue);
      expect(node('Products').flagsCollection.isSelected, Tristate.isFalse);
      handle.dispose();
    });

    testWidgets('Escape and selection return focus to a menu opened by '
        'pointer (#593)', (WidgetTester tester) async {
      await tester.pumpWidget(_host(_tabTraversal(header())));
      await tester.tap(find.text('Products'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Cloud'), findsNothing);
      expect(nodeOf(tester, 'Products').hasPrimaryFocus, isTrue);

      nodeOf(tester, 'Products').unfocus();
      await tester.tap(find.text('Products'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cloud'));
      await tester.pumpAndSettle();
      expect(find.text('Cloud'), findsNothing);
      expect(nodeOf(tester, 'Products').hasPrimaryFocus, isTrue);
    });

    testWidgets('Tab closes an open menu and continues from its trigger '
        '(#593)', (WidgetTester tester) async {
      await tester.pumpWidget(_host(_tabTraversal(header())));
      await tester.tap(find.text('Products'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text('Cloud'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(find.text('Cloud'), findsNothing);
      expect(nodeOf(tester, 'Docs').hasPrimaryFocus, isTrue);

      await tester.tap(find.text('Products'));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(find.text('Cloud'), findsNothing);
      expect(nodeOf(tester, 'Products').hasPrimaryFocus, isTrue);
    });

    for (final LogicalKeyboardKey key in <LogicalKeyboardKey>[
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.space,
    ]) {
      testWidgets('Escape and selection return focus to a menu opened with '
          '${key.keyLabel.trim().isEmpty ? 'Space' : key.keyLabel} (#593)', (
        WidgetTester tester,
      ) async {
        int selected = 0;
        await tester.pumpWidget(
          _host(_tabTraversal(header(onCloud: () => selected++))),
        );
        nodeOf(tester, 'Products').requestFocus();
        await tester.pump();

        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(nodeOf(tester, 'Cloud').hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Cloud'), findsNothing);
        expect(nodeOf(tester, 'Products').hasPrimaryFocus, isTrue);
        expect(selected, 0);

        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(find.text('Cloud'), findsNothing);
        expect(nodeOf(tester, 'Products').hasPrimaryFocus, isTrue);
        expect(selected, 1);
      });
    }

    for (final FocusTraversalPolicy policy in <FocusTraversalPolicy>[
      ReadingOrderTraversalPolicy(),
      WidgetOrderTraversalPolicy(),
    ]) {
      testWidgets('Tab from a menu that ends the header reaches the page with '
          '${policy.runtimeType} (#593)', (WidgetTester tester) async {
        final FocusNode page = FocusNode(debugLabel: 'page');
        addTearDown(page.dispose);
        await tester.pumpWidget(
          _host(
            _tabTraversal(
              FocusTraversalGroup(
                policy: policy,
                child: Column(
                  children: <Widget>[
                    CarbonHeader(
                      name: const CarbonHeaderName(name: 'App'),
                      navigation: <Widget>[
                        CarbonHeaderMenu(
                          label: 'Products',
                          items: <Widget>[
                            CarbonMenuItem(label: 'Cloud', onPressed: () {}),
                            CarbonMenuItem(label: 'AI', onPressed: () {}),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 300),
                    Focus(
                      focusNode: page,
                      child: const SizedBox(width: 100, height: 40),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        // The second round also covers a menu reopened after Tab.
        for (int round = 0; round < 2; round++) {
          await tester.tap(find.text('Products'));
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
          expect(nodeOf(tester, 'AI').hasPrimaryFocus, isTrue);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          expect(find.text('Cloud'), findsNothing);
          expect(page.hasPrimaryFocus, isTrue);
        }

        // Focus can also return to the trigger while the menu is open.
        await tester.tap(find.text('Products'));
        await tester.pumpAndSettle();
        nodeOf(tester, 'Products').requestFocus();
        await tester.pumpAndSettle();
        expect(find.text('Cloud'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(find.text('Cloud'), findsNothing);
        expect(page.hasPrimaryFocus, isTrue);
      });
    }

    testWidgets('the menu closes when focus moves elsewhere, but not when the '
        'window parks focus (#593)', (WidgetTester tester) async {
      await tester.pumpWidget(_host(_tabTraversal(header())));
      await tester.tap(find.text('Products'));
      await tester.pumpAndSettle();
      FocusManager.instance.rootScope.requestScopeFocus();
      await tester.pumpAndSettle();
      expect(find.text('Cloud'), findsOneWidget);

      nodeOf(tester, 'Cloud').requestFocus();
      await tester.pumpAndSettle();
      nodeOf(tester, 'Docs').requestFocus();
      await tester.pumpAndSettle();
      expect(find.text('Cloud'), findsNothing);
      expect(nodeOf(tester, 'Docs').hasPrimaryFocus, isTrue);
    });

    testWidgets('a global action shows its label in a tooltip until it is '
        'activated (#594)', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(header()));
      expect(find.text('Search'), findsNothing);
      await hover(tester, icon(CarbonIcons.search));
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Search'), findsOneWidget);
      expect(
        tester.getRect(find.text('Search')).top,
        greaterThan(tester.getRect(find.byType(CarbonHeader)).bottom),
      );
      expect(find.bySemanticsLabel('Search'), findsOneWidget);
      expectIconTooltip(
        tester,
        bubble: find.text('Search'),
        trigger: find.byWidgetPredicate(
          (Widget w) => w is CarbonHeaderGlobalAction && w.label == 'Search',
        ),
      );

      await tester.tap(icon(CarbonIcons.search), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(find.text('Search'), findsNothing);

      Focus.of(tester.element(icon(CarbonIcons.search))).requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Search'), findsNothing);
      handle.dispose();
    });

    testWidgets('keyboard focus shows the tooltip and Enter hides it (#594)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(header()));
      Focus.of(tester.element(icon(CarbonIcons.search))).requestFocus();
      await tester.pumpAndSettle();
      expect(find.text('Search'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Search'), findsNothing);
    });

    testWidgets('the menu button has no tooltip, and actions work without an '
        'Overlay (#594)', (WidgetTester tester) async {
      await tester.pumpWidget(_host(header()));
      await hover(tester, icon(CarbonIcons.menu));
      await tester.pumpAndSettle(const Duration(milliseconds: 200));
      expect(find.text('Open menu'), findsNothing);

      int pressed = 0;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: CarbonTheme(
            data: theme,
            child: Center(
              child: CarbonHeaderGlobalAction(
                icon: CarbonIcons.search,
                label: 'Search',
                onPressed: () => pressed++,
              ),
            ),
          ),
        ),
      );
      await tester.tap(icon(CarbonIcons.search));
      expect(pressed, 1);
    });
  });

  group('interaction', () {
    testWidgets('nav item + global action fire', (WidgetTester tester) async {
      int nav = 0;
      int action = 0;
      await tester.pumpWidget(
        _host(
          CarbonHeader(
            name: const CarbonHeaderName(name: 'App'),
            navigation: <Widget>[
              CarbonHeaderMenuItem(label: 'Docs', onPressed: () => nav++),
            ],
            globalActions: <Widget>[
              CarbonHeaderGlobalAction(
                icon: CarbonIcons.search,
                label: 'Search',
                onPressed: () => action++,
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Docs'));
      await tester.tap(find.bySemanticsLabel('Search'));
      expect(nav, 1);
      expect(action, 1);
    });

    testWidgets('menu button swaps to a close icon when open', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonHeader(
            menuButton: CarbonHeaderMenuButton(
              label: 'Open menu',
              isOpen: true,
            ),
            name: CarbonHeaderName(name: 'App'),
          ),
        ),
      );
      final bool hasClose = tester
          .widgetList<CarbonIcon>(find.byType(CarbonIcon))
          .any((CarbonIcon i) => i.icon == CarbonIcons.close);
      expect(hasClose, isTrue);
    });

    testWidgets('header name fires onPressed when tapped', (
      WidgetTester tester,
    ) async {
      int tapped = 0;
      await tester.pumpWidget(
        _host(
          CarbonHeader(
            name: CarbonHeaderName(
              prefix: 'IBM',
              name: 'Carbide',
              onPressed: () => tapped++,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Carbide'));
      expect(tapped, 1);
    });

    testWidgets('nav item activates with Enter and Space and shows the '
        'focus ring', (WidgetTester tester) async {
      int pressed = 0;
      await tester.pumpWidget(
        _host(
          CarbonHeader(
            name: const CarbonHeaderName(name: 'App'),
            navigation: <Widget>[
              CarbonHeaderMenuItem(label: 'Docs', onPressed: () => pressed++),
            ],
          ),
        ),
      );
      Focus.of(tester.element(find.text('Docs'))).requestFocus();
      await tester.pumpAndSettle();
      final CarbonFocusRing ring = tester.widget<CarbonFocusRing>(
        find
            .ancestor(
              of: find.text('Docs'),
              matching: find.byType(CarbonFocusRing),
            )
            .first,
      );
      expect(ring.visible, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(pressed, 2);
    });

    testWidgets('hovering a nav item shows the hover background', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonHeader(
            name: const CarbonHeaderName(name: 'App'),
            navigation: <Widget>[
              CarbonHeaderMenuItem(label: 'Docs', onPressed: () {}),
            ],
          ),
        ),
      );
      BoxDecoration decoration() =>
          tester
                  .widget<DecoratedBox>(
                    find
                        .ancestor(
                          of: find.text('Docs'),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;

      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.text('Docs')));
      await tester.pump();
      expect(decoration().color, theme.backgroundHover);

      await gesture.moveTo(const Offset(700, 400));
      await tester.pump();
      expect(decoration().color, const Color(0x00000000));
    });

    testWidgets('global action hover tint, focus ring and keyboard '
        'activation', (WidgetTester tester) async {
      int pressed = 0;
      await tester.pumpWidget(
        _host(
          CarbonHeader(
            name: const CarbonHeaderName(name: 'App'),
            globalActions: <Widget>[
              CarbonHeaderGlobalAction(
                icon: CarbonIcons.search,
                label: 'Search',
                onPressed: () => pressed++,
              ),
            ],
          ),
        ),
      );
      final Finder action = find.byType(CarbonHeaderGlobalAction);
      Color? background() =>
          (tester
                      .widget<DecoratedBox>(
                        find.descendant(
                          of: action,
                          matching: find.byType(DecoratedBox),
                        ),
                      )
                      .decoration
                  as BoxDecoration)
              .color;

      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(action));
      await tester.pump();
      expect(background(), theme.backgroundHover);

      await gesture.moveTo(const Offset(700, 400));
      await tester.pump();
      expect(background(), const Color(0x00000000));

      Focus.of(tester.element(find.byType(CarbonIcon))).requestFocus();
      await tester.pumpAndSettle();
      final CarbonFocusRing ring = tester.widget<CarbonFocusRing>(
        find.descendant(of: action, matching: find.byType(CarbonFocusRing)),
      );
      expect(ring.visible, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(pressed, 2);
    });

    testWidgets('header dropdown menu opens its items', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonHeader(
            name: const CarbonHeaderName(name: 'App'),
            navigation: <Widget>[
              CarbonHeaderMenu(
                label: 'Products',
                items: <Widget>[
                  CarbonMenuItem(label: 'Cloud', onPressed: () {}),
                  CarbonMenuItem(label: 'AI', onPressed: () {}),
                ],
              ),
            ],
          ),
        ),
      );
      expect(find.text('Cloud'), findsNothing);
      await tester.tap(find.text('Products'));
      await tester.pumpAndSettle();
      expect(find.text('Cloud'), findsOneWidget);
      expect(find.text('AI'), findsOneWidget);
    });

    testWidgets('header dropdown closes after selection and on an outside '
        'tap', (WidgetTester tester) async {
      int chosen = 0;
      await tester.pumpWidget(
        _host(
          CarbonHeader(
            name: const CarbonHeaderName(name: 'App'),
            navigation: <Widget>[
              CarbonHeaderMenu(
                label: 'Products',
                items: <Widget>[
                  CarbonMenuItem(label: 'Cloud', onPressed: () => chosen++),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Products'));
      await tester.pumpAndSettle();
      expect(find.text('Cloud'), findsOneWidget);

      // Selecting an item both fires it and dismisses the menu.
      await tester.tap(find.text('Cloud'));
      await tester.pumpAndSettle();
      expect(chosen, 1);
      expect(find.text('Cloud'), findsNothing);

      // Reopen; a tap outside the popover dismisses it.
      await tester.tap(find.text('Products'));
      await tester.pumpAndSettle();
      expect(find.text('Cloud'), findsOneWidget);
      await tester.tapAt(const Offset(700, 500));
      await tester.pumpAndSettle();
      expect(find.text('Cloud'), findsNothing);
    });
  });

  group('skip to content', () {
    testWidgets('hidden until focused; Enter and Space activate it', (
      WidgetTester tester,
    ) async {
      int skipped = 0;
      await tester.pumpWidget(
        _host(CarbonSkipToContent(onPressed: () => skipped++)),
      );
      final Finder label = find.text(
        'Skip to main content',
        skipOffstage: false,
      );
      expect(find.text('Skip to main content'), findsNothing);
      expect(label, findsOneWidget);

      Focus.of(tester.element(label)).requestFocus();
      await tester.pumpAndSettle();
      expect(find.text('Skip to main content'), findsOneWidget);
      expect(tester.widget<Text>(label).style!.color, theme.textSecondary);
      final Finder ring = find.byType(CarbonFocusRing);
      expect(tester.widget<CarbonFocusRing>(ring).thickness, 4);
      expect(tester.getSize(ring).height, 48);
      expect(tester.getRect(label).left - tester.getRect(ring).left, 20);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(skipped, 2);
    });
  });

  group('traversal (#226)', () {
    testWidgets('visits header name, nav, global actions, then side nav', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(1200, 800)),
            child: TapRegionSurface(
              child: CarbonTheme(
                data: CarbonThemeData.white,
                child: Overlay(
                  initialEntries: <OverlayEntry>[
                    managedOverlayEntry(
                      builder: (BuildContext context) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          CarbonHeader(
                            name: const CarbonHeaderName(
                              prefix: 'IBM',
                              name: 'Carbide',
                            ),
                            navigation: <Widget>[
                              CarbonHeaderMenuItem(
                                label: 'Catalog',
                                onPressed: () {},
                              ),
                            ],
                            globalActions: <Widget>[
                              CarbonHeaderGlobalAction(
                                icon: CarbonIcons.notification,
                                label: 'Notifications',
                                onPressed: () {},
                              ),
                            ],
                          ),
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                CarbonSideNav(
                                  items: <Widget>[
                                    CarbonSideNavLink(
                                      label: 'Dashboard',
                                      current: true,
                                      onPressed: () {},
                                    ),
                                    CarbonSideNavLink(
                                      label: 'Documents',
                                      onPressed: () {},
                                    ),
                                  ],
                                ),
                                const Expanded(child: SizedBox()),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final List<String> labels = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((SemanticsNode n) => n.label)
          .where((String l) => l.isNotEmpty)
          .toList();
      expect(
        labels,
        containsAllInOrder(<String>[
          'IBM Carbide',
          'Catalog',
          'Notifications',
          'Dashboard',
          'Documents',
        ]),
      );
      handle.dispose();
    });
  });

  // Keyboard spec (Apache-2.0 Carbon Design System; see NOTICE):
  //   documentation/carbon-website/src/pages/components/UI-shell-header/
  //     accessibility.mdx — "Each element in the header can be reached by
  //     the Tab key. A 'Skip to main content' link appears when a keyboard
  //     user first tabs into the page. Links and icons are activated by
  //     Enter. Icons can also be activated by Space."
  group('keyboard (#231)', () {
    testWidgets('Tab reaches nav items then global actions in order', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          _tabTraversal(
            CarbonHeader(
              name: const CarbonHeaderName(name: 'App'),
              navigation: <Widget>[
                CarbonHeaderMenuItem(label: 'Catalog', onPressed: () {}),
                CarbonHeaderMenuItem(label: 'Docs', onPressed: () {}),
              ],
              globalActions: <Widget>[
                CarbonHeaderGlobalAction(
                  icon: CarbonIcons.search,
                  label: 'Search',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      bool focused(Finder finder) =>
          Focus.of(tester.element(finder)).hasPrimaryFocus;

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(focused(find.text('Catalog')), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(focused(find.text('Docs')), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(focused(find.byType(CarbonIcon)), isTrue);
    });

    testWidgets('the header name is reachable by Tab and activated by Enter', (
      WidgetTester tester,
    ) async {
      int pressed = 0;
      await tester.pumpWidget(
        _host(
          _tabTraversal(
            CarbonHeader(
              name: CarbonHeaderName(
                prefix: 'IBM',
                name: 'Carbide',
                onPressed: () => pressed++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
        Focus.of(tester.element(find.text('Carbide'))).hasPrimaryFocus,
        isTrue,
      );

      // Enter activates the name, like upstream's <a> anchor.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(pressed, 1);
    });

    testWidgets('skip to content: first Tab reveals the link and Enter '
        'moves focus to the content region', (WidgetTester tester) async {
      final FocusNode contentNode = FocusNode(debugLabel: 'content');
      addTearDown(contentNode.dispose);
      int navigated = 0;
      await tester.pumpWidget(
        _host(
          _tabTraversal(
            SizedBox(
              width: 640,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  CarbonSkipToContent(
                    onPressed: () {
                      navigated++;
                      contentNode.requestFocus();
                    },
                  ),
                  CarbonHeader(
                    name: const CarbonHeaderName(name: 'App'),
                    navigation: <Widget>[
                      CarbonHeaderMenuItem(label: 'Catalog', onPressed: () {}),
                    ],
                  ),
                  Focus(focusNode: contentNode, child: const Text('Body')),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The link renders offstage until it receives focus.
      expect(find.text('Skip to main content'), findsNothing);

      // The first Tab into the page lands on the skip link and reveals it.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(find.text('Skip to main content'), findsOneWidget);

      // Enter activates the link; the callback hands focus to the content
      // region, which also hides the link again.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(navigated, 1);
      expect(contentNode.hasPrimaryFocus, isTrue);
      expect(find.text('Skip to main content'), findsNothing);
    });
  });

  group('goldens', () {
    testWidgets('header across themes (gray-100 is the dark shell)', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'ui_shell_header',
        mediaQuery: const MediaQueryData(size: Size(1200, 800)),
        containsText: true,
        size: const Size(640, 48),
        builder: (BuildContext context) => CarbonHeader(
          menuButton: CarbonHeaderMenuButton(
            label: 'Open menu',
            onPressed: () {},
          ),
          name: const CarbonHeaderName(prefix: 'IBM', name: 'Carbide'),
          navigation: <Widget>[
            CarbonHeaderMenuItem(
              label: 'Catalog',
              selected: true,
              onPressed: () {},
            ),
            CarbonHeaderMenuItem(label: 'Docs', onPressed: () {}),
          ],
          globalActions: <Widget>[
            CarbonHeaderGlobalAction(
              icon: CarbonIcons.search,
              label: 'Search',
              onPressed: () {},
            ),
            CarbonHeaderGlobalAction(
              icon: CarbonIcons.notification,
              label: 'Notifications',
              onPressed: () {},
            ),
          ],
        ),
      );
    });

    testWidgets('active actions and an open menu across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'ui_shell_header_active',
        mediaQuery: const MediaQueryData(size: Size(1200, 800)),
        containsText: true,
        size: const Size(640, 120),
        builder: (BuildContext context) => TapRegionSurface(
          child: Overlay.wrap(
            child: Align(
              alignment: Alignment.topLeft,
              child: CarbonHeader(
                menuButton: CarbonHeaderMenuButton(
                  label: 'Close menu',
                  isOpen: true,
                  onPressed: () {},
                ),
                name: const CarbonHeaderName(prefix: 'IBM', name: 'Carbide'),
                navigation: <Widget>[
                  CarbonHeaderMenu(
                    label: 'Products',
                    items: <Widget>[
                      CarbonMenuItem(label: 'Cloud', onPressed: () {}),
                    ],
                  ),
                  CarbonHeaderMenuItem(
                    label: 'Docs',
                    selected: true,
                    onPressed: () {},
                  ),
                ],
                globalActions: <Widget>[
                  CarbonHeaderGlobalAction(
                    icon: CarbonIcons.search,
                    label: 'Search',
                    onPressed: () {},
                  ),
                  CarbonHeaderGlobalAction(
                    icon: CarbonIcons.notification,
                    label: 'Notifications',
                    isActive: true,
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
        afterPump: (WidgetTester tester) async {
          await tester.tap(find.text('Products'));
          await tester.pumpAndSettle();
        },
      );
    });
  });
}
