// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// DPR canaries (#236): the hairline-heavy primitives rendered through a
// 1.5x scale, the way a fractional-DPR display rasterizes them. Carbon
// leans on 1px borders and 2px focus strokes everywhere — exactly the
// geometry that shimmers or doubles at fractional scales, and exactly
// what a 1.0-DPR golden can never catch. A dozen scenes,
// strict-bounded (0.05%), instead of multiplying the whole golden matrix by
// a DPR axis.

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/golden.dart';
import '../support/overlay_entries.dart';

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  testWidgets('checkbox hairlines at 1.5x DPR', (WidgetTester tester) async {
    await expectThemeGoldens(
      tester,
      name: 'dpr15_checkbox',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      size: const Size(180, 60),
      builder: (BuildContext context) =>
          const Center(child: CarbonCheckbox(label: 'Option', value: false)),
    );
  });

  testWidgets('radio ring at 1.5x DPR', (WidgetTester tester) async {
    await expectThemeGoldens(
      tester,
      name: 'dpr15_radio',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      size: const Size(180, 60),
      builder: (BuildContext context) => Center(
        child: CarbonRadioButton(
          label: 'Option',
          selected: true,
          onSelected: () {},
        ),
      ),
    );
  });

  testWidgets('text input border at 1.5x DPR', (WidgetTester tester) async {
    await expectThemeGoldens(
      tester,
      name: 'dpr15_text_input',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      size: const Size(260, 100),
      builder: (BuildContext context) => const Center(
        child: SizedBox(
          width: 220,
          child: CarbonTextInput(labelText: 'Label', placeholder: 'Value'),
        ),
      ),
    );
  });

  testWidgets('focus ring stroke at 1.5x DPR', (WidgetTester tester) async {
    // One node per theme variant; each pump builds a fresh host.
    final List<FocusNode> nodes = <FocusNode>[];
    addTearDown(() {
      for (final FocusNode node in nodes) {
        node.dispose();
      }
    });
    FocusNode nextNode() {
      final FocusNode node = FocusNode();
      nodes.add(node);
      return node;
    }

    await expectThemeGoldens(
      tester,
      name: 'dpr15_focus_ring',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      size: const Size(220, 70),
      afterPump: (WidgetTester tester) async {
        tester
            .widget<CarbonButton>(find.byType(CarbonButton))
            .focusNode!
            .requestFocus();
        await tester.pumpAndSettle();
      },
      builder: (BuildContext context) => Center(
        child: IntrinsicWidth(
          child: CarbonButton(
            label: 'Focused',
            focusNode: nextNode(),
            onPressed: () {},
          ),
        ),
      ),
    );
  });

  testWidgets('data table row dividers at 1.5x DPR', (
    WidgetTester tester,
  ) async {
    await expectThemeGoldens(
      tester,
      name: 'dpr15_table_dividers',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      size: const Size(300, 160),
      builder: (BuildContext context) => const CarbonDataTable(
        size: CarbonTableSize.sm,
        columns: <CarbonTableColumn>[
          CarbonTableColumn(title: 'Name'),
          CarbonTableColumn(title: 'Role'),
        ],
        rows: <CarbonTableRow>[
          CarbonTableRow(cells: <Widget>[Text('Ada'), Text('Admin')]),
          CarbonTableRow(cells: <Widget>[Text('Grace'), Text('Editor')]),
          CarbonTableRow(cells: <Widget>[Text('Mary'), Text('Viewer')]),
        ],
      ),
    );
  });

  testWidgets('tag outline at 1.5x DPR', (WidgetTester tester) async {
    await expectThemeGoldens(
      tester,
      name: 'dpr15_tag_outline',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      size: const Size(200, 50),
      builder: (BuildContext context) => Center(
        child: CarbonOperationalTag(label: 'Filter', onPressed: () {}),
      ),
    );
  });

  testWidgets('toggle track and knob at 1.5x DPR', (WidgetTester tester) async {
    await expectThemeGoldens(
      tester,
      name: 'dpr15_toggle',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      size: const Size(180, 80),
      builder: (BuildContext context) => Center(
        child: CarbonToggle(
          labelText: 'Label',
          toggled: true,
          onToggled: (_) {},
        ),
      ),
    );
  });

  testWidgets('slider track and thumb at 1.5x DPR', (
    WidgetTester tester,
  ) async {
    await expectThemeGoldens(
      tester,
      name: 'dpr15_slider',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      size: const Size(320, 90),
      builder: (BuildContext context) => Center(
        child: SizedBox(
          width: 280,
          child: CarbonSlider(
            labelText: 'Amount',
            value: 60,
            min: 0,
            max: 100,
            onChanged: (num _) {},
          ),
        ),
      ),
    );
  });

  testWidgets('tab dividers and indicators at 1.5x DPR', (
    WidgetTester tester,
  ) async {
    await expectThemeGoldens(
      tester,
      name: 'dpr15_tabs',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      size: const Size(320, 150),
      builder: (BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: <Widget>[
          for (final CarbonTabVariant variant in CarbonTabVariant.values)
            CarbonTabs(
              variant: variant,
              tabs: const <CarbonTab>[
                CarbonTab(label: 'One'),
                CarbonTab(label: 'Two'),
                CarbonTab(label: 'Three'),
              ],
              panels: const <Widget>[SizedBox(), SizedBox(), SizedBox()],
            ),
        ],
      ),
    );
  });

  testWidgets('content switcher outline and dividers at 1.5x DPR', (
    WidgetTester tester,
  ) async {
    await expectThemeGoldens(
      tester,
      name: 'dpr15_content_switcher',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      size: const Size(320, 70),
      builder: (BuildContext context) => Center(
        child: SizedBox(
          width: 280,
          child: CarbonContentSwitcher(
            selectedIndex: 0,
            onChanged: (int _) {},
            switches: const <CarbonSwitch>[
              CarbonSwitch(text: 'Day'),
              CarbonSwitch(text: 'Week'),
              CarbonSwitch(text: 'Month'),
            ],
          ),
        ),
      ),
    );
  });

  testWidgets('low-contrast content switcher hairlines at 1.5x DPR', (
    WidgetTester tester,
  ) async {
    await expectThemeGoldens(
      tester,
      name: 'dpr15_content_switcher_low_contrast',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      directions: TextDirection.values.toSet(),
      size: const Size(320, 70),
      builder: (BuildContext context) => Center(
        child: SizedBox(
          width: 280,
          child: CarbonContentSwitcher(
            lowContrast: true,
            selectedIndex: 0,
            onChanged: (int _) {},
            switches: const <CarbonSwitch>[
              CarbonSwitch(text: 'Day'),
              CarbonSwitch(text: 'Week'),
              CarbonSwitch(text: 'Month'),
            ],
          ),
        ),
      ),
    );
  });

  testWidgets('popover caret and menu dividers at 1.5x DPR', (
    WidgetTester tester,
  ) async {
    await expectThemeGoldens(
      tester,
      name: 'dpr15_popover_menu',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      size: const Size(280, 220),
      // The popover shows one frame after its trigger lays out.
      afterPump: (WidgetTester tester) => tester.pump(),
      builder: (BuildContext context) => Overlay(
        initialEntries: <OverlayEntry>[
          managedOverlayEntry(
            builder: (_) => Padding(
              padding: const EdgeInsets.fromLTRB(40, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 72,
                children: <Widget>[
                  const CarbonPopover(
                    open: true,
                    border: true,
                    align: CarbonPopoverAlignment.bottom,
                    content: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Popover',
                        style: CarbonTypeStyles.bodyCompact01,
                      ),
                    ),
                    child: SizedBox(width: 48, height: 16),
                  ),
                  SizedBox(
                    width: 200,
                    child: CarbonMenu(
                      autofocus: false,
                      children: <Widget>[
                        CarbonMenuItem(label: 'Edit', onPressed: () {}),
                        const CarbonMenuItemDivider(),
                        CarbonMenuItem(label: 'Delete', onPressed: () {}),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  });

  testWidgets('progress bar track and fill at 1.5x DPR', (
    WidgetTester tester,
  ) async {
    await expectThemeGoldens(
      tester,
      name: 'dpr15_progress_bar',
      strict: true,
      containsText: true,
      devicePixelRatio: 1.5,
      size: const Size(280, 80),
      afterPump: (WidgetTester tester) => tester.pumpAndSettle(),
      builder: (BuildContext context) => const Center(
        child: SizedBox(
          width: 240,
          child: CarbonProgressBar(label: 'Uploading', value: 64),
        ),
      ),
    );
  });
}
