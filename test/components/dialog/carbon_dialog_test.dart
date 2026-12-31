// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:carbide/src/utils/dialog_semantics.dart';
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
