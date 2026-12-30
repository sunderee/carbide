// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

// Pins the validation glyphs across the field families (#449). Carbon draws
// `WarningFilled` for an invalid field (useNormalizedInputProps.tsx:81 and
// every `__invalid-icon`) and keeps `ErrorFilled` for notifications,
// progress, inline loading and the failed icon indicator.

import 'package:carbide/carbide.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/overlay_entries.dart';

typedef _InvalidField = Widget Function();

const Map<String, CarbonThemeData Function()> _themes =
    <String, CarbonThemeData Function()>{
      'white': _white,
      'g10': _gray10,
      'g90': _gray90,
      'g100': _gray100,
    };

CarbonThemeData _white() => CarbonThemeData.white;
CarbonThemeData _gray10() => CarbonThemeData.gray10;
CarbonThemeData _gray90() => CarbonThemeData.gray90;
CarbonThemeData _gray100() => CarbonThemeData.gray100;

const String _error = 'Required';

const List<CarbonSelectItem<int>> _selectItems = <CarbonSelectItem<int>>[
  CarbonSelectItem<int>(value: 1, label: 'One'),
];
const List<CarbonDropdownItem<int>> _dropdownItems = <CarbonDropdownItem<int>>[
  CarbonDropdownItem<int>(value: 1, label: 'One'),
];
const List<CarbonComboBoxItem<int>> _comboItems = <CarbonComboBoxItem<int>>[
  CarbonComboBoxItem<int>(value: 1, label: 'One'),
];
const List<CarbonMultiSelectItem<int>> _multiItems =
    <CarbonMultiSelectItem<int>>[
      CarbonMultiSelectItem<int>(value: 1, label: 'One'),
    ];

Widget _multiSelect({bool filterable = false, bool fluid = false}) =>
    CarbonMultiSelect<int>(
      titleText: 'Example',
      label: 'Choose',
      items: _multiItems,
      filterable: filterable,
      fluid: fluid,
      invalid: true,
      invalidText: _error,
      onChanged: (_) {},
    );

// Every text-entry and picker family with an invalid state. The fluid time
// picker draws none inside its box: upstream puts it on the requirement row
// (#450). The fluid text area draws none, as upstream (TextArea.tsx).
final Map<String, _InvalidField> _fields = <String, _InvalidField>{
  'text input': () => const CarbonTextInput(
    labelText: 'Example',
    invalid: true,
    invalidText: _error,
  ),
  'fluid text input': () => const CarbonTextInput(
    labelText: 'Example',
    fluid: true,
    invalid: true,
    invalidText: _error,
  ),
  'password input': () => const CarbonPasswordInput(
    labelText: 'Example',
    invalid: true,
    invalidText: _error,
  ),
  'fluid password input': () => const CarbonPasswordInput(
    labelText: 'Example',
    fluid: true,
    invalid: true,
    invalidText: _error,
  ),
  'text area': () => const CarbonTextArea(
    labelText: 'Example',
    invalid: true,
    invalidText: _error,
  ),
  'number input': () => CarbonNumberInput(
    labelText: 'Example',
    value: 2,
    invalid: true,
    invalidText: _error,
    onChanged: (_) {},
  ),
  'fluid number input': () => CarbonNumberInput(
    labelText: 'Example',
    value: 2,
    fluid: true,
    invalid: true,
    invalidText: _error,
    onChanged: (_) {},
  ),
  'time picker': () => const CarbonTimePicker(
    labelText: 'Example',
    invalid: true,
    invalidText: _error,
  ),
  'select': () => CarbonSelect<int>(
    labelText: 'Example',
    value: 1,
    items: _selectItems,
    invalid: true,
    invalidText: _error,
    onChanged: (_) {},
  ),
  'fluid select': () => CarbonSelect<int>(
    labelText: 'Example',
    value: 1,
    items: _selectItems,
    fluid: true,
    invalid: true,
    invalidText: _error,
    onChanged: (_) {},
  ),
  'dropdown': () => CarbonDropdown<int>(
    titleText: 'Example',
    selectedItem: 1,
    items: _dropdownItems,
    invalid: true,
    invalidText: _error,
    onChanged: (_) {},
  ),
  'fluid dropdown': () => CarbonDropdown<int>(
    titleText: 'Example',
    selectedItem: 1,
    items: _dropdownItems,
    fluid: true,
    invalid: true,
    invalidText: _error,
    onChanged: (_) {},
  ),
  'combo box': () => CarbonComboBox<int>(
    titleText: 'Example',
    items: _comboItems,
    invalid: true,
    invalidText: _error,
    onChanged: (_) {},
  ),
  'fluid combo box': () => CarbonComboBox<int>(
    titleText: 'Example',
    items: _comboItems,
    fluid: true,
    invalid: true,
    invalidText: _error,
    onChanged: (_) {},
  ),
  'multi-select': _multiSelect,
  'fluid multi-select': () => _multiSelect(fluid: true),
  'filterable multi-select': () => _multiSelect(filterable: true),
  'fluid filterable multi-select': () =>
      _multiSelect(filterable: true, fluid: true),
  'date picker': () => CarbonDatePicker(
    labelText: 'Example',
    invalid: true,
    invalidText: _error,
    onChanged: (_) {},
  ),
  'fluid date picker': () => CarbonDatePicker(
    labelText: 'Example',
    fluid: true,
    invalid: true,
    invalidText: _error,
    onChanged: (_) {},
  ),
};

Widget _host(Widget child, {CarbonThemeData? theme}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(disableAnimations: true),
    child: CarbonTheme(
      data: theme ?? CarbonThemeData.white,
      child: Overlay(
        initialEntries: <OverlayEntry>[
          managedOverlayEntry(
            builder: (_) => Center(child: SizedBox(width: 420, child: child)),
          ),
        ],
      ),
    ),
  ),
);

Finder _glyph(CarbonIconData icon) => find.byWidgetPredicate(
  (Widget widget) => widget is CarbonIcon && widget.icon == icon,
);

CarbonIconPainter _painter(WidgetTester tester, Finder icon) =>
    tester
            .widget<CustomPaint>(
              find.descendant(of: icon, matching: find.byType(CustomPaint)),
            )
            .painter!
        as CarbonIconPainter;

void main() {
  group('invalid fields draw WarningFilled in support-error', () {
    for (final MapEntry<String, _InvalidField> field in _fields.entries) {
      for (final MapEntry<String, CarbonThemeData Function()> theme
          in _themes.entries) {
        testWidgets('${field.key} (${theme.key})', (WidgetTester tester) async {
          final CarbonThemeData data = theme.value();
          await tester.pumpWidget(_host(field.value(), theme: data));

          final Finder glyph = _glyph(CarbonIcons.warningFilled);
          expect(glyph, findsOneWidget);
          expect(_glyph(CarbonIcons.errorFilled), findsNothing);
          expect(_glyph(CarbonIcons.warningAltFilled), findsNothing);
          final CarbonIconPainter painter = _painter(tester, glyph);
          expect(painter.color, data.supportError);
          expect(painter.artwork, CarbonIcons.warningFilled.artworkFor(16));
        });
      }
    }
  });

  group('invalid field semantics', () {
    for (final MapEntry<String, _InvalidField> field in _fields.entries) {
      testWidgets('${field.key} keeps its guidelines; the glyph is silent', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(_host(field.value()));
          // Default Carbon field densities are 40px, below the 48dp target,
          // so this keeps the label gate only.
          // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/text-input/_text-input.scss
          await expectA11y(tester, tapTargets: false);
          final List<SemanticsData> nodes = <SemanticsData>[
            for (final SemanticsNode node
                in tester.semantics.simulatedAccessibilityTraversal())
              node.getSemanticsData(),
          ];
          // The requirement text carries the error; the decorative glyph
          // adds no image node of its own.
          expect(
            nodes.any((SemanticsData node) => node.label.contains(_error)),
            isTrue,
          );
          expect(
            nodes.any((SemanticsData node) => node.flagsCollection.isImage),
            isFalse,
          );
        } finally {
          handle.dispose();
        }
      });
    }
  });

  group('non-field failure states keep ErrorFilled', () {
    final Map<String, Widget> failures = <String, Widget>{
      'notification': const CarbonInlineNotification(
        kind: CarbonNotificationKind.error,
        title: 'Failed',
      ),
      'progress bar': const CarbonProgressBar(
        label: 'Upload',
        value: 40,
        status: CarbonProgressBarStatus.error,
      ),
      'inline loading': const CarbonInlineLoading(
        status: CarbonInlineLoadingStatus.error,
        description: 'Failed',
      ),
      'icon indicator': const CarbonIconIndicator(
        kind: CarbonIconIndicatorKind.failed,
        label: 'Failed',
      ),
    };
    for (final MapEntry<String, Widget> failure in failures.entries) {
      testWidgets(failure.key, (WidgetTester tester) async {
        await tester.pumpWidget(_host(failure.value));
        expect(_glyph(CarbonIcons.errorFilled), findsOneWidget);
        expect(_glyph(CarbonIcons.warningFilled), findsNothing);
      });
    }
  });
}
