// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// The 24px `xs` field size (#461) across every component Carbon v11.123.0
// gives it in the issue's scope: `layout.use('size', $default: 'md',
// $min: 'xs', $max: 'lg')` in _text-input.scss, _search.scss, _select.scss and
// _number-input.scss, and the `size` props of the matching React components.

import 'dart:math' as math;

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/legibility.dart';
import '../../support/overlay_entries.dart';

typedef _FieldBuilder = Widget Function(CarbonFieldSize size);

const List<CarbonSelectItem<int>> _items = <CarbonSelectItem<int>>[
  CarbonSelectItem<int>(value: 0, label: 'gypy'),
  CarbonSelectItem<int>(value: 1, label: 'Second'),
];

/// Every control the issue adds `xs` to, filled in so its text can clip.
final Map<String, _FieldBuilder> _fields = <String, _FieldBuilder>{
  'text input': (CarbonFieldSize size) =>
      CarbonTextInput(labelText: 'Name', initialValue: 'gypy', size: size),
  'password input': (CarbonFieldSize size) => CarbonPasswordInput(
    labelText: 'Password',
    initialValue: 'gypy',
    size: size,
  ),
  'search': (CarbonFieldSize size) =>
      CarbonSearch(initialValue: 'gypy', size: size),
  'select': (CarbonFieldSize size) => CarbonSelect<int>(
    labelText: 'City',
    value: 0,
    size: size,
    items: _items,
    onChanged: (_) {},
  ),
  'number input': (CarbonFieldSize size) => CarbonNumberInput(
    labelText: 'Quantity',
    value: 3,
    size: size,
    onChanged: (_) {},
  ),
};

Widget _overlay(Widget child) => Overlay(
  initialEntries: <OverlayEntry>[
    managedOverlayEntry(
      builder: (_) => Align(
        alignment: AlignmentDirectional.topStart,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(width: 288, child: child),
        ),
      ),
    ),
  ],
);

Widget _host(
  Widget child, {
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
}) => Directionality(
  textDirection: direction,
  child: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: CarbonTheme(
      data: CarbonThemeData.white,
      // A new key per pump keeps the entry from holding the previous child.
      child: KeyedSubtree(key: UniqueKey(), child: _overlay(child)),
    ),
  ),
);

/// The field box: the outermost focus ring around the control's text.
Rect _fieldRect(WidgetTester tester) {
  final Finder text = find.byType(EditableText).evaluate().isNotEmpty
      ? find.byType(EditableText)
      : find.text('gypy');
  return tester.getRect(
    find.ancestor(of: text.first, matching: find.byType(CarbonFocusRing)).last,
  );
}

Rect _icon(WidgetTester tester, CarbonIconData icon) => tester.getRect(
  find.byWidgetPredicate((Widget w) => w is CarbonIcon && w.icon == icon),
);

Rect _stepper(WidgetTester tester, String label) => tester.getRect(
  find.byWidgetPredicate(
    (Widget w) => w is Semantics && w.properties.label == label,
  ),
);

/// The distance from [rect]'s trailing edge to the field's trailing edge.
double _inlineEnd(Rect rect, Rect field, TextDirection direction) =>
    direction == TextDirection.ltr
    ? field.right - rect.right
    : rect.left - field.left;

void main() {
  test('xs is the 24px Carbon size and md stays the default', () {
    expect(CarbonFieldSize.xs.height, CarbonSize.xSmall);
    expect(CarbonFieldSize.xs.height, 24);
    expect(const CarbonTextInput(labelText: 'L').size, CarbonFieldSize.md);
    expect(const CarbonNumberInput(labelText: 'L').size, CarbonFieldSize.md);
    expect(const CarbonNumberInputSkeleton().size, CarbonFieldSize.md);
  });

  group('size', () {
    for (final MapEntry<String, _FieldBuilder> entry in <String, _FieldBuilder>{
      ..._fields,
    }.entries) {
      testWidgets('${entry.key} renders a 24px field', (tester) async {
        await tester.pumpWidget(_host(entry.value(CarbonFieldSize.xs)));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(_fieldRect(tester).height, 24);
      });
    }

    testWidgets('expandable search is 24px collapsed and expanded', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const Align(
            alignment: AlignmentDirectional.topStart,
            child: CarbonExpandableSearch(size: CarbonFieldSize.xs),
          ),
        ),
      );
      final Finder button = find.bySemanticsLabel('Expand search');
      expect(tester.getSize(button), const Size.square(24));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(_fieldRect(tester).height, 24);
    });

    testWidgets('password and search buttons are 24px squares', (tester) async {
      await tester.pumpWidget(
        _host(_fields['password input']!(CarbonFieldSize.xs)),
      );
      expect(
        tester.getSize(find.bySemanticsLabel('Show password')),
        const Size.square(24),
      );
      await tester.pumpWidget(_host(_fields['search']!(CarbonFieldSize.xs)));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.bySemanticsLabel('Clear search input')),
        const Size.square(24),
      );
    });

    testWidgets('select options are 24px rows', (tester) async {
      await tester.pumpWidget(_host(_fields['select']!(CarbonFieldSize.xs)));
      await tester.tap(find.text('gypy'));
      await tester.pumpAndSettle();
      final Rect first = tester.getRect(find.text('gypy').last);
      final Rect second = tester.getRect(find.text('Second'));
      expect(second.top - first.top, 24);
    });

    for (final TextDirection direction in TextDirection.values) {
      testWidgets('inline labels center on the field, ${direction.name}', (
        tester,
      ) async {
        for (final Widget field in <Widget>[
          const CarbonTextInput(
            labelText: 'Inline',
            initialValue: 'gypy',
            inline: true,
            size: CarbonFieldSize.xs,
          ),
          CarbonSelect<int>(
            labelText: 'Inline',
            value: 0,
            inline: true,
            size: CarbonFieldSize.xs,
            items: _items,
            onChanged: (_) {},
          ),
        ]) {
          await tester.pumpWidget(_host(field, direction: direction));
          expect(
            tester.getRect(find.text('Inline')).center.dy,
            _fieldRect(tester).center.dy,
            reason: '${field.runtimeType}',
          );
        }
      });
    }

    testWidgets('skeletons take every field size', (tester) async {
      for (final CarbonFieldSize size in CarbonFieldSize.values) {
        for (final Widget skeleton in <Widget>[
          CarbonTextInputSkeleton(hideLabel: true, size: size),
          CarbonNumberInputSkeleton(hideLabel: true, size: size),
          CarbonSelectSkeleton(hideLabel: true, size: size),
          CarbonSearchSkeleton(size: size),
        ]) {
          await tester.pumpWidget(_host(skeleton));
          expect(
            tester.getSize(find.byType(CarbonSkeleton)).height,
            size.height,
            reason: '${skeleton.runtimeType} at ${size.name}',
          );
        }
      }
    });

    test('components without xs support reject it', () {
      const CarbonFieldSize xs = CarbonFieldSize.xs;
      final Map<String, Widget Function()> unsupported =
          <String, Widget Function()>{
            'accordion': () =>
                CarbonAccordion(size: xs, children: const <Widget>[]),
            'content switcher': () => CarbonContentSwitcher(
              size: xs,
              switches: const <CarbonSwitch>[],
            ),
            'tabs': () => CarbonTabs(
              size: xs,
              tabs: const <CarbonTab>[CarbonTab(label: 'One')],
              panels: const <Widget>[SizedBox()],
            ),
            'date picker': () =>
                CarbonDatePicker(size: xs, labelText: 'D', onChanged: (_) {}),
            'date range picker': () =>
                CarbonDateRangePicker(size: xs, onChanged: (_) {}),
            'time picker': () => CarbonTimePicker(size: xs, labelText: 'T'),
            'time picker select': () => CarbonTimePickerSelect<int>(
              size: xs,
              labelText: 'P',
              items: _items,
            ),
            'dropdown': () => CarbonDropdown<int>(size: xs, titleText: 'D'),
            'combo box': () => CarbonComboBox<int>(size: xs, titleText: 'C'),
            'multi select': () =>
                CarbonMultiSelect<int>(size: xs, titleText: 'M', label: 'M'),
            'list box': () => CarbonListBox(size: xs, child: const SizedBox()),
          };
      for (final MapEntry<String, Widget Function()> entry
          in unsupported.entries) {
        expect(entry.value, throwsAssertionError, reason: entry.key);
      }
    });
  });

  // _number-input.scss sets the insets; _vars.scss clamps the xs gaps to
  // $number-input-icon-gap = 8px and $number-input-ai-label-gap = 9px.
  group('number input geometry', () {
    const CarbonAILabel aiLabel = CarbonAILabel(size: CarbonAILabelSize.mini);

    for (final TextDirection direction in TextDirection.values) {
      testWidgets('steppers are 24px each, 48px in total, ${direction.name}', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            _fields['number input']!(CarbonFieldSize.xs),
            direction: direction,
          ),
        );
        final Rect field = _fieldRect(tester);
        final Rect subtract = _stepper(tester, 'Decrement number');
        final Rect add = _stepper(tester, 'Increment number');
        expect(subtract.size, const Size.square(24));
        expect(add.size, const Size.square(24));
        expect(_inlineEnd(add, field, direction), 0);
        expect(_inlineEnd(subtract, field, direction), 24);
      });

      for (final (String name, bool invalid, CarbonIconData icon)
          in <(String, bool, CarbonIconData)>[
            ('invalid', true, CarbonIcons.warningFilled),
            ('warning', false, CarbonIcons.warningAltFilled),
          ]) {
        testWidgets('$name icon sits 8px from the steppers, '
            '${direction.name}', (tester) async {
          await tester.pumpWidget(
            _host(
              CarbonNumberInput(
                labelText: 'Quantity',
                value: 3,
                size: CarbonFieldSize.xs,
                invalid: invalid,
                warn: !invalid,
                onChanged: (_) {},
              ),
              direction: direction,
            ),
          );
          expect(
            _inlineEnd(_icon(tester, icon), _fieldRect(tester), direction),
            48 + 8,
          );
        });
      }

      testWidgets('AI label sits 9px from the steppers, ${direction.name}', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            CarbonNumberInput(
              labelText: 'Quantity',
              value: 3,
              size: CarbonFieldSize.xs,
              aiLabel: aiLabel,
              onChanged: (_) {},
            ),
            direction: direction,
          ),
        );
        // The visible 16px square, not its 24px hit target.
        final Rect label = tester.getRect(
          find.descendant(
            of: find.byType(CarbonAILabel),
            matching: find.byType(AnimatedContainer),
          ),
        );
        final Rect field = _fieldRect(tester);
        // Measured from the center, which a browser's wider placeholder glyphs
        // leave in place: 48px of steppers, the 9px gap and half of 16px.
        expect(
          _inlineEnd(label, field, direction) + label.width / 2,
          48 + 9 + 16 / 2,
        );
        expect(field.height, 24);
      });
    }

    testWidgets('without steppers the icon keeps the 16px inset', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonNumberInput(
            labelText: 'Quantity',
            value: 3,
            size: CarbonFieldSize.xs,
            hideSteppers: true,
            invalid: true,
          ),
        ),
      );
      expect(
        _inlineEnd(
          _icon(tester, CarbonIcons.warningFilled),
          _fieldRect(tester),
          TextDirection.ltr,
        ),
        16,
      );
    });

    testWidgets('steppers step the value', (tester) async {
      num? value;
      await tester.pumpWidget(
        _host(
          CarbonNumberInput(
            labelText: 'Quantity',
            value: 3,
            size: CarbonFieldSize.xs,
            onChanged: (num? next) => value = next,
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('Increment number'));
      expect(value, 4);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Decrement number'));
      expect(value, 3);
      await tester.pumpAndSettle();
    });
  });

  group('text scaling', () {
    for (final double scale in <double>[1.3, 2]) {
      for (final MapEntry<String, _FieldBuilder> entry in _fields.entries) {
        testWidgets('${entry.key} grows without clipping at $scale', (
          tester,
        ) async {
          await tester.pumpWidget(
            _host(entry.value(CarbonFieldSize.xs), scale: scale),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expectNoClippedTextAtScale(tester, scale);
          final Rect field = _fieldRect(tester);
          final Finder text = find.byType(EditableText).evaluate().isNotEmpty
              ? find.byType(EditableText)
              : find.text('gypy');
          final Rect line = tester.getRect(text.first);
          expect(line.top, greaterThanOrEqualTo(field.top));
          expect(line.bottom, lessThanOrEqualTo(field.bottom));
          // An 18px body-compact-01 line passes 24px from 1.34x.
          expect(field.height, greaterThanOrEqualTo(math.max(24, 18 * scale)));
        });
      }

      testWidgets('number input adornments never overlap at $scale', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            CarbonNumberInput(
              labelText: 'Quantity',
              value: 3,
              size: CarbonFieldSize.xs,
              invalid: true,
              aiLabel: const CarbonAILabel(size: CarbonAILabelSize.mini),
              onChanged: (_) {},
            ),
            scale: scale,
          ),
        );
        expect(tester.takeException(), isNull);
        final List<Rect> order = <Rect>[
          tester.getRect(find.byType(EditableText)),
          _icon(tester, CarbonIcons.warningFilled),
          tester.getRect(find.byType(CarbonAILabel)),
          _stepper(tester, 'Decrement number'),
          _stepper(tester, 'Increment number'),
        ];
        for (int i = 1; i < order.length; i++) {
          expect(order[i].left, greaterThanOrEqualTo(order[i - 1].right));
        }
        expect(
          order.last.height,
          greaterThanOrEqualTo(math.max(24, 18 * scale)),
        );
      });

      testWidgets('open select rows grow at $scale', (tester) async {
        await tester.pumpWidget(
          _host(_fields['select']!(CarbonFieldSize.xs), scale: scale),
        );
        await tester.tap(find.text('gypy'));
        await tester.pumpAndSettle();
        expect(find.text('Second'), findsOneWidget);
        expect(tester.takeException(), isNull);
        expectNoClippedTextAtScale(tester, scale);
      });
    }
  });

  group('accessibility', () {
    final Map<String, _FieldBuilder> targets = <String, _FieldBuilder>{
      ..._fields,
      'expandable search': (CarbonFieldSize size) => Align(
        alignment: AlignmentDirectional.topStart,
        child: CarbonExpandableSearch(size: size),
      ),
    };
    for (final MapEntry<String, _FieldBuilder> entry in targets.entries) {
      testWidgets('${entry.key} keeps its labels at xs', (tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(_host(entry.value(CarbonFieldSize.xs)));
        await tester.pumpAndSettle();
        // Carbon's xs density is 24px by definition (`$min: 'xs'` in each
        // field's SCSS), below the 48dp guideline. The labels still apply.
        // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/text-input/_text-input.scss
        // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/search/_search.scss
        // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/select/_select.scss
        // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/number-input/_number-input.scss
        await expectA11y(tester, tapTargets: false);
        handle.dispose();
      });
    }

    for (final String name in <String>[..._fields.keys, 'expandable search']) {
      testWidgets('$name meets every guideline at lg', (tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(_host(targets[name]!(CarbonFieldSize.lg)));
        await tester.pumpAndSettle();
        await expectA11y(tester);
        handle.dispose();
      });
    }
  });

  group('goldens', () {
    const CarbonFieldSize xs = CarbonFieldSize.xs;
    const Widget gap = SizedBox(height: 12);

    Future<void> golden(
      WidgetTester tester,
      String name,
      double height,
      List<Widget> children, {
      bool containsText = true,
      Set<TextDirection> directions = const <TextDirection>{TextDirection.ltr},
    }) => expectThemeGoldens(
      tester,
      name: 'field_xs_$name',
      containsText: containsText,
      size: Size(320, height),
      directions: directions,
      builder: (_) => _overlay(
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final (int index, Widget child)
                in children.indexed) ...<Widget>[if (index > 0) gap, child],
          ],
        ),
      ),
    );

    testWidgets('text input', (tester) async {
      await golden(tester, 'text_input', 210, const <Widget>[
        CarbonTextInput(labelText: 'Name', initialValue: 'gypy', size: xs),
        CarbonTextInput(
          labelText: 'Invalid',
          initialValue: 'gypy',
          size: xs,
          invalid: true,
          invalidText: 'Enter a name',
        ),
        CarbonTextInput(
          labelText: 'Inline',
          initialValue: 'gypy',
          size: xs,
          inline: true,
        ),
      ]);
    });

    testWidgets('password input', (tester) async {
      await golden(tester, 'password_input', 140, const <Widget>[
        CarbonPasswordInput(
          labelText: 'Password',
          initialValue: 'secret',
          size: xs,
        ),
        CarbonPasswordInput(
          labelText: 'Disabled',
          initialValue: 'secret',
          size: xs,
          disabled: true,
        ),
      ]);
    });

    testWidgets('search', (tester) async {
      await golden(tester, 'search', 130, const <Widget>[
        CarbonSearch(size: xs),
        CarbonSearch(initialValue: 'gypy', size: xs),
        CarbonExpandableSearch(size: xs),
      ]);
    });

    testWidgets('select', (tester) async {
      await golden(tester, 'select', 160, <Widget>[
        CarbonSelect<int>(
          labelText: 'City',
          value: 0,
          size: xs,
          items: _items,
          onChanged: (_) {},
        ),
        CarbonSelect<int>(
          labelText: 'Invalid',
          value: 1,
          size: xs,
          invalid: true,
          invalidText: 'Choose another city',
          items: _items,
          onChanged: (_) {},
        ),
      ]);
    });

    testWidgets('number input', (tester) async {
      await golden(
        tester,
        'number_input',
        220,
        <Widget>[
          CarbonNumberInput(
            labelText: 'Quantity',
            value: 3,
            size: xs,
            onChanged: (_) {},
          ),
          CarbonNumberInput(
            labelText: 'Invalid',
            value: 99,
            size: xs,
            invalid: true,
            invalidText: 'Out of range',
            onChanged: (_) {},
          ),
          CarbonNumberInput(
            labelText: 'Generated',
            value: 8,
            size: xs,
            aiLabel: const CarbonAILabel(size: CarbonAILabelSize.mini),
            onChanged: (_) {},
          ),
        ],
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
      );
    });

    // The labelled skeletons reserve the 24px row, but their field bar has no
    // width at any size: `_FieldSkeleton` does not stretch it. The same gap
    // shows in skeleton_form; only the search bar is visible here.
    testWidgets('skeletons', (tester) async {
      await golden(tester, 'skeletons', 240, const <Widget>[
        CarbonTextInputSkeleton(size: xs),
        CarbonNumberInputSkeleton(size: xs),
        CarbonSelectSkeleton(size: xs),
        SizedBox(width: 288, child: CarbonSearchSkeleton(size: xs)),
      ], containsText: false);
    });
  });
}
