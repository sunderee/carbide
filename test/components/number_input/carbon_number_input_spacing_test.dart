// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// The size-aware status-icon and AI-label spacing (#462) of Carbon v11.123.0
// (472442bb88ab): `$number-input-icon-gap`, `$number-input-ai-label-gap` and
// `$number-input-ai-label-cluster` in number-input/_vars.scss, applied by the
// `inset-inline-end` rules of number-input/_number-input.scss.

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/legibility.dart';
import '../../support/overlay_entries.dart';

/// Upstream's insets from the field's end edge, per size.
typedef _Insets = ({double icon, double label, double iconWithLabel});

const Map<CarbonFieldSize, _Insets> _upstream = <CarbonFieldSize, _Insets>{
  CarbonFieldSize.xs: (icon: 56, label: 57, iconWithLabel: 90),
  CarbonFieldSize.sm: (icon: 72, label: 73, iconWithLabel: 106),
  CarbonFieldSize.md: (icon: 96, label: 97, iconWithLabel: 146),
  CarbonFieldSize.lg: (icon: 112, label: 113, iconWithLabel: 162),
};

const Map<CarbonFieldSize, double> _gaps = <CarbonFieldSize, double>{
  CarbonFieldSize.xs: 8,
  CarbonFieldSize.sm: 8,
  CarbonFieldSize.md: 16,
  CarbonFieldSize.lg: 16,
};

const List<CarbonFieldStatus> _statuses = <CarbonFieldStatus>[
  CarbonFieldStatus.invalid,
  CarbonFieldStatus.warning,
];

Widget _number(
  CarbonFieldSize size, {
  CarbonFieldStatus status = CarbonFieldStatus.none,
  bool ai = false,
  bool hideSteppers = false,
  bool readOnly = false,
  bool fluid = false,
}) => CarbonNumberInput(
  labelText: 'Quantity',
  value: 3,
  size: size,
  invalid: status == CarbonFieldStatus.invalid,
  warn: status == CarbonFieldStatus.warning,
  aiLabel: ai ? const CarbonAILabel(size: CarbonAILabelSize.mini) : null,
  hideSteppers: hideSteppers,
  readOnly: readOnly,
  fluid: fluid,
  onChanged: (_) {},
);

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

Rect _field(WidgetTester tester) => tester.getRect(find.byType(CarbonField));

Finder get _statusIcon => find.byWidgetPredicate(
  (Widget w) =>
      w is CarbonIcon &&
      (w.icon == CarbonIcons.warningFilled ||
          w.icon == CarbonIcons.warningAltFilled),
);

Rect _icon(WidgetTester tester) => tester.getRect(_statusIcon);

Finder _stepper(String label) => find.byWidgetPredicate(
  (Widget w) => w is Semantics && w.properties.label == label,
);

/// Both steppers with their dividers.
Rect _steppers(WidgetTester tester) => tester.getRect(
  find
      .ancestor(of: _stepper('Decrement number'), matching: find.byType(Row))
      .first,
);

/// The visible 16px square, not its 24px hit target.
///
/// Rebuilt around the center, which a browser's wider placeholder glyphs leave
/// in place.
Rect _label(WidgetTester tester) => Rect.fromCenter(
  center: tester.getCenter(
    find.descendant(
      of: find.byType(CarbonAILabel),
      matching: find.byType(AnimatedContainer),
    ),
  ),
  width: 16,
  height: 16,
);

/// The 1x16px rule between the status icon and the AI label.
Finder get _rule => find.byWidgetPredicate(
  (Widget w) =>
      w is SizedBox && w.height == 16 && w.width == null && w.child != null,
);

/// The distance from [rect]'s trailing edge to [other]'s trailing edge.
double _inset(Rect rect, Rect other, TextDirection direction) =>
    direction == TextDirection.ltr
    ? other.right - rect.right
    : rect.left - other.left;

/// The space between [before] and the [after] that follows it inline.
double _gap(Rect before, Rect after, TextDirection direction) =>
    direction == TextDirection.ltr
    ? after.left - before.right
    : before.left - after.right;

void main() {
  testWidgets('a mini AI label lays out as a 24px square at every size', (
    tester,
  ) async {
    for (final CarbonFieldSize size in CarbonFieldSize.values) {
      await tester.pumpWidget(_host(_number(size, ai: true)));
      expect(
        tester.getSize(find.byType(CarbonAILabel)),
        const Size.square(24),
        reason: size.name,
      );
    }
  });

  for (final TextDirection direction in TextDirection.values) {
    group('geometry, ${direction.name}', () {
      for (final CarbonFieldSize size in CarbonFieldSize.values) {
        final _Insets insets = _upstream[size]!;
        final double gap = _gaps[size]!;
        // Undecorated md and lg fields keep their two 1px dividers beside the
        // buttons; everywhere else the dividers paint inside them.
        final double dividers = size.height < 40 ? 0 : 2;

        testWidgets('${size.name} status icon', (tester) async {
          for (final CarbonFieldStatus status in _statuses) {
            await tester.pumpWidget(
              _host(_number(size, status: status), direction: direction),
            );
            final Rect steppers = _steppers(tester);
            expect(steppers.width, 2 * size.height + dividers);
            expect(_gap(_icon(tester), steppers, direction), gap);
            expect(
              _inset(_icon(tester), _field(tester), direction),
              insets.icon + dividers,
            );
            expect(_rule, findsNothing);
          }
        });

        testWidgets('${size.name} AI label', (tester) async {
          await tester.pumpWidget(
            _host(_number(size, ai: true), direction: direction),
          );
          final Rect steppers = _steppers(tester);
          expect(steppers.width, 2 * size.height);
          expect(_gap(_label(tester), steppers, direction), gap + 1);
          expect(
            _inset(_label(tester), _field(tester), direction),
            insets.label,
          );
          expect(_rule, findsNothing);
        });

        testWidgets('${size.name} AI label with a status icon', (tester) async {
          for (final CarbonFieldStatus status in _statuses) {
            await tester.pumpWidget(
              _host(
                _number(size, status: status, ai: true),
                direction: direction,
              ),
            );
            final Rect field = _field(tester);
            final Rect rule = tester.getRect(_rule);
            expect(rule.size, const Size(1, 16));
            expect(rule.center.dy, _icon(tester).center.dy);
            expect(_gap(_icon(tester), rule, direction), gap);
            expect(_gap(rule, _label(tester), direction), gap);
            expect(_gap(_label(tester), _steppers(tester), direction), gap + 1);
            expect(_inset(_label(tester), field, direction), insets.label);
            expect(
              _inset(_icon(tester), field, direction),
              insets.iconWithLabel,
            );
            expect(field.height, size.height);
          }
        });
      }
    });
  }

  testWidgets('without steppers the rule still separates icon and label', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        _number(
          CarbonFieldSize.md,
          status: CarbonFieldStatus.invalid,
          ai: true,
          hideSteppers: true,
        ),
      ),
    );
    final Rect rule = tester.getRect(_rule);
    expect(_gap(_icon(tester), rule, TextDirection.ltr), 16);
    expect(_gap(rule, _label(tester), TextDirection.ltr), 16);
    expect(
      _inset(
        tester.getRect(find.byType(CarbonAILabel)),
        _field(tester),
        TextDirection.ltr,
      ),
      16,
    );
  });

  testWidgets('a hidden status icon draws no rule', (tester) async {
    await tester.pumpWidget(
      _host(
        _number(
          CarbonFieldSize.md,
          status: CarbonFieldStatus.invalid,
          ai: true,
          readOnly: true,
        ),
      ),
    );
    expect(_statusIcon, findsNothing);
    expect(_rule, findsNothing);
  });

  // _fluid-number-input.scss hides the AI divider and sets its own insets.
  testWidgets('the fluid field keeps its own spacing', (tester) async {
    await tester.pumpWidget(
      _host(
        _number(
          CarbonFieldSize.sm,
          status: CarbonFieldStatus.invalid,
          ai: true,
          fluid: true,
        ),
      ),
    );
    expect(_rule, findsNothing);
    final Rect hitTarget = tester.getRect(find.byType(CarbonAILabel));
    expect(_gap(_icon(tester), hitTarget, TextDirection.ltr), 0);
    expect(_gap(hitTarget, _steppers(tester), TextDirection.ltr), 8);
  });

  group('text scaling', () {
    for (final double scale in <double>[1.3, 2]) {
      for (final CarbonFieldSize size in CarbonFieldSize.values) {
        for (final TextDirection direction in TextDirection.values) {
          testWidgets('${size.name} never overlaps at $scale, '
              '${direction.name}', (tester) async {
            await tester.pumpWidget(
              _host(
                _number(size, status: CarbonFieldStatus.invalid, ai: true),
                scale: scale,
                direction: direction,
              ),
            );
            expect(tester.takeException(), isNull);
            expectNoClippedTextAtScale(tester, scale);
            final List<Rect> order = <Rect>[
              tester.getRect(find.byType(EditableText)),
              _icon(tester),
              tester.getRect(_rule),
              tester.getRect(find.byType(CarbonAILabel)),
              tester.getRect(_stepper('Decrement number')),
              tester.getRect(_stepper('Increment number')),
            ];
            expect(order.first.width, greaterThan(0));
            for (int i = 1; i < order.length; i++) {
              expect(
                _gap(order[i - 1], order[i], direction),
                greaterThanOrEqualTo(0),
                reason: 'adornment $i',
              );
            }
          });
        }
      }
    }
  });

  testWidgets('an invalid field with an AI label stays accessible', (
    tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    for (final CarbonFieldSize size in CarbonFieldSize.values) {
      await tester.pumpWidget(
        _host(_number(size, status: CarbonFieldStatus.invalid, ai: true)),
      );
      // Carbon gives the mini AI label a 24px click target, below the 48dp
      // guideline at every field size. The labels still apply.
      // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/slug/_slug.scss
      await expectA11y(tester, tapTargets: false);
      expect(find.bySemanticsLabel('Increment number'), findsOneWidget);
      expect(find.bySemanticsLabel('Decrement number'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Show information')), findsOneWidget);
    }
    handle.dispose();
  });

  testWidgets('spacing golden', (tester) async {
    await expectThemeGoldens(
      tester,
      name: 'number_input_spacing',
      containsText: true,
      size: const Size(320, 560),
      directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
      builder: (_) => _overlay(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final CarbonFieldSize size in <CarbonFieldSize>[
              CarbonFieldSize.sm,
              CarbonFieldSize.md,
              CarbonFieldSize.lg,
            ])
              for (final (CarbonFieldStatus status, bool ai)
                  in <(CarbonFieldStatus, bool)>[
                    (CarbonFieldStatus.invalid, false),
                    (CarbonFieldStatus.none, true),
                    (CarbonFieldStatus.warning, true),
                  ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: CarbonNumberInput(
                    labelText: 'Quantity',
                    hideLabel: true,
                    value: 1024,
                    size: size,
                    invalid: status == CarbonFieldStatus.invalid,
                    warn: status == CarbonFieldStatus.warning,
                    aiLabel: ai
                        ? const CarbonAILabel(size: CarbonAILabelSize.mini)
                        : null,
                    onChanged: (_) {},
                  ),
                ),
          ],
        ),
      ),
    );
  });
}
