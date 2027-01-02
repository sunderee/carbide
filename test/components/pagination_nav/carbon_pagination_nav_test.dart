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
import '../../support/popover_surface.dart';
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

/// Applies each requested page, as the page is controlled.
Widget _controlled({
  required int totalItems,
  required int page,
  required List<int> changes,
  int itemsShown = 10,
  bool loop = false,
}) => _host(
  tabTraversal(
    StatefulBuilder(
      builder: (BuildContext context, StateSetter setState) =>
          CarbonPaginationNav(
            totalItems: totalItems,
            page: page,
            itemsShown: itemsShown,
            loop: loop,
            onChange: (int next) {
              changes.add(next);
              setState(() => page = next);
            },
          ),
    ),
  ),
);

/// The bar from left to right, with `…` for an overflow.
String _window(WidgetTester tester) {
  final Finder parts = find.descendant(
    of: find.byType(CarbonPaginationNav),
    matching: find.byWidgetPredicate(
      (Widget w) =>
          w is Text ||
          w is CarbonIcon && w.icon == CarbonIcons.overflowMenuHorizontal,
    ),
  );
  return tester
      .widgetList(parts)
      .map((Widget w) => w is Text ? w.data! : '…')
      .join(' ');
}

CarbonButton _arrow(WidgetTester tester, String label) =>
    tester.widget<CarbonButton>(
      find.byWidgetPredicate(
        (Widget w) => w is CarbonButton && w.label == label,
      ),
    );

final Finder _ellipsis = find.byWidgetPredicate(
  (Widget w) => w is CarbonIcon && w.icon == CarbonIcons.overflowMenuHorizontal,
);

/// The button surface around [content].
Finder _cell(Finder content) =>
    find.ancestor(of: content, matching: find.byType(Container)).first;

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

  group('Carbon geometry', () {
    for (final CarbonPaginationNavSize size in CarbonPaginationNavSize.values) {
      testWidgets('the current-page bar is a centered 16x4px (#536), '
          '${size.name}', (WidgetTester tester) async {
        await tester.pumpWidget(
          _host(
            CarbonPaginationNav(
              totalItems: 5,
              page: 2,
              size: size,
              onChange: (_) {},
            ),
          ),
        );
        final Finder bar = find.byWidgetPredicate(
          (Widget w) =>
              w is ColoredBox &&
              w.color == CarbonThemeData.white.borderInteractive,
        );
        // _mixins.scss `pseudo-underline`: $spacing-05 by $spacing-02.
        expect(tester.getSize(bar), const Size(16, 4));
        expect(
          tester.getRect(bar).bottomCenter,
          tester.getRect(_cell(find.text('3'))).bottomCenter,
        );
      });

      for (final bool disabled in <bool>[false, true]) {
        testWidgets('the ellipsis is horizontal, 4px below the center (#536), '
            '${size.name}, disableOverflow: $disabled', (
          WidgetTester tester,
        ) async {
          await tester.pumpWidget(
            _host(
              CarbonPaginationNav(
                totalItems: 20,
                page: 10,
                itemsShown: 7,
                size: size,
                disableOverflow: disabled,
                onChange: (_) {},
              ),
            ),
          );
          expect(_ellipsis, findsNWidgets(2));
          // `__select-icon` starts at calc(50% - 4px) and is 16px tall.
          final Rect first = tester.getRect(_cell(find.text('1')));
          expect(
            tester.getCenter(_ellipsis.first),
            first.center + Offset(size.height, 4),
          );
        });
      }
    }

    testWidgets('page numbers use body-compact-01 and 4px padding (#606)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonPaginationNav(
            totalItems: 1000000,
            page: 1,
            itemsShown: 5,
            size: CarbonPaginationNavSize.sm,
            onChange: (_) {},
          ),
        ),
      );
      final Finder number = find.text('1000000');
      expect(tester.widget<Text>(number).style!.letterSpacing, 0.16);
      expect(
        tester.getSize(_cell(number)).width,
        moreOrLessEquals(tester.getSize(number).width + 8),
      );
      expect(tester.getSize(_cell(find.text('1'))), const Size(32, 32));
    });
  });

  group('item count (#605)', () {
    /// The number of pages and ellipses between the arrows.
    int shown(WidgetTester tester) =>
        _ellipsis.evaluate().length +
        find
            .descendant(
              of: find.byType(CarbonPaginationNav),
              matching: find.byWidgetPredicate(
                (Widget w) => w is Text && int.tryParse(w.data ?? '') != null,
              ),
            )
            .evaluate()
            .length;

    Future<void> pump(
      WidgetTester tester, {
      required double viewport,
      required CarbonPaginationNavSize size,
      required int itemsShown,
      int page = 0,
    }) => tester.pumpWidget(
      // A new host each time: an Overlay keeps its initial entries.
      KeyedSubtree(
        key: UniqueKey(),
        child: carbideSpecimenHost(
          size: Size(viewport, 400),
          child: CarbonPaginationNav(
            totalItems: 25,
            page: page,
            itemsShown: itemsShown,
            size: size,
            onChange: (_) {},
          ),
        ),
      ),
    );

    for (final (CarbonPaginationNavSize size, int requested, int expected)
        in <(CarbonPaginationNavSize, int, int)>[
          (CarbonPaginationNavSize.lg, 10, 4),
          (CarbonPaginationNavSize.md, 10, 5),
          (CarbonPaginationNavSize.md, 4, 4),
          (CarbonPaginationNavSize.sm, 10, 7),
          (CarbonPaginationNavSize.sm, 5, 5),
        ]) {
      testWidgets('a 320px viewport shows $expected of $requested at '
          '${size.name}', (WidgetTester tester) async {
        for (final int page in <int>[0, 1, 2, 12, 23, 24]) {
          await pump(
            tester,
            viewport: 320,
            size: size,
            itemsShown: requested,
            page: page,
          );
          expect(tester.takeException(), isNull);
          expect(shown(tester), expected, reason: 'page $page');
          expect(find.text('${page + 1}'), findsOneWidget);
        }
      });
    }

    testWidgets('fewer than 4 items fall back to the count of the size', (
      WidgetTester tester,
    ) async {
      for (final (CarbonPaginationNavSize size, int expected)
          in <(CarbonPaginationNavSize, int)>[
            (CarbonPaginationNavSize.lg, 4),
            (CarbonPaginationNavSize.md, 5),
            (CarbonPaginationNavSize.sm, 4),
          ]) {
        await pump(tester, viewport: 1280, size: size, itemsShown: 3);
        expect(shown(tester), expected, reason: size.name);
      }
    });

    testWidgets('a wider viewport shows the requested count', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        viewport: 672,
        size: CarbonPaginationNavSize.lg,
        itemsShown: 10,
      );
      expect(shown(tester), 10);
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

  testWidgets('an arrow has the compact icon tooltip until it is pressed '
      '(#598, #599)', (WidgetTester tester) async {
    int? requested;
    await tester.pumpWidget(
      _host(
        CarbonPaginationNav(
          totalItems: 5,
          page: 0,
          onChange: (int page) => requested = page,
        ),
      ),
    );
    final Finder next = find.byWidgetPredicate(
      (Widget w) => w is CarbonIconButton && w.label == 'Next page',
    );
    final Finder label = find.text('Next page');
    final TestGesture mouse = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(next));
    await tester.pumpAndSettle(const Duration(milliseconds: 150));
    expectIconTooltip(tester, bubble: label, trigger: next);

    // IconButton/index.tsx: leaveDelayMs = 100.
    await mouse.moveTo(Offset.zero);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(label, findsNothing);

    await mouse.moveTo(tester.getCenter(next));
    await tester.pumpAndSettle(const Duration(milliseconds: 150));
    await mouse.down(tester.getCenter(next));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(requested, 1);
    expect(label, findsNothing);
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
      expect(_ellipsis, findsNWidgets(2));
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

  group('current page activation (#610)', () {
    for (final bool loop in <bool>[false, true]) {
      for (final int page in <int>[0, 2, 4]) {
        testWidgets('tapping current page ${page + 1} reports it, '
            'loop: $loop', (WidgetTester tester) async {
          final List<int> changes = <int>[];
          await tester.pumpWidget(
            _controlled(
              totalItems: 5,
              page: page,
              loop: loop,
              changes: changes,
            ),
          );
          await tester.tap(find.text('${page + 1}'));
          await tester.pumpAndSettle();
          expect(changes, <int>[page]);
        });
      }
    }

    testWidgets('loop wraps the next arrow at the last page', (
      WidgetTester tester,
    ) async {
      final List<int> changes = <int>[];
      await tester.pumpWidget(
        _controlled(totalItems: 5, page: 4, loop: true, changes: changes),
      );
      _arrow(tester, 'Next page').onPressed!();
      expect(changes, <int>[0]);
    });
  });

  group('visible window (#611)', () {
    testWidgets('a visible page stays under the pointer', (
      WidgetTester tester,
    ) async {
      final List<int> changes = <int>[];
      await tester.pumpWidget(
        _controlled(totalItems: 20, page: 10, itemsShown: 7, changes: changes),
      );
      expect(_window(tester), '1 … 10 11 12 … 20');
      final Offset twelve = tester.getCenter(find.text('12'));
      await tester.tapAt(twelve);
      await tester.pumpAndSettle();
      expect(_window(tester), '1 … 10 11 12 … 20');
      await tester.tapAt(twelve);
      await tester.tap(find.text('10'));
      await tester.tap(find.text('20'));
      await tester.pumpAndSettle();
      expect(changes, <int>[11, 11, 9, 19]);
      expect(_window(tester), '1 … 10 11 12 … 20');
    });

    testWidgets('a hidden page moves the window in its direction', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _controlled(totalItems: 20, page: 10, itemsShown: 7, changes: <int>[]),
      );
      Future<void> press(String arrow) async {
        _arrow(tester, arrow).onPressed!();
        await tester.pumpAndSettle();
      }

      await press('Next page');
      expect(_window(tester), '1 … 10 11 12 … 20');
      await press('Next page');
      expect(_window(tester), '1 … 11 12 13 … 20');
      await press('Previous page');
      await press('Previous page');
      expect(_window(tester), '1 … 11 12 13 … 20');
      await press('Previous page');
      expect(_window(tester), '1 … 10 11 12 … 20');
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();
      expect(_window(tester), '1 2 3 4 5 … 20');
    });

    testWidgets('a new total or item count centers the window again', (
      WidgetTester tester,
    ) async {
      late StateSetter update;
      int total = 20;
      int shown = 7;
      int page = 10;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              update = setState;
              return CarbonPaginationNav(
                totalItems: total,
                page: page,
                itemsShown: shown,
                onChange: (_) {},
              );
            },
          ),
        ),
      );
      update(() => page = 11);
      await tester.pump();
      expect(_window(tester), '1 … 10 11 12 … 20');
      update(() => total = 30);
      await tester.pump();
      expect(_window(tester), '1 … 11 12 13 … 30');
      update(() => shown = 5);
      await tester.pump();
      expect(_window(tester), '1 … 12 … 30');
    });

    for (final int shown in <int>[4, 5, 6, 7]) {
      testWidgets('every page change keeps the current page visible and the '
          'count at $shown', (WidgetTester tester) async {
        late StateSetter update;
        int page = 0;
        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                update = setState;
                return CarbonPaginationNav(
                  totalItems: 9,
                  page: page,
                  itemsShown: shown,
                  onChange: (_) {},
                );
              },
            ),
          ),
        );
        for (int from = 0; from < 9; from++) {
          for (int to = 0; to < 9; to++) {
            update(() => page = from);
            await tester.pump();
            final List<String> before = _window(tester).split(' ');
            update(() => page = to);
            await tester.pump();
            final List<String> after = _window(tester).split(' ');
            final String reason = '$from to $to: $before, $after';
            expect(after, contains('${to + 1}'), reason: reason);
            expect(after, hasLength(shown), reason: reason);
            if (to > 0 && before.contains('${to + 1}')) {
              expect(after, before, reason: reason);
            }
          }
        }
      });
    }

    for (final LogicalKeyboardKey key in <LogicalKeyboardKey>[
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.space,
    ]) {
      testWidgets('${key.keyLabel} keeps focus on the activated page', (
        WidgetTester tester,
      ) async {
        final List<int> changes = <int>[];
        await tester.pumpWidget(
          _controlled(
            totalItems: 20,
            page: 10,
            itemsShown: 7,
            changes: changes,
          ),
        );
        focusNodeOf(tester, find.text('12')).requestFocus();
        await tester.pumpAndSettle();
        await pressKey(tester, key);
        await pressKey(tester, key);
        expect(changes, <int>[11, 11]);
        expect(focusNodeOf(tester, find.text('12')).hasPrimaryFocus, isTrue);
      });
    }

    testWidgets('focus stays on its page when the window moves', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _controlled(totalItems: 20, page: 11, itemsShown: 7, changes: <int>[]),
      );
      expect(_window(tester), '1 … 11 12 13 … 20');
      focusNodeOf(tester, find.text('13')).requestFocus();
      await tester.pumpAndSettle();
      _arrow(tester, 'Next page').onPressed!();
      _arrow(tester, 'Next page').onPressed!();
      await tester.pump();
      _arrow(tester, 'Next page').onPressed!();
      await tester.pumpAndSettle();
      expect(_window(tester), '1 … 12 13 14 … 20');
      expect(focusNodeOf(tester, find.text('13')).hasPrimaryFocus, isTrue);
    });
  });

  group('focus after an overflow choice (#612)', () {
    for (final (bool front, int expected) in <(bool, int)>[
      (true, 1),
      (false, 18),
    ]) {
      testWidgets('page ${expected + 1} takes focus from the '
          '${front ? 'front' : 'back'} overflow it removes', (
        WidgetTester tester,
      ) async {
        final List<int> changes = <int>[];
        await tester.pumpWidget(
          _controlled(
            totalItems: 20,
            page: 10,
            itemsShown: 7,
            changes: changes,
          ),
        );
        final Finder trigger = front ? _ellipsis.first : _ellipsis.last;
        focusNodeOf(tester, trigger).requestFocus();
        await tester.pumpAndSettle();
        await pressKey(tester, LogicalKeyboardKey.enter);
        await pressKey(
          tester,
          front ? LogicalKeyboardKey.home : LogicalKeyboardKey.end,
        );
        await pressKey(tester, LogicalKeyboardKey.enter);
        expect(changes, <int>[expected]);
        expect(_ellipsis, findsOneWidget);
        final Finder page = find.text('${expected + 1}');
        expect(focusNodeOf(tester, page).hasPrimaryFocus, isTrue);
        // Tab continues from there.
        await pressKey(tester, LogicalKeyboardKey.tab);
        final Finder next = find.text('${expected + 2}');
        expect(focusNodeOf(tester, next).hasPrimaryFocus, isTrue);
      });
    }

    testWidgets('an overflow that stays keeps focus', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _controlled(totalItems: 20, page: 0, itemsShown: 7, changes: <int>[]),
      );
      focusNodeOf(tester, _ellipsis).requestFocus();
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.enter);
      await pressKey(tester, LogicalKeyboardKey.arrowDown);
      await pressKey(tester, LogicalKeyboardKey.arrowDown);
      await pressKey(tester, LogicalKeyboardKey.arrowDown);
      await pressKey(tester, LogicalKeyboardKey.enter);
      expect(_window(tester), '1 … 7 8 9 … 20');
      expect(focusNodeOf(tester, _ellipsis.last).hasPrimaryFocus, isTrue);
    });

    testWidgets('a wider viewport that removes the overflow moves focus', (
      WidgetTester tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MediaQuery.fromView(
          view: tester.view,
          child: _controlled(totalItems: 6, page: 0, changes: <int>[]),
        ),
      );
      focusNodeOf(tester, _ellipsis).requestFocus();
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(800, 640);
      await tester.pumpAndSettle();
      expect(_window(tester), '1 2 3 4 5 6');
      expect(focusNodeOf(tester, find.text('1')).hasPrimaryFocus, isTrue);
    });

    testWidgets('a page change does not take focus from elsewhere', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _controlled(totalItems: 20, page: 10, itemsShown: 7, changes: <int>[]),
      );
      await tester.pumpAndSettle();
      final FocusNode? before = FocusManager.instance.primaryFocus;
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();
      expect(_ellipsis, findsOneWidget);
      expect(FocusManager.instance.primaryFocus, same(before));
    });
  });

  group('keyboard', () {
    final Finder more = find.byWidgetPredicate(
      (Widget w) =>
          w is CarbonIcon && w.icon == CarbonIcons.overflowMenuHorizontal,
    );

    testWidgets('Tab walks the pages; Enter and Space activate them', (
      WidgetTester tester,
    ) async {
      final List<int> changes = <int>[];
      await tester.pumpWidget(
        _controlled(totalItems: 3, page: 0, changes: changes),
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
        _controlled(totalItems: 5, page: 0, changes: changes),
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
        _controlled(totalItems: 20, page: 10, itemsShown: 7, changes: changes),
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
        _controlled(totalItems: 20, page: 10, itemsShown: 7, changes: changes),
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

    testWidgets('a semantic tap opens the page and moves the active name', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<int> changes = <int>[];
      int page = 0;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) =>
                CarbonPaginationNav(
                  totalItems: 5,
                  page: page,
                  onChange: (int next) {
                    changes.add(next);
                    setState(() => page = next);
                  },
                ),
          ),
        ),
      );
      expect(find.semantics.byLabel('Active, Page 1'), findsOne);

      tester.semantics.tap(find.semantics.byLabel('Page 4'));
      await tester.pumpAndSettle();

      expect(changes, <int>[3]);
      expect(find.semantics.byLabel('Active, Page 4'), findsOne);
      expect(find.semantics.byLabel('Page 1'), findsOne);
      expect(find.semantics.byLabel('Active, Page 1'), findsNothing);
      handle.dispose();
    });
  });

  group('announcements and overflow state', () {
    testWidgets('a page change is announced, the first page is not (#607)', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      int page = 0;
      late StateSetter update;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              update = setState;
              return CarbonPaginationNav(
                totalItems: 5,
                page: page,
                onChange: (_) {},
              );
            },
          ),
        ),
      );
      bool live(String label) => tester
          .getSemantics(find.bySemanticsLabel(label))
          .flagsCollection
          .isLiveRegion;

      expect(live('Page 1 of 5'), isFalse);
      update(() {});
      await tester.pump();
      expect(live('Page 1 of 5'), isFalse);
      update(() => page = 1);
      await tester.pump();
      expect(live('Page 2 of 5'), isTrue);
      handle.dispose();
    });

    testWidgets('the overflow trigger exposes whether it is open (#608)', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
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
      Matcher trigger({required bool open}) => isSemantics(
        label: 'More pages',
        isButton: true,
        hasTapAction: true,
        hasExpandedState: true,
        isExpanded: open,
      );
      Color? background() =>
          (tester.widget<Container>(_cell(_ellipsis)).decoration!
                  as BoxDecoration)
              .color;
      final Finder more = find.bySemanticsLabel('More pages');
      expect(tester.getSemantics(more), trigger(open: false));
      tester.semantics.tap(find.semantics.byLabel('More pages'));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(more), trigger(open: true));
      expect(background(), CarbonThemeData.white.backgroundSelected);
      handle.dispose();
    });

    testWidgets('a static ellipsis is a named, disabled control', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonPaginationNav(
            totalItems: 20,
            page: 0,
            itemsShown: 7,
            disableOverflow: true,
            onChange: (_) {},
          ),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('More pages')),
        isSemantics(
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
        ),
      );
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
      testWidgets('pages sit between previous and next, named and tappable, '
          '${direction.name}', (tester) async {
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
          'Page 1',
          'Active, Page 2',
          'Page 3',
          'Page 4',
          'Next page',
        ]);
        final List<SemanticsNode> pages = tester.semantics
            .simulatedAccessibilityTraversal()
            .where((node) => RegExp(r'Page \d$').hasMatch(node.label))
            .toList();
        expect(pages.map((node) => node.flagsCollection.isSelected), <Tristate>[
          Tristate.isFalse,
          Tristate.isTrue,
          Tristate.isFalse,
          Tristate.isFalse,
        ], reason: 'The second of four pages is current.');
        for (final SemanticsNode node in pages) {
          expect(
            node,
            isSemantics(isButton: true, isFocusable: true, hasTapAction: true),
          );
        }
        handle.dispose();
      });
    }
  });
}
