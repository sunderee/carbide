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

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/overlay_entries.dart';
import '../../support/specimens.dart';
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

CarbonButton _arrow(WidgetTester tester, String label) =>
    tester.widget<CarbonButton>(
      find.byWidgetPredicate(
        (Widget w) => w is CarbonButton && w.label == label,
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

  group('layout / spec-lock', () {
    testWidgets('renders every page when they fit, no overflow', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(CarbonPaginationNav(totalItems: 5, page: 0, onChange: (_) {})),
      );
      for (final String n in <String>['1', '2', '3', '4', '5']) {
        expect(find.text(n), findsOneWidget);
      }
      expect(find.byType(CarbonOverflowMenu), findsNothing);
    });

    testWidgets('page buttons take the size height', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonPaginationNav(
            totalItems: 3,
            page: 0,
            size: CarbonPaginationNavSize.md,
            onChange: (_) {},
          ),
        ),
      );
      final Size box = tester.getSize(
        find
            .ancestor(of: find.text('2'), matching: find.byType(Container))
            .first,
      );
      expect(box.height, 40);
      expect(box.width, greaterThanOrEqualTo(40));
    });

    testWidgets('the active page is bold', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(CarbonPaginationNav(totalItems: 5, page: 2, onChange: (_) {})),
      );
      expect(
        tester.widget<Text>(find.text('3')).style!.fontWeight,
        FontWeight.w600,
      );
      expect(
        tester.widget<Text>(find.text('1')).style!.fontWeight,
        FontWeight.w400,
      );
    });
  });

  group('navigation', () {
    testWidgets('tapping a page reports its index', (
      WidgetTester tester,
    ) async {
      int? changed;
      await tester.pumpWidget(
        _host(
          CarbonPaginationNav(
            totalItems: 5,
            page: 0,
            onChange: (int p) => changed = p,
          ),
        ),
      );
      await tester.tap(find.text('4'));
      await tester.pumpAndSettle();
      expect(changed, 3);
    });

    testWidgets('arrows are bounded without loop', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(CarbonPaginationNav(totalItems: 5, page: 0, onChange: (_) {})),
      );
      expect(_arrow(tester, 'Previous page').onPressed, isNull);
      expect(_arrow(tester, 'Next page').onPressed, isNotNull);
    });

    testWidgets('next advances the page', (WidgetTester tester) async {
      int? changed;
      await tester.pumpWidget(
        _host(
          CarbonPaginationNav(
            totalItems: 5,
            page: 1,
            onChange: (int p) => changed = p,
          ),
        ),
      );
      _arrow(tester, 'Next page').onPressed!();
      expect(changed, 2);
    });

    testWidgets('loop wraps the previous arrow at the first page', (
      WidgetTester tester,
    ) async {
      int? changed;
      await tester.pumpWidget(
        _host(
          CarbonPaginationNav(
            totalItems: 5,
            page: 0,
            loop: true,
            onChange: (int p) => changed = p,
          ),
        ),
      );
      final CarbonButton prev = _arrow(tester, 'Previous page');
      expect(prev.onPressed, isNotNull);
      prev.onPressed!();
      expect(changed, 4);
    });

    testWidgets('hovering a page button fills backgroundHover', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(CarbonPaginationNav(totalItems: 5, page: 0, onChange: (_) {})),
      );
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: tester.getCenter(find.text('2')));
      await tester.pumpAndSettle();
      final Container box = tester.widget<Container>(
        find
            .ancestor(of: find.text('2'), matching: find.byType(Container))
            .first,
      );
      expect(
        (box.decoration! as BoxDecoration).color,
        CarbonThemeData.white.backgroundHover,
      );
    });
  });

  group('truncation', () {
    testWidgets('collapses the middle into overflow menus', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonPaginationNav(
            totalItems: 20,
            page: 10,
            itemsShown: 7,
            onChange: (_) {},
          ),
        ),
      );
      // First and last pages are always shown.
      expect(find.text('1'), findsOneWidget);
      expect(find.text('20'), findsOneWidget);
      // At least one overflow menu is rendered.
      expect(find.byType(CarbonOverflowMenu), findsWidgets);
    });

    testWidgets('start-anchored window collapses only the back', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonPaginationNav(
            totalItems: 20,
            page: 0,
            itemsShown: 7,
            onChange: (_) {},
          ),
        ),
      );
      // The front cut is negative and folds into the back cut: 1..5 stay.
      for (final String n in <String>['1', '2', '3', '4', '5', '20']) {
        expect(find.text(n), findsOneWidget);
      }
      expect(find.byType(CarbonOverflowMenu), findsOneWidget);
    });

    testWidgets('end-anchored window collapses only the front', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonPaginationNav(
            totalItems: 20,
            page: 19,
            itemsShown: 7,
            onChange: (_) {},
          ),
        ),
      );
      // The back cut is negative and folds into the front cut: 16..20 stay.
      for (final String n in <String>['1', '16', '17', '18', '19', '20']) {
        expect(find.text(n), findsOneWidget);
      }
      expect(find.byType(CarbonOverflowMenu), findsOneWidget);
    });

    testWidgets('disableOverflow renders static ellipses instead of menus', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonPaginationNav(
            totalItems: 20,
            page: 10,
            itemsShown: 7,
            disableOverflow: true,
            onChange: (_) {},
          ),
        ),
      );
      expect(find.text('…'), findsNWidgets(2));
      expect(find.byType(CarbonOverflowMenu), findsNothing);
    });

    testWidgets('an overflow menu item navigates to its page', (
      WidgetTester tester,
    ) async {
      int? changed;
      await tester.pumpWidget(
        _host(
          CarbonPaginationNav(
            totalItems: 20,
            page: 10,
            itemsShown: 7,
            onChange: (int p) => changed = p,
          ),
        ),
      );
      await tester.tap(find.byType(CarbonOverflowMenu).first);
      await tester.pumpAndSettle();
      // The front menu lists the hidden pages 2..9.
      await tester.tap(find.text('2'));
      await tester.pumpAndSettle();
      expect(changed, 1);
    });
  });

  group('keyboard', () {
    // The page is controlled, so a stateful host applies each change.
    Widget controlled({
      required int totalItems,
      required int page,
      required List<int> changes,
      int itemsShown = 10,
    }) => _host(
      tabTraversal(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) =>
              CarbonPaginationNav(
                totalItems: totalItems,
                page: page,
                itemsShown: itemsShown,
                onChange: (int next) {
                  changes.add(next);
                  setState(() => page = next);
                },
              ),
        ),
      ),
    );

    final Finder more = find.byWidgetPredicate(
      (Widget w) =>
          w is CarbonIcon && w.icon == CarbonIcons.overflowMenuVertical,
    );

    testWidgets('Tab walks the pages; Enter and Space activate them', (
      WidgetTester tester,
    ) async {
      final List<int> changes = <int>[];
      await tester.pumpWidget(
        controlled(totalItems: 3, page: 0, changes: changes),
      );
      await tester.pumpAndSettle();
      // The previous arrow is disabled on the first page, so Tab skips it.
      await pressKey(tester, LogicalKeyboardKey.tab);
      expect(focusNodeOf(tester, find.text('1')).hasPrimaryFocus, isTrue);
      await pressKey(tester, LogicalKeyboardKey.tab);
      expect(focusNodeOf(tester, find.text('2')).hasPrimaryFocus, isTrue);
      await pressKey(tester, LogicalKeyboardKey.enter);
      expect(changes, <int>[1]);
      expect(focusNodeOf(tester, find.text('2')).hasPrimaryFocus, isTrue);
      await pressKey(tester, LogicalKeyboardKey.tab);
      await pressKey(tester, LogicalKeyboardKey.space);
      expect(changes, <int>[1, 2]);
    });

    testWidgets('Enter on the next arrow advances and keeps focus', (
      WidgetTester tester,
    ) async {
      final List<int> changes = <int>[];
      await tester.pumpWidget(
        controlled(totalItems: 5, page: 0, changes: changes),
      );
      final FocusNode next = focusNodeOf(
        tester,
        find.byWidgetPredicate(
          (Widget w) => w is CarbonIcon && w.icon == CarbonIcons.caretRight,
        ),
      )..requestFocus();
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.enter);
      await pressKey(tester, LogicalKeyboardKey.enter);
      expect(changes, <int>[1, 2]);
      expect(next.hasPrimaryFocus, isTrue);
    });

    testWidgets('an overflow page chosen by keyboard returns focus', (
      WidgetTester tester,
    ) async {
      final List<int> changes = <int>[];
      await tester.pumpWidget(
        controlled(totalItems: 20, page: 10, itemsShown: 7, changes: changes),
      );
      focusNodeOf(tester, more.first).requestFocus();
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.enter);
      expect(focusNodeOf(tester, find.text('2')).hasPrimaryFocus, isTrue);
      // The front menu lists the hidden pages 2..9; End is page 9.
      await pressKey(tester, LogicalKeyboardKey.end);
      await pressKey(tester, LogicalKeyboardKey.enter);
      expect(changes, <int>[8]);
      expect(find.byType(CarbonMenu), findsNothing);
      expect(focusNodeOf(tester, more.first).hasPrimaryFocus, isTrue);
    });

    testWidgets('Escape closes the overflow menu and returns focus', (
      WidgetTester tester,
    ) async {
      final List<int> changes = <int>[];
      await tester.pumpWidget(
        controlled(totalItems: 20, page: 10, itemsShown: 7, changes: changes),
      );
      focusNodeOf(tester, more.last).requestFocus();
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.space);
      expect(find.byType(CarbonMenu), findsOneWidget);
      await pressKey(tester, LogicalKeyboardKey.arrowDown);
      await pressKey(tester, LogicalKeyboardKey.escape);
      expect(find.byType(CarbonMenu), findsNothing);
      expect(focusNodeOf(tester, more.last).hasPrimaryFocus, isTrue);
      expect(changes, isEmpty);
    });
  });

  group('semantics', () {
    testWidgets('exposes the current page', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(CarbonPaginationNav(totalItems: 5, page: 2, onChange: (_) {})),
      );
      expect(find.bySemanticsLabel('Page 3 of 5'), findsOneWidget);
      handle.dispose();
    });
  });

  group('a11y (#226)', () {
    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      // Default size is lg (48px, `_pagination-nav.scss` layout default
      // 'lg' and $button-direction-size: $spacing-09), so the 48dp gate
      // stays fully on. A middle page keeps both arrows enabled.
      await tester.pumpWidget(
        _host(CarbonPaginationNav(totalItems: 5, page: 2, onChange: (_) {})),
      );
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

    testWidgets('full range', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'pagination_nav_full',
        containsText: true,
        size: const Size(420, 80),
        builder: (BuildContext context) => overlaid(
          CarbonPaginationNav(totalItems: 5, page: 2, onChange: (_) {}),
        ),
      );
    });

    testWidgets('truncated', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'pagination_nav_truncated',
        containsText: true,
        size: const Size(480, 80),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => overlaid(
          CarbonPaginationNav(
            totalItems: 20,
            page: 10,
            itemsShown: 7,
            onChange: (_) {},
          ),
        ),
      );
    });
  });

  group('reading order', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets(
        'previous precedes the pages, and next follows them, ${direction.name}',
        (tester) async {
          final SemanticsHandle handle = tester.ensureSemantics();
          await tester.pumpWidget(
            carbideSpecimenHost(
              direction: direction,
              child: CarbonPaginationNav(
                totalItems: 4,
                page: 1,
                onChange: (_) {},
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(traversalLabels(tester), <String>[
            'Page 2 of 4',
            'Previous page',
            'Next page',
          ]);
          final List<SemanticsNode> nodes = tester.semantics
              .simulatedAccessibilityTraversal()
              .toList();
          int indexOf(String label) =>
              nodes.indexWhere((node) => node.label == label);
          expect(
            nodes
                .sublist(indexOf('Previous page') + 1, indexOf('Next page'))
                .map((node) => node.flagsCollection.isSelected)
                .where((selected) => selected != Tristate.none),
            <Tristate>[
              Tristate.isFalse,
              Tristate.isTrue,
              Tristate.isFalse,
              Tristate.isFalse,
            ],
            reason: 'The second of four pages is current.',
          );
          handle.dispose();
        },
      );

      testWidgets(
        'each page is announced by its number, ${direction.name}',
        (tester) async {
          final SemanticsHandle handle = tester.ensureSemantics();
          await tester.pumpWidget(
            carbideSpecimenHost(
              direction: direction,
              child: CarbonPaginationNav(
                totalItems: 4,
                page: 1,
                onChange: (_) {},
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(traversalLabels(tester), <String>[
            'Page 2 of 4',
            'Previous page',
            '1',
            '2',
            '3',
            '4',
            'Next page',
          ]);
          handle.dispose();
        },
        // Known defect: page buttons have neither a label nor a tap action in
        // semantics. Carbon names each button by its number
        // (PaginationNav.tsx, v11.123.0).
        skip: true,
      );
    }
  });
}
