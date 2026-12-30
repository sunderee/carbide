// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

// Focus return after a pointer-opened menu (#454). Upstream focuses the
// trigger on a primary mousedown so Menu's `focusReturn` captures it, and the
// MenuButton, ComboButton and OverflowMenu/next suites each pin "returns focus
// to the trigger when the menu was opened with a mouse click"
// (documentation/carbon/packages/react/src/internal/useAttachedMenu.ts:87-100
// @ v11.123.0). This suite is dart:io-free and runs in the PR Chrome subset.

import 'dart:ui' show ViewFocusDirection, ViewFocusEvent, ViewFocusState;

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/overlay_entries.dart';

/// Hosts [child] after a focusable "Before" button, beside an outside target
/// that takes focus on pointer down, as a browser mousedown would.
Widget _host(
  Widget child, {
  required FocusNode before,
  required FocusNode outside,
  double width = 520,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: TapRegionSurface(
    child: CarbonTheme(
      data: CarbonThemeData.white,
      child: Overlay(
        initialEntries: <OverlayEntry>[
          managedOverlayEntry(
            builder: (BuildContext context) => Column(
              children: <Widget>[
                CarbonButton(
                  label: 'Before',
                  focusNode: before,
                  onPressed: () {},
                ),
                SizedBox(
                  width: width,
                  child: Center(child: child),
                ),
                const SizedBox(height: 160),
                Focus(
                  focusNode: outside,
                  child: Listener(
                    key: const ValueKey<String>('outside'),
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (_) => outside.requestFocus(),
                    child: const SizedBox(width: 120, height: 48),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);

/// Gives the test view platform focus, then focuses [node].
///
/// A fresh Chrome test view has no native focus event yet and can drop
/// synthetic focus (see page_header_actions_test.dart).
Future<void> _focus(WidgetTester tester, FocusNode node) async {
  tester.binding.handleViewFocusChanged(
    ViewFocusEvent(
      viewId: tester.view.viewId,
      state: ViewFocusState.focused,
      direction: ViewFocusDirection.undefined,
    ),
  );
  node.requestFocus();
  await tester.pumpAndSettle();
  expect(node.hasPrimaryFocus, isTrue);
}

Future<void> _mouseTap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder, kind: PointerDeviceKind.mouse);
  await tester.pumpAndSettle();
}

Future<void> _escape(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
}

/// The focus node of the control that contains [finder].
FocusNode _nodeOf(WidgetTester tester, Finder finder) =>
    Focus.of(tester.element(finder.first));

Finder _icon(CarbonIconData icon) =>
    find.byWidgetPredicate((Widget w) => w is CarbonIcon && w.icon == icon);

List<Widget> _items(List<String> sink, {VoidCallback? onEdit}) => <Widget>[
  CarbonMenuItem(
    label: 'Edit',
    onPressed: () {
      sink.add('edit');
      onEdit?.call();
    },
  ),
  CarbonMenuItem(label: 'Delete', onPressed: () => sink.add('delete')),
];

/// A trigger under test: how to build it, where to tap it, and whether its
/// closed trigger is below the 48dp tap-target guideline.
typedef _Subject = ({
  String name,
  Widget Function(List<Widget> items) build,
  Finder Function() trigger,
  bool compact,
});

final List<_Subject> _subjects = <_Subject>[
  (
    name: 'CarbonOverflowMenu',
    build: (List<Widget> items) => CarbonOverflowMenu(items: items),
    trigger: () => _icon(CarbonIcons.overflowMenuVertical),
    compact: true,
  ),
  (
    name: 'CarbonMenuButton',
    build: (List<Widget> items) =>
        CarbonMenuButton(label: 'Actions', items: items),
    trigger: () => find.text('Actions'),
    compact: false,
  ),
  (
    name: 'CarbonComboButton chevron',
    build: (List<Widget> items) =>
        CarbonComboButton(label: 'Save', onPressed: () {}, items: items),
    trigger: () => _icon(CarbonIcons.chevronDown),
    compact: false,
  ),
];

void main() {
  late FocusNode before;
  late FocusNode outside;

  setUp(() {
    before = FocusNode(debugLabel: 'Before');
    outside = FocusNode(debugLabel: 'Outside');
  });
  tearDown(() {
    before.dispose();
    outside.dispose();
  });

  for (final _Subject subject in _subjects) {
    group('${subject.name} after a mouse open', () {
      testWidgets('Escape returns focus to the trigger', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(
            subject.build(_items(<String>[])),
            before: before,
            outside: outside,
          ),
        );
        await _focus(tester, before);
        await _mouseTap(tester, subject.trigger());
        expect(find.byType(CarbonMenu), findsOneWidget);
        expect(_nodeOf(tester, find.text('Edit')).hasPrimaryFocus, isTrue);
        await _escape(tester);
        expect(find.byType(CarbonMenu), findsNothing);
        expect(_nodeOf(tester, subject.trigger()).hasPrimaryFocus, isTrue);
        expect(before.hasFocus, isFalse);
      });

      testWidgets('an item tap runs it and returns focus to the trigger', (
        WidgetTester tester,
      ) async {
        final List<String> ran = <String>[];
        await tester.pumpWidget(
          _host(subject.build(_items(ran)), before: before, outside: outside),
        );
        await _focus(tester, before);
        await _mouseTap(tester, subject.trigger());
        await _mouseTap(tester, find.text('Delete'));
        expect(ran, <String>['delete']);
        expect(find.byType(CarbonMenu), findsNothing);
        expect(_nodeOf(tester, subject.trigger()).hasPrimaryFocus, isTrue);
      });

      testWidgets("the item's own focus request wins over focus return", (
        WidgetTester tester,
      ) async {
        final List<String> ran = <String>[];
        await tester.pumpWidget(
          _host(
            subject.build(_items(ran, onEdit: () => outside.requestFocus())),
            before: before,
            outside: outside,
          ),
        );
        await _focus(tester, before);
        await _mouseTap(tester, subject.trigger());
        await _mouseTap(tester, find.text('Edit'));
        expect(ran, <String>['edit']);
        expect(outside.hasPrimaryFocus, isTrue);
      });

      testWidgets('an outside tap leaves focus on the tapped target', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(
            subject.build(_items(<String>[])),
            before: before,
            outside: outside,
          ),
        );
        await _focus(tester, before);
        await _mouseTap(tester, subject.trigger());
        expect(find.byType(CarbonMenu), findsOneWidget);
        await _mouseTap(tester, find.byKey(const ValueKey<String>('outside')));
        expect(find.byType(CarbonMenu), findsNothing);
        expect(outside.hasPrimaryFocus, isTrue);
        expect(_nodeOf(tester, subject.trigger()).hasFocus, isFalse);
      });
    });
  }

  group('overrides', () {
    testWidgets('a caller focusNode on a custom trigger receives focus', (
      WidgetTester tester,
    ) async {
      final FocusNode trigger = FocusNode(debugLabel: 'Custom trigger');
      addTearDown(trigger.dispose);
      await tester.pumpWidget(
        _host(
          CarbonOverflowMenu(
            items: _items(<String>[]),
            focusNode: trigger,
            triggerBuilder:
                (BuildContext context, bool open, VoidCallback toggle) =>
                    CarbonButton(
                      label: 'Custom',
                      focusNode: trigger,
                      onPressed: toggle,
                    ),
          ),
          before: before,
          outside: outside,
        ),
      );
      await _focus(tester, before);
      await _mouseTap(tester, find.text('Custom'));
      await _escape(tester);
      expect(trigger.hasPrimaryFocus, isTrue);
    });

    testWidgets('a custom trigger without a focusNode keeps keyboard return', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonOverflowMenu(
            items: _items(<String>[]),
            triggerBuilder: (
              BuildContext context,
              bool open,
              VoidCallback toggle,
            ) => CarbonButton(label: 'Custom', onPressed: toggle),
          ),
          before: before,
          outside: outside,
        ),
      );
      final FocusNode trigger = _nodeOf(tester, find.text('Custom'));
      await _focus(tester, trigger);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(CarbonMenu), findsOneWidget);
      await _escape(tester);
      expect(trigger.hasPrimaryFocus, isTrue);
    });

    testWidgets('a keyboard open still returns focus to the trigger', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonMenuButton(label: 'Actions', items: _items(<String>[])),
          before: before,
          outside: outside,
        ),
      );
      final FocusNode trigger = _nodeOf(tester, find.text('Actions'));
      await _focus(tester, trigger);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(_nodeOf(tester, find.text('Edit')).hasPrimaryFocus, isTrue);
      await _escape(tester);
      expect(trigger.hasPrimaryFocus, isTrue);
    });
  });

  group('derived overflow triggers', () {
    Future<void> expectReturn(
      WidgetTester tester,
      Widget subject,
      Finder trigger, {
      double width = 520,
    }) async {
      await tester.pumpWidget(
        _host(subject, before: before, outside: outside, width: width),
      );
      await tester.pumpAndSettle();
      await _focus(tester, before);
      await _mouseTap(tester, trigger);
      expect(find.byType(CarbonMenu), findsOneWidget);
      await _escape(tester);
      expect(find.byType(CarbonMenu), findsNothing);
      expect(_nodeOf(tester, trigger).hasPrimaryFocus, isTrue);
    }

    testWidgets('breadcrumb', (WidgetTester tester) async {
      await expectReturn(
        tester,
        CarbonBreadcrumb(
          items: <CarbonBreadcrumbItem>[
            for (final String label in <String>[
              'Home',
              'Organization',
              'Projects',
              'Research',
              'Reports',
              'Quarter',
            ])
              CarbonBreadcrumbItem(label: label, onPressed: () {}),
            const CarbonBreadcrumbItem(label: 'Here', isCurrentPage: true),
          ],
        ),
        _icon(CarbonIcons.overflowMenuHorizontal),
        width: 320,
      );
    });

    testWidgets('pagination nav', (WidgetTester tester) async {
      await expectReturn(
        tester,
        CarbonPaginationNav(
          totalItems: 20,
          page: 10,
          itemsShown: 7,
          onChange: (_) {},
        ),
        find
            .descendant(
              of: find.byType(CarbonOverflowMenu),
              matching: find.byType(CarbonIcon),
            )
            .first,
      );
    });

    testWidgets('table toolbar', (WidgetTester tester) async {
      await expectReturn(
        tester,
        CarbonTableToolbar(
          overflowItems: <Widget>[
            CarbonMenuItem(label: 'Settings', onPressed: () {}),
          ],
        ),
        _icon(CarbonIcons.overflowMenuVertical),
      );
    });

    testWidgets('page header actions', (WidgetTester tester) async {
      await expectReturn(
        tester,
        CarbonPageHeader(
          title: 'Report',
          actions: <CarbonPageHeaderAction>[
            for (final String label in <String>['Edit', 'Download', 'Share'])
              CarbonPageHeaderAction(id: label, label: label, onPressed: () {}),
          ],
        ),
        _icon(CarbonIcons.overflowMenuVertical),
        width: 320,
      );
    });
  });

  group('a11y (#226)', () {
    for (final _Subject subject in _subjects) {
      testWidgets('${subject.name} meets the guidelines open and closed', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _host(
              subject.build(_items(<String>[])),
              before: before,
              outside: outside,
            ),
          );
          await _focus(tester, before);
          await _mouseTap(tester, subject.trigger());
          // Tap targets are off while open: the menu rows are 32px
          // (`_menu.scss` `block-size: 2rem`), so 48dp is unattainable.
          // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/menu/_menu.scss
          await expectA11y(tester, tapTargets: false);
          await _escape(tester);
          expect(_nodeOf(tester, subject.trigger()).hasPrimaryFocus, isTrue);
          if (subject.compact) {
            // The closed overflow trigger is under 48dp too: upstream sizes
            // it 40px (`.cds--overflow-menu { block-size: $spacing-08 }`).
            // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/overflow-menu/_overflow-menu.scss
            await expectA11y(tester, tapTargets: false);
          } else {
            await expectA11y(tester);
          }
        } finally {
          handle.dispose();
        }
      });
    }
  });
}
