// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: CarbonTheme(
    data: CarbonThemeData.white,
    child: Center(child: SizedBox(width: 340, child: child)),
  ),
);

BoxDecoration _boxOf(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(CarbonTextArea),
        matching: find.byType(DecoratedBox),
      ),
    )
    .map((DecoratedBox d) => d.decoration as BoxDecoration)
    .firstWhere((BoxDecoration d) => d.color != null);

/// The field box: the bordered surface around the editor.
Finder _field() => find
    .descendant(
      of: find.byType(CarbonTextArea),
      matching: find.byWidgetPredicate(
        (Widget w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).color != null,
      ),
    )
    .first;

/// The status glyph, when the text area draws one.
Finder _statusIcon() => find.descendant(
  of: find.byType(CarbonTextArea),
  matching: find.byWidgetPredicate(
    (Widget w) =>
        w is CarbonIcon &&
        (w.icon == CarbonIcons.warningFilled ||
            w.icon == CarbonIcons.warningAltFilled),
  ),
);

const Widget _aiLabel = CarbonAILabel(size: CarbonAILabelSize.mini);

/// Hosts [child] at [scale] in [direction], 340px wide.
Widget _directionalHost(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  double scale = 1,
}) => Directionality(
  textDirection: direction,
  child: MediaQuery(
    data: MediaQueryData(
      textScaler: TextScaler.linear(scale),
      disableAnimations: true,
    ),
    child: CarbonTheme(
      data: CarbonThemeData.white,
      child: Center(child: SizedBox(width: 340, child: child)),
    ),
  ),
);

/// The distance from [inner]'s inline end to [outer]'s.
double _endInset(Rect outer, Rect inner, TextDirection direction) =>
    direction == TextDirection.ltr
    ? outer.right - inner.right
    : inner.left - outer.left;

/// Whether [text] stays clear of [icon]'s column on the inline-end side.
bool _clearOf(Rect text, Rect icon, TextDirection direction) =>
    direction == TextDirection.ltr
    ? text.right <= icon.left
    : text.left >= icon.right;

const String _longValue =
    'A longer note that wraps across several lines of the text area, with '
    'an unbroken token WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW '
    'so that a forced break also has to stop before the status icon.';

void main() {
  final CarbonThemeData theme = CarbonThemeData.white;

  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('spec locks (_text-area.scss)', () {
    testWidgets('field bg + 1px border-strong bottom; multiline; min 40', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_host(const CarbonTextArea(labelText: 'Bio')));
      final BoxDecoration box = _boxOf(tester);
      expect(box.color, theme.field01);
      final Border border = box.border! as Border;
      expect(border.bottom.width, 1);
      expect(border.bottom.color, theme.borderStrong01);

      final EditableText editable = tester.widget<EditableText>(
        find.byType(EditableText),
      );
      expect(editable.maxLines, isNull);
      expect(editable.minLines, 4);
      expect(CarbonTextArea.minHeight, 40);
    });
  });

  group('counter', () {
    testWidgets('character counter shows N/max and updates on entry', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonTextArea(
            labelText: 'Note',
            initialValue: 'abc',
            enableCounter: true,
            maxCount: 100,
          ),
        ),
      );
      expect(find.text('3/100'), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'abcd');
      await tester.pump();
      expect(find.text('4/100'), findsOneWidget);
    });

    testWidgets('word counter counts whitespace-separated words', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonTextArea(
            labelText: 'Note',
            initialValue: 'hello there world',
            enableCounter: true,
            maxCount: 50,
            counterMode: CarbonCounterMode.word,
          ),
        ),
      );
      expect(find.text('3/50'), findsOneWidget);
    });
  });

  group('states', () {
    testWidgets('disabled greys + transparent border; invalid shows message', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(const CarbonTextArea(labelText: 'D', disabled: true)),
      );
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).readOnly,
        isTrue,
      );
      expect(
        (_boxOf(tester).border! as Border).bottom.color,
        const Color(0x00000000),
      );

      await tester.pumpWidget(
        _host(
          const CarbonTextArea(
            labelText: 'E',
            invalid: true,
            invalidText: 'Too long',
            helperText: 'Helper',
          ),
        ),
      );
      expect(find.text('Too long'), findsOneWidget);
      expect(find.text('Helper'), findsNothing);
    });
  });

  // `.cds--text-area__invalid-icon` (_text-area.scss:80-94) and the
  // decorator offsets (_text-area.scss:178-228); TextArea.tsx:642-650.
  group('status icon (#451)', () {
    final List<(String, bool, CarbonIconData, Color)> kinds =
        <(String, bool, CarbonIconData, Color)>[
          ('invalid', true, CarbonIcons.warningFilled, theme.supportError),
          ('warn', false, CarbonIcons.warningAltFilled, theme.supportWarning),
        ];

    for (final TextDirection direction in TextDirection.values) {
      for (final (String kind, bool invalid, CarbonIconData glyph, Color color)
          in kinds) {
        testWidgets('$kind: 12px from the top, 16px from the end '
            '(${direction.name})', (WidgetTester tester) async {
          await tester.pumpWidget(
            _directionalHost(
              CarbonTextArea(
                labelText: 'Notes',
                invalid: invalid,
                invalidText: 'Error',
                warn: !invalid,
                warnText: 'Warning',
              ),
              direction: direction,
            ),
          );

          expect(_statusIcon(), findsOneWidget);
          final CarbonIcon icon = tester.widget<CarbonIcon>(_statusIcon());
          expect(icon.icon, glyph);
          expect(icon.color, color);
          final Rect field = tester.getRect(_field());
          final Rect rect = tester.getRect(_statusIcon());
          expect(rect.size, const Size.square(16));
          expect(rect.top - field.top, CarbonSpacing.spacing04);
          expect(_endInset(field, rect, direction), CarbonField.paddingInline);
          // The editor stops 8px short of the icon.
          final Rect editor = tester.getRect(find.byType(EditableText));
          expect(_endInset(field, editor, direction), CarbonSpacing.spacing08);
        });
      }

      testWidgets('an AI label moves to spacing-08 beside the icon '
          '(${direction.name})', (WidgetTester tester) async {
        Future<void> pump({required bool invalid}) => tester.pumpWidget(
          _directionalHost(
            CarbonTextArea(
              labelText: 'Prompt',
              aiLabel: _aiLabel,
              invalid: invalid,
              invalidText: 'Error',
            ),
            direction: direction,
          ),
        );
        Rect rectOf(Finder finder) => tester.getRect(finder);

        await pump(invalid: false);
        expect(_statusIcon(), findsNothing);
        expect(
          _endInset(
            rectOf(_field()),
            rectOf(find.byType(CarbonAILabel)),
            direction,
          ),
          CarbonSpacing.spacing05,
        );
        final State<StatefulWidget> label = tester.state(
          find.byType(CarbonAILabel),
        );
        final EditableTextState editor = tester.state(
          find.byType(EditableText),
        );

        await pump(invalid: true);
        final Rect field = rectOf(_field());
        final Rect ai = rectOf(find.byType(CarbonAILabel));
        final Rect icon = rectOf(_statusIcon());
        final Rect text = rectOf(find.byType(EditableText));
        expect(ai.top - field.top, CarbonSpacing.spacing04);
        expect(_endInset(field, ai, direction), CarbonSpacing.spacing08);
        expect(_endInset(field, icon, direction), CarbonField.paddingInline);
        // padding-inline-end: $spacing-10 keeps text clear of both.
        expect(_endInset(field, text, direction), CarbonSpacing.spacing10);
        expect(_clearOf(ai, icon, direction), isTrue);
        expect(_clearOf(text, ai, direction), isTrue);
        // Toggling validation keeps the label and the editor mounted.
        expect(tester.state(find.byType(CarbonAILabel)), same(label));
        expect(tester.state(find.byType(EditableText)), same(editor));

        await pump(invalid: false);
        expect(_statusIcon(), findsNothing);
        expect(
          _endInset(
            rectOf(_field()),
            rectOf(find.byType(CarbonAILabel)),
            direction,
          ),
          CarbonSpacing.spacing05,
        );
        expect(tester.state(find.byType(CarbonAILabel)), same(label));
        expect(tester.state(find.byType(EditableText)), same(editor));
      });

      for (final double scale in <double>[1, 1.3, 2]) {
        testWidgets('text wraps before the icon at ${scale}x '
            '(${direction.name})', (WidgetTester tester) async {
          // Browser test fonts draw wide placeholder glyphs; leave room for
          // the extra lines at 2x.
          await tester.binding.setSurfaceSize(const Size(800, 1600));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.pumpWidget(
            _directionalHost(
              const CarbonTextArea(
                labelText: 'Notes',
                initialValue: _longValue,
                invalid: true,
                invalidText: 'Error',
              ),
              direction: direction,
              scale: scale,
            ),
          );

          final Rect icon = tester.getRect(_statusIcon());
          expect(
            _clearOf(
              tester.getRect(find.byType(EditableText)),
              icon,
              direction,
            ),
            isTrue,
          );
          // Every visible character stays clear of the icon's column. A
          // space at a line break hangs past the line end but paints
          // nothing, so whitespace is skipped.
          final RenderEditable editable = tester
              .state<EditableTextState>(find.byType(EditableText))
              .renderEditable;
          final Matrix4 toGlobal = editable.getTransformTo(null);
          final List<Rect> glyphs = <Rect>[
            for (int i = 0; i < _longValue.length; i++)
              if (_longValue[i].trim().isNotEmpty)
                for (final TextBox box in editable.getBoxesForSelection(
                  TextSelection(baseOffset: i, extentOffset: i + 1),
                ))
                  MatrixUtils.transformRect(toGlobal, box.toRect()),
          ];
          expect(
            <double>{for (final Rect glyph in glyphs) glyph.top}.length,
            greaterThan(2),
            reason: 'the value wraps over several lines',
          );
          for (final Rect glyph in glyphs) {
            expect(glyph.overlaps(icon), isFalse);
            expect(_clearOf(glyph, icon, direction), isTrue);
          }
        });
      }
    }

    testWidgets('read-only, disabled and fluid fields draw no icon', (
      WidgetTester tester,
    ) async {
      final Map<String, CarbonTextArea> areas = <String, CarbonTextArea>{
        'read-only invalid': const CarbonTextArea(
          labelText: 'Notes',
          readOnly: true,
          invalid: true,
        ),
        'disabled warn': const CarbonTextArea(
          labelText: 'Notes',
          disabled: true,
          warn: true,
        ),
        'fluid invalid': const CarbonTextArea(
          labelText: 'Notes',
          fluid: true,
          invalid: true,
          aiLabel: _aiLabel,
        ),
        'fluid warn': const CarbonTextArea(
          labelText: 'Notes',
          fluid: true,
          warn: true,
          aiLabel: _aiLabel,
        ),
      };
      for (final MapEntry<String, CarbonTextArea> area in areas.entries) {
        await tester.pumpWidget(_directionalHost(area.value));
        final Rect field = tester.getRect(_field());
        expect(_statusIcon(), findsNothing, reason: area.key);
        expect(
          _endInset(
            field,
            tester.getRect(find.byType(EditableText)),
            TextDirection.ltr,
          ),
          CarbonField.paddingInline,
          reason: area.key,
        );
        if (area.value.aiLabel != null) {
          expect(
            _endInset(
              field,
              tester.getRect(find.byType(CarbonAILabel)),
              TextDirection.ltr,
            ),
            CarbonSpacing.spacing05,
            reason: area.key,
          );
        }
      }
    });

    for (final (String kind, bool invalid, _, _) in kinds) {
      testWidgets('$kind meets tap-target and label guidelines', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _host(
            CarbonTextArea(
              labelText: 'Bio',
              invalid: invalid,
              invalidText: 'Error',
              warn: !invalid,
              warnText: 'Warning',
            ),
          ),
        );
        expect(_statusIcon(), findsOneWidget);
        await expectA11y(tester);
        handle.dispose();
      });
    }
  });

  group('fluid + semantics', () {
    testWidgets('fluid hides the outer label row (label moves inside)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonTextArea(
            labelText: 'Fluid',
            initialValue: 'x',
            fluid: true,
          ),
        ),
      );
      // Label rendered once, inside the box (above the editable).
      expect(find.text('Fluid'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Fluid')).dy,
        lessThan(tester.getTopLeft(find.byType(EditableText)).dy),
      );
    });

    testWidgets('exposes a text field with its label', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(const CarbonTextArea(labelText: 'Comments')),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Comments')),
        isSemantics(label: 'Comments', isTextField: true),
      );
      handle.dispose();
    });

    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(const CarbonTextArea(labelText: 'Bio')));
      await expectA11y(tester);
      handle.dispose();
    });
  });

  group('word-count hint (#460)', () {
    String hintOf(WidgetTester tester) => tester
        .getSemantics(find.bySemanticsLabel('Note'))
        .getSemanticsData()
        .hint;

    testWidgets('defaults to English and follows the text', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const CarbonTextArea(
            labelText: 'Note',
            initialValue: 'hello there world',
            maxCount: 50,
            counterMode: CarbonCounterMode.word,
          ),
        ),
      );
      expect(hintOf(tester), '3 of 50 words');

      await tester.enterText(find.byType(EditableText), 'hello there');
      await tester.pump();
      expect(hintOf(tester), '2 of 50 words');
      handle.dispose();
    });

    testWidgets('a custom hint receives the count and maxCount', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      Future<void> pump(String unit) => tester.pumpWidget(
        _host(
          CarbonTextArea(
            labelText: 'Note',
            initialValue: 'hallo schöne Welt',
            enableCounter: true,
            maxCount: 50,
            counterMode: CarbonCounterMode.word,
            wordCountHint: (int count, int maxCount) =>
                '$count von $maxCount $unit',
          ),
        ),
      );
      await pump('Wörtern');
      expect(hintOf(tester), '3 von 50 Wörtern');
      expect(find.text('3/50'), findsOneWidget);

      await tester.enterText(find.byType(EditableText), 'hallo Welt');
      await tester.pump();
      expect(hintOf(tester), '2 von 50 Wörtern');

      // A locale change replaces the callback without touching the text.
      await pump('Worten');
      expect(hintOf(tester), '2 von 50 Worten');
      handle.dispose();
    });

    testWidgets('is unused for character limits and unlimited input', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      for (final (CarbonCounterMode mode, int? maxCount)
          in <(CarbonCounterMode, int?)>[
            (CarbonCounterMode.character, 50),
            (CarbonCounterMode.word, null),
          ]) {
        await tester.pumpWidget(
          _host(
            CarbonTextArea(
              labelText: 'Note',
              initialValue: 'hello',
              maxCount: maxCount,
              counterMode: mode,
              wordCountHint: (int count, int maxCount) => 'unexpected',
            ),
          ),
        );
        expect(hintOf(tester), isEmpty, reason: '$mode, $maxCount');
      }
      handle.dispose();
    });
  });

  group('goldens', () {
    testWidgets('states + counter across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'text_area_states',
        containsText: true,
        size: const Size(360, 420),
        builder: (BuildContext context) => const Center(
          child: SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CarbonTextArea(
                  labelText: 'Default',
                  placeholder: 'Tell us more',
                  rows: 2,
                ),
                SizedBox(height: 12),
                CarbonTextArea(
                  labelText: 'With counter',
                  initialValue: 'Some content',
                  rows: 2,
                  enableCounter: true,
                  maxCount: 100,
                ),
                SizedBox(height: 12),
                CarbonTextArea(
                  labelText: 'Invalid',
                  initialValue: 'Oops',
                  rows: 2,
                  invalid: true,
                  invalidText: 'Error message',
                ),
              ],
            ),
          ),
        ),
      );
    });

    testWidgets('status icons, AI label and RTL across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'text_area_status',
        containsText: true,
        size: const Size(360, 440),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => const Center(
          child: SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CarbonTextArea(
                  labelText: 'Invalid',
                  initialValue:
                      'A longer value that wraps before it reaches the '
                      'status icon',
                  rows: 2,
                  invalid: true,
                  invalidText: 'Error message',
                ),
                SizedBox(height: 12),
                CarbonTextArea(
                  labelText: 'Warning',
                  initialValue: 'Check this value',
                  rows: 2,
                  warn: true,
                  warnText: 'Warning message',
                ),
                SizedBox(height: 12),
                CarbonTextArea(
                  labelText: 'AI + invalid',
                  initialValue:
                      'An AI suggestion that wraps before the label and '
                      'the icon',
                  rows: 2,
                  aiLabel: _aiLabel,
                  invalid: true,
                  invalidText: 'Error message',
                ),
              ],
            ),
          ),
        ),
      );
    });

    testWidgets('focus ring', (WidgetTester tester) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await expectThemeGoldens(
        tester,
        name: 'text_area_focus',
        containsText: true,
        size: const Size(360, 130),
        builder: (BuildContext context) => Center(
          child: SizedBox(
            width: 320,
            child: CarbonTextArea(
              labelText: 'Focused',
              initialValue: 'Value',
              rows: 2,
              focusNode: node,
            ),
          ),
        ),
        afterPump: (WidgetTester tester) async {
          node.requestFocus();
          await tester.pumpAndSettle();
        },
      );
    });
  });
}
