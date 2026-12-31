// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of the Carbide gallery and is licensed under the
// Apache License, Version 2.0. See the LICENSE file in the project root.

import 'dart:js_interop';
import 'dart:ui' as ui;
import 'dart:ui' show ViewFocusDirection, ViewFocusEvent, ViewFocusState;

import 'package:carbide/carbide.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final TextDirection direction in TextDirection.values) {
    testWidgets(
      'low-contrast native pointer and keyboard, $direction',
      (WidgetTester tester) =>
          _drivePointerAndKeyboard(tester, binding, direction),
    );
    for (final (bool iconOnly, bool lowContrast) in <(bool, bool)>[
      (false, false),
      (true, false),
      (false, true),
      (true, true),
    ]) {
      testWidgets('native switcher names, $direction iconOnly=$iconOnly '
          'lowContrast=$lowContrast', (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        final GlobalKey<_FixtureState> key = GlobalKey<_FixtureState>();
        try {
          await tester.pumpWidget(
            WidgetsApp(
              color: const Color(0xFFFFFFFF),
              builder: (_, _) => Directionality(
                textDirection: direction,
                child: CarbonTheme(
                  data: CarbonThemeData.white,
                  child: _Fixture(
                    key: key,
                    iconOnly: iconOnly,
                    lowContrast: lowContrast,
                  ),
                ),
              ),
            ),
          );
          await _settle(tester);
          _document.querySelectorAll('flutter-view').item(0)!.focus();
          tester.binding.handleViewFocusChanged(
            ViewFocusEvent(
              viewId: tester.view.viewId,
              state: ViewFocusState.focused,
              direction: ViewFocusDirection.undefined,
            ),
          );
          await _settle(tester);
          final _FixtureState state = key.currentState!;
          expect(_named('Liste anzeigen').length, 1);
          expect(_named('Grid view').length, 1);
          expect(_named('Archived view').length, 1);
          expect(
            _button('Liste anzeigen').getAttribute('aria-current'),
            'true',
          );
          expect(_button('Grid view').getAttribute('aria-current'), 'false');
          expect(
            _button('Archived view').getAttribute('aria-disabled'),
            'true',
          );
          // Labels belong to the button; its decorative icon adds no child.
          expect(
            _button('Liste anzeigen').querySelectorAll('[aria-label]').length,
            0,
          );
          _button('Grid view').click();
          await _settle(tester);
          expect(state.selected, 1);
          expect(state.changes, 1);
          expect(_button('Grid view').getAttribute('aria-current'), 'true');
          _button('Archived view').click();
          await _settle(tester);
          expect(state.selected, 1);
          expect(state.changes, 1);
          await tester.sendKeyEvent(
            direction == TextDirection.ltr
                ? LogicalKeyboardKey.arrowRight
                : LogicalKeyboardKey.arrowLeft,
            // Flutter infers physical keys from debug names, which are absent
            // in release mode. Supply the real key in both configurations.
            physicalKey: direction == TextDirection.ltr
                ? PhysicalKeyboardKey.arrowRight
                : PhysicalKeyboardKey.arrowLeft,
          );
          await _settle(tester);
          expect(state.selected, 0);
          expect(state.changes, 2);
          state.renameAndEnable();
          await _settle(tester);
          expect(_named('Liste anzeigen'), isEmpty);
          expect(_named('List view').length, 1);
          expect(_button('List view').getAttribute('aria-current'), 'true');
          expect(
            _button('Archived view').getAttribute('aria-disabled'),
            isNull,
          );
          _button('Archived view').click();
          await _settle(tester);
          expect(state.selected, 2);
          expect(state.changes, 3);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await _settle(tester);
          semantics.dispose();
        }
      });
    }
  }
}

/// Hovers, clicks and roves with DOM events on the page itself, and reads the
/// fills back from the browser's own rendering.
Future<void> _drivePointerAndKeyboard(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  TextDirection direction,
) async {
  binding.shouldPropagateDevicePointerEvents = true;
  final CarbonThemeData theme = CarbonThemeData.gray100;
  final GlobalKey<_FixtureState> key = GlobalKey<_FixtureState>();
  final GlobalKey boundary = GlobalKey();
  try {
    await tester.pumpWidget(
      WidgetsApp(
        color: theme.background,
        builder: (_, _) => Directionality(
          textDirection: direction,
          child: CarbonTheme(
            data: theme,
            child: RepaintBoundary(
              key: boundary,
              child: ColoredBox(
                color: theme.background,
                child: _Fixture(key: key, iconOnly: true, lowContrast: true),
              ),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    final _FixtureState state = key.currentState!;
    final _Element view = _document.querySelectorAll('flutter-view').item(0)!;
    Offset center(int index) =>
        tester.getCenter(find.byType(MouseRegion).at(index));
    // Between the 40px group's border and its 16px icon.
    Future<Color> fill(int index) =>
        _pixel(boundary, center(index) - const Offset(0, 14));
    final Color selected = Color.alphaBlend(
      theme.contentSwitcherSelected,
      theme.background,
    );
    final Color hovered = Color.alphaBlend(
      theme.contentSwitcherBackgroundHover,
      theme.background,
    );
    expect(await fill(0), _closeTo(selected));
    expect(await fill(1), _closeTo(theme.background));

    _pointer(view, 'pointermove', center(1));
    await _settle(tester);
    expect(await fill(1), _closeTo(hovered));
    _pointer(view, 'pointerdown', center(1));
    _pointer(view, 'pointerup', center(1));
    await _settle(tester);
    expect(state.selected, 1);
    expect(state.changes, 1);
    expect(await fill(1), _closeTo(selected));
    expect(await fill(0), _closeTo(theme.background));

    // The disabled segment neither fills nor selects.
    for (final String type in <String>[
      'pointermove',
      'pointerdown',
      'pointerup',
    ]) {
      _pointer(view, type, center(2));
    }
    await _settle(tester);
    expect(await fill(2), _closeTo(theme.background));
    expect(state.changes, 1);

    // The click moved focus to the group, so the keys rove from there.
    final String previous = direction == TextDirection.ltr
        ? 'ArrowLeft'
        : 'ArrowRight';
    for (final (String name, int expected) in <(String, int)>[
      (previous, 0),
      ('End', 1),
      ('Home', 0),
    ]) {
      _key(name);
      await _settle(tester);
      expect(state.selected, expected, reason: name);
      expect(await fill(expected), _closeTo(selected), reason: name);
    }
    expect(state.changes, 4);
    expect(tester.takeException(), isNull);
  } finally {
    binding.shouldPropagateDevicePointerEvents = false;
    await tester.pumpWidget(const SizedBox.shrink());
    await _settle(tester);
  }
}

Future<Color> _pixel(GlobalKey boundary, Offset position) async {
  final ui.Image image =
      await (boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary)
          .toImage();
  final ByteData bytes = (await image.toByteData())!;
  final int offset =
      (position.dy.floor() * image.width + position.dx.floor()) * 4;
  image.dispose();
  return Color.fromARGB(
    bytes.getUint8(offset + 3),
    bytes.getUint8(offset),
    bytes.getUint8(offset + 1),
    bytes.getUint8(offset + 2),
  );
}

/// Matches [expected] within one 8-bit step of blending error per channel.
Matcher _closeTo(Color expected) => isA<Color>()
    .having((Color c) => c.r, 'red', closeTo(expected.r, 1.5 / 255))
    .having((Color c) => c.g, 'green', closeTo(expected.g, 1.5 / 255))
    .having((Color c) => c.b, 'blue', closeTo(expected.b, 1.5 / 255));

void _pointer(_Element target, String type, Offset position) {
  target.dispatchEvent(
    _PointerEvent(
      type,
      _PointerOptions(
        clientX: position.dx,
        clientY: position.dy,
        pointerId: 1,
        pointerType: 'mouse',
        button: type == 'pointermove' ? -1 : 0,
        buttons: type == 'pointerdown' ? 1 : 0,
        bubbles: true,
        cancelable: true,
      ),
    ),
  );
}

void _key(String key) {
  for (final String type in <String>['keydown', 'keyup']) {
    _document.activeElement!.dispatchEvent(
      _KeyboardEvent(
        type,
        _KeyboardOptions(key: key, code: key, bubbles: true, cancelable: true),
      ),
    );
  }
}

class _Fixture extends StatefulWidget {
  const _Fixture({
    required this.iconOnly,
    required this.lowContrast,
    super.key,
  });
  final bool iconOnly;
  final bool lowContrast;
  @override
  State<_Fixture> createState() => _FixtureState();
}

class _FixtureState extends State<_Fixture> {
  int selected = 0;
  int changes = 0;
  bool disabled = true;
  String label = 'Liste anzeigen';
  void renameAndEnable() => setState(() {
    label = 'List view';
    disabled = false;
  });
  @override
  Widget build(BuildContext context) => Center(
    child: CarbonContentSwitcher(
      lowContrast: widget.lowContrast,
      selectedIndex: selected,
      onChanged: (int index) => setState(() {
        selected = index;
        changes++;
      }),
      switches: <CarbonSwitch>[
        CarbonSwitch(
          text: widget.iconOnly ? null : 'Visible list',
          icon: CarbonIcons.list,
          semanticLabel: label,
        ),
        const CarbonSwitch(icon: CarbonIcons.grid, semanticLabel: 'Grid view'),
        CarbonSwitch(
          icon: CarbonIcons.archive,
          semanticLabel: 'Archived view',
          disabled: disabled,
        ),
      ],
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await Future<void>.delayed(const Duration(milliseconds: 60));
  await tester.pumpAndSettle();
}

List<_Element> _named(String label) {
  final _NodeList nodes = _document.querySelectorAll(
    'flt-semantics[role="button"]',
  );
  return <_Element>[
    for (int i = 0; i < nodes.length; i++)
      if (nodes.item(i)!.getAttribute('aria-label') == label ||
          nodes.item(i)!.textContent?.trim() == label)
        nodes.item(i)!,
  ];
}

_Element _button(String label) => _named(label).single;

@JS('document')
external _Document get _document;

extension type _Document(JSObject _) implements JSObject {
  external _NodeList querySelectorAll(String selector);
  external _Element? get activeElement;
}

extension type _NodeList(JSObject _) implements JSObject {
  external int get length;
  external _Element? item(int index);
}

extension type _Element(JSObject _) implements JSObject {
  external String? get textContent;
  external String? getAttribute(String name);
  external _NodeList querySelectorAll(String selector);
  external void click();
  external void focus();
  external bool dispatchEvent(JSObject event);
}

@JS('PointerEvent')
extension type _PointerEvent._(JSObject _) implements JSObject {
  external factory _PointerEvent(String type, _PointerOptions options);
}

@JS()
@anonymous
extension type _PointerOptions._(JSObject _) implements JSObject {
  external factory _PointerOptions({
    required double clientX,
    required double clientY,
    required int pointerId,
    required String pointerType,
    required int button,
    required int buttons,
    required bool bubbles,
    required bool cancelable,
  });
}

@JS('KeyboardEvent')
extension type _KeyboardEvent._(JSObject _) implements JSObject {
  external factory _KeyboardEvent(String type, _KeyboardOptions options);
}

@JS()
@anonymous
extension type _KeyboardOptions._(JSObject _) implements JSObject {
  external factory _KeyboardOptions({
    required String key,
    required String code,
    required bool bubbles,
    required bool cancelable,
  });
}
