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

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/overlay_entries.dart';

/// OverlayPortal (submenus) needs an Overlay ancestor.
Widget _host(Widget child, {TextDirection textDirection = TextDirection.ltr}) =>
    Directionality(
      textDirection: textDirection,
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
    );

AnimatedContainer _row(WidgetTester tester, String label) =>
    tester.widget<AnimatedContainer>(
      find
          .ancestor(
            of: find.text(label),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );

Color? _fill(WidgetTester tester, String label) =>
    (_row(tester, label).decoration! as BoxDecoration).color;

CarbonFocusRing _ring(WidgetTester tester, String label) =>
    tester.widget<CarbonFocusRing>(
      find.ancestor(
        of: find.text(label),
        matching: find.byType(CarbonFocusRing),
      ),
    );

/// The distance from the start edge of the row to the start of [finder].
double _inset(WidgetTester tester, String label, Finder finder) {
  final Rect row = tester.getRect(find.byWidget(_row(tester, label)));
  final Rect target = tester.getRect(finder);
  return Directionality.of(tester.element(find.text(label))) ==
          TextDirection.rtl
      ? row.right - target.right
      : target.left - row.left;
}

Finder _icon(CarbonIconData icon) => find.byWidgetPredicate(
  (Widget widget) => widget is CarbonIcon && widget.icon == icon,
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

  group('surface (_menu.scss)', () {
    testWidgets('layer background + drop shadow; no border by default', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            autofocus: false,
            children: <Widget>[
              CarbonMenuItem(label: 'Cut', onPressed: () {}),
              CarbonMenuItem(label: 'Copy', onPressed: () {}),
            ],
          ),
        ),
      );
      final BoxDecoration deco =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: find.byType(CarbonMenu),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      expect(deco.color, theme.layer01);
      expect(deco.boxShadow, isNotNull);
      expect(deco.border, isNull);
    });

    testWidgets('border modifier outlines with 1px border-subtle', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            border: true,
            autofocus: false,
            children: <Widget>[CarbonMenuItem(label: 'A', onPressed: () {})],
          ),
        ),
      );
      final BoxDecoration deco =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: find.byType(CarbonMenu),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      final Border border = deco.border! as Border;
      expect(border.top.width, 1);
      // `outline`, so row fills never cover it (#626).
      expect(border.top.strokeAlign, BorderSide.strokeAlignOutside);
      expect(border.top.color, theme.borderSubtle00);
    });

    testWidgets('row height follows size', (WidgetTester tester) async {
      const List<(CarbonMenuSize, double)> sizes = <(CarbonMenuSize, double)>[
        (CarbonMenuSize.xs, 24),
        (CarbonMenuSize.sm, 32),
        (CarbonMenuSize.md, 40),
        (CarbonMenuSize.lg, 48),
      ];
      // Render all sizes in one tree (the test Overlay honours its entries
      // once, so re-pumping a fresh host would not swap the menu).
      await tester.pumpWidget(
        _host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final (CarbonMenuSize size, _) in sizes)
                CarbonMenu(
                  size: size,
                  autofocus: false,
                  children: <Widget>[
                    CarbonMenuItem(
                      label: 'Item ${size.name}',
                      onPressed: () {},
                    ),
                  ],
                ),
            ],
          ),
        ),
      );
      for (final (CarbonMenuSize size, double height) in sizes) {
        expect(
          tester
              .getSize(
                find.byWidgetPredicate(
                  (Widget widget) =>
                      widget is CarbonMenuItem &&
                      widget.label == 'Item ${size.name}',
                ),
              )
              .height,
          height,
          reason: '$size',
        );
      }
    });
  });

  group('CarbonMenuItem', () {
    testWidgets('tap activates and closes the menu', (
      WidgetTester tester,
    ) async {
      int pressed = 0;
      int closes = 0;
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            autofocus: false,
            onClose: () => closes++,
            children: <Widget>[
              CarbonMenuItem(label: 'Run', onPressed: () => pressed++),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Run'));
      await tester.pump();
      expect(pressed, 1);
      expect(closes, 1);
    });

    testWidgets('disabled item is inert and greyed', (
      WidgetTester tester,
    ) async {
      int pressed = 0;
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            autofocus: false,
            children: <Widget>[
              CarbonMenuItem(
                label: 'Nope',
                disabled: true,
                onPressed: () => pressed++,
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Nope'));
      expect(pressed, 0);
      expect(
        tester.widget<Text>(find.text('Nope')).style!.color,
        theme.textDisabled,
      );
    });

    testWidgets('danger item fills with danger token on focus', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            // The lone item autofocuses, so it is focused after settling.
            children: <Widget>[
              CarbonMenuItem(
                label: 'Delete',
                kind: CarbonMenuItemKind.danger,
                onPressed: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_focusedLabel(tester), 'Delete');
      expect(
        (_row(tester, 'Delete').decoration! as BoxDecoration).color,
        theme.buttonDangerPrimary,
      );
      expect(
        tester.widget<Text>(find.text('Delete')).style!.color,
        theme.textOnColor,
      );
    });

    testWidgets('Enter activates the focused item and closes the menu', (
      WidgetTester tester,
    ) async {
      int pressed = 0;
      int closes = 0;
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            onClose: () => closes++,
            children: <Widget>[
              CarbonMenuItem(label: 'Run', onPressed: () => pressed++),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_focusedLabel(tester), 'Run');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(pressed, 1);
      expect(closes, 1);
    });

    testWidgets('hovering an item paints the hover layer', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            autofocus: false,
            children: <Widget>[
              CarbonMenuItem(label: 'Cut', onPressed: () {}),
              CarbonMenuItem(label: 'Copy', onPressed: () {}),
            ],
          ),
        ),
      );
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();

      await gesture.moveTo(tester.getCenter(find.text('Copy')));
      await tester.pumpAndSettle();
      expect(
        (_row(tester, 'Copy').decoration! as BoxDecoration).color,
        theme.layerHover01,
      );
      expect(
        tester.widget<Text>(find.text('Copy')).style!.color,
        theme.textPrimary,
      );

      await gesture.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(
        (_row(tester, 'Copy').decoration! as BoxDecoration).color,
        const Color(0x00000000),
      );
    });

    testWidgets('exposes a button with its label', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            autofocus: false,
            children: <Widget>[CarbonMenuItem(label: 'Save', onPressed: () {})],
          ),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Save')),
        isSemantics(label: 'Save', isButton: true),
      );
      handle.dispose();
    });
  });

  group('keyboard roving', () {
    Future<void> pumpMenu(WidgetTester tester) => tester.pumpWidget(
      _host(
        CarbonMenu(
          children: <Widget>[
            CarbonMenuItem(label: 'Apple', onPressed: () {}),
            CarbonMenuItem(label: 'Banana', onPressed: () {}),
            CarbonMenuItem(label: 'Cherry', onPressed: () {}),
          ],
        ),
      ),
    );

    testWidgets('autofocus lands on the first item', (
      WidgetTester tester,
    ) async {
      await pumpMenu(tester);
      await tester.pumpAndSettle();
      expect(_focusedLabel(tester), 'Apple');
    });

    testWidgets('arrow down/up rove and wrap', (WidgetTester tester) async {
      await pumpMenu(tester);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(_focusedLabel(tester), 'Banana');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(_focusedLabel(tester), 'Cherry'); // wrapped past the top
    });

    testWidgets('Home/End jump to the ends', (WidgetTester tester) async {
      await pumpMenu(tester);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(_focusedLabel(tester), 'Cherry');
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(_focusedLabel(tester), 'Apple');
    });

    testWidgets('type-ahead jumps to the next matching label', (
      WidgetTester tester,
    ) async {
      await pumpMenu(tester);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pump();
      expect(_focusedLabel(tester), 'Cherry');
    });

    testWidgets('Escape requests close', (WidgetTester tester) async {
      int closes = 0;
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            onClose: () => closes++,
            children: <Widget>[
              CarbonMenuItem(label: 'Apple', onPressed: () {}),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(closes, 1);
    });
  });

  group('selectable + radio + divider', () {
    testWidgets('selectable toggles and shows the checkmark', (
      WidgetTester tester,
    ) async {
      bool selected = false;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) => CarbonMenu(
              autofocus: false,
              children: <Widget>[
                CarbonMenuItemSelectable(
                  label: 'Wrap',
                  selected: selected,
                  onChanged: (bool v) => setState(() => selected = v),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(CarbonIcon), findsNothing);
      await tester.tap(find.text('Wrap'));
      await tester.pump();
      expect(selected, isTrue);
      expect(find.byType(CarbonIcon), findsOneWidget); // the checkmark
    });

    testWidgets('selectable exposes a checked state', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            autofocus: false,
            children: <Widget>[
              CarbonMenuItemSelectable(
                label: 'Wrap',
                selected: true,
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Wrap')),
        isSemantics(hasCheckedState: true, isChecked: true),
      );
      handle.dispose();
    });

    testWidgets('radio group single-selects with exclusive semantics', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      String value = 'a';
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) => CarbonMenu(
              autofocus: false,
              children: <Widget>[
                CarbonMenuItemRadioGroup<String>(
                  label: 'Sort',
                  value: value,
                  onChanged: (String v) => setState(() => value = v),
                  options: const <(String, String)>[
                    ('a', 'Ascending'),
                    ('b', 'Descending'),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Ascending')),
        isSemantics(isInMutuallyExclusiveGroup: true, isChecked: true),
      );
      await tester.tap(find.text('Descending'));
      await tester.pump();
      expect(value, 'b');
      handle.dispose();
    });

    testWidgets('Space toggles the focused selectable', (
      WidgetTester tester,
    ) async {
      bool? changed;
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            children: <Widget>[
              CarbonMenuItemSelectable(
                label: 'Wrap',
                selected: false,
                onChanged: (bool v) => changed = v,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Focus draws the outline alone; only hover fills the row.
      expect(_fill(tester, 'Wrap'), const Color(0x00000000));
      expect(
        tester.widget<Text>(find.text('Wrap')).style!.color,
        theme.textSecondary,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(changed, isTrue);
    });

    testWidgets('disabled selectable is inert and greyed', (
      WidgetTester tester,
    ) async {
      bool? changed;
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            autofocus: false,
            children: <Widget>[
              CarbonMenuItemSelectable(
                label: 'Wrap',
                selected: false,
                disabled: true,
                onChanged: (bool v) => changed = v,
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Wrap'));
      await tester.pump();
      expect(changed, isNull);
      expect(
        tester.widget<Text>(find.text('Wrap')).style!.color,
        theme.textDisabled,
      );
    });

    testWidgets('hover paints selectable and radio rows with layer-hover', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            autofocus: false,
            children: <Widget>[
              CarbonMenuItemSelectable(
                label: 'Wrap',
                selected: false,
                onChanged: (_) {},
              ),
              CarbonMenuItemRadioGroup<String>(
                label: 'Sort',
                value: 'a',
                onChanged: (_) {},
                options: const <(String, String)>[('a', 'Ascending')],
              ),
            ],
          ),
        ),
      );
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();

      for (final String label in <String>['Wrap', 'Ascending']) {
        await gesture.moveTo(tester.getCenter(find.text(label)));
        await tester.pumpAndSettle();
        expect(
          (_row(tester, label).decoration! as BoxDecoration).color,
          theme.layerHover01,
          reason: label,
        );
        await gesture.moveTo(Offset.zero);
        await tester.pumpAndSettle();
        expect(
          (_row(tester, label).decoration! as BoxDecoration).color,
          const Color(0x00000000),
          reason: label,
        );
      }
    });

    testWidgets('Enter selects the focused radio option', (
      WidgetTester tester,
    ) async {
      String? value;
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            children: <Widget>[
              CarbonMenuItemRadioGroup<String>(
                label: 'Sort',
                value: 'a',
                onChanged: (String v) => value = v,
                options: const <(String, String)>[
                  ('a', 'Ascending'),
                  ('b', 'Descending'),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(_focusedLabel(tester), 'Descending');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(value, 'b');
    });

    testWidgets('group labels its items; keyboard roves through them', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            children: <Widget>[
              CarbonMenuItemGroup(
                label: 'Actions',
                children: <Widget>[
                  CarbonMenuItem(label: 'One', onPressed: () {}),
                  CarbonMenuItemDivider(key: UniqueKey()),
                  CarbonMenuItem(label: 'Two', onPressed: () {}),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Actions'), findsOneWidget);
      expect(find.byType(CarbonMenuItemDivider), findsOneWidget);
      // Grouped items still register with the menu's roving order.
      expect(_focusedLabel(tester), 'One');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(_focusedLabel(tester), 'Two');
      handle.dispose();
    });

    testWidgets('divider is a 1px border-subtle rule', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonMenu(
            autofocus: false,
            children: <Widget>[CarbonMenuItemDivider()],
          ),
        ),
      );
      final SizedBox rule = tester.widget<SizedBox>(
        find
            .descendant(
              of: find.byType(CarbonMenuItemDivider),
              matching: find.byType(SizedBox),
            )
            .first,
      );
      expect(rule.height, 1);
      expect(
        tester
            .widget<ColoredBox>(
              find.descendant(
                of: find.byType(CarbonMenuItemDivider),
                matching: find.byType(ColoredBox),
              ),
            )
            .color,
        theme.borderSubtle00,
      );
    });
  });

  // `_menu.scss`: `grid-template-columns: 1rem 1rem 1fr max-content` with an
  // 8px column gap and 16px inline padding.
  group('columns', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets('checkmarks and icons have separate columns in '
          '${direction.name}', (WidgetTester tester) async {
        await tester.pumpWidget(_host(_mixedMenu(), textDirection: direction));
        expect(_inset(tester, 'Bold', _icon(CarbonIcons.checkmark)), 16);
        expect(_inset(tester, 'Bold', _icon(CarbonIcons.textBold)), 40);
        for (final String label in <String>['Cut', 'Bold', 'Light']) {
          expect(_inset(tester, label, find.text(label)), 64, reason: label);
        }
        // The shortcut ends at the inline padding.
        final Rect row = tester.getRect(find.byWidget(_row(tester, 'Bold')));
        final Rect shortcut = tester.getRect(find.text('Ctrl+B'));
        expect(
          direction == TextDirection.ltr
              ? row.right - shortcut.right
              : shortcut.left - row.left,
          16,
        );
        expect(tester.getSize(find.byType(CarbonMenu)).width >= 192, isTrue);
      });
    }

    testWidgets('a menu reserves only the columns it uses', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          Column(
            children: <Widget>[
              IntrinsicWidth(
                child: CarbonMenu(
                  autofocus: false,
                  children: <Widget>[
                    CarbonMenuItem(label: 'A', onPressed: () {}),
                    CarbonMenuItemSelectable(
                      label: 'B',
                      selected: true,
                      onChanged: (_) {},
                    ),
                  ],
                ),
              ),
              IntrinsicWidth(
                child: CarbonMenu(
                  autofocus: false,
                  children: <Widget>[
                    CarbonMenuItem(label: 'C', onPressed: () {}),
                    CarbonMenuItem(
                      label: 'D',
                      icon: CarbonIcons.cut,
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      for (final String label in <String>['A', 'B', 'C', 'D']) {
        expect(_inset(tester, label, find.text(label)), 40, reason: label);
      }
      // Only `--with-icons` raises the minimum width, to 12rem.
      expect(tester.getSize(find.byType(CarbonMenu).first).width, 160);
      expect(tester.getSize(find.byType(CarbonMenu).last).width, 192);
    });

    testWidgets('an item wrapped in another widget keeps its own columns', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            autofocus: false,
            children: <Widget>[
              Builder(
                builder: (_) => CarbonMenuItemSelectable(
                  label: 'Bold',
                  icon: CarbonIcons.textBold,
                  selected: true,
                  onChanged: (_) {},
                ),
              ),
            ],
          ),
        ),
      );
      expect(_icon(CarbonIcons.checkmark), findsOneWidget);
      expect(_icon(CarbonIcons.textBold), findsOneWidget);
    });
  });

  // `_menu.scss`: `:focus` is `focus-outline('outline')`; only a danger row
  // also fills, with a 1px visible `$background` inner ring.
  group('focus treatment', () {
    testWidgets('focus draws the ring alone', (WidgetTester tester) async {
      await tester.pumpWidget(_host(_mixedMenu(autofocus: true)));
      await tester.pumpAndSettle();
      for (final String label in <String>['Cut', 'Bold', 'Light']) {
        expect(_focusedLabel(tester), label);
        expect(_ring(tester, label).visible, isTrue, reason: label);
        expect(_ring(tester, label).inset, isFalse, reason: label);
        expect(_fill(tester, label), const Color(0x00000000), reason: label);
        expect(
          tester.widget<Text>(find.text(label)).style!.color,
          theme.textSecondary,
          reason: label,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
      }
      expect(_focusedLabel(tester), 'Delete');
      expect(_ring(tester, 'Delete').visible, isTrue);
      expect(_ring(tester, 'Delete').inset, isTrue);
      expect(_ring(tester, 'Delete').insetColor, theme.background);
      expect(_fill(tester, 'Delete'), theme.buttonDangerPrimary);
    });

    testWidgets('hovering a focused row fills it and keeps the ring', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(_mixedMenu(autofocus: true)));
      await tester.pumpAndSettle();
      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.text('Cut')));
      await tester.pumpAndSettle();
      expect(_fill(tester, 'Cut'), theme.layerHover01);
      expect(_ring(tester, 'Cut').visible, isTrue);
    });
  });

  testWidgets('assistive technology reads shortcuts (#625)', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(_mixedMenu()));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Cut')),
      isSemantics(label: 'Cut', hint: 'Ctrl+X'),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Bold')),
      isSemantics(label: 'Bold', hint: 'Ctrl+B', isChecked: true),
    );
    handle.dispose();
  });

  testWidgets('a row added to an open menu follows the visual order '
      '(#624)', (WidgetTester tester) async {
    bool added = false;
    late StateSetter update;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            update = setState;
            return CarbonMenu(
              children: <Widget>[
                if (added)
                  CarbonMenuItem(
                    key: const ValueKey<String>('new'),
                    label: 'New',
                    onPressed: () {},
                  ),
                CarbonMenuItem(
                  key: const ValueKey<String>('one'),
                  label: 'One',
                  onPressed: () {},
                ),
                CarbonMenuItem(
                  key: const ValueKey<String>('two'),
                  label: 'Two',
                  onPressed: () {},
                ),
              ],
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    update(() => added = true);
    await tester.pumpAndSettle();
    expect(_focusedLabel(tester), 'One');
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(_focusedLabel(tester), 'New');
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    expect(_focusedLabel(tester), 'Two');
  });

  group('submenu', () {
    testWidgets('the parent item reports its expanded state (#627)', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(_shareMenu()));
      await tester.pumpAndSettle();
      final Finder share = find.bySemanticsLabel('Share');
      expect(
        tester.getSemantics(share),
        isSemantics(hasExpandedState: true, isExpanded: false),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(share),
        isSemantics(hasExpandedState: true, isExpanded: true),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(share),
        isSemantics(hasExpandedState: true, isExpanded: false),
      );
      handle.dispose();
    });

    testWidgets('Escape closes one level at a time (#628)', (
      WidgetTester tester,
    ) async {
      int closes = 0;
      await tester.pumpWidget(_host(_shareMenu(onClose: () => closes++)));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_focusedLabel(tester), 'Email');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Email'), findsNothing);
      expect(_focusedLabel(tester), 'Share');
      expect(closes, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(closes, 1);
    });

    testWidgets('activating a nested item closes every level once', (
      WidgetTester tester,
    ) async {
      int closes = 0;
      int pressed = 0;
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            onClose: () => closes++,
            children: <Widget>[
              CarbonMenuItem(
                label: 'Share',
                submenu: <Widget>[
                  CarbonMenuItem(
                    label: 'People',
                    submenu: <Widget>[
                      CarbonMenuItem(
                        label: 'Email',
                        onPressed: () => pressed++,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (int level = 0; level < 2; level++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
      }
      expect(_focusedLabel(tester), 'Email');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(pressed, 1);
      expect(closes, 1);
      expect(find.text('People'), findsNothing);
      expect(find.text('Email'), findsNothing);
    });

    // MenuItem.tsx:356 @ v11.123.0 (472442bb88ab):
    // `{rtl ? <CaretLeft /> : <CaretRight />}`.
    for (final (TextDirection direction, CarbonIconData caret)
        in <(TextDirection, CarbonIconData)>[
          (TextDirection.ltr, CarbonIcons.caretRight),
          (TextDirection.rtl, CarbonIcons.caretLeft),
        ]) {
      testWidgets('indicator is the caret toward the submenu in '
          '${direction.name}', (WidgetTester tester) async {
        await tester.pumpWidget(
          _host(
            CarbonMenu(
              autofocus: false,
              children: <Widget>[
                CarbonMenuItem(
                  label: 'Share',
                  submenu: <Widget>[
                    CarbonMenuItem(label: 'Email', onPressed: () {}),
                  ],
                ),
                CarbonMenuItem(label: 'Rename', onPressed: () {}),
              ],
            ),
            textDirection: direction,
          ),
        );
        // The only icon in the menu: rows without a submenu have none.
        final CarbonIcon icon = tester.widget<CarbonIcon>(
          find.byType(CarbonIcon),
        );
        expect(icon.icon, caret);
      });
    }

    testWidgets('caret item opens a nested menu; Left closes it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            children: <Widget>[
              CarbonMenuItem(
                label: 'Share',
                submenu: <Widget>[
                  CarbonMenuItem(label: 'Email', onPressed: () {}),
                  CarbonMenuItem(label: 'Link', onPressed: () {}),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Email'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('Email'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(find.text('Email'), findsNothing);
    });
  });

  group('a11y (#226)', () {
    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            autofocus: false,
            children: <Widget>[
              CarbonMenuItem(label: 'Cut', onPressed: () {}),
              CarbonMenuItem(label: 'Copy', onPressed: () {}),
              CarbonMenuItem(label: 'Paste', onPressed: () {}),
            ],
          ),
        ),
      );
      // Tap targets are off: menu rows are 32px by upstream default
      // (`.cds--menu-item { block-size: 2rem }` in documentation/carbon/
      // packages/styles/scss/components/menu/_menu.scss), so 48dp is
      // unattainable at the default `sm` size.
      // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/menu/_menu.scss
      await expectA11y(tester, tapTargets: false);
      handle.dispose();
    });

    testWidgets('traversal visits items in source order', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            autofocus: false,
            children: <Widget>[
              CarbonMenuItem(label: 'One', onPressed: () {}),
              CarbonMenuItem(label: 'Two', onPressed: () {}),
              CarbonMenuItem(label: 'Three', onPressed: () {}),
            ],
          ),
        ),
      );
      final List<String> labels = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((SemanticsNode n) => n.label)
          .where((String l) => l.isNotEmpty)
          .toList();
      expect(labels, containsAllInOrder(<String>['One', 'Two', 'Three']));
      handle.dispose();
    });
  });

  group('motion (#235)', () {
    // Spec source: `_menu.scss` (line 84): the row's only motion is
    // `transition: background-color $duration-fast-01
    // motion(standard, productive)`; the menu itself has no open
    // transition, so it appears instantly.
    testWidgets('spec lock: row tint is fast-01 × standard-productive', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonMenu(
            autofocus: false,
            children: <Widget>[CarbonMenuItem(label: 'Run', onPressed: () {})],
          ),
        ),
      );
      final AnimatedContainer row = _row(tester, 'Run');
      expect(row.duration, CarbonDuration.fast01);
      expect(row.curve, CarbonEasing.standardProductive);
    });

    testWidgets('reduced motion: row tint applies instantly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _host(
            CarbonMenu(
              autofocus: false,
              children: <Widget>[
                CarbonMenuItem(label: 'Run', onPressed: () {}),
              ],
            ),
          ),
        ),
      );
      expect(_row(tester, 'Run').duration, Duration.zero);
    });
  });

  group('goldens', () {
    testWidgets('action menu across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'menu_actions',
        // Direction-sensitive geometry (#227): mirrored fill / side
        // accent / overlay side re-snapshots under RTL.
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        containsText: true,
        size: const Size(260, 220),
        builder: (BuildContext context) => Center(
          child: CarbonMenu(
            autofocus: false,
            children: <Widget>[
              CarbonMenuItem(
                label: 'Cut',
                icon: CarbonIcons.close,
                shortcut: 'Ctrl+X',
                onPressed: () {},
              ),
              CarbonMenuItem(
                label: 'Copy',
                icon: CarbonIcons.copy,
                onPressed: () {},
              ),
              const CarbonMenuItemDivider(),
              CarbonMenuItem(
                label: 'Delete',
                icon: CarbonIcons.trashCan,
                kind: CarbonMenuItemKind.danger,
                onPressed: () {},
              ),
              CarbonMenuItem(
                label: 'Disabled',
                icon: CarbonIcons.edit,
                disabled: true,
                onPressed: () {},
              ),
            ],
          ),
        ),
      );
    });

    testWidgets('checkmark and icon columns with a focused row', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'menu_columns_focus',
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        containsText: true,
        size: const Size(320, 180),
        builder: (BuildContext context) => Center(child: _mixedMenu()),
        afterPump: (WidgetTester tester) async {
          Focus.of(tester.element(find.text('Bold'))).requestFocus();
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('focused danger row across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'menu_danger_focus',
        containsText: true,
        size: const Size(320, 180),
        builder: (BuildContext context) => Center(child: _mixedMenu()),
        afterPump: (WidgetTester tester) async {
          Focus.of(tester.element(find.text('Delete'))).requestFocus();
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('submenu indicator across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'menu_submenu',
        // The indicator flips with the direction (MenuItem.tsx:356).
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        containsText: true,
        size: const Size(240, 140),
        builder: (BuildContext context) => Center(
          child: CarbonMenu(
            autofocus: false,
            children: <Widget>[
              const CarbonMenuItem(
                label: 'Share',
                submenu: <Widget>[CarbonMenuItem(label: 'Email')],
              ),
              const CarbonMenuItem(
                label: 'Export',
                disabled: true,
                submenu: <Widget>[CarbonMenuItem(label: 'PDF')],
              ),
              CarbonMenuItem(label: 'Rename', onPressed: () {}),
            ],
          ),
        ),
      );
    });

    testWidgets('selectable + radio across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'menu_selectable',
        containsText: true,
        size: const Size(240, 200),
        builder: (BuildContext context) => Center(
          child: CarbonMenu(
            autofocus: false,
            children: <Widget>[
              CarbonMenuItemSelectable(
                label: 'Word wrap',
                selected: true,
                onChanged: (_) {},
              ),
              CarbonMenuItemSelectable(
                label: 'Minimap',
                selected: false,
                onChanged: (_) {},
              ),
              const CarbonMenuItemDivider(),
              CarbonMenuItemRadioGroup<String>(
                label: 'Theme',
                value: 'light',
                onChanged: (_) {},
                options: const <(String, String)>[
                  ('light', 'Light'),
                  ('dark', 'Dark'),
                ],
              ),
            ],
          ),
        ),
      );
    });
  });
}

/// A menu with every leading column, a shortcut and a danger row.
Widget _mixedMenu({bool autofocus = false}) => CarbonMenu(
  autofocus: autofocus,
  border: true,
  children: <Widget>[
    CarbonMenuItem(
      label: 'Cut',
      icon: CarbonIcons.cut,
      shortcut: 'Ctrl+X',
      onPressed: () {},
    ),
    CarbonMenuItemGroup(
      label: 'Font style',
      children: <Widget>[
        CarbonMenuItemSelectable(
          label: 'Bold',
          icon: CarbonIcons.textBold,
          shortcut: 'Ctrl+B',
          selected: true,
          onChanged: (_) {},
        ),
      ],
    ),
    CarbonMenuItemRadioGroup<String>(
      label: 'Theme',
      value: 'dark',
      onChanged: (_) {},
      options: const <(String, String)>[('light', 'Light')],
    ),
    CarbonMenuItem(
      label: 'Delete',
      icon: CarbonIcons.trashCan,
      kind: CarbonMenuItemKind.danger,
      onPressed: () {},
    ),
  ],
);

/// A menu whose only item opens a submenu.
Widget _shareMenu({VoidCallback? onClose}) => CarbonMenu(
  onClose: onClose,
  children: <Widget>[
    CarbonMenuItem(
      label: 'Share',
      submenu: <Widget>[CarbonMenuItem(label: 'Email', onPressed: () {})],
    ),
  ],
);

/// The label of the menu row that currently owns primary focus.
String? _focusedLabel(WidgetTester tester) {
  for (final Focus f in tester.widgetList<Focus>(find.byType(Focus))) {
    if (f.focusNode?.hasPrimaryFocus ?? false) {
      final Finder textIn = find.descendant(
        of: find.byWidget(f),
        matching: find.byType(Text),
      );
      if (textIn.evaluate().isNotEmpty) {
        return (textIn.evaluate().first.widget as Text).data;
      }
    }
  }
  return null;
}
