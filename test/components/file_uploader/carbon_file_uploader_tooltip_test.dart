// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

// Tooltips on truncated file names (#469). Behavior source: Carbon v11.123.0
// (472442bb88ab) react/src/components/FileUploader/FileUploaderItem.tsx
// `isEllipsisApplied`, `align` and `autoAlign`.

import 'dart:ui' show Tristate;

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/overlay_entries.dart';

// Chrome's placeholder glyphs are one em wide, so the whole name must stay
// short enough to fit the 800px test surface.
const String _long = 'quarterly-financial-report-with-appendices.pdf';
const String _short = 'report.pdf';

/// Everything a mounted row can change without being remounted.
class _Settings {
  const _Settings({
    this.name = _long,
    this.width = 320,
    this.scale = 1,
    this.direction = TextDirection.ltr,
  });

  final String name;
  final double width;
  final double scale;
  final TextDirection direction;
}

typedef _ItemBuilder = CarbonFileUploaderItem Function(String name);

CarbonFileUploaderItem _item(String name) =>
    CarbonFileUploaderItem(name: name, onDelete: () {});

Future<ValueNotifier<_Settings>> _pump(
  WidgetTester tester, {
  _Settings settings = const _Settings(),
  _ItemBuilder item = _item,
  VoidCallback? onOuterEscape,
  bool muted = false,
}) async {
  final ValueNotifier<_Settings> notifier = ValueNotifier<_Settings>(settings);
  addTearDown(notifier.dispose);
  await tester.pumpWidget(
    ValueListenableBuilder<_Settings>(
      valueListenable: notifier,
      builder: (_, _Settings value, Widget? overlay) => Directionality(
        textDirection: value.direction,
        child: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(value.scale)),
          child: CarbonTheme(data: CarbonThemeData.white, child: overlay!),
        ),
      ),
      child: Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.tab): NextFocusIntent(),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{NextFocusIntent: NextFocusAction()},
          child: Focus(
            canRequestFocus: false,
            onKeyEvent: (_, KeyEvent event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.escape) {
                onOuterEscape?.call();
              }
              return KeyEventResult.ignored;
            },
            child: FocusScope(
              autofocus: true,
              child: Overlay(
                initialEntries: <OverlayEntry>[
                  managedOverlayEntry(
                    builder: (_) => Align(
                      alignment: Alignment.topCenter,
                      child: ValueListenableBuilder<_Settings>(
                        valueListenable: notifier,
                        builder: (_, _Settings value, _) => SizedBox(
                          width: value.width,
                          // The uploading spinner never settles.
                          child: TickerMode(
                            enabled: !muted,
                            child: item(value.name),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return notifier;
}

/// The name inside its row; the tooltip bubble does not limit its lines.
Finder _name(String name) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is Text && widget.data == name && widget.maxLines == 1,
);

Finder _bubble(String name) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is Text && widget.data == name && widget.maxLines == null,
);

final Finder _close = find.byWidgetPredicate(
  (Widget widget) => widget is CarbonIcon && widget.icon == CarbonIcons.close,
);

bool _hasFocus(WidgetTester tester, Finder finder) =>
    Focus.of(tester.element(finder)).hasPrimaryFocus;

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<void> _tab(WidgetTester tester) =>
    _press(tester, LogicalKeyboardKey.tab);

Future<TestGesture> _mouse(WidgetTester tester) async {
  final TestGesture mouse = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await mouse.addPointer(location: const Offset(780, 580));
  addTearDown(mouse.removePointer);
  await tester.pump();
  return mouse;
}

/// The narrowest valid row in which [name] still fits.
double _fittingWidth(String name) {
  final TextPainter painter = TextPainter(
    text: TextSpan(text: name, style: CarbonTypeStyles.bodyCompact01),
    textDirection: TextDirection.ltr,
  )..layout();
  // 16px and 4px around the name, then the 24px control and its 12px padding.
  final double width = painter.width.ceilToDouble() + 16 + 4 + 24 + 12;
  painter.dispose();
  return width;
}

/// Every semantics node that exposes [text] in any announced property.
List<SemanticsData> _exposing(WidgetTester tester, String text) {
  final List<SemanticsData> found = <SemanticsData>[];
  bool visit(SemanticsNode node) {
    final SemanticsData data = node.getSemanticsData();
    if ('${data.label}${data.tooltip}${data.hint}${data.value}'.contains(
      text,
    )) {
      found.add(data);
    }
    node.visitChildren(visit);
    return true;
  }

  visit(
    tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('truncated name', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets('hover shows it in full (${direction.name})', (
        WidgetTester tester,
      ) async {
        await _pump(tester, settings: _Settings(direction: direction));
        final TestGesture mouse = await _mouse(tester);
        final Rect name = tester.getRect(_name(_long));

        await mouse.moveTo(name.center);
        await tester.pump(const Duration(milliseconds: 120));
        await tester.pumpAndSettle();
        expect(_bubble(_long), findsOneWidget);
        final Rect bubble = tester.getRect(_bubble(_long));
        expect(bubble.top, greaterThan(name.bottom));
        expect(bubble.center.dx, moreOrLessEquals(name.center.dx, epsilon: 1));

        await mouse.moveTo(const Offset(780, 580));
        await tester.pump(const Duration(milliseconds: 320));
        await tester.pumpAndSettle();
        expect(_bubble(_long), findsNothing);
      });

      testWidgets('Tab stops on the name, then on remove (${direction.name})', (
        WidgetTester tester,
      ) async {
        await _pump(tester, settings: _Settings(direction: direction));
        expect(_bubble(_long), findsNothing);

        await _tab(tester);
        expect(_hasFocus(tester, _name(_long)), isTrue);
        expect(_bubble(_long), findsOneWidget);

        await _tab(tester);
        expect(_hasFocus(tester, _close), isTrue);
        expect(_bubble(_long), findsNothing);
      });
    }

    testWidgets('the focus outline surrounds the text without moving it', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      final Rect row = tester.getRect(find.byType(CarbonFileUploaderItem));
      final Rect name = tester.getRect(_name(_long));
      final Finder ring = find.descendant(
        of: find.byType(CarbonTooltip),
        matching: find.byType(CarbonFocusRing),
      );
      expect(ring, findsNothing);

      await _tab(tester);
      expect(tester.getRect(ring), name.inflate(2));
      expect(tester.getRect(_name(_long)), name);
      expect(tester.getRect(find.byType(CarbonFileUploaderItem)), row);
      expect(tester.getRect(ring).overlaps(tester.getRect(_close)), isFalse);
    });

    testWidgets('a disabled row keeps its tooltip', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        item: (String name) =>
            CarbonFileUploaderItem(name: name, disabled: true),
      );
      await _tab(tester);
      expect(_bubble(_long), findsOneWidget);
    });

    for (final CarbonFileStatus status in CarbonFileStatus.values) {
      testWidgets('an invalid ${status.name} row shows the tooltip', (
        WidgetTester tester,
      ) async {
        await _pump(
          tester,
          item: (String name) => CarbonFileUploaderItem(
            name: name,
            status: status,
            invalid: true,
            errorSubject: 'File too large',
          ),
          muted: true,
        );
        await _tab(tester);
        expect(_bubble(_long), findsOneWidget);
      });
    }

    testWidgets('Escape hides the tooltip before reaching an ancestor', (
      WidgetTester tester,
    ) async {
      int outer = 0;
      await _pump(tester, onOuterEscape: () => outer++);
      await _tab(tester);
      await _press(tester, LogicalKeyboardKey.escape);
      expect(_bubble(_long), findsNothing);
      expect(_hasFocus(tester, _name(_long)), isTrue);
      expect(outer, 0);

      await _press(tester, LogicalKeyboardKey.escape);
      expect(outer, 1);
    });
  });

  group('name that fits', () {
    testWidgets('has no tooltip and no focus stop', (
      WidgetTester tester,
    ) async {
      await _pump(tester, settings: const _Settings(name: _short));
      expect(find.byType(CarbonTooltip), findsNothing);

      final TestGesture mouse = await _mouse(tester);
      await mouse.moveTo(tester.getCenter(_name(_short)));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(_bubble(_short), findsNothing);

      await _tab(tester);
      expect(_hasFocus(tester, _close), isTrue);
      await _tab(tester);
      expect(_hasFocus(tester, _close), isTrue);
    });
  });

  group('placement', () {
    CarbonTooltip tooltip(WidgetTester tester) =>
        tester.widget<CarbonTooltip>(find.byType(CarbonTooltip));

    testWidgets('defaults to bottom without auto-align', (
      WidgetTester tester,
    ) async {
      await _pump(tester);
      expect(tooltip(tester).label, _long);
      expect(tooltip(tester).align, CarbonPopoverAlignment.bottom);
      expect(tooltip(tester).autoAlign, isFalse);
    });

    testWidgets('align and autoAlign reach the tooltip', (
      WidgetTester tester,
    ) async {
      for (final CarbonPopoverAlignment align
          in CarbonPopoverAlignment.values) {
        // An Overlay keeps its first entries, so mount a new one each time.
        await tester.pumpWidget(const SizedBox());
        await _pump(
          tester,
          item: (String name) =>
              CarbonFileUploaderItem(name: name, align: align, autoAlign: true),
        );
        expect(tooltip(tester).align, align);
        expect(tooltip(tester).autoAlign, isTrue);
      }
    });

    testWidgets('autoAlign flips a tooltip that has no room above', (
      WidgetTester tester,
    ) async {
      for (final bool autoAlign in <bool>[false, true]) {
        await tester.pumpWidget(const SizedBox());
        // The row touches the top of the viewport.
        await _pump(
          tester,
          item: (String name) => CarbonFileUploaderItem(
            name: name,
            align: CarbonPopoverAlignment.top,
            autoAlign: autoAlign,
          ),
        );
        await _tab(tester);
        await tester.pumpAndSettle();
        final Rect name = tester.getRect(_name(_long));
        final Rect bubble = tester.getRect(_bubble(_long));
        expect(bubble.top > name.bottom, autoAlign);
      }
    });
  });

  group('truncation updates', () {
    testWidgets('widening removes the tooltip and the focus stop', (
      WidgetTester tester,
    ) async {
      final double fitting = _fittingWidth(_long);
      final ValueNotifier<_Settings> settings = await _pump(
        tester,
        settings: _Settings(width: fitting - 4),
      );
      await _tab(tester);
      expect(_bubble(_long), findsOneWidget);

      settings.value = _Settings(width: fitting);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(CarbonTooltip), findsNothing);
      expect(_bubble(_long), findsNothing);
      await _tab(tester);
      expect(_hasFocus(tester, _close), isTrue);
    });

    testWidgets('a renamed file is checked again', (WidgetTester tester) async {
      final ValueNotifier<_Settings> settings = await _pump(
        tester,
        settings: const _Settings(name: _short),
      );
      expect(find.byType(CarbonTooltip), findsNothing);
      settings.value = const _Settings();
      await tester.pumpAndSettle();
      expect(find.byType(CarbonTooltip), findsOneWidget);
      settings.value = const _Settings(name: _short);
      await tester.pumpAndSettle();
      expect(find.byType(CarbonTooltip), findsNothing);
    });

    for (final TextDirection direction in TextDirection.values) {
      for (final double scale in <double>[1.3, 2]) {
        testWidgets('$scale× text truncates a fitting name '
            '(${direction.name})', (WidgetTester tester) async {
          final double fitting = _fittingWidth(_long);
          final ValueNotifier<_Settings> settings = await _pump(
            tester,
            settings: _Settings(width: fitting, direction: direction),
          );
          expect(find.byType(CarbonTooltip), findsNothing);

          settings.value = _Settings(
            width: fitting,
            scale: scale,
            direction: direction,
          );
          await tester.pumpAndSettle();
          await _tab(tester);
          expect(_hasFocus(tester, _name(_long)), isTrue);
          expect(_bubble(_long), findsOneWidget);
          expect(tester.takeException(), isNull);
          final Rect name = tester.getRect(_name(_long));
          final Rect close = tester.getRect(_close);
          expect(
            direction == TextDirection.ltr
                ? name.right <= close.left
                : name.left >= close.right,
            isTrue,
          );
        });
      }
    }
  });

  group('semantics', () {
    testWidgets('the name is announced once, tooltip closed and open', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await _pump(tester);
      for (final bool open in <bool>[false, true]) {
        if (open) await _tab(tester);
        expect(_bubble(_long), open ? findsOneWidget : findsNothing);

        final SemanticsData name = _exposing(tester, _long).single;
        expect(name.label, _long);
        expect(name.tooltip, isEmpty);
        expect(
          name.flagsCollection.isFocused,
          open ? Tristate.isTrue : Tristate.isFalse,
        );
        expect(name.flagsCollection.isButton, isFalse);
        expect(
          tester.semantics.simulatedAccessibilityTraversal().map(
            (SemanticsNode node) => node.label,
          ),
          <String>[_long, 'Remove file'],
        );
        // The remove control is 24px at every size (`.cds--file-close`), so
        // 48dp targets are unattainable.
        // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/file-uploader/_file-uploader.scss
        await expectA11y(tester, tapTargets: false);
      }
      handle.dispose();
    });

    testWidgets('a name that fits is not focusable', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await _pump(tester, settings: const _Settings(name: _short));
      final SemanticsData name = _exposing(tester, _short).single;
      expect(name.label, _short);
      expect(name.flagsCollection.isFocused, Tristate.none);
      handle.dispose();
    });
  });

  group('goldens', () {
    testWidgets('truncated name with its tooltip across themes and RTL', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'file_uploader_truncated_tooltip',
        containsText: true,
        size: const Size(360, 160),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (_) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (_) => Align(
                alignment: Alignment.topCenter,
                child: SizedBox(width: 320, child: _item(_long)),
              ),
            ),
          ],
        ),
        afterPump: (WidgetTester tester) async {
          Focus.of(tester.element(_name(_long))).requestFocus();
          await tester.pumpAndSettle();
        },
      );
    });
  });
}
