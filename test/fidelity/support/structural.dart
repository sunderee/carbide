// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:carbide/carbide.dart';
import 'package:carbide/src/utils/dialog_semantics.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

/// The actual control bounds, excluding the Storybook background frame.
Size fidelityControlSize(
  WidgetTester tester,
  String component,
  Widget fixture,
) {
  final Finder target = switch (component) {
    'modal' || 'dialog' => find.byType(CarbonDialogSemantics),
    'tooltip' => find.byType(FidelityTooltipTrigger),
    'ui-shell' => find.byType(CarbonHeader),
    'menu' => find.byType(CarbonMenu),
    'popover' => find.byKey(fidelityPopoverContent),
    'ai-label' => find.byType(CarbonAILabel),
    'icon-button' => find.byType(CarbonIconButton),
    _ => find.byWidget(fixture),
  };
  return tester.getSize(target);
}

/// Reproduces the interaction state that a story captures.
///
/// IconButton's story opens its tooltip without hovering the button. Carbide
/// has no equivalent option, so the pointer opens the tooltip and leaves; the
/// frame falls inside the 100ms leave delay, after the 70ms hover fade.
Future<void> settleFidelityStory(WidgetTester tester, String component) async {
  if (component == 'icon-button') {
    final TestGesture mouse = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    await mouse.addPointer(location: const Offset(1200, 700));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(CarbonIconButton)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    await mouse.moveTo(const Offset(1200, 700));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
  }
}

/// Locks the measured control dimensions and important semantic token fills.
Future<void> checkFidelityStructure(
  WidgetTester tester,
  String component,
  CarbonThemeData theme,
  Size actualSize,
  ui.Image image,
  Map<String, dynamic> contract,
) async {
  final List<dynamic> expectedSize = contract['size'] as List<dynamic>;
  final double tolerance = (contract['sizeTolerance'] as num).toDouble();
  expect(
    actualSize.width,
    closeTo((expectedSize[0] as num).toDouble(), tolerance),
    reason: '$component structural width',
  );
  expect(
    actualSize.height,
    closeTo((expectedSize[1] as num).toDouble(), tolerance),
    reason: '$component structural height',
  );
  final List<(Offset, Color)> colours = switch (component) {
    'button' => <(Offset, Color)>[(const Offset(5, 24), theme.buttonPrimary)],
    'notification' => <(Offset, Color)>[
      (const Offset(5, 5), theme.backgroundInverse),
    ],
    'text-input' ||
    'dropdown' ||
    'multiselect' ||
    'number-input' ||
    'select' ||
    'combo-box' ||
    'time-picker' ||
    'text-area' ||
    'password-input' ||
    'date-picker' => <(Offset, Color)>[(const Offset(5, 40), theme.field01)],
    'search' => <(Offset, Color)>[(const Offset(5, 10), theme.field01)],
    'content-switcher' => <(Offset, Color)>[
      (const Offset(5, 20), theme.layerSelectedInverse),
    ],
    'tile' ||
    'code-snippet' => <(Offset, Color)>[(const Offset(5, 5), theme.layer01)],
    'tooltip' => <(Offset, Color)>[
      (Offset(image.width / 4, image.height / 4), theme.iconPrimary),
    ],
    'overflow-menu' => <(Offset, Color)>[
      (const Offset(20, 20), theme.iconPrimary),
    ],
    'progress-bar' => <(Offset, Color)>[
      (const Offset(5, 30), theme.interactive),
    ],
    'dialog' => <(Offset, Color)>[
      (const Offset(600, 90), theme.layer01),
      (const Offset(976, 80), theme.focus),
      (const Offset(400, 640), theme.buttonSecondary),
      (const Offset(900, 640), theme.buttonPrimary),
    ],
    'file-uploader' => <(Offset, Color)>[
      (const Offset(5, 80), theme.buttonPrimary),
    ],
    'menu' => <(Offset, Color)>[
      (const Offset(100, 10), theme.layer01),
      (const Offset(9, 28), theme.focus),
      // The focused row has no fill (#538).
      (const Offset(14, 28), theme.layer01),
      (const Offset(100, 48.5), theme.borderSubtle00),
    ],
    'popover' => <(Offset, Color)>[
      (const Offset(30, 66), theme.layer01),
      (const Offset(184.5, 32), theme.borderSubtle00),
    ],
    'ai-label' => <(Offset, Color)>[(const Offset(52, 0), theme.borderInverse)],
    'contained-list' => <(Offset, Color)>[
      (const Offset(600, 47.5), theme.borderSubtle00),
    ],
    'pagination-nav' => <(Offset, Color)>[
      (const Offset(72, 47), theme.borderInteractive),
    ],
    'icon-button' => <(Offset, Color)>[
      (const Offset(68, 68), theme.buttonPrimary),
      (const Offset(36, 131), theme.backgroundInverse),
    ],
    _ => const <(Offset, Color)>[],
  };
  if (colours.isNotEmpty) {
    final ByteData pixels = (await tester.runAsync<ByteData?>(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    for (final (Offset point, Color colour) in colours) {
      final int x = (point.dx * 2).round(), y = (point.dy * 2).round();
      final int index = (y * image.width + x) * 4;
      final int rgb =
          (pixels.getUint8(index) << 16) |
          (pixels.getUint8(index + 1) << 8) |
          pixels.getUint8(index + 2);
      expect(
        rgb,
        colour.toARGB32() & 0xffffff,
        reason: '$component structural token colour at $point',
      );
    }
  }
  switch (component) {
    case 'button':
      final CarbonButton button = tester.widget(find.byType(CarbonButton));
      expect(button.kind, CarbonButtonKind.primary);
      expect(button.size, CarbonButtonSize.lg);
      expect(button.onPressed, isNotNull);
    case 'checkbox':
      final List<CarbonCheckbox> rows = tester
          .widgetList<CarbonCheckbox>(find.byType(CarbonCheckbox))
          .toList();
      expect(rows.length, 2);
      expect(rows.every((row) => !row.value), isTrue);
    case 'toggle':
      expect(
        tester.widget<CarbonToggle>(find.byType(CarbonToggle)).toggled,
        isTrue,
      );
    case 'notification':
      final CarbonInlineNotification bar = tester.widget(
        find.byType(CarbonInlineNotification),
      );
      expect(bar.kind, CarbonNotificationKind.error);
      expect(bar.onClose, isNotNull);
    case 'content-switcher':
      final CarbonContentSwitcher control = tester.widget(
        find.byType(CarbonContentSwitcher),
      );
      expect(control.selectedIndex, 0);
      expect(control.switches.length, 3);
      expect(control.switches.every((item) => !item.disabled), isTrue);
    case 'modal':
      final CarbonModal modal = tester.widget(find.byType(CarbonModal));
      expect(modal.open, isTrue);
      expect(modal.danger, isFalse);
      expect(modal.size, CarbonModalSize.lg);
      expect(find.text('Domain name'), findsOneWidget);
      expect(find.text('Terms of Agreement'), findsOneWidget);
    case 'tooltip':
      expect(
        tester.widget<CarbonTooltip>(find.byType(CarbonTooltip)).defaultOpen,
        isFalse,
      );
    case 'progress-indicator':
      final CarbonProgressIndicator steps = tester.widget(
        find.byType(CarbonProgressIndicator),
      );
      expect(steps.currentIndex, 1);
      expect(steps.steps[3].invalid, isTrue);
    case 'tree-view':
      expect(
        tester
            .widget<CarbonTreeView>(find.byType(CarbonTreeView))
            .nodes
            .last
            .disabled,
        isTrue,
      );
    case 'radio-button':
      expect(
        tester
            .widget<CarbonRadioButtonGroup<int>>(
              find.byType(CarbonRadioButtonGroup<int>),
            )
            .value,
        1,
      );
    case 'dialog':
      final CarbonDialog dialog = tester.widget(find.byType(CarbonDialog));
      expect(dialog.open, isTrue);
      expect(dialog.modal, isTrue);
      expect(find.text('Modal Dialog Example'), findsOneWidget);
    case 'ui-shell':
      final CarbonHeader header = tester.widget(find.byType(CarbonHeader));
      expect(header.navigation.length, 4);
      expect(header.globalActions.length, 3);
      expect(
        tester.widget<CarbonHeaderMenu>(find.byType(CarbonHeaderMenu)).selected,
        isTrue,
      );
    case 'time-picker':
      expect(find.text('AM'), findsOneWidget);
      expect(find.text('Time zone 1'), findsOneWidget);
    case 'text-area':
      expect(find.text('0/500'), findsOneWidget);
    case 'file-uploader':
      expect(
        tester
            .widget<CarbonFileUploader>(find.byType(CarbonFileUploader))
            .items,
        isEmpty,
      );
      // The coarse score samples past an icon this thin.
      expect(find.byType(CarbonIcon), findsNothing);
    case 'menu':
      expect(find.byType(CarbonMenuItemDivider), findsNWidgets(4));
      expect(find.text('Product team'), findsNothing);
      // Checkmarks, icons and labels have separate columns (#538).
      final double start = tester.getTopLeft(find.byType(CarbonMenu)).dx;
      double column(CarbonIconData icon) =>
          tester
              .getTopLeft(
                find
                    .byWidgetPredicate(
                      (Widget w) => w is CarbonIcon && w.icon == icon,
                    )
                    .first,
              )
              .dx -
          start;
      expect(column(CarbonIcons.checkmark), 16);
      expect(column(CarbonIcons.textBold), 40);
      expect(tester.getTopLeft(find.text('Italic')).dx - start, 64);
    case 'popover':
      final CarbonPopover popover = tester.widget(find.byType(CarbonPopover));
      expect(popover.open, isTrue);
      expect(popover.caret, isTrue);
      expect(popover.align, CarbonPopoverAlignment.bottom);
    case 'toggletip':
      expect(
        tester
            .widget<CarbonToggletip>(find.byType(CarbonToggletip))
            .defaultOpen,
        isFalse,
      );
      expect(find.text('Link action'), findsNothing);
      expect(
        tester.widget<CarbonIcon>(find.byType(CarbonIcon)).color,
        theme.iconSecondary,
      );
    case 'ai-label':
      expect(
        tester.widget<CarbonAILabel>(find.byType(CarbonAILabel)).size,
        CarbonAILabelSize.md,
      );
      expect(find.text('AI Explained'), findsNothing);
    case 'contained-list':
      expect(find.byType(CarbonContainedList), findsNWidgets(4));
      expect(find.byType(CarbonContainedListItem), findsNWidgets(32));
    case 'pagination-nav':
      final CarbonPaginationNav nav = tester.widget(
        find.byType(CarbonPaginationNav),
      );
      expect(nav.page, 0);
      expect(nav.totalItems, 25);
      expect(nav.itemsShown, 10);
    case 'icon-button':
      expect(find.text('Custom label'), findsOneWidget);
    case 'password-input':
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).obscureText,
        isTrue,
      );
    default:
      break;
  }
}
