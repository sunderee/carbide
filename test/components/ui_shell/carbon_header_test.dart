// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/golden.dart';
import '../../support/overlay_entries.dart';

/// CarbonHeaderMenu's dropdown needs an Overlay + TapRegionSurface + backdrop.
Widget _host(Widget child) => Directionality(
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

    testWidgets('selected nav item has the 2px interactive underline', (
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
      expect(border.bottom.width, 2);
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
        moreOrLessEquals(32),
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
      Color background() => tester
          .widget<ColoredBox>(
            find.descendant(of: action, matching: find.byType(ColoredBox)),
          )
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
      expect(tester.widget<Text>(label).style!.color, theme.focus);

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
  });
}
