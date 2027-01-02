// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

// Tooltips on truncated node labels (#468). Behavior source: Carbon v11.123.0
// (472442bb88ab) react/src/components/TreeView/TreeNode.tsx `useEllipsisCheck`
// and `renderLabelText`; row focus follows web-components tree-node.ts.

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/overlay_entries.dart';
import '../../support/popover_surface.dart';

const String _long = 'Application development and integration solutions';
const String _otherLong = 'Business process automation and process mapping';
const String _short = 'src';

const List<CarbonTreeNode> _nodes = <CarbonTreeNode>[
  CarbonTreeNode(id: 'long', label: _long),
  CarbonTreeNode(id: 'other', label: _otherLong),
  CarbonTreeNode(id: 'short', label: _short),
];

/// Rebuilds the same tree with new surroundings, without remounting it.
class _Settings {
  const _Settings({
    this.width = 200,
    this.scale = 1,
    this.direction = TextDirection.ltr,
    this.reducedMotion = false,
  });

  final double width;
  final double scale;
  final TextDirection direction;
  final bool reducedMotion;
}

Future<ValueNotifier<_Settings>> _pump(
  WidgetTester tester, {
  _Settings settings = const _Settings(),
  List<CarbonTreeNode> nodes = _nodes,
  bool virtualized = false,
  double viewportHeight = 160,
  ScrollController? scrollController,
  ValueChanged<Object>? onSelect,
  KeyEventResult Function(KeyEvent)? onOuterKey,
}) async {
  final ValueNotifier<_Settings> notifier = ValueNotifier<_Settings>(settings);
  addTearDown(notifier.dispose);
  await tester.pumpWidget(
    ValueListenableBuilder<_Settings>(
      valueListenable: notifier,
      builder: (_, _Settings value, Widget? overlay) => Directionality(
        textDirection: value.direction,
        child: MediaQuery(
          data: MediaQueryData(
            textScaler: TextScaler.linear(value.scale),
            disableAnimations: value.reducedMotion,
          ),
          child: CarbonTheme(data: CarbonThemeData.white, child: overlay!),
        ),
      ),
      child: Overlay(
        initialEntries: <OverlayEntry>[
          managedOverlayEntry(
            builder: (_) => Align(
              alignment: Alignment.topCenter,
              child: ValueListenableBuilder<_Settings>(
                valueListenable: notifier,
                builder: (_, _Settings value, _) => SizedBox(
                  width: value.width,
                  child: Focus(
                    canRequestFocus: false,
                    onKeyEvent: (_, KeyEvent event) =>
                        onOuterKey?.call(event) ?? KeyEventResult.ignored,
                    child: CarbonTreeView(
                      label: 'Files',
                      nodes: nodes,
                      virtualized: virtualized,
                      viewportHeight: viewportHeight,
                      scrollController: scrollController,
                      onSelect: onSelect,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
  return notifier;
}

Finder _tooltip(String label) => find.byWidgetPredicate(
  (Widget widget) => widget is CarbonTooltip && widget.label == label,
);

/// The label inside its row, which has one line; the bubble wraps.
Finder _label(String label) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is Text && widget.data == label && widget.maxLines == 1,
);

Finder _bubble(String label) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is Text && widget.data == label && widget.maxLines == null,
);

FocusNode _rowFocus(WidgetTester tester, String label) => tester
    .widgetList<Focus>(
      find.ancestor(of: _label(label), matching: find.byType(Focus)),
    )
    .map((Focus focus) => focus.focusNode)
    .whereType<FocusNode>()
    .first;

Future<void> _focus(WidgetTester tester, String label) async {
  _rowFocus(tester, label).requestFocus();
  await tester.pumpAndSettle();
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<TestGesture> _mouse(WidgetTester tester) async {
  final TestGesture mouse = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await mouse.addPointer(location: const Offset(780, 580));
  addTearDown(mouse.removePointer);
  await tester.pump();
  return mouse;
}

Future<void> _hover(WidgetTester tester, TestGesture mouse, Offset to) async {
  await mouse.moveTo(to);
  await tester.pump(const Duration(milliseconds: 120));
  await tester.pumpAndSettle();
}

/// The narrowest tree in which a root leaf labelled [label] still fits.
double _fittingWidth(String label) {
  final TextPainter painter = TextPainter(
    text: TextSpan(text: label, style: CarbonTypeStyles.bodyCompact01),
    textDirection: TextDirection.ltr,
  )..layout();
  // 2.5rem leaf indent, 4px label inset and 16px trailing padding.
  final double width = painter.width.ceilToDouble() + 40 + 4 + 16;
  painter.dispose();
  return width;
}

List<SemanticsData> _named(WidgetTester tester, String text) {
  final List<SemanticsData> found = <SemanticsData>[];
  void visit(SemanticsNode node) {
    final SemanticsData data = node.getSemanticsData();
    if ('${data.label}${data.tooltip}${data.hint}${data.value}'.contains(
      text,
    )) {
      found.add(data);
    }
    node.visitChildren((SemanticsNode child) {
      visit(child);
      return true;
    });
  }

  visit(
    tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('trigger', () {
    for (final bool virtualized in <bool>[false, true]) {
      for (final TextDirection direction in TextDirection.values) {
        final String variant =
            '${virtualized ? 'virtualized' : 'eager'} ${direction.name}';

        testWidgets('hovering a truncated label shows it in full ($variant)', (
          WidgetTester tester,
        ) async {
          await _pump(
            tester,
            settings: _Settings(direction: direction),
            virtualized: virtualized,
          );
          final TestGesture mouse = await _mouse(tester);
          final Rect label = tester.getRect(_label(_long));

          // The indent belongs to the row, not to the label.
          await _hover(
            tester,
            mouse,
            Offset(
              direction == TextDirection.ltr
                  ? label.left - 20
                  : label.right + 20,
              label.center.dy,
            ),
          );
          expect(_bubble(_long), findsNothing);

          await _hover(tester, mouse, label.center);
          expect(_bubble(_long), findsOneWidget);
          expect(tester.getRect(_bubble(_long)).top, greaterThan(label.bottom));

          await mouse.moveTo(const Offset(780, 580));
          await tester.pump(const Duration(milliseconds: 120));
          await tester.pumpAndSettle();
          expect(_bubble(_long), findsNothing);
        });

        testWidgets('roving focus moves the tooltip ($variant)', (
          WidgetTester tester,
        ) async {
          await _pump(
            tester,
            settings: _Settings(direction: direction),
            virtualized: virtualized,
          );
          await _focus(tester, _long);
          expect(_bubble(_long), findsOneWidget);

          await _press(tester, LogicalKeyboardKey.arrowDown);
          expect(_bubble(_long), findsNothing);
          expect(_bubble(_otherLong), findsOneWidget);

          await _press(tester, LogicalKeyboardKey.arrowDown);
          expect(find.byType(CarbonTooltip), findsNWidgets(2));
          expect(_bubble(_otherLong), findsNothing);
          expect(_bubble(_short), findsNothing);
        });
      }
    }

    testWidgets('the tooltip sits below without auto-align', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      final CarbonTooltip tooltip = tester.widget(_tooltip(_long));
      expect(tooltip.align, CarbonPopoverAlignment.bottom);
      expect(tooltip.autoAlign, isFalse);
      // _treeview.scss keeps 1rem padding in the compact icon tooltip.
      expect(tooltip.padding, const EdgeInsets.all(16));
      await _focus(tester, _long);
      final Rect surface = tester.getRect(popoverSurface(_bubble(_long)));
      final Rect text = tester.getRect(_bubble(_long));
      expect(text.top - surface.top, 16);
      expect(
        gapBetween(surface, tester.getRect(_tooltip(_long))),
        closeTo(8, 0.01),
      );
      expect(
        tester.widget<Text>(_bubble(_long)).style?.height,
        CarbonTypeStyles.bodyCompact01.height,
      );
    });

    testWidgets('a fitting label has no tooltip', (WidgetTester tester) async {
      await _pump(tester);
      expect(_tooltip(_short), findsNothing);
      final TestGesture mouse = await _mouse(tester);
      await _hover(tester, mouse, tester.getCenter(_label(_short)));
      expect(_bubble(_short), findsNothing);
      await _focus(tester, _short);
      expect(_bubble(_short), findsNothing);
    });

    testWidgets('clicking a row does not open the tooltip', (
      WidgetTester tester,
    ) async {
      Object? selected;
      await _pump(tester, onSelect: (Object id) => selected = id);
      final Rect label = tester.getRect(_label(_long));
      final Offset indent = Offset(label.left - 20, label.center.dy);
      await tester.tapAt(indent, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(selected, 'long');
      expect(_rowFocus(tester, _long).hasPrimaryFocus, isTrue);
      expect(_bubble(_long), findsNothing);

      // Keyboard focus still opens it afterwards.
      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(_bubble(_otherLong), findsOneWidget);
      await _press(tester, LogicalKeyboardKey.arrowUp);
      expect(_bubble(_long), findsOneWidget);
    });

    testWidgets('a disabled truncated label still explains itself on hover', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        nodes: const <CarbonTreeNode>[
          CarbonTreeNode(id: 'long', label: _long, disabled: true),
        ],
      );
      final TestGesture mouse = await _mouse(tester);
      await _hover(tester, mouse, tester.getCenter(_label(_long)));
      expect(_bubble(_long), findsOneWidget);
    });
  });

  group('Escape', () {
    testWidgets('hides the focused tooltip before reaching an ancestor', (
      WidgetTester tester,
    ) async {
      int outer = 0;
      await _pump(
        tester,
        onOuterKey: (KeyEvent event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            outer++;
          }
          return KeyEventResult.ignored;
        },
      );
      await _focus(tester, _long);
      await _press(tester, LogicalKeyboardKey.escape);
      expect(_bubble(_long), findsNothing);
      expect(_rowFocus(tester, _long).hasPrimaryFocus, isTrue);
      expect(outer, 0);

      await _press(tester, LogicalKeyboardKey.escape);
      expect(outer, 1);

      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(_bubble(_otherLong), findsOneWidget);
      await _press(tester, LogicalKeyboardKey.arrowUp);
      expect(_bubble(_long), findsOneWidget);
    });

    testWidgets('hides a hovered tooltip while another row has focus', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      await _focus(tester, _short);
      final TestGesture mouse = await _mouse(tester);
      await _hover(tester, mouse, tester.getCenter(_label(_long)));
      expect(_bubble(_long), findsOneWidget);
      await _press(tester, LogicalKeyboardKey.escape);
      expect(_bubble(_long), findsNothing);
    });
  });

  group('truncation updates', () {
    for (final bool virtualized in <bool>[false, true]) {
      final String variant = virtualized ? 'virtualized' : 'eager';

      testWidgets('widening removes the trigger ($variant)', (
        WidgetTester tester,
      ) async {
        final double fitting = _fittingWidth(_long);
        final ValueNotifier<_Settings> settings = await _pump(
          tester,
          settings: _Settings(width: fitting - 4),
          nodes: const <CarbonTreeNode>[
            CarbonTreeNode(id: 'long', label: _long),
          ],
          virtualized: virtualized,
        );
        await _focus(tester, _long);
        expect(_bubble(_long), findsOneWidget);

        settings.value = _Settings(width: fitting);
        await tester.pumpAndSettle();
        expect(find.byType(CarbonTooltip), findsNothing);
        expect(_bubble(_long), findsNothing);
        expect(_rowFocus(tester, _long).hasPrimaryFocus, isTrue);

        settings.value = _Settings(width: fitting - 4);
        await tester.pumpAndSettle();
        expect(_bubble(_long), findsOneWidget);
      });

      for (final double scale in <double>[1.3, 2.0]) {
        testWidgets('$scale× text truncates a fitting label ($variant)', (
          WidgetTester tester,
        ) async {
          final double fitting = _fittingWidth(_long);
          final ValueNotifier<_Settings> settings = await _pump(
            tester,
            settings: _Settings(width: fitting),
            nodes: const <CarbonTreeNode>[
              CarbonTreeNode(id: 'long', label: _long),
            ],
            virtualized: virtualized,
          );
          expect(find.byType(CarbonTooltip), findsNothing);

          settings.value = _Settings(width: fitting, scale: scale);
          await tester.pumpAndSettle();
          expect(_tooltip(_long), findsOneWidget);
          await _focus(tester, _long);
          expect(_bubble(_long), findsOneWidget);
          expect(tester.takeException(), isNull);

          settings.value = _Settings(width: fitting);
          await tester.pumpAndSettle();
          expect(find.byType(CarbonTooltip), findsNothing);
        });
      }
    }

    testWidgets('a renamed label is checked again', (
      WidgetTester tester,
    ) async {
      Widget tree(String label) => Directionality(
        textDirection: TextDirection.ltr,
        child: CarbonTheme(
          data: CarbonThemeData.white,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              child: CarbonTreeView(
                label: 'Files',
                nodes: <CarbonTreeNode>[CarbonTreeNode(id: 1, label: label)],
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(tree(_short));
      await tester.pumpAndSettle();
      expect(find.byType(CarbonTooltip), findsNothing);
      await tester.pumpWidget(tree(_long));
      await tester.pumpAndSettle();
      expect(_tooltip(_long), findsOneWidget);
      await tester.pumpWidget(tree(_short));
      await tester.pumpAndSettle();
      expect(find.byType(CarbonTooltip), findsNothing);
    });

    testWidgets('eager trees keep their intrinsic width', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: CarbonTheme(
            data: CarbonThemeData.white,
            child: const Align(
              alignment: Alignment.topLeft,
              child: IntrinsicWidth(
                child: CarbonTreeView(label: 'Files', nodes: _nodes),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(CarbonTooltip), findsNothing);
    });
  });

  testWidgets('scrolling a virtualized row away does not strand the tooltip', (
    WidgetTester tester,
  ) async {
    final ScrollController scroll = ScrollController();
    addTearDown(scroll.dispose);
    Object? selected;
    await _pump(
      tester,
      virtualized: true,
      viewportHeight: 320,
      scrollController: scroll,
      onSelect: (Object id) => selected = id,
      nodes: <CarbonTreeNode>[
        const CarbonTreeNode(id: 'long', label: _long),
        for (int i = 0; i < 100; i++) CarbonTreeNode(id: i, label: 'n$i'),
      ],
    );
    await _focus(tester, _long);
    final Offset bubble = tester.getCenter(_bubble(_long));
    scroll.jumpTo(1600);
    await tester.pumpAndSettle();
    expect(_rowFocus(tester, 'n50').hasFocus, isFalse);

    // Neither painted nor hit-testable: the row below takes the tap.
    await tester.tapAt(bubble);
    await tester.pumpAndSettle();
    expect(selected, isA<int>());
    expect(_bubble(_long), findsNothing);
  });

  testWidgets('the tooltip appears without a transition', (
    WidgetTester tester,
  ) async {
    // `_tooltip.scss` defines no motion; the enter delay is hover debounce.
    await _pump(tester, settings: const _Settings(reducedMotion: true));
    _rowFocus(tester, _long).requestFocus();
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(_bubble(_long), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
    expect(
      find.ancestor(
        of: _bubble(_long),
        matching: find.byWidgetPredicate(
          (Widget widget) =>
              widget is FadeTransition || widget is AnimatedOpacity,
        ),
      ),
      findsNothing,
    );
  });

  group('semantics', () {
    // Runs in the PR Chrome subset too; the browser DOM itself is covered by
    // example/integration_test/tree_view_state_test.dart.
    testWidgets('the label is announced once with the tooltip open', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await _pump(tester, onSelect: (_) {});
      final int closedNodes = tester.semantics
          .simulatedAccessibilityTraversal()
          .length;
      await _focus(tester, _long);
      expect(_bubble(_long), findsOneWidget);

      final List<SemanticsData> named = _named(tester, _long);
      expect(named, hasLength(1));
      expect(named.single.label, _long);
      expect(named.single.tooltip, isEmpty);
      expect(
        tester.semantics.simulatedAccessibilityTraversal(),
        hasLength(closedNodes),
      );
      // Rows are 32px by upstream default, so 48dp targets are unattainable.
      // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/treeview/_treeview.scss
      await expectA11y(tester, tapTargets: false);
      handle.dispose();
    });
  });

  group('goldens', () {
    testWidgets('truncated label with its tooltip across themes and RTL', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'tree_view_truncated_tooltip',
        containsText: true,
        size: const Size(360, 200),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (_) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (_) => const Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: 240,
                  child: CarbonTreeView(label: 'Files', nodes: _nodes),
                ),
              ),
            ),
          ],
        ),
        afterPump: (WidgetTester tester) => _focus(tester, _long),
      );
    });
  });
}
