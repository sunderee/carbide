// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

/// Large-size tap targets for families whose compact sizes waive the 48dp
/// guideline.
///
/// `_large` pumps each family at a size of 48dp or more and runs every
/// guideline. `_compact` lists the families, or parts of one, that Carbon
/// never draws that large. Those run at their largest size and must still
/// miss the guideline, so a waiver cannot outlive its reason.
library;

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/a11y.dart';
import '../support/specimens.dart';

typedef _Open = Future<void> Function(WidgetTester tester);
typedef _Case = ({Widget child, _Open? open});

_Case _closed(Widget child) => (child: child, open: null);

_Case _opened(Widget child, Finder trigger) =>
    (child: child, open: (tester) => tester.tap(trigger));

List<Widget> _menuItems() => <Widget>[
  CarbonMenuItem(label: 'Edit', onPressed: () {}),
  CarbonMenuItem(label: 'Archive', onPressed: () {}),
];

const CarbonFieldSize _lg = CarbonFieldSize.lg;

final Map<String, _Case> _large = <String, _Case>{
  'text_input lg': _closed(const CarbonTextInput(labelText: 'Name', size: _lg)),
  'text_input password lg': _closed(
    const CarbonPasswordInput(
      labelText: 'Password',
      initialValue: 'secret',
      size: _lg,
    ),
  ),
  'search lg with its clear button': _closed(
    const CarbonSearch(labelText: 'Find', initialValue: 'query', size: _lg),
  ),
  'dropdown lg, open': _opened(
    CarbonDropdown<int>(
      titleText: 'Theme',
      selectedItem: 0,
      size: _lg,
      onChanged: (_) {},
      items: const <CarbonDropdownItem<int>>[
        CarbonDropdownItem<int>(value: 0, label: 'White'),
        CarbonDropdownItem<int>(value: 1, label: 'Gray 100'),
      ],
    ),
    find.text('White'),
  ),
  'select lg, open': _opened(
    CarbonSelect<int>(
      labelText: 'Density',
      value: 0,
      size: _lg,
      onChanged: (_) {},
      items: const <CarbonSelectItem<int>>[
        CarbonSelectItem<int>(value: 0, label: 'Compact'),
        CarbonSelectItem<int>(value: 1, label: 'Normal'),
      ],
    ),
    find.text('Compact'),
  ),
  'combo_box lg, open': _opened(
    CarbonComboBox<int>(
      titleText: 'City',
      size: _lg,
      onChanged: (_) {},
      items: const <CarbonComboBoxItem<int>>[
        CarbonComboBoxItem<int>(value: 0, label: 'Berlin'),
        CarbonComboBoxItem<int>(value: 1, label: 'Tallinn'),
      ],
    ),
    find.byType(CarbonListBoxMenuIcon),
  ),
  'multi_select lg, open': _opened(
    CarbonMultiSelect<int>(
      titleText: 'Cities',
      label: 'Choose cities',
      size: _lg,
      onChanged: (_) {},
      items: const <CarbonMultiSelectItem<int>>[
        CarbonMultiSelectItem<int>(value: 0, label: 'Berlin'),
        CarbonMultiSelectItem<int>(value: 1, label: 'Tallinn'),
      ],
    ),
    find.text('Choose cities'),
  ),
  'menu lg': _closed(
    CarbonMenu(
      size: CarbonMenuSize.lg,
      autofocus: false,
      children: _menuItems(),
    ),
  ),
  'overflow_menu lg, open': _opened(
    CarbonOverflowMenu(
      size: CarbonMenuSize.lg,
      buttonSize: CarbonButtonSize.lg,
      items: _menuItems(),
    ),
    find.byType(CarbonOverflowMenu),
  ),
  'overflow_menu menu button lg, open': _opened(
    CarbonMenuButton(
      label: 'Actions',
      menuSize: CarbonMenuSize.lg,
      items: _menuItems(),
    ),
    find.text('Actions'),
  ),
  'overflow_menu combo button lg, open': _opened(
    CarbonComboButton(
      label: 'Save',
      onPressed: () {},
      menuSize: CarbonMenuSize.lg,
      items: _menuItems(),
    ),
    find.byType(CarbonButton).last,
  ),
  for (final size in <CarbonButtonSize>[
    CarbonButtonSize.lg,
    CarbonButtonSize.xl,
  ])
    'file_uploader button ${size.name}': _closed(
      CarbonFileUploaderButton(size: size, onPressed: () {}),
    ),
  'copy_button lg': _closed(
    const CarbonCopyButton(value: 'copied', size: CarbonCopySize.lg),
  ),
  for (final size in <CarbonAILabelSize>[
    CarbonAILabelSize.lg,
    CarbonAILabelSize.xl,
  ])
    'ai_label ${size.name}': _closed(
      CarbonAILabel(size: size, content: const Text('Details')),
    ),
  'notification inline close': _closed(
    CarbonInlineNotification(
      kind: CarbonNotificationKind.info,
      title: 'Saved',
      onClose: () {},
    ),
  ),
  'notification toast close': _closed(
    CarbonToastNotification(
      kind: CarbonNotificationKind.info,
      title: 'Saved',
      onClose: () {},
    ),
  ),
};

/// The largest form Carbon offers of each family that never reaches 48dp.
final Map<String, Widget> _compact = <String, Widget>{
  // Carbon has one checkbox size, a 16px box beside its label.
  // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/checkbox/_checkbox.scss
  'checkbox': CarbonCheckbox(
    label: 'Subscribe',
    value: false,
    onChanged: (_) {},
  ),
  // Carbon has one radio size, an 18px circle beside its label.
  // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/radio-button/_radio-button.scss
  'radio_button': CarbonRadioButton(
    label: 'Email',
    selected: false,
    onSelected: () {},
  ),
  // The larger of the two toggle sizes, md, has a 24px track.
  // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/toggle/_toggle.scss
  'toggle md': CarbonToggle(
    labelText: 'Wi-Fi',
    toggled: false,
    onToggled: (_) {},
  ),
  // Tags stop at lg, 32px. The close button matches the tag height.
  // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/tag/_tag.scss
  'tag operational lg': CarbonOperationalTag(
    label: 'Production',
    size: CarbonTagSize.lg,
    onPressed: () {},
  ),
  'tag selectable lg': CarbonSelectableTag(
    label: 'Production',
    selected: false,
    size: CarbonTagSize.lg,
    onChanged: (_) {},
  ),
  'tag dismissible lg': CarbonDismissibleTag(
    label: 'Production',
    size: CarbonTagSize.lg,
    onClose: () {},
  ),
  // Tree rows are 24px at xs and 32px at sm, the only two sizes.
  // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/treeview/_treeview.scss
  'tree_view sm': CarbonTreeView(
    label: 'Files',
    onSelect: (_) {},
    nodes: const <CarbonTreeNode>[CarbonTreeNode(id: 'a', label: 'main.dart')],
  ),
  // The item's remove control is 24px at every row size.
  // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/file-uploader/_file-uploader.scss
  'file_uploader item lg': CarbonFileUploaderItem(
    name: 'report.pdf',
    size: _lg,
    onDelete: () {},
  ),
  // Snippets have no size. The tallest copy button is the 40px single bar's.
  // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/code-snippet/_code-snippet.scss
  'code_snippet single': const CarbonCodeSnippet(code: 'flutter pub get'),
  // The ghost action is fixed at 32px. The close buttons are in `_large`.
  // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/notification/_actionable-notification.scss
  'notification action': CarbonActionableNotification(
    kind: CarbonNotificationKind.info,
    title: 'Update ready',
    actionLabel: 'Restart',
    onAction: () {},
  ),
  // The trigger is the bare 16px icon, with no size option.
  // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/toggletip/_toggletip.scss
  'toggletip': const CarbonToggletip(content: Text('Details')),
};

/// Hosts [child] away from the edges: the guideline skips a target that
/// touches the edge of the view, which would pass without being measured.
Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    carbideSpecimenHost(
      size: const Size(800, 600),
      child: Padding(
        padding: const EdgeInsets.all(64),
        child: SizedBox(
          width: 480,
          child: Align(
            alignment: AlignmentDirectional.topStart,
            heightFactor: 1,
            child: child,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final MapEntry(key: name, value: (:child, :open)) in _large.entries) {
    testWidgets('$name meets every guideline', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await _pump(tester, child);
      await expectA11y(tester);
      if (open != null) {
        final int closed = traversalLabels(tester).length;
        await open(tester);
        await tester.pumpAndSettle();
        expect(
          traversalLabels(tester).length,
          greaterThan(closed),
          reason: 'The popup must be open for its rows to be measured.',
        );
        await expectA11y(tester);
      }
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
  }

  for (final MapEntry(key: name, value: child) in _compact.entries) {
    testWidgets('$name is below 48dp at its largest size', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await _pump(tester, child);
      await expectLater(
        tester,
        doesNotMeetGuideline(androidTapTargetGuideline),
        reason: 'It now meets 48dp: move it to `_large`, drop its waiver.',
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }

  test('families without a 48dp size still offer none', () {
    expect(
      CarbonTagSize.values.map((s) => s.height),
      everyElement(lessThan(48)),
    );
    expect(
      CarbonTreeSize.values.map((s) => s.height),
      everyElement(lessThan(48)),
    );
    expect(
      CarbonToggleSize.values.map((s) => s.trackHeight),
      everyElement(lessThan(48)),
    );
  });
}
