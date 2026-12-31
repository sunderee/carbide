// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/tab_traversal.dart';

/// Builds one selection control; every activation calls [onActivate].
typedef _ControlBuilder = Widget Function(VoidCallback? onActivate);

final Map<String, _ControlBuilder> _controls = <String, _ControlBuilder>{
  'checkbox': (VoidCallback? onActivate) => CarbonCheckbox(
    label: 'Control',
    value: false,
    onChanged: onActivate == null ? null : (_) => onActivate(),
  ),
  'inline checkbox': (VoidCallback? onActivate) => CarbonInlineCheckbox(
    semanticsLabel: 'Control',
    value: false,
    onChanged: onActivate == null ? null : (_) => onActivate(),
  ),
  'radio button': (VoidCallback? onActivate) => CarbonRadioButton(
    label: 'Control',
    selected: false,
    onSelected: onActivate,
  ),
  'toggle': (VoidCallback? onActivate) => CarbonToggle(
    labelText: 'Control',
    toggled: false,
    onToggled: onActivate == null ? null : (_) => onActivate(),
  ),
  'radio tile': (VoidCallback? onActivate) => CarbonRadioTile(
    selected: false,
    onSelected: onActivate,
    child: const Text('Control'),
  ),
  'selectable tile': (VoidCallback? onActivate) => CarbonSelectableTile(
    selected: false,
    onChanged: onActivate == null ? null : (_) => onActivate(),
    child: const Text('Control'),
  ),
  'selectable tag': (VoidCallback? onActivate) => CarbonSelectableTag(
    label: 'Control',
    selected: false,
    onChanged: onActivate == null ? null : (_) => onActivate(),
  ),
};

final Map<String, Widget> _readOnlyControls = <String, Widget>{
  'checkbox': CarbonCheckbox(
    label: 'Control',
    value: false,
    readOnly: true,
    onChanged: (_) => fail('read-only'),
  ),
  'radio button': CarbonRadioButton(
    label: 'Control',
    selected: false,
    readOnly: true,
    onSelected: () => fail('read-only'),
  ),
  'toggle': CarbonToggle(
    labelText: 'Control',
    toggled: false,
    readOnly: true,
    onToggled: (_) => fail('read-only'),
  ),
};

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: CarbonTheme(
    data: CarbonThemeData.white,
    child: Center(
      child: SizedBox(
        width: 280,
        child: tabTraversal(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              child,
              CarbonButton(label: 'After', onPressed: () {}),
            ],
          ),
        ),
      ),
    ),
  ),
);

/// The region of the control under test, which comes before the button.
Finder get _region => find.byType(CarbonInteraction).first;

FocusNode _node(WidgetTester tester) => focusNodeOf(
  tester,
  find.descendant(of: _region, matching: find.byType(GestureDetector)).first,
);

/// Whether the control is styled as focused, which draws its ring.
bool _showsFocus(WidgetTester tester) {
  final BuildContext context = tester.element(
    find.descendant(of: _region, matching: find.byType(ListenableBuilder)),
  );
  final ListenableBuilder builder = context.widget as ListenableBuilder;
  return (builder.listenable as WidgetStatesController).value.contains(
    WidgetState.focused,
  );
}

Future<void> _click(
  WidgetTester tester, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
}) async {
  await tester.tap(_region, kind: kind);
  await tester.pumpAndSettle();
}

void main() {
  // `alwaysTraditional` is what a desktop or web app gets for a mouse.
  setUp(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional,
  );
  tearDown(
    () => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic,
  );

  for (final MapEntry<String, _ControlBuilder>(
        key: String name,
        value: _ControlBuilder build,
      )
      in _controls.entries) {
    group('$name (#500)', () {
      testWidgets('a click activates and focuses without the ring', (
        WidgetTester tester,
      ) async {
        int activations = 0;
        await tester.pumpWidget(_host(build(() => activations++)));
        await _click(tester);

        expect(activations, 1);
        expect(_node(tester).hasPrimaryFocus, isTrue);
        expect(_showsFocus(tester), isFalse);

        await pressKey(tester, LogicalKeyboardKey.space);
        expect(activations, 2);
        expect(_showsFocus(tester), isTrue);
      });

      testWidgets('Tab continues from a clicked control', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(_host(build(() {})));
        await _click(tester);
        await pressKey(tester, LogicalKeyboardKey.tab);
        expect(focusNodeOf(tester, find.text('After')).hasPrimaryFocus, isTrue);
        expect(_showsFocus(tester), isFalse);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await pressKey(tester, LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        expect(_node(tester).hasPrimaryFocus, isTrue);
        expect(_showsFocus(tester), isTrue);
      });

      testWidgets('a disabled control takes no focus', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(_host(build(null)));
        await _click(tester);
        expect(_node(tester).hasFocus, isFalse);
      });
    });
  }

  for (final MapEntry<String, Widget>(key: String name, value: Widget control)
      in _readOnlyControls.entries) {
    testWidgets('a click focuses a read-only $name without activating it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(control));
      await _click(tester);
      expect(_node(tester).hasPrimaryFocus, isTrue);
      expect(_showsFocus(tester), isFalse);
    });
  }

  group('focus highlight after a click', () {
    Widget checkbox({FocusNode? focusNode}) => _host(
      CarbonCheckbox(
        label: 'Control',
        value: false,
        focusNode: focusNode,
        onChanged: (_) {},
      ),
    );

    testWidgets('touch focuses, and a key press then shows the ring', (
      WidgetTester tester,
    ) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
      await tester.pumpWidget(checkbox());
      await _click(tester, kind: PointerDeviceKind.touch);
      expect(_node(tester).hasPrimaryFocus, isTrue);
      expect(_showsFocus(tester), isFalse);
      await pressKey(tester, LogicalKeyboardKey.keyA);
      expect(_showsFocus(tester), isTrue);
    });

    testWidgets('clicking a keyboard-focused control hides the ring', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(checkbox());
      await tester.pump();
      await pressKey(tester, LogicalKeyboardKey.tab);
      expect(_showsFocus(tester), isTrue);
      await _click(tester);
      expect(_node(tester).hasPrimaryFocus, isTrue);
      expect(_showsFocus(tester), isFalse);
    });

    testWidgets('a modifier key alone does not show the ring', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(checkbox());
      await _click(tester);
      await pressKey(tester, LogicalKeyboardKey.metaLeft);
      expect(_showsFocus(tester), isFalse);
    });

    testWidgets('programmatic focus shows the ring again after a blur', (
      WidgetTester tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(checkbox(focusNode: node));
      await _click(tester);
      node.unfocus();
      await tester.pumpAndSettle();
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(_showsFocus(tester), isTrue);
    });

    testWidgets('leaving and re-entering the window keeps the ring off', (
      WidgetTester tester,
    ) async {
      FocusManager.instance.listenToApplicationLifecycleChangesIfSupported();
      await tester.pumpWidget(checkbox());
      await _click(tester);
      final FocusNode node = _node(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      expect(node.hasFocus, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(node.hasPrimaryFocus, isTrue);
      expect(_showsFocus(tester), isFalse);
    }, variant: TargetPlatformVariant.desktop());
  });

  testWidgets('focus requested by the callback wins over the tap', (
    WidgetTester tester,
  ) async {
    final FocusNode other = FocusNode();
    addTearDown(other.dispose);
    await tester.pumpWidget(
      _host(
        Column(
          children: <Widget>[
            CarbonCheckbox(
              label: 'Control',
              value: false,
              onChanged: (_) => other.requestFocus(),
            ),
            Focus(focusNode: other, child: const SizedBox.shrink()),
          ],
        ),
      ),
    );
    await _click(tester);
    expect(other.hasPrimaryFocus, isTrue);
  });

  testWidgets('arrow keys from a clicked radio tile show the next ring', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        CarbonTileGroup<int>(
          legend: 'Plan',
          value: 0,
          onChanged: (_) {},
          options: const <(int, Widget)>[(0, Text('Free')), (1, Text('Pro'))],
        ),
      ),
    );
    bool ring(int index) => tester
        .widget<CarbonFocusRing>(
          find.descendant(
            of: find.byType(CarbonRadioTile).at(index),
            matching: find.byType(CarbonFocusRing),
          ),
        )
        .visible;
    await _click(tester);
    expect(ring(0), isFalse);
    await pressKey(tester, LogicalKeyboardKey.arrowDown);
    expect(ring(0), isFalse);
    expect(ring(1), isTrue);
  });

  testWidgets('the padding of an inline checkbox follows the same rule', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        CarbonInlineCheckbox(
          semanticsLabel: 'Control',
          value: false,
          targetSize: const Size.square(48),
          onChanged: (_) {},
        ),
      ),
    );
    await tester.tapAt(
      tester.getCenter(_region) - const Offset(20, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(_node(tester).hasPrimaryFocus, isTrue);
    expect(_showsFocus(tester), isFalse);
  });

  testWidgets('the padding of a table row radio follows the same rule', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        CarbonDataTable(
          columns: const <CarbonTableColumn>[CarbonTableColumn(title: 'Name')],
          rows: const <CarbonTableRow>[
            CarbonTableRow(cells: <Widget>[Text('Load')]),
          ],
          selection: CarbonTableSelection.single,
          selectedRows: const <int>{},
          onSelectionChanged: (_) {},
        ),
      ),
    );
    await tester.tapAt(
      tester.getCenter(_region) - const Offset(16, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(_node(tester).hasPrimaryFocus, isTrue);
    expect(_showsFocus(tester), isFalse);
  });

  testWidgets('a button does not take focus on click', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(CarbonButton(label: 'Go', onPressed: () {})));
    await _click(tester);
    expect(_node(tester).hasFocus, isFalse);
  });
}
