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
import '../../support/specimens.dart';
import '../../support/tab_traversal.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: CarbonTheme(
    data: CarbonThemeData.white,
    child: Center(child: SizedBox(width: 280, child: child)),
  ),
);

/// Hosts [child] in a [height]-bounded scroll view driven by [controller].
///
/// The optional [anchor] sits above the scroll view and is the starting point
/// for Tab traversal; the bare test host has no WidgetsApp, so this also
/// installs the Tab → next-focus wiring an app would normally provide.
Widget _scrollHost(
  Widget child, {
  required ScrollController controller,
  FocusNode? anchor,
  double height = 160,
  Axis axis = Axis.vertical,
  TextDirection direction = TextDirection.ltr,
}) => Shortcuts(
  shortcuts: const <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.tab): NextFocusIntent(),
  },
  child: Actions(
    actions: <Type, Action<Intent>>{NextFocusIntent: NextFocusAction()},
    child: Directionality(
      textDirection: direction,
      child: CarbonTheme(
        data: CarbonThemeData.white,
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (anchor != null)
                  Focus(focusNode: anchor, child: const SizedBox.shrink()),
                SizedBox(
                  height: height,
                  child: SingleChildScrollView(
                    controller: controller,
                    scrollDirection: axis,
                    child: child,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);

/// The [index]th radio tile.
Finder _tile(int index) => find.byType(CarbonRadioTile).at(index);

/// Asserts the tile at [index] lies wholly inside the scroll viewport.
void _expectFullyVisible(WidgetTester tester, int index) {
  final Rect viewport = tester.getRect(find.byType(SingleChildScrollView));
  final Rect tile = tester.getRect(_tile(index));
  expect(
    _isFullyVisible(tester, index),
    isTrue,
    reason: 'tile $index at $tile is not inside the viewport $viewport',
  );
}

/// Whether the tile at [index] lies wholly inside the scroll viewport.
bool _isFullyVisible(WidgetTester tester, int index) {
  const double epsilon = 0.01;
  final Rect viewport = tester.getRect(find.byType(SingleChildScrollView));
  final Rect tile = tester.getRect(_tile(index));
  return tile.left >= viewport.left - epsilon &&
      tile.top >= viewport.top - epsilon &&
      tile.right <= viewport.right + epsilon &&
      tile.bottom <= viewport.bottom + epsilon;
}

/// Runs the frame that applies a focus change and its post-frame reveal,
/// then the frame that lays out the new scroll offset.
///
/// No time elapses, so a reveal that animated instead of jumping would not
/// have arrived yet.
Future<void> _pumpReveal(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

void main() {
  final CarbonThemeData theme = CarbonThemeData.white;

  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('motion', () {
    testWidgets('spec tokens match _tile.scss', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          CarbonRadioTile(
            selected: true,
            onSelected: () {},
            aiLabel: const SizedBox.square(dimension: 8),
            child: const Text('R'),
          ),
        ),
      );
      // Surface: $duration-moderate-01 motion(standard, productive).
      final AnimatedContainer surface = tester.widget(
        find.byType(AnimatedContainer),
      );
      expect(surface.duration, CarbonDuration.moderate01);
      expect(surface.curve, CarbonEasing.standardProductive);
      // Indicator fade: opacity $duration-fast-02
      // motion(standard, productive).
      final AnimatedOpacity indicator = tester.widget(
        find.byType(AnimatedOpacity),
      );
      expect(indicator.duration, CarbonDuration.fast02);
      expect(indicator.curve, CarbonEasing.standardProductive);
      // AI decorator slide (`--tile--radio` AI selectors):
      // inset-inline-end $duration-fast-02 motion(standard, productive).
      final AnimatedPositionedDirectional slide = tester.widget(
        find.byType(AnimatedPositionedDirectional),
      );
      expect(slide.duration, CarbonDuration.fast02);
      expect(slide.curve, CarbonEasing.standardProductive);
    });

    testWidgets('reduced motion is instant', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: CarbonRadioTile(
              selected: true,
              onSelected: () {},
              aiLabel: const SizedBox.square(dimension: 8),
              child: const Text('R'),
            ),
          ),
        ),
      );
      expect(
        tester
            .widget<AnimatedContainer>(find.byType(AnimatedContainer))
            .duration,
        Duration.zero,
      );
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).duration,
        Duration.zero,
      );
      expect(
        tester
            .widget<AnimatedPositionedDirectional>(
              find.byType(AnimatedPositionedDirectional),
            )
            .duration,
        Duration.zero,
      );
    });
  });

  group('spec locks (_tile.scss radio-tile)', () {
    testWidgets('selected: layerSelectedInverse border + visible checkmark', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonRadioTile(
            selected: true,
            onSelected: () {},
            child: const Text('Standard'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final AnimatedContainer container = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      expect(
        (container.decoration! as BoxDecoration).border!.top.color,
        theme.layerSelectedInverse,
      );
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        1,
      );
      final CarbonIconPainter icon =
          tester
                  .widget<CustomPaint>(
                    find.descendant(
                      of: find.byType(CarbonIcon),
                      matching: find.byType(CustomPaint),
                    ),
                  )
                  .painter!
              as CarbonIconPainter;
      expect(icon.color, theme.iconPrimary);
    });

    testWidgets('unselected at rest hides the checkmark', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonRadioTile(
            selected: false,
            onSelected: () {},
            child: const Text('Standard'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        0,
      );
    });
  });

  group('TileGroup selection + keyboard', () {
    Widget group(String? value, ValueChanged<String> onChanged) =>
        CarbonTileGroup<String>(
          legend: 'Storage',
          value: value,
          onChanged: onChanged,
          options: const <(String, Widget)>[
            ('s', Text('Small')),
            ('m', Text('Medium')),
            ('l', Text('Large')),
          ],
        );

    testWidgets('tap single-selects', (WidgetTester tester) async {
      String? value = 's';
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) =>
                group(value, (String v) => setState(() => value = v)),
          ),
        ),
      );
      await tester.tap(find.text('Large'));
      await tester.pump();
      expect(value, 'l');
    });

    testWidgets('arrow up/down rove selection with wrap', (
      WidgetTester tester,
    ) async {
      String? value = 's';
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) =>
                group(value, (String v) => setState(() => value = v)),
          ),
        ),
      );
      tester
          .widget<CarbonRadioTile>(find.byType(CarbonRadioTile).first)
          .focusNode!
          .requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(value, 'm');

      value = 's';
      await tester.pump();
      tester
          .widget<CarbonRadioTile>(find.byType(CarbonRadioTile).first)
          .focusNode!
          .requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(value, 'l'); // wraps to last
    });

    testWidgets('exclusive-group semantics + legend', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(group('s', (_) {})));
      expect(find.text('Storage'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Small')),
        isSemantics(isInMutuallyExclusiveGroup: true, isChecked: true),
      );
      handle.dispose();
    });
  });

  // TileGroup.tsx @ v11.123.0 gives every radio input one `name`, which makes
  // the group a single tab stop in browsers.
  group('single tab stop (#501)', () {
    const List<String> labels = <String>['Small', 'Medium', 'Large'];
    final Finder before = find.text('Before');
    final Finder after = find.text('After');

    Widget button(String label) => CarbonButton(onPressed: () {}, label: label);

    /// Pumps a tile group between two buttons.
    ///
    /// With [accepts] false the owner ignores every requested change.
    Future<ValueNotifier<String?>> pumpGroup(
      WidgetTester tester,
      String? initial, {
      bool enabled = true,
      bool accepts = true,
    }) async {
      final ValueNotifier<String?> value = ValueNotifier<String?>(initial);
      addTearDown(value.dispose);
      await tester.pumpWidget(
        _host(
          tabTraversal(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                button('Before'),
                ValueListenableBuilder<String?>(
                  valueListenable: value,
                  builder: (BuildContext context, String? current, Widget? _) =>
                      CarbonTileGroup<String>(
                        legend: 'Storage',
                        value: current,
                        onChanged: enabled
                            ? (String next) {
                                if (accepts) value.value = next;
                              }
                            : null,
                        options: <(String, Widget)>[
                          for (final String label in labels)
                            (label, Text(label)),
                        ],
                      ),
                ),
                button('After'),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      return value;
    }

    void expectFocused(WidgetTester tester, Finder finder) =>
        expect(focusNodeOf(tester, finder).hasPrimaryFocus, isTrue);

    Future<void> tab(WidgetTester tester) =>
        pressKey(tester, LogicalKeyboardKey.tab);

    Future<void> shiftTab(WidgetTester tester) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tab(tester);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    }

    for (final (String? selected, String stop) in <(String?, String)>[
      ('Small', 'Small'),
      ('Medium', 'Medium'),
      ('Large', 'Large'),
      (null, 'Small'),
      ('Unknown', 'Small'),
    ]) {
      testWidgets('with $selected selected, Tab stops once, on $stop', (
        WidgetTester tester,
      ) async {
        await pumpGroup(tester, selected);
        await tab(tester);
        expectFocused(tester, before);
        await tab(tester);
        expectFocused(tester, find.text(stop));
        await tab(tester);
        expectFocused(tester, after);
        await shiftTab(tester);
        expectFocused(tester, find.text(stop));
        await shiftTab(tester);
        expectFocused(tester, before);
      });
    }

    testWidgets('arrow keys move the tab stop with the selection', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<String?> value = await pumpGroup(tester, 'Small');
      await tab(tester);
      await tab(tester);
      await pressKey(tester, LogicalKeyboardKey.arrowDown);
      expect(value.value, 'Medium');
      expectFocused(tester, find.text('Medium'));
      await tab(tester);
      expectFocused(tester, after);
      await shiftTab(tester);
      expectFocused(tester, find.text('Medium'));
      await pressKey(tester, LogicalKeyboardKey.arrowUp);
      await pressKey(tester, LogicalKeyboardKey.arrowUp);
      expect(value.value, 'Large');
      expectFocused(tester, find.text('Large'));
      await shiftTab(tester);
      expectFocused(tester, before);
    });

    testWidgets('Tab leaves from a focused tile that is not selected', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<String?> value = await pumpGroup(
        tester,
        'Large',
        accepts: false,
      );
      await tab(tester);
      await tab(tester);
      await pressKey(tester, LogicalKeyboardKey.arrowDown);
      expect(value.value, 'Large');
      expectFocused(tester, find.text('Small'));

      await tab(tester);
      expectFocused(tester, after);
      await shiftTab(tester);
      expectFocused(tester, find.text('Large'));
    });

    testWidgets('a selection change from outside moves the tab stop', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<String?> value = await pumpGroup(tester, 'Small');
      await tab(tester);
      value.value = 'Large';
      await tester.pump();
      await tab(tester);
      expectFocused(tester, find.text('Large'));
      await tab(tester);
      expectFocused(tester, after);
    });

    testWidgets('a disabled group is not a tab stop', (
      WidgetTester tester,
    ) async {
      await pumpGroup(tester, 'Medium', enabled: false);
      await tab(tester);
      await tab(tester);
      expectFocused(tester, after);
    });

    testWidgets('changing the number of options keeps one tab stop', (
      WidgetTester tester,
    ) async {
      Future<void> pumpOptions(List<String> options) => tester.pumpWidget(
        _host(
          tabTraversal(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CarbonTileGroup<String>(
                  legend: 'Storage',
                  value: 'Medium',
                  onChanged: (_) {},
                  options: <(String, Widget)>[
                    for (final String label in options) (label, Text(label)),
                  ],
                ),
                button('After'),
              ],
            ),
          ),
        ),
      );
      await pumpOptions(<String>['Small']);
      await pumpOptions(labels);
      await tester.pump();
      await tab(tester);
      expectFocused(tester, find.text('Medium'));
      await tab(tester);
      expectFocused(tester, after);
    });

    testWidgets('standalone tiles each keep their own tab stop', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          tabTraversal(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final String label in labels)
                  CarbonRadioTile(
                    selected: label == 'Medium',
                    onSelected: () {},
                    child: Text(label),
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      for (final String label in labels) {
        await tab(tester);
        expectFocused(tester, find.text(label));
      }
    });
  });

  // RadioTile.tsx @ v11.123.0 :188-193 and :215 (Carbon PR 23214): focusing
  // a tile scrolls it into view with `block` and `inline` set to 'nearest'.
  group('scroll into view on focus (#456)', () {
    const int count = 8;

    /// A many-option group whose selection follows [onChanged].
    Widget longGroup(String value, ValueChanged<String> onChanged) =>
        CarbonTileGroup<String>(
          legend: 'Region',
          value: value,
          onChanged: onChanged,
          options: <(String, Widget)>[
            for (int i = 0; i < count; i++) ('o$i', Text('Option $i')),
          ],
        );

    /// The focus node [CarbonTileGroup] gave the tile at [index].
    FocusNode node(WidgetTester tester, int index) =>
        tester.widget<CarbonRadioTile>(_tile(index)).focusNode!;

    Future<ScrollController> pumpGroup(
      WidgetTester tester,
      ValueNotifier<String> value,
    ) async {
      final ScrollController controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _scrollHost(
          ValueListenableBuilder<String>(
            valueListenable: value,
            builder: (BuildContext context, String current, Widget? _) =>
                longGroup(current, (String next) => value.value = next),
          ),
          controller: controller,
        ),
      );
      return controller;
    }

    testWidgets('arrow-down roving keeps each focused tile fully visible', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<String> value = ValueNotifier<String>('o0');
      addTearDown(value.dispose);
      final ScrollController controller = await pumpGroup(tester, value);
      node(tester, 0).requestFocus();
      await _pumpReveal(tester);
      expect(controller.offset, 0);

      for (int i = 1; i < count; i++) {
        final bool wasVisible = _isFullyVisible(tester, i);
        final double before = controller.offset;
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await _pumpReveal(tester);

        expect(value.value, 'o$i');
        expect(node(tester, i).hasPrimaryFocus, isTrue);
        _expectFullyVisible(tester, i);
        if (wasVisible) {
          expect(controller.offset, before, reason: 'tile $i was visible');
        } else {
          expect(controller.offset, greaterThan(before));
          // Minimal reveal: the tile's bottom edge meets the viewport's.
          expect(
            tester.getRect(_tile(i)).bottom,
            moreOrLessEquals(
              tester.getRect(find.byType(SingleChildScrollView)).bottom,
            ),
          );
        }
      }
      expect(controller.offset, greaterThan(0));
    });

    testWidgets('wrap-around scrolls the target tile into view', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<String> value = ValueNotifier<String>(
        'o${count - 1}',
      );
      addTearDown(value.dispose);
      final ScrollController controller = await pumpGroup(tester, value);
      node(tester, count - 1).requestFocus();
      await _pumpReveal(tester);
      final double atLast = controller.offset;
      expect(atLast, greaterThan(0));
      _expectFullyVisible(tester, count - 1);

      // Last → first.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await _pumpReveal(tester);
      expect(value.value, 'o0');
      expect(node(tester, 0).hasPrimaryFocus, isTrue);
      _expectFullyVisible(tester, 0);
      expect(controller.offset, lessThan(atLast));
      expect(
        tester.getRect(_tile(0)).top,
        moreOrLessEquals(
          tester.getRect(find.byType(SingleChildScrollView)).top,
        ),
      );

      // First → last.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await _pumpReveal(tester);
      expect(value.value, 'o${count - 1}');
      expect(node(tester, count - 1).hasPrimaryFocus, isTrue);
      _expectFullyVisible(tester, count - 1);
      expect(controller.offset, moreOrLessEquals(atLast));
    });

    testWidgets('focusing an already fully visible tile does not scroll', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<String> value = ValueNotifier<String>('o0');
      addTearDown(value.dispose);
      final ScrollController controller = await pumpGroup(tester, value);
      controller.jumpTo(controller.position.maxScrollExtent / 2);
      await tester.pump();
      final double before = controller.offset;
      final int visible = List<int>.generate(
        count,
        (int i) => i,
      ).firstWhere((int i) => _isFullyVisible(tester, i));
      // The neighbor above is cut off, so a scroll would be easy to spot.
      expect(_isFullyVisible(tester, visible - 1), isFalse);

      node(tester, visible).requestFocus();
      await _pumpReveal(tester);

      expect(node(tester, visible).hasPrimaryFocus, isTrue);
      expect(controller.offset, before);
    });

    Widget belowTheFold({bool autofocus = false, FocusNode? focusNode}) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 400),
            CarbonRadioTile(
              selected: false,
              autofocus: autofocus,
              focusNode: focusNode,
              onSelected: () {},
              child: const Text('Below the fold'),
            ),
          ],
        );

    testWidgets('Tab into a standalone tile below the fold reveals it', (
      WidgetTester tester,
    ) async {
      final FocusNode anchor = FocusNode(debugLabel: 'anchor');
      final FocusNode tile = FocusNode(debugLabel: 'tile');
      final ScrollController controller = ScrollController();
      addTearDown(anchor.dispose);
      addTearDown(tile.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _scrollHost(
          belowTheFold(focusNode: tile),
          controller: controller,
          anchor: anchor,
        ),
      );
      anchor.requestFocus();
      await tester.pump();
      expect(_isFullyVisible(tester, 0), isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await _pumpReveal(tester);

      // The tile's own node takes the stop: the reveal listener adds none.
      expect(tile.hasPrimaryFocus, isTrue);
      expect(controller.offset, greaterThan(0));
      _expectFullyVisible(tester, 0);
    });

    testWidgets('autofocus reveals a standalone tile below the fold', (
      WidgetTester tester,
    ) async {
      final ScrollController controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _scrollHost(belowTheFold(autofocus: true), controller: controller),
      );
      await _pumpReveal(tester);

      expect(controller.offset, greaterThan(0));
      _expectFullyVisible(tester, 0);
    });

    testWidgets('a programmatic focus request reveals a standalone tile', (
      WidgetTester tester,
    ) async {
      final FocusNode tile = FocusNode(debugLabel: 'tile');
      final ScrollController controller = ScrollController();
      addTearDown(tile.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _scrollHost(belowTheFold(focusNode: tile), controller: controller),
      );
      expect(controller.offset, 0);

      tile.requestFocus();
      await _pumpReveal(tester);

      expect(controller.offset, greaterThan(0));
      _expectFullyVisible(tester, 0);
    });

    testWidgets('clicking a partially visible standalone tile reveals it', (
      WidgetTester tester,
    ) async {
      final ScrollController controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _scrollHost(belowTheFold(), controller: controller),
      );
      final Rect viewport = tester.getRect(find.byType(SingleChildScrollView));
      // Leave the tile's top 20px showing at the bottom of the viewport.
      controller.jumpTo(tester.getRect(_tile(0)).top - viewport.bottom + 20);
      await tester.pump();
      final double before = controller.offset;
      expect(_isFullyVisible(tester, 0), isFalse);

      await tester.tapAt(
        tester.getRect(_tile(0)).topCenter + const Offset(0, 10),
        kind: PointerDeviceKind.mouse,
      );
      await _pumpReveal(tester);

      expect(controller.offset, greaterThan(before));
      _expectFullyVisible(tester, 0);
      expect(
        tester.widget<CarbonFocusRing>(find.byType(CarbonFocusRing)).visible,
        isFalse,
      );
    });

    testWidgets('reveals along a horizontal scroll view in RTL', (
      WidgetTester tester,
    ) async {
      const int tiles = 5;
      final List<FocusNode> nodes = List<FocusNode>.generate(
        tiles,
        (int i) => FocusNode(debugLabel: 'tile $i'),
      );
      final ScrollController controller = ScrollController();
      for (final FocusNode node in nodes) {
        addTearDown(node.dispose);
      }
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _scrollHost(
          Row(
            children: <Widget>[
              for (int i = 0; i < tiles; i++)
                SizedBox(
                  width: 160,
                  child: CarbonRadioTile(
                    selected: i == 0,
                    focusNode: nodes[i],
                    onSelected: () {},
                    child: Text('Tile $i'),
                  ),
                ),
            ],
          ),
          controller: controller,
          height: 100,
          axis: Axis.horizontal,
          direction: TextDirection.rtl,
        ),
      );
      final Rect viewport = tester.getRect(find.byType(SingleChildScrollView));
      // RTL starts at the right edge; the last tile is off to the left.
      expect(tester.getRect(_tile(0)).right, moreOrLessEquals(viewport.right));
      expect(_isFullyVisible(tester, tiles - 1), isFalse);

      nodes[tiles - 1].requestFocus();
      await _pumpReveal(tester);
      expect(controller.offset, greaterThan(0));
      _expectFullyVisible(tester, tiles - 1);
      expect(
        tester.getRect(_tile(tiles - 1)).left,
        moreOrLessEquals(viewport.left),
      );

      nodes[0].requestFocus();
      await _pumpReveal(tester);
      expect(controller.offset, 0);
      _expectFullyVisible(tester, 0);
    });

    testWidgets(
      'without a Scrollable, focus changes nothing and never throws',
      (WidgetTester tester) async {
        final FocusNode tile = FocusNode(debugLabel: 'tile');
        addTearDown(tile.dispose);
        await tester.pumpWidget(
          _host(
            CarbonRadioTile(
              selected: false,
              focusNode: tile,
              onSelected: () {},
              child: const Text('Unscrolled'),
            ),
          ),
        );
        final Rect before = tester.getRect(_tile(0));

        tile.requestFocus();
        await _pumpReveal(tester);

        expect(tester.takeException(), isNull);
        expect(tile.hasPrimaryFocus, isTrue);
        expect(tester.getRect(_tile(0)), before);
      },
    );
  });

  group('goldens (layer 0 and layer 1)', () {
    Widget specimen() => Center(
      child: SizedBox(
        width: 220,
        child: CarbonTileGroup<String>(
          legend: 'Plan',
          value: 'pro',
          onChanged: (_) {},
          options: const <(String, Widget)>[
            ('free', Text('Free')),
            ('pro', Text('Pro')),
          ],
        ),
      ),
    );

    testWidgets('tiles at layer 0', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'radio_tile_layer0',
        containsText: true,
        size: const Size(260, 220),
        builder: (BuildContext context) => specimen(),
      );
    });

    testWidgets('tiles inside a CarbonLayer', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'radio_tile_layer1',
        containsText: true,
        size: const Size(260, 220),
        builder: (BuildContext context) =>
            CarbonLayer(child: Builder(builder: (_) => specimen())),
      );
    });
  });

  group('reading order', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets('the legend precedes the options, ${direction.name}', (
        tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          carbideSpecimenHost(
            direction: direction,
            child: SizedBox(
              width: 360,
              child: CarbonTileGroup<int>(
                legend: 'Plan',
                value: 1,
                onChanged: (_) {},
                options: const <(int, Widget)>[
                  (1, Text('Free')),
                  (2, Text('Pro')),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(traversalLabels(tester), <String>['Plan', 'Free', 'Pro']);
        handle.dispose();
      });
    }
  });
}
