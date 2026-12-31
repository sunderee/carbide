// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

/// Interactive families under the high-contrast adaptation.
///
/// `HighContrastSpecimen` covers fields, buttons and the data table. These
/// scenes add pickers, navigation, selection controls, messages, overlays and
/// the UI shell. Each family comes from the shared specimen registry.
library;

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'overlay_entries.dart';
import 'specimens.dart';

/// The registry specimens every high-contrast widget test runs over.
const List<String> highContrastFamilies = <String>[
  'dropdown',
  'select',
  'combo box',
  'multi select',
  'filterable multi select',
  'date picker',
  'time picker',
  'tabs (contained)',
  'content switcher',
  'content switcher (low contrast)',
  'ai label',
  'tag',
  'dismissible tag',
  'notification',
  'modal',
  'dialog (non-modal)',
  'slider',
  'toggle',
  'radio group',
  'menu',
  'overflow menu',
  'context menu',
  'progress bar',
  'ui shell',
  'side nav',
  'switcher',
];

/// One golden scene.
typedef HighContrastScene = ({
  Size size,
  WidgetBuilder builder,
  Future<void> Function(WidgetTester tester)? open,
});

/// Golden scenes by name.
final Map<String, HighContrastScene> highContrastScenes =
    <String, HighContrastScene>{
      'controls': (
        size: const Size(960, 580),
        builder: (_) => _columns(<List<Widget>>[
          <Widget>[
            _family('tabs (contained)'),
            CarbonTabs(
              tabs: const <CarbonTab>[
                CarbonTab(label: 'One'),
                CarbonTab(label: 'Two'),
                CarbonTab(label: 'Three', disabled: true),
              ],
              panels: const <Widget>[Text('1'), Text('2'), Text('3')],
            ),
            _family('content switcher'),
            _family('content switcher (icon-only)'),
            _family('progress bar'),
            const CarbonProgressBar(
              label: 'Failed',
              value: 40,
              status: CarbonProgressBarStatus.error,
            ),
            _family('slider'),
          ],
          <Widget>[
            _family('radio group'),
            const CarbonRadioButtonGroup<int>(
              legend: 'Locked plan',
              value: 1,
              disabled: true,
              options: <(int, String)>[(1, 'Free'), (2, 'Pro')],
            ),
            CarbonToggle(
              labelText: 'Notifications',
              toggled: true,
              onToggled: (_) {},
            ),
            CarbonToggle(
              labelText: 'Sounds',
              toggled: false,
              onToggled: (_) {},
            ),
            const CarbonToggle(
              labelText: 'Unavailable',
              toggled: true,
              disabled: true,
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final type in CarbonTagType.values)
                  CarbonTag(label: type.name, type: type),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _family('dismissible tag'),
                CarbonSelectableTag(
                  label: 'Chosen',
                  selected: true,
                  onChanged: (_) {},
                ),
                CarbonSelectableTag(
                  label: 'Available',
                  selected: false,
                  onChanged: (_) {},
                ),
                CarbonOperationalTag(label: 'Open', onPressed: () {}),
              ],
            ),
          ],
        ]),
        open: null,
      ),
      'outlines': (
        size: const Size(720, 400),
        builder: (_) => _columns(<List<Widget>>[
          for (
            int level = CarbonLayer.minLevel;
            level <= CarbonLayer.maxLevel;
            level++
          )
            <Widget>[
              CarbonLayer(
                level: level,
                withBackground: true,
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: BorderInverseOutlines(),
                ),
              ),
            ],
        ]),
        open: null,
      ),
      'notifications': (
        size: const Size(960, 480),
        builder: (_) => _columns(<List<Widget>>[
          for (final bool lowContrast in <bool>[false, true])
            <Widget>[
              for (final kind in <CarbonNotificationKind>[
                CarbonNotificationKind.error,
                CarbonNotificationKind.success,
                CarbonNotificationKind.warning,
                CarbonNotificationKind.info,
              ])
                CarbonActionableNotification(
                  kind: kind,
                  title: 'Status',
                  subtitle: kind.name,
                  actionLabel: 'Review',
                  lowContrast: lowContrast,
                  onAction: () {},
                  onClose: () {},
                ),
            ],
        ]),
        open: null,
      ),
      'pickers': (
        size: const Size(960, 500),
        builder: (_) => _columns(<List<Widget>>[
          <Widget>[
            _family('select'),
            _family('combo box'),
            _family('multi select'),
            _family('time picker'),
          ],
          <Widget>[
            CarbonDatePicker(
              labelText: 'Start date',
              value: DateTime(2026, 3, 18),
              onChanged: (_) {},
            ),
          ],
        ]),
        open: (tester) => tester.tap(find.byType(CarbonDatePicker)),
      ),
      'dropdown': (
        size: const Size(360, 220),
        builder: (_) => _columns(<List<Widget>>[
          <Widget>[_family('dropdown')],
        ]),
        open: (tester) => tester.tap(find.text('White')),
      ),
      'shell_and_menus': (
        size: const Size(1240, 240),
        builder: (_) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _family('ui shell'),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _family('side nav'),
                  const SizedBox(width: 24),
                  _family('switcher'),
                  const SizedBox(width: 24),
                  SizedBox(
                    width: 240,
                    child: CarbonMenu(
                      autofocus: false,
                      children: <Widget>[
                        CarbonMenuItem(label: 'Edit', onPressed: () {}),
                        const CarbonMenuItem(label: 'Locked', disabled: true),
                        const CarbonMenuItemDivider(),
                        CarbonMenuItem(
                          label: 'Delete',
                          kind: CarbonMenuItemKind.danger,
                          onPressed: () {},
                        ),
                      ],
                    ),
                  ),
                  // The open menu extends toward the start of its trigger.
                  const SizedBox(width: 296),
                  _family('overflow menu'),
                ],
              ),
            ),
          ],
        ),
        open: (tester) => tester.tap(find.byType(CarbonOverflowMenu)),
      ),
      'modal': (
        size: const Size(760, 420),
        builder: (_) => CarbonModal(
          open: true,
          danger: true,
          title: 'Delete project',
          onClose: () {},
          primaryButton: CarbonModalAction(label: 'Delete', onPressed: () {}),
          secondaryButton: CarbonModalAction(label: 'Cancel', onPressed: () {}),
          child: const Text('This cannot be undone.'),
        ),
        open: null,
      ),
      'dialog': (
        size: const Size(440, 360),
        builder: (_) => _family('dialog (non-modal)'),
        open: null,
      ),
    };

/// The controls Carbon outlines with `border-inverse` on normal surfaces.
class BorderInverseOutlines extends StatelessWidget {
  /// Creates the outlined controls.
  const BorderInverseOutlines({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    spacing: 16,
    children: <Widget>[
      CarbonContentSwitcher(
        selectedIndex: 0,
        onChanged: (_) {},
        switches: const <CarbonSwitch>[
          CarbonSwitch(text: 'All'),
          CarbonSwitch(text: 'Mine'),
          CarbonSwitch(text: 'New'),
        ],
      ),
      const CarbonAILabel(),
      CarbonSelectableTag(
        label: 'Available',
        selected: false,
        onChanged: (_) {},
      ),
    ],
  );
}

/// Hosts [child] with the high-contrast preference on, in an [Overlay].
Widget highContrastHost({
  required Widget child,
  required CarbonThemeData theme,
  bool highContrast = true,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: MediaQueryData(
      size: const Size(1400, 1000),
      highContrast: highContrast,
      disableAnimations: true,
    ),
    child: CarbonTheme(
      data: theme,
      child: Builder(
        builder: (context) => ColoredBox(
          color: CarbonTheme.of(context).background,
          child: highContrastSurface(child),
        ),
      ),
    ),
  ),
);

/// Gives [child] the body text style and the [Overlay] popups need.
Widget highContrastSurface(Widget child) => Overlay(
  initialEntries: <OverlayEntry>[
    managedOverlayEntry(
      builder: (context) => DefaultTextStyle(
        style: CarbonTypeStyles.body01.copyWith(
          color: CarbonTheme.of(context).textPrimary,
        ),
        child: FocusTraversalGroup(
          child: Align(alignment: AlignmentDirectional.topStart, child: child),
        ),
      ),
    ),
  ],
);

Widget _family(String name) => Builder(builder: carbideSpecimens[name]!);

Widget _columns(List<List<Widget>> columns) => Padding(
  padding: const EdgeInsets.all(24),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      for (final List<Widget> column in columns)
        Expanded(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final Widget child in column) ...<Widget>[
                  child,
                  const SizedBox(height: 20),
                ],
              ],
            ),
          ),
        ),
    ],
  ),
);
