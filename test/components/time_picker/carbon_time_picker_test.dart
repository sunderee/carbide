// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey, rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/overlay_entries.dart';
import '../../support/true_type_metrics.dart';

/// The trailing selects mount an OverlayPortal, so the picker needs an Overlay
/// + TapRegionSurface — a real app's scaffold supplies both.
Widget _host(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  double scale = 1,
}) => Directionality(
  textDirection: direction,
  child: CarbonTheme(
    data: CarbonThemeData.white,
    child: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: TapRegionSurface(
        child: Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => Stack(
                children: <Widget>[
                  Positioned.fill(
                    // Tap-outside backdrop is test scaffolding; keep it out
                    // of the semantics tree so a11y sweeps only see the
                    // picker.
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTap: () {},
                    ),
                  ),
                  Align(alignment: Alignment.topLeft, child: child),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

List<CarbonSelectEntry<String>> _periods() => const <CarbonSelectEntry<String>>[
  CarbonSelectItem<String>(value: 'AM', label: 'AM'),
  CarbonSelectItem<String>(value: 'PM', label: 'PM'),
];

/// The widest `hh:mm` value in a twelve-hour field.
const String _fullValue = '12:59';

/// The warning glyph inside the picker, when it draws one.
Finder _warningIcon() => find.descendant(
  of: find.byType(CarbonTimePicker),
  matching: find.byWidgetPredicate(
    (Widget w) => w is CarbonIcon && w.icon == CarbonIcons.warningAltFilled,
  ),
);

/// The rendered width of the field box, default or fluid: the nearest sized
/// ancestor of the editor.
double _renderedFieldWidth(WidgetTester tester) => tester
    .getSize(
      find
          .ancestor(
            of: find.byType(EditableText),
            matching: find.byWidgetPredicate(
              (Widget w) => w is SizedBox && w.width != null,
            ),
          )
          .first,
    )
    .width;

/// The width [text] lays out at in `code-02` under [scale].
double _code02Width(String text, double scale) {
  final TextPainter painter = TextPainter(
    text: TextSpan(text: text, style: CarbonTypeStyles.code02),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(scale),
    maxLines: 1,
  )..layout();
  final double width = painter.width;
  painter.dispose();
  return width;
}

/// The distance from [inner]'s inline end to [outer]'s.
double _endInset(Rect outer, Rect inner, TextDirection direction) =>
    direction == TextDirection.ltr
    ? outer.right - inner.right
    : inner.left - outer.left;

/// Whether [rect] ends before [icon] starts along the inline axis.
bool _clearOf(Rect rect, Rect icon, TextDirection direction) =>
    direction == TextDirection.ltr
    ? rect.right <= icon.left
    : rect.left >= icon.right;

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('field', () {
    testWidgets('renders the label and placeholder', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonTimePicker(labelText: 'Time')));
      expect(find.text('Time'), findsOneWidget);
      expect(find.text('hh:mm'), findsOneWidget);
    });

    testWidgets('typing reports the value', (WidgetTester tester) async {
      String? value;
      await tester.pumpWidget(
        _host(
          CarbonTimePicker(
            labelText: 'Time',
            onChanged: (String v) => value = v,
          ),
        ),
      );
      await tester.enterText(find.byType(EditableText), '09:30');
      await tester.pump();
      expect(value, '09:30');
      // The placeholder hides once there is text.
      expect(find.text('hh:mm'), findsNothing);
    });

    testWidgets('the editable uses the code-02 monospace style', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonTimePicker(labelText: 'Time')));
      final TextStyle style = tester
          .widget<EditableText>(find.byType(EditableText))
          .style;
      expect(style.fontFamily, CarbonTypeStyles.code02.fontFamily);
      expect(style.fontSize, 14);
      expect(style.letterSpacing, 0.32);
    });

    double fieldBoxWidth(WidgetTester tester) => tester
        .widget<SizedBox>(
          find
              .ancestor(
                of: find.byType(CarbonField),
                matching: find.byType(SizedBox),
              )
              .first,
        )
        .width!;

    testWidgets('field is 4.875rem wide', (WidgetTester tester) async {
      await tester.pumpWidget(_host(const CarbonTimePicker(labelText: 'Time')));
      expect(fieldBoxWidth(tester), CarbonTimePicker.fieldWidth);
    });

    testWidgets('field widens to 6.175rem when invalid', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonTimePicker(
            labelText: 'Time',
            invalid: true,
            invalidText: 'Invalid time',
          ),
        ),
      );
      expect(fieldBoxWidth(tester), CarbonTimePicker.fieldWidthError);
      expect(find.text('Invalid time'), findsOneWidget);
    });

    testWidgets('a warned field widens to 6.175rem, default and fluid', (
      WidgetTester tester,
    ) async {
      for (final bool fluid in <bool>[false, true]) {
        await tester.pumpWidget(
          _host(
            CarbonTimePicker(
              key: ValueKey<bool>(fluid),
              labelText: 'Time',
              fluid: fluid,
              warn: true,
              warnText: 'Check the time',
            ),
          ),
        );
        expect(_renderedFieldWidth(tester), CarbonTimePicker.fieldWidthError);
        expect(find.text('Check the time'), findsOneWidget);
      }
    });

    testWidgets('exposes a text-field semantics node with the label', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(const CarbonTimePicker(labelText: 'Appointment time')),
      );
      expect(
        tester.getSemantics(find.byType(EditableText)),
        isSemantics(label: 'Appointment time', isTextField: true),
      );
      handle.dispose();
    });

    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      // The md field is 40px (_time-picker.scss block-size:
      // convert.to-rem(40px)) — below the 48dp android guideline, so pump
      // the real lg (48px) variant instead.
      await tester.pumpWidget(
        _host(
          CarbonTimePicker(
            labelText: 'Time',
            size: CarbonFieldSize.lg,
            children: <Widget>[
              CarbonTimePickerSelect<String>(
                labelText: 'AM/PM',
                value: 'AM',
                size: CarbonFieldSize.lg,
                items: _periods(),
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      );
      await expectA11y(tester);
      handle.dispose();
    });
  });

  // Upstream widens the input for `invalid || warn` after normalization
  // (TimePicker.tsx:209-210) and pads its end by spacing-08 so the value
  // clears the icon (_time-picker.scss:79-82).
  group('warning width (#452)', () {
    TrueTypeMetrics? mono;
    setUpAll(() async {
      // Font assets never load under `--platform chrome` (#271), where tests
      // draw placeholder glyphs anyway, so the ink checks are VM-only.
      if (!kIsWeb) {
        mono = TrueTypeMetrics(
          await rootBundle.load('fonts/IBMPlexMono-Regular.ttf'),
        );
      }
    });

    /// Expects every glyph of [_fullValue] to paint inside [editor].
    ///
    /// Carbon's 6.175rem leaves the value 42.8px, while code-02 lays `12:59`
    /// out at 43.6px. The excess is the 0.32px tracking after the last digit
    /// and that digit's right side bearing, which paint nothing, so the check
    /// narrows each glyph's box to the outline bounds in the bundled font.
    void expectInkInside(WidgetTester tester, Rect editor, double scale) {
      final TrueTypeMetrics? font = mono;
      if (font == null) return;
      final RenderEditable editable = tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      final Matrix4 toGlobal = editable.getTransformTo(null);
      final double fontSize = TextScaler.linear(scale).scale(14);
      for (int i = 0; i < _fullValue.length; i++) {
        final Rect box = MatrixUtils.transformRect(
          toGlobal,
          editable
              .getBoxesForSelection(
                TextSelection(baseOffset: i, extentOffset: i + 1),
              )
              .single
              .toRect(),
        );
        final ({double start, double end})? ink = font.inkExtentOf(
          _fullValue.codeUnitAt(i),
        );
        if (ink == null) continue;
        final String glyph = _fullValue[i];
        expect(
          box.left + ink.start * fontSize,
          greaterThanOrEqualTo(editor.left),
          reason: '"$glyph" starts inside the editor',
        );
        expect(
          box.left + ink.end * fontSize,
          lessThanOrEqualTo(editor.right),
          reason: '"$glyph" ends inside the editor',
        );
      }
    }

    for (final TextDirection direction in TextDirection.values) {
      for (final double scale in <double>[1, 1.3, 2]) {
        testWidgets('the full $_fullValue shows beside the icon at ${scale}x '
            '(${direction.name})', (WidgetTester tester) async {
          await tester.pumpWidget(
            _host(
              const CarbonTimePicker(
                labelText: 'Time',
                initialValue: _fullValue,
                warn: true,
                warnText: 'Check the time',
              ),
              direction: direction,
              scale: scale,
            ),
          );

          final Rect field = tester.getRect(find.byType(CarbonField));
          final Rect editor = tester.getRect(find.byType(EditableText));
          final Rect icon = tester.getRect(_warningIcon());
          expect(_endInset(field, icon, direction), CarbonField.paddingInline);
          expect(_clearOf(editor, icon, direction), isTrue);
          // 6.175rem at 1x; beyond it the field grows by as much as the value
          // does (docs/text-scaling.md).
          expect(
            field.width,
            closeTo(
              CarbonTimePicker.fieldWidthError +
                  _code02Width(_fullValue, scale) -
                  _code02Width(_fullValue, 1),
              1e-6,
            ),
          );
          expectInkInside(tester, editor, scale);
        });
      }

      testWidgets('warning keeps the invalid geometry (${direction.name})', (
        WidgetTester tester,
      ) async {
        Future<List<Rect>> geometry({required bool invalid}) async {
          await tester.pumpWidget(
            _host(
              CarbonTimePicker(
                labelText: 'Time',
                initialValue: _fullValue,
                invalid: invalid,
                warn: !invalid,
              ),
              direction: direction,
            ),
          );
          return <Rect>[
            tester.getRect(find.byType(CarbonField)),
            tester.getRect(find.byType(EditableText)),
            tester.getRect(
              find.descendant(
                of: find.byType(CarbonField),
                matching: find.byType(CarbonIcon),
              ),
            ),
          ];
        }

        final List<Rect> invalid = await geometry(invalid: true);
        expect(invalid.first.width, CarbonTimePicker.fieldWidthError);
        // Upstream's content box: 16px start and spacing-08 end padding.
        expect(
          invalid[1].width,
          closeTo(
            CarbonTimePicker.fieldWidthError -
                CarbonField.paddingInline -
                CarbonSpacing.spacing08,
            1e-6,
          ),
        );
        expect(await geometry(invalid: false), invalid);
      });
    }

    for (final double scale in <double>[1, 1.3, 2]) {
      testWidgets('fluid warned and unflagged fields fit the laid-out '
          '$_fullValue at ${scale}x', (WidgetTester tester) async {
        for (final (bool fluid, bool warn) in <(bool, bool)>[
          (true, true),
          (false, false),
        ]) {
          await tester.pumpWidget(
            _host(
              CarbonTimePicker(
                key: ValueKey<bool>(fluid),
                labelText: 'Time',
                initialValue: _fullValue,
                fluid: fluid,
                warn: warn,
              ),
              scale: scale,
            ),
          );
          expect(
            tester.getSize(find.byType(EditableText)).width,
            greaterThanOrEqualTo(_code02Width(_fullValue, scale)),
          );
          // The fluid field reserves no in-field icon (#450).
          expect(_warningIcon(), findsNothing);
        }
      });
    }

    testWidgets('a warned field meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      // The md field is 40px (_time-picker.scss block-size:
      // convert.to-rem(40px)), below the 48dp android guideline, so pump the
      // real lg (48px) variant instead.
      await tester.pumpWidget(
        _host(
          CarbonTimePicker(
            labelText: 'Time',
            initialValue: _fullValue,
            size: CarbonFieldSize.lg,
            warn: true,
            warnText: 'Check the time',
            children: <Widget>[
              CarbonTimePickerSelect<String>(
                labelText: 'AM/PM',
                value: 'PM',
                size: CarbonFieldSize.lg,
                items: _periods(),
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      );
      expect(_warningIcon(), findsOneWidget);
      await expectA11y(tester);
      handle.dispose();
    });
  });

  group('selects', () {
    testWidgets('inline selects render and change value', (
      WidgetTester tester,
    ) async {
      String? period;
      await tester.pumpWidget(
        _host(
          CarbonTimePicker(
            labelText: 'Time',
            children: <Widget>[
              CarbonTimePickerSelect<String>(
                labelText: 'AM/PM',
                value: 'AM',
                items: _periods(),
                onChanged: (String v) => period = v,
              ),
            ],
          ),
        ),
      );
      expect(find.text('AM'), findsOneWidget);
      await tester.tap(find.text('AM'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PM').last);
      await tester.pumpAndSettle();
      expect(period, 'PM');
    });

    testWidgets('a select sits a 2px (spacing-01) gap after the field', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonTimePicker(
            labelText: 'Time',
            children: <Widget>[
              CarbonTimePickerSelect<String>(
                labelText: 'AM/PM',
                value: 'AM',
                items: _periods(),
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      );
      final Padding pad = tester.widget<Padding>(
        find
            .ancestor(
              of: find.byType(CarbonTimePickerSelect<String>),
              matching: find.byType(Padding),
            )
            .first,
      );
      expect(
        (pad.padding.resolve(TextDirection.ltr)).left,
        CarbonSpacing.spacing01,
      );
    });
  });

  // Keyboard spec: upstream renders a native <input> followed by native
  // <select>s in DOM order (documentation/carbon/packages/react/src/
  // components/TimePicker/TimePicker.tsx and
  // TimePickerSelect/TimePickerSelect.tsx), so Tab runs field → AM/PM
  // select, typing lands in the focused field, and the selects keep
  // Carbon's select keyboard model (Enter/Space/Down opens, arrows move,
  // Enter/Space commits — documentation/carbon-website/src/pages/
  // components/pagination/accessibility.mdx describes it for selects).
  group('keyboard & focus (#231)', () {
    /// The bare test host has no WidgetsApp, so install the Tab →
    /// focus-traversal wiring an app scaffold would normally provide.
    Widget tabTraversal(Widget child) => Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.tab): NextFocusIntent(),
        SingleActivator(LogicalKeyboardKey.tab, shift: true):
            PreviousFocusIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          NextFocusIntent: NextFocusAction(),
          PreviousFocusIntent: PreviousFocusAction(),
        },
        child: FocusTraversalGroup(child: child),
      ),
    );

    Future<FocusNode> pumpPicker(
      WidgetTester tester, {
      ValueChanged<String>? onFieldChanged,
      ValueChanged<String>? onPeriodChanged,
    }) async {
      final FocusNode field = FocusNode(debugLabel: 'time field');
      addTearDown(field.dispose);
      await tester.pumpWidget(
        _host(
          tabTraversal(
            CarbonTimePicker(
              labelText: 'Time',
              focusNode: field,
              onChanged: onFieldChanged,
              children: <Widget>[
                CarbonTimePickerSelect<String>(
                  labelText: 'AM/PM',
                  value: 'AM',
                  items: _periods(),
                  onChanged: onPeriodChanged ?? (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      return field;
    }

    testWidgets('Tab moves from the time field to the AM/PM select', (
      WidgetTester tester,
    ) async {
      final FocusNode field = await pumpPicker(tester);
      field.requestFocus();
      await tester.pump();
      expect(field.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(field.hasPrimaryFocus, isFalse);
      final BuildContext? focused =
          tester.binding.focusManager.primaryFocus?.context;
      expect(
        focused
            ?.findAncestorWidgetOfExactType<CarbonTimePickerSelect<String>>(),
        isNotNull,
      );
    });

    testWidgets('the focused field shows its focus chrome and takes '
        'keyboard entry', (WidgetTester tester) async {
      String? value;
      final FocusNode field = await pumpPicker(
        tester,
        onFieldChanged: (String v) => value = v,
      );
      field.requestFocus();
      // One pump applies the focus change, the next rebuilds the chrome.
      await tester.pump();
      await tester.pump();

      // The time field's chrome reflects keyboard focus.
      expect(
        find.byWidgetPredicate((Widget w) => w is CarbonField && w.focused),
        findsOneWidget,
      );

      await tester.enterText(find.byType(EditableText), '10:45');
      await tester.pump();
      expect(value, '10:45');
    });

    testWidgets('the AM/PM select opens with Enter, arrows move and Enter '
        'commits', (WidgetTester tester) async {
      String? period;
      final FocusNode field = await pumpPicker(
        tester,
        onPeriodChanged: (String v) => period = v,
      );
      field.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      // Enter opens the menu on the focused select; PM becomes visible.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('PM'), findsOneWidget);

      // Down highlights PM; Enter commits it and closes the menu.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(period, 'PM');
      expect(find.text('PM'), findsNothing);
    });

    testWidgets('Escape closes the select menu and keeps focus on it', (
      WidgetTester tester,
    ) async {
      final FocusNode field = await pumpPicker(tester);
      field.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.text('PM'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('PM'), findsNothing);
      final BuildContext? focused =
          tester.binding.focusManager.primaryFocus?.context;
      expect(
        focused
            ?.findAncestorWidgetOfExactType<CarbonTimePickerSelect<String>>(),
        isNotNull,
      );
    });
  });

  group('goldens', () {
    testWidgets('time picker with AM/PM select across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'time_picker',
        containsText: true,
        size: const Size(220, 90),
        builder: (BuildContext context) => Align(
          alignment: Alignment.topLeft,
          child: CarbonTimePicker(
            labelText: 'Time',
            initialValue: '09:30',
            children: <Widget>[
              CarbonTimePickerSelect<String>(
                labelText: 'AM/PM',
                value: 'AM',
                items: _periods(),
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      );
    });

    testWidgets('warned default and fluid pickers across themes/RTL', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'time_picker_warning',
        containsText: true,
        size: const Size(240, 230),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => Align(
          alignment: AlignmentDirectional.topStart,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final bool fluid in <bool>[false, true]) ...<Widget>[
                if (fluid) const SizedBox(height: 16),
                CarbonTimePicker(
                  labelText: 'Time',
                  initialValue: _fullValue,
                  fluid: fluid,
                  warn: true,
                  warnText: 'Check the time',
                  // The 80px fluid select wraps its label; its own goldens
                  // cover it.
                  children: <Widget>[
                    if (!fluid)
                      CarbonTimePickerSelect<String>(
                        labelText: 'AM/PM',
                        value: 'PM',
                        items: _periods(),
                        onChanged: (_) {},
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );
    });
  });
}
