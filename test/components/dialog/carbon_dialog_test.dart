// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:carbide/src/utils/dialog_semantics.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderAnimatedOpacity;
import 'package:flutter/semantics.dart'
    show SemanticsAction, SemanticsNode, SemanticsRole;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/overlay_entries.dart';
import '../../support/tab_traversal.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: CarbonTheme(
    data: CarbonThemeData.white,
    child: Overlay(
      initialEntries: <OverlayEntry>[
        managedOverlayEntry(builder: (BuildContext context) => child),
      ],
    ),
  ),
);

List<Widget> _slots({VoidCallback? onClose, Widget? body}) => <Widget>[
  CarbonDialogHeader(
    controls: CarbonDialogControls(
      children: <Widget>[CarbonDialogCloseButton(onPressed: onClose)],
    ),
    children: const <Widget>[
      CarbonDialogSubtitle('Account'),
      CarbonDialogTitle('Dialog title'),
    ],
  ),
  CarbonDialogBody(child: body ?? const Text('Body content.')),
];

void _a11yTest(String name, WidgetTesterCallback body) =>
    testWidgets(name, (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await body(tester);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        handle.dispose();
      }
    });

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('visibility and dismissal', () {
    testWidgets('content shows only while open; Escape requests close', (
      WidgetTester tester,
    ) async {
      int closes = 0;
      late StateSetter set;
      bool open = false;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              set = setState;
              return CarbonDialog(
                open: open,
                onRequestClose: () => closes++,
                children: _slots(onClose: () => closes++),
              );
            },
          ),
        ),
      );
      expect(find.text('Dialog title'), findsNothing);
      set(() => open = true);
      await tester.pumpAndSettle();
      expect(find.text('Dialog title'), findsOneWidget);
      expect(find.text('Body content.'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      expect(closes, 1);
    });

    testWidgets('the close button fires; backdrop taps do NOT close', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      int closes = 0;
      await tester.pumpWidget(
        _host(
          CarbonDialog(
            open: true,
            onRequestClose: () => closes++,
            children: _slots(onClose: () => closes++),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The native dialog element does not close on backdrop clicks.
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(closes, 0);

      await tester.tap(find.bySemanticsLabel('Close'));
      expect(closes, 1);
      handle.dispose();
    });
  });

  group('modal vs non-modal (show()/showModal())', () {
    testWidgets('modal renders the overlay backdrop', (
      WidgetTester tester,
    ) async {
      final CarbonThemeData theme = CarbonThemeData.white;
      await tester.pumpWidget(
        _host(CarbonDialog(open: true, children: _slots())),
      );
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is ColoredBox && w.color == theme.overlay,
        ),
        findsOneWidget,
      );
    });

    testWidgets('non-modal has no backdrop and keeps the page interactive', (
      WidgetTester tester,
    ) async {
      final CarbonThemeData theme = CarbonThemeData.white;
      int pagePresses = 0;
      await tester.pumpWidget(
        _host(
          Stack(
            children: <Widget>[
              Align(
                alignment: Alignment.topLeft,
                child: CarbonButton(
                  label: 'Page action',
                  size: CarbonButtonSize.sm,
                  onPressed: () => pagePresses++,
                ),
              ),
              CarbonDialog(open: true, modal: false, children: _slots()),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is ColoredBox && w.color == theme.overlay,
        ),
        findsNothing,
      );
      // The page behind stays clickable.
      await tester.tapAt(const Offset(30, 15));
      expect(pagePresses, 1);
    });
  });

  group('non-modal keyboard', () {
    testWidgets('page and dialog controls both work; Escape is scoped to the '
        'dialog', (WidgetTester tester) async {
      final FocusNode page = FocusNode();
      addTearDown(page.dispose);
      int pagePresses = 0;
      int saves = 0;
      int closes = 0;
      await tester.pumpWidget(
        _host(
          Stack(
            children: <Widget>[
              Align(
                alignment: Alignment.topLeft,
                child: CarbonButton(
                  label: 'Page action',
                  size: CarbonButtonSize.sm,
                  focusNode: page,
                  onPressed: () => pagePresses++,
                ),
              ),
              CarbonDialog(
                open: true,
                modal: false,
                onRequestClose: () => closes++,
                children: _slots(
                  body: CarbonButton(label: 'Save', onPressed: () => saves++),
                ),
              ),
            ],
          ),
        ),
      );
      // Opening does not trap focus, so the page keeps the keyboard.
      page.requestFocus();
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.enter);
      expect(pagePresses, 1);
      await pressKey(tester, LogicalKeyboardKey.escape);
      expect(closes, 0);

      final FocusNode save = focusNodeOf(tester, find.text('Save'))
        ..requestFocus();
      await tester.pumpAndSettle();
      expect(save.hasPrimaryFocus, isTrue);
      await pressKey(tester, LogicalKeyboardKey.enter);
      expect(saves, 1);
      await pressKey(tester, LogicalKeyboardKey.escape);
      expect(closes, 1);
    });
  });

  group('spec geometry (_dialog.scss)', () {
    testWidgets('width tiers: 84% under lg, capped at 48rem from xlg', (
      WidgetTester tester,
    ) async {
      // 800px viewport (>= md 672): 84% = 672.
      await tester.binding.setSurfaceSize(const Size(800, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _host(CarbonDialog(open: true, children: _slots())),
      );
      await tester.pumpAndSettle();
      final Finder surface = find.byWidgetPredicate(
        (Widget w) =>
            w is DecoratedBox &&
            (w.decoration as BoxDecoration?)?.border is Border,
      );
      expect(tester.getSize(surface.first).width, closeTo(672, 0.001));
    });

    testWidgets('the 48rem cap applies on wide viewports', (
      WidgetTester tester,
    ) async {
      // 1600px (>= xlg 1312): 48% = 768 = the 48rem cap.
      await tester.binding.setSurfaceSize(const Size(1600, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _host(CarbonDialog(open: true, children: _slots())),
      );
      await tester.pumpAndSettle();
      final Finder surface = find.byWidgetPredicate(
        (Widget w) =>
            w is DecoratedBox &&
            (w.decoration as BoxDecoration?)?.border is Border,
      );
      expect(tester.getSize(surface.first).width, closeTo(768, 0.001));
    });

    testWidgets('slot styling: title, subtitle, footer buttons', (
      WidgetTester tester,
    ) async {
      final CarbonThemeData theme = CarbonThemeData.white;
      await tester.pumpWidget(
        _host(
          CarbonDialog(
            open: true,
            children: <Widget>[
              ..._slots(),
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
          ),
        ),
      );
      await tester.pumpAndSettle();
      final TextStyle title = tester
          .widget<Text>(find.text('Dialog title'))
          .style!;
      expect(title.fontSize, CarbonTypeStyles.heading03.fontSize);
      final TextStyle subtitle = tester
          .widget<Text>(find.text('Account'))
          .style!;
      expect(subtitle.fontSize, CarbonTypeStyles.label01.fontSize);
      expect(subtitle.color, theme.textSecondary);
      // Footer: 64px tall (`$spacing-10`).
      expect(tester.getSize(find.byType(CarbonDialogFooter)).height, 64);
    });

    testWidgets('a long body scrolls within the dialog max height', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonDialog(
            open: true,
            children: _slots(
              body: Column(
                children: <Widget>[for (int i = 0; i < 60; i++) Text('Row $i')],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final Finder scroll = find.descendant(
        of: find.byType(CarbonDialogBody),
        matching: find.byType(SingleChildScrollView),
      );
      expect(scroll, findsOneWidget);
      final ScrollableState state = tester.state<ScrollableState>(
        find.descendant(of: scroll, matching: find.byType(Scrollable)),
      );
      expect(state.position.maxScrollExtent, greaterThan(0));
    });
  });

  group('layer, close tooltip and body clearance (#533)', () {
    // Dialog.tsx:DialogBody renders a Layer; DialogCloseButton is an
    // IconButton with align="left"; _dialog.scss --dialog-scroll-content.
    Finder tooltip() => find.text('Close');

    Future<void> show(
      WidgetTester tester, {
      Widget? body,
      int layers = 0,
      TextDirection direction = TextDirection.ltr,
      VoidCallback? onRequestClose,
    }) async {
      Widget dialog = CarbonDialog(
        open: true,
        onRequestClose: onRequestClose,
        children: _slots(onClose: () {}, body: body),
      );
      for (int i = 0; i < layers; i++) {
        dialog = CarbonLayer(child: dialog);
      }
      await tester.pumpWidget(
        _host(Directionality(textDirection: direction, child: dialog)),
      );
      await tester.pumpAndSettle();
    }

    for (final (int layers, int body) in <(int, int)>[(0, 1), (1, 2), (2, 2)]) {
      testWidgets('body content is on layer $body of a dialog on $layers', (
        WidgetTester tester,
      ) async {
        await show(
          tester,
          layers: layers,
          body: const CarbonTextInput(labelText: 'Name'),
        );
        int levelAt(Type type) =>
            CarbonLayer.levelOf(tester.element(find.byType(type)));
        expect(levelAt(CarbonTextInput), body);
        expect(levelAt(CarbonDialogHeader), layers);
        expect(
          find.byWidgetPredicate(
            (Widget w) =>
                w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).color ==
                    CarbonLayerTokens.resolve(
                      CarbonThemeData.white,
                      layers,
                    ).layer,
          ),
          findsWidgets,
        );
      });
    }

    testWidgets('initial focus shows the tooltip left of the button', (
      WidgetTester tester,
    ) async {
      await show(tester);
      final Rect button = tester.getRect(find.byType(CarbonDialogCloseButton));
      final Rect label = tester.getRect(tooltip());
      expect(label.right, lessThan(button.left));
      expect(label.center.dy, closeTo(button.center.dy, 0.5));
    });

    testWidgets('the tooltip moves right when the left has no room', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await show(tester, direction: TextDirection.rtl);
      final Rect button = tester.getRect(find.byType(CarbonDialogCloseButton));
      expect(tester.getRect(tooltip()).left, greaterThan(button.right));
    });

    testWidgets('hover shows and hides the tooltip', (
      WidgetTester tester,
    ) async {
      await show(
        tester,
        body: CarbonButton(label: 'Save', autofocus: true, onPressed: () {}),
      );
      expect(tooltip(), findsNothing);
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(
        tester.getCenter(find.byType(CarbonDialogCloseButton)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(tooltip(), findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(tooltip(), findsNothing);
    });

    testWidgets('one Escape hides the tooltip and requests close once', (
      WidgetTester tester,
    ) async {
      int closes = 0;
      await show(tester, onRequestClose: () => closes++);
      expect(tooltip(), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(closes, 1);
      expect(tooltip(), findsNothing);
      // The dialog stayed open; without a tooltip the next press still counts.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      expect(closes, 2);
    });

    _a11yTest('the tooltip does not repeat the accessible name', (
      WidgetTester tester,
    ) async {
      await show(tester);
      expect(tooltip(), findsOneWidget);
      expect(find.bySemanticsLabel('Close'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Close')).tooltip,
        isEmpty,
      );
    });

    const Key contentKey = ValueKey<String>('content');
    Widget content(double height) => SizedBox(key: contentKey, height: height);
    Finder scrollView() => find.descendant(
      of: find.byType(CarbonDialogBody),
      matching: find.byType(SingleChildScrollView),
    );
    ScrollPosition position(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(of: scrollView(), matching: find.byType(Scrollable)),
        )
        .position;
    // The mask is painted by the body's own render object.
    Finder fade() => find.byType(CarbonDialogBody);

    testWidgets('fitting content keeps 48px below it and is not masked', (
      WidgetTester tester,
    ) async {
      await show(tester, body: content(330));
      expect(position(tester).maxScrollExtent, 0);
      expect(
        tester.getRect(find.byType(CarbonDialogBody)).bottom -
            tester.getRect(find.byKey(contentKey)).bottom,
        48,
      );
      expect(fade(), isNot(paints..rect()));
    });

    testWidgets('overflowing content is masked above the footer', (
      WidgetTester tester,
    ) async {
      await show(tester, body: content(1000));
      final Size body = tester.getSize(find.byType(CarbonDialogBody));
      expect(body.height, greaterThan(356));
      // The band spares the surface border and the scrollbar gutter.
      expect(
        fade(),
        paints..rect(
          rect: Rect.fromLTRB(
            2,
            body.height - 80,
            body.width - 16,
            body.height - 2,
          ),
        ),
      );
      // 48px padding plus the 24px last-child margin.
      position(tester).jumpTo(position(tester).maxScrollExtent);
      await tester.pump();
      expect(
        tester.getRect(find.byType(CarbonDialogBody)).bottom -
            tester.getRect(find.byKey(contentKey)).bottom,
        closeTo(72, 0.001),
      );
    });

    testWidgets('the mask follows content and viewport changes', (
      WidgetTester tester,
    ) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final ValueNotifier<double> height = ValueNotifier<double>(330);
      addTearDown(height.dispose);
      await show(
        tester,
        body: ValueListenableBuilder<double>(
          valueListenable: height,
          builder: (BuildContext context, double value, Widget? child) =>
              content(value),
        ),
      );
      expect(fade(), isNot(paints..rect()));
      height.value = 1000;
      await tester.pumpAndSettle();
      expect(fade(), paints..rect());
      height.value = 330;
      await tester.pumpAndSettle();
      expect(fade(), isNot(paints..rect()));
      expect(position(tester).maxScrollExtent, 0);
      // --dialog-scroll-content--no-fade: a content box of at most 300px.
      await tester.binding.setSurfaceSize(const Size(800, 400));
      await tester.pumpAndSettle();
      expect(position(tester).maxScrollExtent, greaterThan(0));
      expect(fade(), isNot(paints..rect()));
    });
  });

  group('anchored popups during the exit (#582)', () {
    // In Carbon a popup is a DOM descendant of the dialog, so the dialog's
    // opacity applies to it.
    final FocusNode inside = FocusNode(debugLabel: 'inside');
    tearDownAll(inside.dispose);

    /// The opacity [finder] is painted with, from all its render ancestors.
    double opacityOf(WidgetTester tester, Finder finder) {
      double opacity = 1;
      RenderObject? node = tester.renderObject(finder);
      while (node != null) {
        if (node is RenderAnimatedOpacity) opacity *= node.opacity.value;
        node = node.parent;
      }
      return opacity;
    }

    /// The dialog starts its exit after the frame that closes it.
    Future<void> startExit(WidgetTester tester) async {
      await tester.pump();
      await tester.pump();
    }

    Future<StateSetter> show(
      WidgetTester tester, {
      required ValueGetter<bool> open,
      Widget? body,
      bool modal = true,
      bool reducedMotion = false,
      VoidCallback? onClose,
      Widget? page,
    }) async {
      late StateSetter set;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reducedMotion),
          child: _host(
            StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                set = setState;
                return Column(
                  children: <Widget>[
                    ?page,
                    CarbonDialog(
                      open: open(),
                      modal: modal,
                      onRequestClose: onClose,
                      children: _slots(onClose: onClose ?? () {}, body: body),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return set;
    }

    Widget popover(String content, {FocusNode? focusNode}) => CarbonPopover(
      open: true,
      content: Text(content),
      child: CarbonButton(
        label: 'Trigger',
        focusNode: focusNode,
        onPressed: () {},
      ),
    );

    for (final bool modal in <bool>[true, false]) {
      testWidgets('pressing Close fades its tooltip with the '
          '${modal ? 'modal' : 'non-modal'} dialog and keeps focus', (
        WidgetTester tester,
      ) async {
        bool open = true;
        late StateSetter set;
        set = await show(
          tester,
          open: () => open,
          modal: modal,
          onClose: () => set(() => open = false),
        );
        final Finder tooltip = find.text('Close');
        // A non-modal dialog opens without moving focus.
        if (!modal) {
          Focus.of(
            tester.element(
              find.descendant(
                of: find.byType(CarbonDialogCloseButton),
                matching: find.byType(CarbonIcon),
              ),
            ),
          ).requestFocus();
          await tester.pumpAndSettle();
        }
        final FocusNode? focused = FocusManager.instance.primaryFocus;
        expect(opacityOf(tester, tooltip), 1);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await startExit(tester);
        expect(open, isFalse);
        await tester.pump(const Duration(milliseconds: 200));
        final double dialog = opacityOf(tester, find.text('Dialog title'));
        expect(dialog, inExclusiveRange(0, 0.5));
        expect(opacityOf(tester, tooltip), closeTo(dialog, 0.001));
        expect(FocusManager.instance.primaryFocus, same(focused));

        await tester.pumpAndSettle();
        expect(tooltip, findsNothing);
        expect(find.text('Dialog title'), findsNothing);
      });
    }

    final Map<String, (Widget, Future<void> Function(WidgetTester))> popups =
        <String, (Widget, Future<void> Function(WidgetTester))>{
          'popover': (popover('Popup'), (_) async {}),
          'dropdown': (
            CarbonDropdown<int>(
              titleText: 'Choice',
              items: const <CarbonDropdownItem<int>>[
                CarbonDropdownItem<int>(value: 1, label: 'Popup'),
              ],
              onChanged: (_) {},
            ),
            (WidgetTester tester) =>
                tester.tap(find.byType(CarbonDropdown<int>)),
          ),
          'overflow menu': (
            CarbonOverflowMenu(
              items: <Widget>[CarbonMenuItem(label: 'Popup', onPressed: () {})],
            ),
            (WidgetTester tester) =>
                tester.tap(find.byType(CarbonOverflowMenu)),
          ),
          'context menu': (
            CarbonContextMenu(
              items: <Widget>[CarbonMenuItem(label: 'Popup', onPressed: () {})],
              child: const SizedBox(width: 80, height: 40),
            ),
            (WidgetTester tester) =>
                tester.longPress(find.byType(CarbonContextMenu)),
          ),
        };
    for (final MapEntry<String, (Widget, Future<void> Function(WidgetTester))>
        entry
        in popups.entries) {
      testWidgets('an open ${entry.key} fades with the dialog', (
        WidgetTester tester,
      ) async {
        bool open = true;
        final (Widget body, Future<void> Function(WidgetTester) reveal) =
            entry.value;
        final StateSetter set = await show(
          tester,
          open: () => open,
          body: body,
        );
        await reveal(tester);
        await tester.pumpAndSettle();
        final Finder popup = find.text('Popup');
        expect(opacityOf(tester, popup), 1);
        final FocusNode? focused = FocusManager.instance.primaryFocus;

        set(() => open = false);
        await startExit(tester);
        for (int i = 0; i < 2; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          final double dialog = opacityOf(tester, find.text('Dialog title'));
          expect(dialog, inExclusiveRange(0, 1));
          expect(opacityOf(tester, popup), closeTo(dialog, 0.001));
          expect(FocusManager.instance.primaryFocus, same(focused));
        }
        await tester.pumpAndSettle();
        expect(popup, findsNothing);
      });
    }

    testWidgets('reopening during the exit restores the popup', (
      WidgetTester tester,
    ) async {
      bool open = true;
      final StateSetter set = await show(
        tester,
        open: () => open,
        body: popover('Popup', focusNode: inside),
      );
      inside.requestFocus();
      await tester.pumpAndSettle();
      set(() => open = false);
      await startExit(tester);
      await tester.pump(const Duration(milliseconds: 200));
      expect(opacityOf(tester, find.text('Popup')), lessThan(0.5));
      set(() => open = true);
      // Apply the reopening before time passes and the exit completes.
      await tester.pump();
      await tester.pumpAndSettle();
      expect(opacityOf(tester, find.text('Popup')), 1);
      expect(inside.hasPrimaryFocus, isTrue);
    });

    testWidgets('a popup on the page stays opaque', (
      WidgetTester tester,
    ) async {
      bool open = true;
      final StateSetter set = await show(
        tester,
        open: () => open,
        modal: false,
        page: popover('Page popup'),
      );
      set(() => open = false);
      await startExit(tester);
      await tester.pump(const Duration(milliseconds: 200));
      expect(opacityOf(tester, find.text('Dialog title')), lessThan(0.5));
      expect(opacityOf(tester, find.text('Page popup')), 1);
      await tester.pumpAndSettle();
      expect(find.text('Page popup'), findsOneWidget);
    });

    testWidgets('reduced motion removes the popup with the dialog', (
      WidgetTester tester,
    ) async {
      bool open = true;
      final StateSetter set = await show(
        tester,
        open: () => open,
        reducedMotion: true,
        body: popover('Popup'),
      );
      expect(opacityOf(tester, find.text('Popup')), 1);
      set(() => open = false);
      await startExit(tester);
      expect(find.text('Popup'), findsNothing);
      expect(find.text('Dialog title'), findsNothing);
    });
  });

  group('reduced motion', () {
    testWidgets('the dialog appears without the entrance transition', (
      WidgetTester tester,
    ) async {
      late StateSetter set;
      bool open = false;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: CarbonTheme(
              data: CarbonThemeData.white,
              child: Overlay(
                initialEntries: <OverlayEntry>[
                  managedOverlayEntry(
                    builder: (BuildContext context) => StatefulBuilder(
                      builder: (BuildContext context, StateSetter setState) {
                        set = setState;
                        return CarbonDialog(open: open, children: _slots());
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      set(() => open = true);
      await tester.pump();
      await tester.pump();
      final AnimatedOpacity opacity = tester.widget<AnimatedOpacity>(
        find.byType(AnimatedOpacity).last,
      );
      expect(opacity.duration, Duration.zero);
    });
  });

  group('motion spec locks (#235)', () {
    // Spec source: `_dialog.scss` — the `[open]` transitions (and the
    // `presence-dialog__enter` keyframes) run opacity + transform at
    // $duration-moderate-02 × motion(entrance, expressive); only the
    // entrance plays in Carbide (closing unmounts the overlay).
    testWidgets('entrance is moderate-02 × entrance-expressive', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(CarbonDialog(open: true, children: _slots())),
      );
      final AnimatedSlide slide = tester.widget<AnimatedSlide>(
        find.byType(AnimatedSlide),
      );
      expect(slide.duration, CarbonDuration.moderate02);
      expect(slide.curve, CarbonEasing.entranceExpressive);
      // The surface fade and the backdrop fade.
      for (final AnimatedOpacity fade in tester.widgetList<AnimatedOpacity>(
        find.byType(AnimatedOpacity),
      )) {
        expect(fade.duration, CarbonDuration.moderate02);
      }
    });

    // Spec source: `_dialog.scss` `--dialog__close`: transition
    // background-color $duration-fast-02 motion(standard, productive).
    testWidgets('close button hover tint is fast-02 × standard-productive; '
        'instant under reduced motion', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(CarbonDialog(open: true, children: _slots(onClose: () {}))),
      );
      final Finder button = find.descendant(
        of: find.byType(CarbonDialogCloseButton),
        matching: find.byType(AnimatedContainer),
      );
      expect(
        tester.widget<AnimatedContainer>(button).duration,
        CarbonDuration.fast02,
      );
      expect(
        tester.widget<AnimatedContainer>(button).curve,
        CarbonEasing.standardProductive,
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _host(
            CarbonDialog(open: true, children: _slots(onClose: () {})),
          ),
        ),
      );
      expect(tester.widget<AnimatedContainer>(button).duration, Duration.zero);
    });
  });

  group('accessibility guidelines (#226)', () {
    testWidgets('inert backdrop exposes no control, only named Close (#305)', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        int closes = 0;
        await tester.pumpWidget(
          _host(
            CarbonDialog(
              open: true,
              onRequestClose: () => closes++,
              children: _slots(onClose: () => closes++),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final Iterable<SemanticsNode> controls = tester.semantics
            .simulatedAccessibilityTraversal()
            .where(
              (SemanticsNode node) =>
                  node.getSemanticsData().hasAction(SemanticsAction.tap),
            );
        expect(controls.map((SemanticsNode node) => node.label), <String>[
          'Close',
        ]);
        await tester.tapAt(const Offset(5, 5));
        await tester.pump();
        expect(closes, 0);
        await expectA11y(tester);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        handle.dispose();
      }
    });

    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonDialog(
            open: true,
            children: <Widget>[
              ..._slots(onClose: () {}),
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
          ),
        ),
      );
      await tester.pumpAndSettle();
      // The 48px close button (`--dialog__close`) and the 64px footer
      // buttons all clear the 48dp guideline; the backdrop is inert.
      await expectA11y(tester);
      handle.dispose();
    });
  });

  group('accessible name and description (#464)', () {
    // Dialog.tsx:235-288 at v11.123.0: aria-label, else the title, plus
    // aria-describedby.
    SemanticsNode surface(WidgetTester tester) =>
        tester.getSemantics(find.byType(CarbonDialogSemantics));

    for (final bool modal in <bool>[true, false]) {
      final String kind = modal ? 'modal' : 'non-modal';

      _a11yTest('$kind: the title names the surface', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(
            CarbonDialog(
              open: true,
              modal: modal,
              semanticDescription: 'Applies to every invoice.',
              children: _slots(onClose: () {}),
            ),
          ),
        );
        // The first frame already carries the name, for route announcements.
        final SemanticsNode node = surface(tester);
        expect(
          node,
          isSemantics(
            label: 'Dialog title',
            hint: 'Applies to every invoice.',
            scopesRoute: modal,
            namesRoute: modal,
          ),
        );
        // The dialog role would break web announcements; see
        // CarbonDialogSemantics.
        expect(node.role, SemanticsRole.none);
        await tester.pumpAndSettle();
        await expectA11y(tester);
      });

      _a11yTest('$kind: an explicit label wins; no default description', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(
            CarbonDialog(
              open: true,
              modal: modal,
              semanticLabel: 'Billing contact',
              children: _slots(onClose: () {}),
            ),
          ),
        );
        expect(
          surface(tester),
          isSemantics(
            label: 'Billing contact',
            hint: '',
            scopesRoute: modal,
            namesRoute: modal,
          ),
        );
      });
    }

    _a11yTest('a blank label falls back to the title', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(CarbonDialog(open: true, semanticLabel: ' ', children: _slots())),
      );
      expect(surface(tester).label, 'Dialog title');
    });

    _a11yTest('an unnamed dialog does not claim to name its route', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonDialog(
            open: true,
            children: <Widget>[CarbonDialogBody(child: Text('Body'))],
          ),
        ),
      );
      expect(
        surface(tester),
        isSemantics(label: '', scopesRoute: true, namesRoute: false),
      );
    });

    _a11yTest('a wrapped title that rebuilds alone renames the dialog', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<String> title = ValueNotifier<String>('Step one');
      addTearDown(title.dispose);
      await tester.pumpWidget(
        _host(
          CarbonDialog(
            open: true,
            children: <Widget>[
              ValueListenableBuilder<String>(
                valueListenable: title,
                builder: (BuildContext context, String value, Widget? child) =>
                    CarbonDialogTitle(value),
              ),
            ],
          ),
        ),
      );
      expect(surface(tester).label, 'Step one');
      title.value = 'Step two';
      await tester.pumpAndSettle();
      expect(surface(tester).label, 'Step two');
    });
  });

  group('goldens', () {
    testWidgets('modal dialog across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'dialog',
        containsText: true,
        size: const Size(760, 420),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => CarbonDialog(
                open: true,
                children: <Widget>[
                  CarbonDialogHeader(
                    controls: CarbonDialogControls(
                      children: <Widget>[
                        CarbonDialogCloseButton(onPressed: () {}),
                      ],
                    ),
                    children: const <Widget>[
                      CarbonDialogSubtitle('Account'),
                      CarbonDialogTitle('Update billing details'),
                    ],
                  ),
                  const CarbonDialogBody(
                    child: Text(
                      'Changing the billing contact updates every invoice '
                      'issued after the change.',
                    ),
                  ),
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
              ),
            ),
          ],
        ),
        afterPump: (WidgetTester tester) async {
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('scrolling body with fields across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'dialog_scrolling',
        containsText: true,
        size: const Size(760, 560),
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => CarbonDialog(
                open: true,
                children: _slots(
                  onClose: () {},
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: CarbonSpacing.spacing05,
                    children: <Widget>[
                      const CarbonTextInput(labelText: 'Name'),
                      for (int i = 1; i <= 16; i++) Text('Paragraph $i'),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        afterPump: (WidgetTester tester) => tester.pumpAndSettle(),
      );
    });

    testWidgets('non-modal dialog over its page across themes', (
      WidgetTester tester,
    ) async {
      await expectThemeGoldens(
        tester,
        name: 'dialog_non_modal',
        containsText: true,
        size: const Size(760, 420),
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => Stack(
                children: <Widget>[
                  // Page content stays unscrimmed around the dialog.
                  Align(
                    alignment: Alignment.topLeft,
                    child: CarbonButton(
                      label: 'Page action',
                      size: CarbonButtonSize.sm,
                      onPressed: () {},
                    ),
                  ),
                  CarbonDialog(
                    open: true,
                    modal: false,
                    children: _slots(onClose: () {}),
                  ),
                ],
              ),
            ),
          ],
        ),
        afterPump: (WidgetTester tester) => tester.pumpAndSettle(),
      );
    });
  });
}
