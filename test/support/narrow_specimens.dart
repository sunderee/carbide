// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

/// Responsive families composed for the smallest Carbon breakpoint (#473).
///
/// The shared registry in `specimens.dart` gives every specimen a comfortable
/// width, which hides what happens at 320px. These builders never set a width:
/// each one takes whatever the host offers, so the narrow scaling sweep and the
/// narrow goldens both exercise the component's own wrap, scroll or ellipsis.
library;

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';

/// Carbon's `sm` breakpoint, the narrowest supported viewport.
const double narrowViewportWidth = 320;

/// A narrow composition and the height its unscaled golden needs.
typedef NarrowSpecimen = ({double goldenHeight, WidgetBuilder builder});

/// Family name → narrow composition.
final Map<String, NarrowSpecimen> narrowSpecimens = <String, NarrowSpecimen>{
  'tabs': (
    goldenHeight: 120,
    builder: (_) => CarbonTabs(
      tabs: const <CarbonTab>[
        CarbonTab(label: 'Overview'),
        CarbonTab(label: 'Deployments'),
        CarbonTab(label: 'Monitoring'),
        CarbonTab(label: 'Settings'),
      ],
      panels: const <Widget>[
        CarbonText('Overview of the current project.'),
        CarbonText('Deployments'),
        CarbonText('Monitoring'),
        CarbonText('Settings'),
      ],
    ),
  ),
  'breadcrumb': (
    goldenHeight: 80,
    builder: (_) => CarbonBreadcrumb(
      items: <CarbonBreadcrumbItem>[
        CarbonBreadcrumbItem(label: 'Home', onPressed: () {}),
        CarbonBreadcrumbItem(label: 'Organizations', onPressed: () {}),
        CarbonBreadcrumbItem(label: 'Infrastructure', onPressed: () {}),
        const CarbonBreadcrumbItem(
          label: 'Quarterly reports',
          isCurrentPage: true,
        ),
      ],
    ),
  ),
  'content_switcher': (
    goldenHeight: 80,
    builder: (_) => CarbonContentSwitcher(
      selectedIndex: 1,
      onChanged: (int _) {},
      switches: const <CarbonSwitch>[
        CarbonSwitch(text: 'All'),
        CarbonSwitch(text: 'Running'),
        CarbonSwitch(text: 'Archived'),
      ],
    ),
  ),
  'ui_shell': (
    goldenHeight: 240,
    builder: (_) => SizedBox(
      height: 240,
      child: Column(
        children: <Widget>[
          CarbonHeader(
            menuButton: CarbonHeaderMenuButton(
              label: 'Navigation',
              onPressed: () {},
            ),
            name: const CarbonHeaderName(prefix: 'IBM', name: 'Carbide'),
            navigation: <Widget>[
              CarbonHeaderMenuItem(label: 'Catalog', onPressed: () {}),
            ],
            globalActions: <Widget>[
              CarbonHeaderGlobalAction(
                icon: CarbonIcons.search,
                label: 'Search',
                onPressed: () {},
              ),
              CarbonHeaderGlobalAction(
                icon: CarbonIcons.notification,
                label: 'Notifications',
                onPressed: () {},
              ),
            ],
          ),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: CarbonSideNav(
                expanded: true,
                items: <Widget>[
                  CarbonSideNavLink(
                    label: 'Overview',
                    icon: CarbonIcons.dashboard,
                    current: true,
                    onPressed: () {},
                  ),
                  CarbonSideNavLink(
                    label: 'Quarterly reports',
                    icon: CarbonIcons.document,
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  ),
  'modal': (goldenHeight: 400, builder: (_) => _modal()),
  'dialog': (goldenHeight: 400, builder: (_) => _dialog()),
  'data_table': (goldenHeight: 280, builder: (_) => _dataTable()),
  'date_picker': (
    goldenHeight: 240,
    builder: (_) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: CarbonSpacing.spacing05,
      children: <Widget>[
        CarbonDatePicker(
          labelText: 'Start date',
          value: DateTime(2026, 12, 29),
          helperText: 'Reports are generated from this day.',
          onChanged: (_) {},
        ),
        CarbonDateRangePicker(
          value: CarbonDateRange(DateTime(2026, 12, 1), DateTime(2026, 12, 29)),
          onChanged: (_) {},
        ),
      ],
    ),
  ),
  'time_picker': (goldenHeight: 100, builder: (_) => _timePicker()),
  'file_uploader': (
    goldenHeight: 340,
    builder: (_) => CarbonFileUploader(
      labelTitle: 'Upload files',
      labelDescription: 'Max 5 files, 500kb each.',
      items: <CarbonFileUploaderItem>[
        CarbonFileUploaderItem(
          name: 'quarterly-infrastructure-report.pdf',
          onDelete: () {},
        ),
        CarbonFileUploaderItem(
          name: 'malware.exe',
          invalid: true,
          errorSubject: 'File type invalid',
          errorBody: 'Only PDFs are allowed.',
          onDelete: () {},
        ),
      ],
      child: CarbonFileUploaderButton(onPressed: () {}),
    ),
  ),
  'progress_indicator': (
    goldenHeight: 100,
    builder: (_) => const CarbonProgressIndicator(
      currentIndex: 1,
      steps: <CarbonProgressStep>[
        CarbonProgressStep(label: 'Account'),
        CarbonProgressStep(label: 'Profile', secondaryLabel: 'Optional'),
        CarbonProgressStep(label: 'Confirm'),
      ],
    ),
  ),
  'slider': (
    goldenHeight: 100,
    builder: (_) => CarbonSlider(
      labelText: 'Amount',
      value: 60,
      min: 0,
      max: 100,
      onChanged: (num _) {},
    ),
  ),
};

/// Families whose full composition has a known scaling defect, recomposed
/// without the defective part so the rest keeps its coverage.
final Map<String, WidgetBuilder> narrowReducedSpecimens =
    <String, WidgetBuilder>{
      'modal without footer': (_) => _modal(footer: false),
      'dialog without footer': (_) => _dialog(footer: false),
      'data_table without batch actions': (_) =>
          _dataTable(selection: CarbonTableSelection.single),
      'time_picker with built-in period': (_) => const CarbonTimePicker(
        labelText: 'Time',
        initialValue: '12:00',
        format: CarbonTimeFormat.twelveHour,
      ),
    };

const String _dialogCopy =
    'Changing the billing contact updates every invoice issued after the '
    'change.';

Widget _modal({bool footer = true}) => CarbonModal(
  open: true,
  label: 'Account',
  title: 'Update billing details',
  onClose: () {},
  passiveModal: !footer,
  primaryButton: CarbonModalAction(label: 'Save', onPressed: () {}),
  secondaryButton: CarbonModalAction(label: 'Cancel', onPressed: () {}),
  child: const Text(_dialogCopy),
);

Widget _dialog({bool footer = true}) => CarbonDialog(
  open: true,
  children: <Widget>[
    CarbonDialogHeader(
      controls: CarbonDialogControls(
        children: <Widget>[CarbonDialogCloseButton(onPressed: () {})],
      ),
      children: const <Widget>[
        CarbonDialogSubtitle('Account'),
        CarbonDialogTitle('Update billing details'),
      ],
    ),
    const CarbonDialogBody(child: Text(_dialogCopy)),
    if (footer)
      CarbonDialogFooter(
        children: <Widget>[
          CarbonButton(
            label: 'Cancel',
            kind: CarbonButtonKind.secondary,
            size: CarbonButtonSize.xl,
            onPressed: () {},
          ),
          CarbonButton(
            label: 'Save',
            size: CarbonButtonSize.xl,
            onPressed: () {},
          ),
        ],
      ),
  ],
);

Widget _dataTable({
  CarbonTableSelection selection = CarbonTableSelection.multi,
}) => CarbonDataTable(
  title: 'Members',
  description: 'People with access to this project.',
  selection: selection,
  selectedRows: const <int>{0},
  onSelectionChanged: (_) {},
  columns: const <CarbonTableColumn>[
    CarbonTableColumn(title: 'Name'),
    CarbonTableColumn(title: 'Role'),
  ],
  rows: const <CarbonTableRow>[
    CarbonTableRow(cells: <Widget>[Text('Ada'), Text('Admin')]),
    CarbonTableRow(cells: <Widget>[Text('Grace'), Text('Editor')]),
  ],
);

Widget _timePicker() => CarbonTimePicker(
  labelText: 'Time',
  initialValue: '12:00',
  children: <Widget>[
    CarbonTimePickerSelect<String>(
      labelText: 'AM/PM',
      value: 'AM',
      onChanged: (String? _) {},
      items: const <CarbonSelectItem<String>>[
        CarbonSelectItem<String>(value: 'AM', label: 'AM'),
        CarbonSelectItem<String>(value: 'PM', label: 'PM'),
      ],
    ),
    CarbonTimePickerSelect<String>(
      labelText: 'Time zone',
      width: 96,
      value: 'EET',
      onChanged: (String? _) {},
      items: const <CarbonSelectItem<String>>[
        CarbonSelectItem<String>(value: 'EET', label: 'EET'),
        CarbonSelectItem<String>(value: 'UTC', label: 'UTC'),
      ],
    ),
  ],
);
