// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

// Pins Carbon's field precedence, disabled > read-only > invalid > warning,
// across the text-entry fields, pickers and the slider value box (#450).
// Upstream hides the outline, status icon and requirement text on a field
// the user can't edit (useNormalizedInputProps.tsx:66-76; TextArea.tsx
// `showValidation`; the picker families suppress on `disabled || readOnly`)
// and normalizes `disabled: disabled` over read-only.

import 'package:carbide/carbide.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/overlay_entries.dart';

const String _helper = 'Helper copy';
const String _error = 'Error copy';
const String _warning = 'Warning copy';
const Key _fieldKey = ValueKey<String>('field');
const Color _transparent = Color(0x00000000);

typedef _Flags = ({bool disabled, bool readOnly, bool invalid, bool warn});

/// A field family under test, built from one set of flags.
class _Family {
  const _Family(
    this.build, {
    this.warns = true,
    this.helps = true,
    this.glyphs = true,
    this.replacesWebEditor = false,
  });

  final Widget Function(_Flags flags) build;

  /// Whether the family has a warning state (date pickers and the slider
  /// don't).
  final bool warns;

  /// Whether the family renders helper text (the slider doesn't).
  final bool helps;

  /// Whether the editable family draws a status glyph. The fluid text area
  /// and the fluid time picker draw none.
  final bool glyphs;

  /// Whether a read-only or disabled change replaces the native editor on
  /// the web. `CarbonTextControlSemantics` keys its region by editability so
  /// the browser input reconnects with the new policy, keeping the caller's
  /// value and focus node (#380). Validation alone never replaces it.
  final bool replacesWebEditor;
}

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

Widget _textInput(_Flags f, {bool fluid = false, Key? key = _fieldKey}) =>
    CarbonTextInput(
      key: key,
      labelText: 'Example',
      initialValue: 'Value',
      helperText: _helper,
      fluid: fluid,
      disabled: f.disabled,
      readOnly: f.readOnly,
      invalid: f.invalid,
      invalidText: _error,
      warn: f.warn,
      warnText: _warning,
    );

Widget _password(_Flags f) => CarbonPasswordInput(
  key: _fieldKey,
  labelText: 'Example',
  initialValue: 'Secret',
  helperText: _helper,
  disabled: f.disabled,
  readOnly: f.readOnly,
  invalid: f.invalid,
  invalidText: _error,
  warn: f.warn,
  warnText: _warning,
);

Widget _textArea(_Flags f, {bool fluid = false}) => CarbonTextArea(
  key: _fieldKey,
  labelText: 'Example',
  initialValue: 'Value',
  helperText: _helper,
  fluid: fluid,
  disabled: f.disabled,
  readOnly: f.readOnly,
  invalid: f.invalid,
  invalidText: _error,
  warn: f.warn,
  warnText: _warning,
);

Widget _numberInput(_Flags f, {bool fluid = false}) => CarbonNumberInput(
  key: _fieldKey,
  labelText: 'Example',
  value: 2,
  onChanged: (_) {},
  helperText: _helper,
  fluid: fluid,
  disabled: f.disabled,
  readOnly: f.readOnly,
  invalid: f.invalid,
  invalidText: _error,
  warn: f.warn,
  warnText: _warning,
);

Widget _timePicker(_Flags f, {bool fluid = false, Key? key = _fieldKey}) =>
    CarbonTimePicker(
      key: key,
      labelText: 'Example',
      initialValue: '09:30',
      helperText: _helper,
      fluid: fluid,
      disabled: f.disabled,
      readOnly: f.readOnly,
      invalid: f.invalid,
      invalidText: _error,
      warn: f.warn,
      warnText: _warning,
    );

Widget _select(_Flags f, {bool fluid = false}) => CarbonSelect<int>(
  key: _fieldKey,
  labelText: 'Example',
  value: 1,
  items: _selectItems,
  onChanged: (_) {},
  helperText: _helper,
  fluid: fluid,
  disabled: f.disabled,
  readOnly: f.readOnly,
  invalid: f.invalid,
  invalidText: _error,
  warn: f.warn,
  warnText: _warning,
);

Widget _dropdown(_Flags f, {bool fluid = false, Key? key = _fieldKey}) =>
    CarbonDropdown<int>(
      key: key,
      titleText: 'Example',
      selectedItem: 1,
      items: _dropdownItems,
      onChanged: (_) {},
      helperText: _helper,
      fluid: fluid,
      disabled: f.disabled,
      readOnly: f.readOnly,
      invalid: f.invalid,
      invalidText: _error,
      warn: f.warn,
      warnText: _warning,
    );

Widget _comboBox(_Flags f, {bool fluid = false}) => CarbonComboBox<int>(
  key: _fieldKey,
  titleText: 'Example',
  items: _comboItems,
  onChanged: (_) {},
  helperText: _helper,
  fluid: fluid,
  disabled: f.disabled,
  readOnly: f.readOnly,
  invalid: f.invalid,
  invalidText: _error,
  warn: f.warn,
  warnText: _warning,
);

Widget _multiSelect(_Flags f, {bool fluid = false, bool filterable = false}) =>
    CarbonMultiSelect<int>(
      key: _fieldKey,
      titleText: 'Example',
      label: 'Choose',
      items: _multiItems,
      onChanged: (_) {},
      helperText: _helper,
      fluid: fluid,
      filterable: filterable,
      disabled: f.disabled,
      readOnly: f.readOnly,
      invalid: f.invalid,
      invalidText: _error,
      warn: f.warn,
      warnText: _warning,
    );

Widget _datePicker(_Flags f, {bool fluid = false}) => CarbonDatePicker(
  key: _fieldKey,
  labelText: 'Example',
  value: DateTime(2026, 1, 15),
  onChanged: (_) {},
  helperText: _helper,
  fluid: fluid,
  disabled: f.disabled,
  readOnly: f.readOnly,
  invalid: f.invalid,
  invalidText: _error,
);

Widget _dateRangePicker(_Flags f, {bool fluid = false}) =>
    CarbonDateRangePicker(
      key: _fieldKey,
      onChanged: (_) {},
      helperText: _helper,
      fluid: fluid,
      disabled: f.disabled,
      readOnly: f.readOnly,
      invalid: f.invalid,
      invalidText: _error,
    );

Widget _slider(_Flags f) => CarbonSlider(
  key: _fieldKey,
  labelText: 'Example',
  value: 40,
  min: 0,
  max: 100,
  onChanged: (_) {},
  disabled: f.disabled,
  readOnly: f.readOnly,
  invalid: f.invalid,
  invalidText: _error,
);

final Map<String, _Family> _families = <String, _Family>{
  'text input': const _Family(_textInput),
  'fluid text input': _Family((_Flags f) => _textInput(f, fluid: true)),
  'password input': const _Family(_password),
  'fluid password input': _Family(
    (_Flags f) => CarbonFluidForm(child: _password(f)),
  ),
  'text area': const _Family(_textArea),
  'fluid text area': _Family(
    (_Flags f) => _textArea(f, fluid: true),
    glyphs: false,
  ),
  'number input': const _Family(_numberInput),
  'fluid number input': _Family((_Flags f) => _numberInput(f, fluid: true)),
  'time picker': const _Family(_timePicker),
  'fluid time picker': _Family(
    (_Flags f) => _timePicker(f, fluid: true),
    glyphs: false,
  ),
  'select': const _Family(_select),
  'fluid select': _Family((_Flags f) => _select(f, fluid: true)),
  'dropdown': const _Family(_dropdown),
  'fluid dropdown': _Family((_Flags f) => _dropdown(f, fluid: true)),
  'combo box': const _Family(_comboBox, replacesWebEditor: true),
  'fluid combo box': _Family(
    (_Flags f) => _comboBox(f, fluid: true),
    replacesWebEditor: true,
  ),
  'multi-select': const _Family(_multiSelect),
  'fluid multi-select': _Family((_Flags f) => _multiSelect(f, fluid: true)),
  'filterable multi-select': _Family(
    (_Flags f) => _multiSelect(f, filterable: true),
    replacesWebEditor: true,
  ),
  'fluid filterable multi-select': _Family(
    (_Flags f) => _multiSelect(f, fluid: true, filterable: true),
    replacesWebEditor: true,
  ),
  'date picker': const _Family(_datePicker, warns: false),
  'fluid date picker': _Family(
    (_Flags f) => _datePicker(f, fluid: true),
    warns: false,
  ),
  'date range picker': const _Family(_dateRangePicker, warns: false),
  'fluid date range picker': _Family(
    (_Flags f) => _dateRangePicker(f, fluid: true),
    warns: false,
  ),
  'slider value box': const _Family(_slider, warns: false, helps: false),
};

const List<(String, bool, bool)> _lockedStates = <(String, bool, bool)>[
  ('disabled', true, false),
  ('read-only', false, true),
  ('disabled + read-only', true, true),
];

const List<(String, bool, bool)> _kinds = <(String, bool, bool)>[
  ('invalid', true, false),
  ('warn', false, true),
];

final CarbonThemeData _theme = CarbonThemeData.white;

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(disableAnimations: true),
    child: CarbonTheme(
      data: _theme,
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

Finder _inField(Finder matching) =>
    find.descendant(of: find.byKey(_fieldKey), matching: matching);

Iterable<BoxDecoration> _decorations(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(_inField(find.byType(DecoratedBox)))
    .map((DecoratedBox box) => box.decoration)
    .whereType<BoxDecoration>();

bool _hasErrorRing(WidgetTester tester) =>
    _decorations(tester).any((BoxDecoration decoration) {
      final BoxBorder? border = decoration.border;
      return border is Border &&
          <BorderSide>[
            border.top,
            border.right,
            border.bottom,
            border.left,
          ].any((BorderSide side) => side.color == _theme.supportError);
    });

Finder _glyph(CarbonIconData icon) => find.byWidgetPredicate(
  (Widget widget) => widget is CarbonIcon && widget.icon == icon,
);

/// Every status a field chrome was handed: CarbonField's and ListBox's.
List<CarbonFieldStatus> _chromeStatuses(WidgetTester tester) =>
    <CarbonFieldStatus>[
      for (final CarbonField field in tester.widgetList<CarbonField>(
        _inField(find.byType(CarbonField)),
      ))
        field.status,
      for (final CarbonListBox box in tester.widgetList<CarbonListBox>(
        _inField(find.byType(CarbonListBox)),
      ))
        box.invalid
            ? CarbonFieldStatus.invalid
            : box.warn
            ? CarbonFieldStatus.warning
            : CarbonFieldStatus.none,
    ];

/// The rendered treatment: surfaces, borders and text and icon colors.
List<Object?> _treatment(WidgetTester tester) => <Object?>[
  for (final BoxDecoration decoration in _decorations(tester))
    (decoration.color, decoration.border, decoration.gradient),
  for (final Text text in tester.widgetList<Text>(_inField(find.byType(Text))))
    (text.data, text.style?.color),
  for (final EditableText editable in tester.widgetList<EditableText>(
    _inField(find.byType(EditableText)),
  ))
    (editable.style.color, editable.readOnly),
  for (final CarbonIcon icon in tester.widgetList<CarbonIcon>(
    _inField(find.byType(CarbonIcon)),
  ))
    (icon.icon, icon.color),
];

List<SemanticsData> _semantics(WidgetTester tester) => <SemanticsData>[
  for (final SemanticsNode node
      in tester.semantics.simulatedAccessibilityTraversal())
    node.getSemanticsData(),
];

/// Asserts the field shows no validation and keeps its helper text.
void _expectSuppressed(
  WidgetTester tester,
  _Family family, {
  required bool disabled,
}) {
  expect(
    _chromeStatuses(tester),
    everyElement(CarbonFieldStatus.none),
    reason: 'field chrome status',
  );
  expect(_glyph(CarbonIcons.warningFilled), findsNothing);
  expect(_glyph(CarbonIcons.warningAltFilled), findsNothing);
  expect(_hasErrorRing(tester), isFalse, reason: 'error ring');
  expect(find.byType(CarbonFieldRequirement), findsNothing);
  expect(find.text(_error), findsNothing);
  expect(find.text(_warning), findsNothing);
  if (family.helps) {
    expect(find.text(_helper), findsOneWidget);
    expect(
      tester.widget<CarbonHelperText>(find.byType(CarbonHelperText)).disabled,
      disabled,
    );
    expect(
      tester.widget<Text>(find.text(_helper)).style!.color,
      disabled ? _theme.textDisabled : _theme.textHelper,
    );
  }
}

void main() {
  group('locked fields suppress validation', () {
    for (final MapEntry<String, _Family> family in _families.entries) {
      for (final (String state, bool disabled, bool readOnly)
          in _lockedStates) {
        for (final (String kind, bool invalid, bool warn) in _kinds) {
          if (warn && !family.value.warns) continue;
          testWidgets('${family.key}: $state + $kind', (
            WidgetTester tester,
          ) async {
            final SemanticsHandle handle = tester.ensureSemantics();
            try {
              await tester.pumpWidget(
                _host(
                  family.value.build((
                    disabled: disabled,
                    readOnly: readOnly,
                    invalid: invalid,
                    warn: warn,
                  )),
                ),
              );
              _expectSuppressed(tester, family.value, disabled: disabled);

              // No requirement text reaches assistive technology: Carbide
              // has no validation flag, so this stands in for aria-invalid.
              final List<SemanticsData> nodes = _semantics(tester);
              expect(
                nodes.where(
                  (SemanticsData node) =>
                      node.label.contains(_error) ||
                      node.label.contains(_warning),
                ),
                isEmpty,
              );
              if (family.value.helps) {
                expect(
                  nodes.any(
                    (SemanticsData node) => node.label.contains(_helper),
                  ),
                  isTrue,
                );
              }
              // Default Carbon field densities are 40px, below the 48dp
              // target, so this keeps the label gate only.
              // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/text-input/_text-input.scss
              await expectA11y(tester, tapTargets: false);
            } finally {
              handle.dispose();
            }
          });
        }
      }
    }
  });

  group('disabled wins over read-only', () {
    for (final MapEntry<String, _Family> family in _families.entries) {
      testWidgets('${family.key} renders the disabled treatment', (
        WidgetTester tester,
      ) async {
        for (final (String _, bool invalid, bool warn) in _kinds) {
          if (warn && !family.value.warns) continue;
          await tester.pumpWidget(
            _host(
              family.value.build((
                disabled: true,
                readOnly: false,
                invalid: invalid,
                warn: warn,
              )),
            ),
          );
          final List<Object?> disabledOnly = _treatment(tester);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(
            _host(
              family.value.build((
                disabled: true,
                readOnly: true,
                invalid: invalid,
                warn: warn,
              )),
            ),
          );
          expect(_treatment(tester), disabledOnly);

          final CarbonLayerTokens layer = CarbonLayer.of(
            tester.element(find.byKey(_fieldKey)),
          );
          final Iterable<BoxDecoration> surfaces = _decorations(tester);
          expect(
            surfaces.any(
              (BoxDecoration decoration) =>
                  decoration.color == layer.field &&
                  decoration.border is Border &&
                  (decoration.border! as Border).bottom.color == _transparent,
            ),
            isTrue,
            reason: 'field background on a transparent bottom border',
          );
          expect(
            surfaces.any(
              (BoxDecoration decoration) =>
                  decoration.border is Border &&
                  (decoration.border! as Border).bottom.color ==
                      layer.borderSubtle,
            ),
            isFalse,
            reason: 'no read-only border',
          );
          for (final EditableText editable in tester.widgetList<EditableText>(
            _inField(find.byType(EditableText)),
          )) {
            expect(editable.style.color, _theme.textDisabled);
          }
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
    }
  });

  group('editable fields keep their validation', () {
    for (final MapEntry<String, _Family> family in _families.entries) {
      for (final (String kind, bool invalid, bool warn) in _kinds) {
        if (warn && !family.value.warns) continue;
        testWidgets('${family.key}: $kind', (WidgetTester tester) async {
          await tester.pumpWidget(
            _host(
              family.value.build((
                disabled: false,
                readOnly: false,
                invalid: invalid,
                warn: warn,
              )),
            ),
          );
          expect(find.text(invalid ? _error : _warning), findsOneWidget);
          expect(find.text(_helper), findsNothing);
          expect(_hasErrorRing(tester), invalid);
          if (family.value.glyphs) {
            expect(
              _glyph(
                invalid
                    ? CarbonIcons.warningFilled
                    : CarbonIcons.warningAltFilled,
              ),
              findsWidgets,
            );
          }
        });
      }
    }
  });

  group('locking and unlocking keeps the editor mounted', () {
    for (final MapEntry<String, _Family> family in _families.entries) {
      for (final (String lock, bool disabled, bool readOnly)
          in _lockedStates.take(2)) {
        testWidgets('${family.key}: invalid → $lock → editable', (
          WidgetTester tester,
        ) async {
          _Flags flags = (
            disabled: false,
            readOnly: false,
            invalid: true,
            warn: false,
          );
          late StateSetter setFlags;
          await tester.pumpWidget(
            _host(
              StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  setFlags = setState;
                  return family.value.build(flags);
                },
              ),
            ),
          );
          final State<StatefulWidget> field = tester.state(
            find.byKey(_fieldKey),
          );
          final List<EditableTextState> editors = tester
              .stateList<EditableTextState>(_inField(find.byType(EditableText)))
              .toList();
          if (editors.isNotEmpty) {
            editors.first.widget.focusNode.requestFocus();
            await tester.pump();
          }
          bool focused() =>
              editors.isNotEmpty && editors.first.widget.focusNode.hasFocus;
          final bool wasFocused = focused();
          expect(wasFocused, editors.isNotEmpty, reason: 'editor took focus');
          expect(find.text(_error), findsOneWidget);
          // The same field and editor states survive, so focus and IME
          // composition do too. Read-only fields stay focusable; disabled
          // ones release focus.
          final bool keepsEditor = !(kIsWeb && family.value.replacesWebEditor);
          void expectSameEditor() {
            expect(tester.state(find.byKey(_fieldKey)), same(field));
            if (!keepsEditor) return;
            expect(
              tester.stateList<EditableTextState>(
                _inField(find.byType(EditableText)),
              ),
              orderedEquals(editors),
            );
            if (readOnly) expect(focused(), wasFocused);
          }

          setFlags(
            () => flags = (
              disabled: disabled,
              readOnly: readOnly,
              invalid: true,
              warn: false,
            ),
          );
          await tester.pump();
          _expectSuppressed(tester, family.value, disabled: disabled);
          expectSameEditor();

          setFlags(
            () => flags = (
              disabled: false,
              readOnly: false,
              invalid: true,
              warn: false,
            ),
          );
          await tester.pump();
          expect(find.text(_error), findsOneWidget);
          expect(find.text(_helper), findsNothing);
          expect(
            _chromeStatuses(tester),
            everyElement(CarbonFieldStatus.invalid),
          );
          if (family.value.glyphs) {
            expect(_glyph(CarbonIcons.warningFilled), findsWidgets);
          }
          expectSameEditor();

          // Focus wins over the error ring; once blurred, the ring returns.
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
          expect(_hasErrorRing(tester), isTrue);
        });
      }
    }
  });

  group('time picker width', () {
    for (final (String state, bool disabled, bool readOnly) in _lockedStates) {
      for (final (String kind, bool invalid, bool warn) in _kinds) {
        for (final bool fluid in <bool>[false, true]) {
          testWidgets('$state + $kind keeps 4.875rem, fluid=$fluid', (
            WidgetTester tester,
          ) async {
            await tester.pumpWidget(
              _host(
                _timePicker((
                  disabled: disabled,
                  readOnly: readOnly,
                  invalid: invalid,
                  warn: warn,
                ), fluid: fluid),
              ),
            );
            final Finder field = _inField(
              find.byWidgetPredicate(
                (Widget widget) =>
                    widget is SizedBox &&
                    (widget.width == CarbonTimePicker.fieldWidth ||
                        widget.width == CarbonTimePicker.fieldWidthError),
              ),
            );
            expect(
              tester.widget<SizedBox>(field.first).width,
              CarbonTimePicker.fieldWidth,
            );
          });
        }
      }
    }

    for (final (String kind, bool invalid, bool warn) in _kinds) {
      testWidgets('an editable $kind field widens to 6.175rem', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(
            _timePicker((
              disabled: false,
              readOnly: false,
              invalid: invalid,
              warn: warn,
            )),
          ),
        );
        expect(
          tester.getSize(_inField(find.byType(CarbonField))).width,
          CarbonTimePicker.fieldWidthError,
        );
      });
    }
  });

  group('goldens', () {
    testWidgets('locked fields hide validation across themes', (
      WidgetTester tester,
    ) async {
      _Flags locked({bool disabled = false, bool readOnly = false}) =>
          (disabled: disabled, readOnly: readOnly, invalid: true, warn: false);
      await expectThemeGoldens(
        tester,
        name: 'field_status_suppressed',
        containsText: true,
        size: const Size(340, 600),
        builder: (BuildContext context) => Center(
          child: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _textInput(locked(readOnly: true), key: null),
                const SizedBox(height: 12),
                _textInput(locked(disabled: true), key: null),
                const SizedBox(height: 12),
                _textInput((
                  disabled: true,
                  readOnly: true,
                  invalid: false,
                  warn: true,
                ), key: null),
                const SizedBox(height: 12),
                _textInput(locked(disabled: true), fluid: true, key: null),
                const SizedBox(height: 12),
                _dropdown(locked(readOnly: true), key: null),
                const SizedBox(height: 12),
                _timePicker(locked(readOnly: true), key: null),
              ],
            ),
          ),
        ),
      );
    });
  });
}
