// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/overlay_entries.dart';
import '../../support/popover_surface.dart';
import '../../support/specimens.dart';
import '../../support/tab_traversal.dart';

/// OverlayPortal needs an Overlay ancestor; TapRegion needs a surface.
Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: TapRegionSurface(
    child: CarbonTheme(
      data: CarbonThemeData.white,
      child: Overlay(
        initialEntries: <OverlayEntry>[
          managedOverlayEntry(
            builder: (BuildContext context) => Stack(
              children: <Widget>[
                // The backdrop is a hit-test aid, not UI: keep it out of the
                // semantics tree so a11y sweeps only see the component.
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {},
                    ),
                  ),
                ),
                Center(child: child),
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);

const Key _edgeTrigger = ValueKey<String>('edge trigger');

/// The trigger button pads its icon by spacing-02 on every side.
const double _edgeOutset = CarbonSpacing.spacing02;

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('open / close', () {
    testWidgets('tap toggles the popover content', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(const CarbonToggletip(content: Text('Details'))),
      );
      expect(find.text('Details'), findsNothing);
      await tester.tap(find.byType(CarbonIcon));
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
      await tester.tap(find.byType(CarbonIcon));
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsNothing);
    });

    testWidgets('Enter on the trigger opens it', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(const CarbonToggletip(content: Text('Details'))),
      );
      // Focus the trigger (the only focusable node) and press Enter.
      final FocusNode node = tester
          .widgetList<Focus>(find.byType(Focus))
          .map((Focus f) => f.focusNode)
          .firstWhere((FocusNode? n) => n != null && n.canRequestFocus)!;
      node.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
    });

    testWidgets('outside tap closes it', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(const CarbonToggletip(content: Text('Details'))),
      );
      await tester.tap(find.byType(CarbonIcon));
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsNothing);
    });

    testWidgets('defaultOpen starts open', (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          const CarbonToggletip(defaultOpen: true, content: Text('Details')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
    });
  });

  group('content', () {
    testWidgets('actions row renders beneath the content', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonToggletip(
            defaultOpen: true,
            content: Text('Body'),
            actions: <Widget>[Text('Cancel'), Text('Apply')],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Apply'), findsOneWidget);
      // The actions sit below the body.
      expect(
        tester.getTopLeft(find.text('Apply')).dy,
        greaterThan(tester.getTopLeft(find.text('Body')).dy),
      );
    });
  });

  group('surface (#602)', () {
    final Finder body = find.textContaining('Body');

    Future<void> pump(
      WidgetTester tester,
      CarbonThemeData theme, {
      bool highContrast = false,
      FocusNode? linkFocus,
      String text = 'Body',
    }) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(highContrast: highContrast),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: CarbonTheme(
              data: theme,
              child: Overlay.wrap(
                child: Center(
                  child: CarbonToggletip(
                    defaultOpen: true,
                    content: Text(text),
                    actions: <Widget>[
                      CarbonLink(
                        label: 'Link',
                        focusNode: linkFocus,
                        onPressed: () {},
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
    }

    Color? textColor(WidgetTester tester, Finder text) => tester
        .renderObject<RenderParagraph>(
          find.descendant(of: text, matching: find.byType(RichText)),
        )
        .text
        .style
        ?.color;

    for (final CarbonThemeData theme in <CarbonThemeData>[
      CarbonThemeData.white,
      CarbonThemeData.gray10,
      CarbonThemeData.gray90,
      CarbonThemeData.gray100,
    ]) {
      for (final bool highContrast in <bool>[false, true]) {
        testWidgets('is inverse without a shadow '
            '(${theme.background}, high contrast: $highContrast)', (
          WidgetTester tester,
        ) async {
          final FocusNode node = FocusNode();
          addTearDown(node.dispose);
          await pump(
            tester,
            theme,
            highContrast: highContrast,
            linkFocus: node,
          );
          final BoxDecoration surface = popoverDecoration(tester, body);
          expect(surface.color, theme.backgroundInverse);
          expect(surface.boxShadow, isNull);
          expect(textColor(tester, body), theme.textInverse);
          expect(textColor(tester, find.text('Link')), theme.linkInverse);

          final CarbonThemeData content = CarbonTheme.of(
            tester.element(find.byType(CarbonLink)),
          );
          // High contrast strengthens focus for the inverse surface.
          expect(
            content.focus,
            highContrast
                ? CarbonThemeData.highContrast(theme).focusInverse
                : theme.focusInverse,
          );
        });
      }
    }

    testWidgets('is at most 288px wide and 13px from the trigger', (
      WidgetTester tester,
    ) async {
      await pump(tester, CarbonThemeData.white, text: 'Body ' * 40);
      final Rect surface = tester.getRect(popoverSurface(body));
      expect(surface.width, 288);
      expect(
        gapBetween(surface, tester.getRect(find.byType(CarbonToggletip))),
        closeTo(13, 0.01),
      );
    });
  });

  group('actions layout (#518)', () {
    Future<void> pumpActions(
      WidgetTester tester,
      List<Widget> actions, {
      double scale = 1,
      TextDirection direction = TextDirection.ltr,
      Size size = const Size(800, 600),
    }) async {
      await tester.pumpWidget(
        carbideSpecimenHost(
          scale: scale,
          direction: direction,
          size: size,
          child: Center(
            child: CarbonToggletip(
              defaultOpen: true,
              autoAlign: true,
              content: const Text('Body'),
              actions: actions,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    /// The callout's content box, inside its spacing-05 padding.
    Rect contentBox(WidgetTester tester) => tester
        .getRect(
          find
              .ancestor(
                of: find.text('Body'),
                matching: find.byType(DecoratedBox),
              )
              .first,
        )
        .deflate(CarbonSpacing.spacing05);

    void expectInside(WidgetTester tester, Finder action) {
      final Rect box = contentBox(tester);
      final Rect rect = tester.getRect(action);
      expect(rect.left, greaterThanOrEqualTo(box.left - 0.01));
      expect(rect.right, lessThanOrEqualTo(box.right + 0.01));
      expect(rect.bottom, lessThanOrEqualTo(box.bottom + 0.01));
    }

    CarbonLink link([String label = 'Link']) =>
        CarbonLink(label: label, onPressed: () {});
    CarbonButton button({
      String label = 'Go',
      CarbonButtonKind kind = CarbonButtonKind.primary,
    }) => CarbonButton(
      label: label,
      kind: kind,
      size: CarbonButtonSize.sm,
      onPressed: () {},
    );

    for (final TextDirection direction in TextDirection.values) {
      for (final CarbonButtonKind kind in CarbonButtonKind.values) {
        testWidgets('link and small ${kind.name} button, ${direction.name}', (
          WidgetTester tester,
        ) async {
          await pumpActions(tester, <Widget>[
            link(),
            button(kind: kind),
          ], direction: direction);
          final Rect box = contentBox(tester);
          final Rect linkRect = tester.getRect(find.byType(CarbonLink));
          final Rect buttonRect = tester.getRect(find.byType(CarbonButton));
          final bool ltr = direction == TextDirection.ltr;
          // Space-between on one line, with the button hugging its label.
          expect(
            ltr ? linkRect.left : linkRect.right,
            closeTo(ltr ? box.left : box.right, 0.01),
          );
          expect(
            ltr ? buttonRect.right : buttonRect.left,
            closeTo(ltr ? box.right : box.left, 0.01),
          );
          expect(linkRect.center.dy, closeTo(buttonRect.center.dy, 0.51));
          final bool ghost =
              kind == CarbonButtonKind.ghost ||
              kind == CarbonButtonKind.dangerGhost;
          // Inline padding and border: 16 + 16 for ghosts, 16 + 64 otherwise.
          expect(
            buttonRect.width,
            closeTo(
              tester.getSize(find.text('Go')).width + (ghost ? 32 : 80),
              1,
            ),
          );
        });
      }
    }

    testWidgets('actions too wide for one line continue on the next', (
      WidgetTester tester,
    ) async {
      await pumpActions(tester, <Widget>[
        button(label: 'Review the changes', kind: CarbonButtonKind.secondary),
        button(label: 'Apply the changes'),
      ]);
      final Finder first = find.byType(CarbonButton).first;
      final Finder last = find.byType(CarbonButton).last;
      expectInside(tester, first);
      expectInside(tester, last);
      expect(
        tester.getTopLeft(last).dy - tester.getBottomLeft(first).dy,
        closeTo(CarbonSpacing.spacing05, 0.01),
      );
    });

    testWidgets('a narrow viewport at 2x text stays inside the callout', (
      WidgetTester tester,
    ) async {
      await pumpActions(
        tester,
        <Widget>[link('Link action'), button(label: 'Button')],
        scale: 2,
        size: const Size(320, 600),
      );
      expectInside(tester, find.byType(CarbonLink));
      expectInside(tester, find.byType(CarbonButton));
    });

    testWidgets('flex actions still divide the row', (
      WidgetTester tester,
    ) async {
      await pumpActions(tester, <Widget>[link(), Expanded(child: button())]);
      final Rect linkRect = tester.getRect(find.byType(CarbonLink));
      final Rect buttonRect = tester.getRect(find.byType(CarbonButton));
      expect(
        buttonRect.left - linkRect.right,
        closeTo(CarbonSpacing.spacing05, 0.01),
      );
      expect(buttonRect.right, closeTo(contentBox(tester).right, 0.01));

      await pumpActions(tester, <Widget>[const Spacer(), button()]);
      expectInside(tester, find.byType(CarbonButton));
    });
  });

  group('keyboard', () {
    Finder trigger() => find.byType(CarbonIcon);

    Widget withActions(List<String> ran) => _host(
      tabTraversal(
        CarbonToggletip(
          content: const Text('Body'),
          actions: <Widget>[
            CarbonLink(label: 'Learn more', onPressed: () => ran.add('link')),
            CarbonButton(
              label: 'Apply',
              size: CarbonButtonSize.sm,
              onPressed: () => ran.add('apply'),
            ),
          ],
        ),
      ),
    );

    testWidgets('Enter and Space both open and close from the trigger', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(withActions(<String>[]));
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.tab);
      expect(focusNodeOf(tester, trigger()).hasPrimaryFocus, isTrue);
      for (final LogicalKeyboardKey key in <LogicalKeyboardKey>[
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.space,
      ]) {
        await pressKey(tester, key);
        expect(find.text('Body'), findsOneWidget);
        await pressKey(tester, key);
        expect(find.text('Body'), findsNothing);
      }
    });

    testWidgets('Tab reaches each action; Enter and Space run them', (
      WidgetTester tester,
    ) async {
      final List<String> ran = <String>[];
      await tester.pumpWidget(withActions(ran));
      await tester.pumpAndSettle();
      await pressKey(tester, LogicalKeyboardKey.tab);
      await pressKey(tester, LogicalKeyboardKey.enter);
      await pressKey(tester, LogicalKeyboardKey.tab);
      expect(
        focusNodeOf(tester, find.text('Learn more')).hasPrimaryFocus,
        isTrue,
      );
      await pressKey(tester, LogicalKeyboardKey.enter);
      await pressKey(tester, LogicalKeyboardKey.tab);
      expect(focusNodeOf(tester, find.text('Apply')).hasPrimaryFocus, isTrue);
      await pressKey(tester, LogicalKeyboardKey.space);
      expect(ran, <String>['link', 'apply']);
      // Running an action does not dismiss the toggletip.
      expect(find.text('Body'), findsOneWidget);
    });

    for (final String origin in <String>['trigger', 'Learn more', 'Apply']) {
      testWidgets('Escape from $origin closes and focuses the trigger', (
        WidgetTester tester,
      ) async {
        final List<String> ran = <String>[];
        await tester.pumpWidget(withActions(ran));
        await tester.pumpAndSettle();
        await pressKey(tester, LogicalKeyboardKey.tab);
        await pressKey(tester, LogicalKeyboardKey.enter);
        if (origin != 'trigger') {
          focusNodeOf(tester, find.text(origin)).requestFocus();
          await tester.pumpAndSettle();
        }
        await pressKey(tester, LogicalKeyboardKey.escape);
        expect(find.text('Body'), findsNothing);
        expect(focusNodeOf(tester, trigger()).hasPrimaryFocus, isTrue);
        expect(ran, isEmpty);
      });
    }
  });

  group('edge flip', () {
    // A trigger parked at the requested side has no room there, so autoAlign
    // moves the surface to the opposite side and keeps the Start/End edge.
    for (final CarbonPopoverAlignment align in CarbonPopoverAlignment.values) {
      for (final bool autoAlign in <bool>[true, false]) {
        testWidgets('${align.name} with autoAlign=$autoAlign', (
          WidgetTester tester,
        ) async {
          final String name = align.name;
          final Alignment edge = name.startsWith('top')
              ? Alignment.topCenter
              : name.startsWith('bottom')
              ? Alignment.bottomCenter
              : name.startsWith('left')
              ? Alignment.centerLeft
              : Alignment.centerRight;
          await tester.pumpWidget(
            _host(
              SizedBox.expand(
                child: Align(
                  alignment: edge,
                  child: CarbonToggletip(
                    align: align,
                    autoAlign: autoAlign,
                    defaultOpen: true,
                    content: const Text('Information'),
                    button: const SizedBox.square(
                      key: _edgeTrigger,
                      dimension: 40,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final Rect trigger = tester.getRect(find.byKey(_edgeTrigger));
          final Rect surface = tester.getRect(
            find
                .ancestor(
                  of: find.text('Information'),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          );
          final bool vertical = edge.x == 0;
          final bool before = vertical ? edge.y < 0 : edge.x < 0;
          // Unflipped, the surface leaves the viewport on the requested side.
          if (vertical) {
            before == autoAlign
                ? expect(surface.top, greaterThanOrEqualTo(trigger.bottom))
                : expect(surface.bottom, lessThanOrEqualTo(trigger.top));
          } else {
            before == autoAlign
                ? expect(surface.left, greaterThanOrEqualTo(trigger.right))
                : expect(surface.right, lessThanOrEqualTo(trigger.left));
          }
          final (double surfaceStart, double surfaceEnd) = vertical
              ? (surface.left, surface.right)
              : (surface.top, surface.bottom);
          final (double triggerStart, double triggerEnd) = vertical
              ? (trigger.left - _edgeOutset, trigger.right + _edgeOutset)
              : (trigger.top - _edgeOutset, trigger.bottom + _edgeOutset);
          if (name.endsWith('Start')) {
            expect(surfaceStart, closeTo(triggerStart, 0.01));
          } else if (name.endsWith('End')) {
            expect(surfaceEnd, closeTo(triggerEnd, 0.01));
          } else {
            expect(
              surfaceStart + surfaceEnd,
              closeTo(triggerStart + triggerEnd, 0.01),
            );
          }
        });
      }
    }
  });

  group('semantics', () {
    testWidgets('trigger is a labelled button', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(const CarbonToggletip(content: Text('Details'))),
      );
      expect(find.bySemanticsLabel('Show information'), findsOneWidget);
      handle.dispose();
    });

    // Toggletip/index.tsx:127-133 @ v11.123.0 (472442bb88ab): the trigger
    // sets aria-expanded and has no aria-describedby.
    for (final (String name, Widget? button) in <(String, Widget?)>[
      ('default', null),
      ('custom', const Text('Help')),
    ]) {
      testWidgets('$name trigger reports whether it is expanded', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _host(
            CarbonToggletip(button: button, content: const Text('Details')),
          ),
        );
        final Finder trigger = find.bySemanticsLabel('Show information');
        Matcher disclosure({required bool expanded}) => isSemantics(
          label: 'Show information',
          hint: '',
          value: '',
          tooltip: '',
          isButton: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
          hasExpandedState: true,
          isExpanded: expanded,
        );

        expect(tester.getSemantics(trigger), disclosure(expanded: false));

        await tester.tap(find.byType(CarbonToggletip));
        await tester.pumpAndSettle();
        expect(find.text('Details'), findsOneWidget);
        expect(tester.getSemantics(trigger), disclosure(expanded: true));

        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(tester.getSemantics(trigger), disclosure(expanded: false));

        // Assistive technology activates the node, not a screen position.
        final FinderBase<SemanticsNode> node = find.semantics.byLabel(
          'Show information',
        );
        tester.semantics.tap(node);
        await tester.pumpAndSettle();
        expect(find.text('Details'), findsOneWidget);
        expect(tester.getSemantics(trigger), disclosure(expanded: true));

        tester.semantics.tap(node);
        await tester.pumpAndSettle();
        expect(find.text('Details'), findsNothing);
        expect(tester.getSemantics(trigger), disclosure(expanded: false));
        handle.dispose();
      });
    }

    testWidgets('defaultOpen starts expanded', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const CarbonToggletip(defaultOpen: true, content: Text('Details')),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.bySemanticsLabel('Show information')),
        isSemantics(hasExpandedState: true, isExpanded: true),
      );
      handle.dispose();
    });
  });

  group('a11y (#226)', () {
    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const CarbonToggletip(defaultOpen: true, content: Text('Details')),
        ),
      );
      await tester.pumpAndSettle();
      // Tap targets are off: the trigger is the bare 16px information icon
      // by upstream default (`.cds--toggletip-button` is only
      // `button-reset` + flex, with no minimum size), so 48dp is
      // unattainable.
      // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/toggletip/_toggletip.scss
      await expectA11y(tester, tapTargets: false);
      handle.dispose();
    });
  });

  group('motion (#235)', () {
    // Spec source: `_toggletip.scss` defines no transition or animation —
    // the popover pops in and out instantly, so there is no decorative
    // motion to disable under reduced motion.
    testWidgets('opens instantly with no implicit animations', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _host(const CarbonToggletip(content: Text('Details'))),
        ),
      );
      await tester.tap(find.byType(CarbonIcon));
      await tester.pump();
      await tester.pump(); // the deferred overlay show renders next frame.
      expect(find.text('Details'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.byType(AnimatedOpacity), findsNothing);
      expect(find.byType(FadeTransition), findsNothing);
    });
  });

  group('goldens', () {
    testWidgets('open toggletip across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'toggletip_open',
        containsText: true,
        size: const Size(280, 200),
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => const Center(
                child: CarbonToggletip(
                  defaultOpen: true,
                  content: Text('This explains the field.'),
                ),
              ),
            ),
          ],
        ),
        afterPump: (WidgetTester tester) async {
          await tester.pumpAndSettle();
        },
      );
    });

    testWidgets('link and small primary button', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'toggletip_actions',
        containsText: true,
        size: const Size(420, 240),
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => Align(
                alignment: const Alignment(0, -0.8),
                child: CarbonToggletip(
                  defaultOpen: true,
                  autoAlign: true,
                  content: const Text('This explains the field.'),
                  actions: <Widget>[
                    CarbonLink(label: 'Link action', onPressed: () {}),
                    CarbonButton(
                      label: 'Button',
                      size: CarbonButtonSize.sm,
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        afterPump: (WidgetTester tester) => tester.pumpAndSettle(),
      );
    });

    testWidgets('start-aligned mirrors in RTL', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'toggletip_bottom_start',
        containsText: true,
        size: const Size(420, 200),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => Overlay(
          initialEntries: <OverlayEntry>[
            managedOverlayEntry(
              builder: (BuildContext context) => const Center(
                child: CarbonToggletip(
                  defaultOpen: true,
                  align: CarbonPopoverAlignment.bottomStart,
                  content: Text('This explains the field.'),
                ),
              ),
            ),
          ],
        ),
      );
    });
  });

  group('reading order', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets(
        'the trigger precedes its open content and actions, ${direction.name}',
        (tester) async {
          final SemanticsHandle handle = tester.ensureSemantics();
          await tester.pumpWidget(
            carbideSpecimenHost(
              direction: direction,
              child: Padding(
                padding: const EdgeInsets.all(160),
                child: CarbonToggletip(
                  defaultOpen: true,
                  content: const Text('Details'),
                  actions: <Widget>[
                    CarbonButton(label: 'Learn more', onPressed: () {}),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(traversalLabels(tester), <String>[
            'Show information',
            'Details',
            'Learn more',
          ]);
          handle.dispose();
        },
      );
    }
  });
}
