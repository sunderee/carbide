// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:carbide/carbide.dart';
import 'package:flutter/gestures.dart' show kPressTimeout;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/a11y.dart';
import '../../support/golden.dart';
import '../../support/legibility.dart';
import '../../support/specimens.dart';

Widget _host(
  Widget child, {
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
  double width = 360,
}) => Directionality(
  textDirection: direction,
  child: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
    child: CarbonTheme(
      data: CarbonThemeData.white,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

const String _longName =
    'quarterly-financial-report-with-a-very-long-descriptive-name-final.pdf';

CarbonFileUploaderItem _invalidItem(
  CarbonFieldSize size, {
  String name = 'bad.exe',
}) => CarbonFileUploaderItem(
  name: name,
  size: size,
  invalid: true,
  errorSubject: 'File type invalid',
  errorBody: 'Only PDFs are allowed.',
  onDelete: () {},
);

final Finder _dropZone = find.byType(CarbonFileUploaderDropContainer);

final Finder _item = find.byType(CarbonFileUploaderItem);

/// The filename row, without the invalid padding or the error message.
Rect _nameRow(WidgetTester tester) => tester.getRect(
  find.descendant(of: _item, matching: find.byType(Row)).first,
);

/// The error block's box, whose top edge is the 1px divider.
Rect _requirement(WidgetTester tester) => tester.getRect(
  find
      .ancestor(
        of: find.text('File type invalid'),
        matching: find.byType(DecoratedBox),
      )
      .first,
);

CarbonFocusRing _ringAround(WidgetTester tester, Finder of) =>
    tester.widget<CarbonFocusRing>(
      find.ancestor(of: of, matching: find.byType(CarbonFocusRing)).first,
    );

final Finder _closeIcon = find.byWidgetPredicate(
  (Widget w) => w is CarbonIcon && w.icon == CarbonIcons.close,
);

/// The cursor of the innermost mouse region around [of].
MouseCursor _cursorAround(WidgetTester tester, Finder of) => tester
    .widget<MouseRegion>(
      find.ancestor(of: of, matching: find.byType(MouseRegion)).first,
    )
    .cursor;

/// The bare host has no WidgetsApp shortcut map, so real Tab traversal is
/// wired up locally (same pattern as the ui_shell header tests).
Widget _tabTraversal(Widget child) => Shortcuts(
  shortcuts: const <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.tab): NextFocusIntent(),
  },
  child: Actions(
    actions: <Type, Action<Intent>>{NextFocusIntent: NextFocusAction()},
    child: FocusScope(autofocus: true, child: child),
  ),
);

void main() {
  final CarbonThemeData theme = CarbonThemeData.white;

  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  group('button', () {
    testWidgets('renders the label and fires on tap', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        _host(
          CarbonFileUploaderButton(label: 'Add files', onPressed: () => taps++),
        ),
      );
      expect(find.text('Add files'), findsOneWidget);
      await tester.tap(find.text('Add files'));
      expect(taps, 1);
    });

    testWidgets('has no icon, as in Carbon', (WidgetTester tester) async {
      for (final CarbonButtonKind kind in CarbonButtonKind.values) {
        await tester.pumpWidget(
          _host(CarbonFileUploaderButton(kind: kind, onPressed: () {})),
        );
        expect(find.byType(CarbonIcon), findsNothing, reason: kind.name);
      }
    });

    testWidgets('is disabled when onPressed is null', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(const CarbonFileUploaderButton(label: 'Add files')),
      );
      await tester.tap(find.text('Add files'));
      // No callback wired; nothing to assert beyond no exception/no crash.
      expect(find.text('Add files'), findsOneWidget);
    });
  });

  group('drop container', () {
    testWidgets('is 96px tall and fires on tap', (WidgetTester tester) async {
      int taps = 0;
      await tester.pumpWidget(
        _host(
          CarbonFileUploaderDropContainer(
            label: 'Drag and drop or click',
            onPressed: () => taps++,
          ),
        ),
      );
      expect(
        tester.getSize(_dropZone).height,
        CarbonFileUploaderDropContainer.height,
      );
      await tester.tap(find.text('Drag and drop or click'));
      expect(taps, 1);
    });

    testWidgets('drag-over shows the 2px focus outline', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonFileUploaderDropContainer(
            label: 'Drop zone',
            dragOver: true,
          ),
        ),
      );
      expect(_ringAround(tester, find.text('Drop zone')).visible, isTrue);
    });

    testWidgets('disabled greys the label and does not fire', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        _host(
          CarbonFileUploaderDropContainer(
            label: 'Drop zone',
            disabled: true,
            onPressed: () => taps++,
          ),
        ),
      );
      expect(
        tester.widget<Text>(find.text('Drop zone')).style!.color,
        theme.textDisabled,
      );
      await tester.tap(find.text('Drop zone'));
      expect(taps, 0);
    });

    for (final double scale in <double>[1.3, 2]) {
      testWidgets('grows with its label at ${scale}x in 320px', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          _host(
            CarbonFileUploaderDropContainer(
              label: 'Drag and drop files here or click to upload them all',
              onPressed: () {},
            ),
            scale: scale,
            width: 320,
          ),
        );
        final RenderParagraph label = tester.renderObject(
          find.descendant(of: _dropZone, matching: find.byType(RichText)),
        );
        final double needed = label.getMaxIntrinsicHeight(label.size.width);
        expect(label.size.height, greaterThanOrEqualTo(needed));
        final Size zone = tester.getSize(_dropZone);
        expect(zone.width, 320);
        expect(
          zone.height,
          math.max(
            CarbonFileUploaderDropContainer.height,
            needed + 2 * CarbonSpacing.spacing05,
          ),
        );
        if (scale == 2) {
          expect(
            zone.height,
            greaterThan(CarbonFileUploaderDropContainer.height),
          );
        }
      });
    }

    testWidgets('label and outline follow hover, press and focus', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonFileUploaderDropContainer(label: 'Drop zone', onPressed: () {}),
        ),
      );
      final Finder label = find.text('Drop zone');
      void expectLook(Color color, {required bool active}) {
        final TextStyle style = tester.widget<Text>(label).style!;
        expect(style.color, color);
        expect(style.decoration, active ? TextDecoration.underline : null);
        final CarbonFocusRing ring = _ringAround(tester, label);
        expect(ring.visible, active);
        expect(ring.inset, isFalse);
      }

      expectLook(theme.linkPrimary, active: false);

      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: const Offset(700, 500));
      await mouse.moveTo(tester.getCenter(_dropZone));
      await tester.pump();
      expectLook(theme.linkPrimary, active: true);

      await mouse.down(tester.getCenter(_dropZone));
      await tester.pump(kPressTimeout);
      expectLook(theme.textPrimary, active: true);

      await mouse.up();
      await mouse.moveTo(const Offset(700, 500));
      await tester.pump();
      expectLook(theme.linkPrimary, active: false);

      Focus.of(tester.element(label)).requestFocus();
      await tester.pumpAndSettle();
      expectLook(theme.linkPrimary, active: true);
    });

    testWidgets('a touch press underlines the label without the outline', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonFileUploaderDropContainer(label: 'Drop zone', onPressed: () {}),
        ),
      );
      final Finder label = find.text('Drop zone');
      TextStyle style() => tester.widget<Text>(label).style!;

      final TestGesture touch = await tester.startGesture(
        tester.getCenter(_dropZone),
      );
      await tester.pump(kPressTimeout);
      expect(style().color, theme.textPrimary);
      expect(style().decoration, TextDecoration.underline);
      expect(_ringAround(tester, label).visible, isFalse);

      await touch.up();
      await tester.pump();
      expect(style().color, theme.linkPrimary);
      expect(style().decoration, isNull);
    });

    testWidgets('the cursor follows whether it can be activated', (
      WidgetTester tester,
    ) async {
      for (final (VoidCallback? onPressed, bool disabled, MouseCursor cursor)
          in <(VoidCallback?, bool, MouseCursor)>[
            (() {}, false, SystemMouseCursors.click),
            (null, false, SystemMouseCursors.basic),
            (() {}, true, SystemMouseCursors.forbidden),
          ]) {
        await tester.pumpWidget(
          _host(
            CarbonFileUploaderDropContainer(
              label: 'Drop zone',
              onPressed: onPressed,
              disabled: disabled,
            ),
          ),
        );
        expect(_cursorAround(tester, find.text('Drop zone')), cursor);
      }
    });

    testWidgets('disabling during a press clears the pressed color', (
      WidgetTester tester,
    ) async {
      Widget zone({required bool disabled}) => _host(
        CarbonFileUploaderDropContainer(
          label: 'Drop zone',
          disabled: disabled,
          onPressed: () {},
        ),
      );
      await tester.pumpWidget(zone(disabled: false));
      final TestGesture touch = await tester.startGesture(
        tester.getCenter(_dropZone),
      );
      await tester.pump(kPressTimeout);
      await tester.pumpWidget(zone(disabled: true));
      await touch.up();
      await tester.pumpWidget(zone(disabled: false));
      expect(
        tester.widget<Text>(find.text('Drop zone')).style!.color,
        theme.linkPrimary,
      );
    });

    testWidgets('disabled ignores hover and drag-over', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonFileUploaderDropContainer(
            label: 'Drop zone',
            disabled: true,
            dragOver: true,
            onPressed: () {},
          ),
        ),
      );
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: tester.getCenter(_dropZone));
      await tester.pump();
      expect(_ringAround(tester, find.text('Drop zone')).visible, isFalse);
      expect(
        tester.widget<Text>(find.text('Drop zone')).style!.decoration,
        isNull,
      );
    });

    testWidgets('exposes a button semantics node with the label', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonFileUploaderDropContainer(label: 'Drop zone', onPressed: () {}),
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Drop zone')),
        isSemantics(label: 'Drop zone', isButton: true, hasTapAction: true),
      );
      handle.dispose();
    });
  });

  group('item', () {
    testWidgets('edit status shows a remove control that fires onDelete', (
      WidgetTester tester,
    ) async {
      int removed = 0;
      await tester.pumpWidget(
        _host(
          CarbonFileUploaderItem(name: 'report.pdf', onDelete: () => removed++),
        ),
      );
      expect(find.text('report.pdf'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Remove file'));
      expect(removed, 1);
    });

    testWidgets('the remove cursor follows whether it can be activated', (
      WidgetTester tester,
    ) async {
      for (final (VoidCallback? onDelete, bool disabled, MouseCursor cursor)
          in <(VoidCallback?, bool, MouseCursor)>[
            (() {}, false, SystemMouseCursors.click),
            (null, false, SystemMouseCursors.basic),
            (() {}, true, SystemMouseCursors.forbidden),
          ]) {
        await tester.pumpWidget(
          _host(
            CarbonFileUploaderItem(
              name: 'a.pdf',
              onDelete: onDelete,
              disabled: disabled,
            ),
          ),
        );
        expect(_cursorAround(tester, _closeIcon), cursor);
      }
    });

    testWidgets('the remove focus ring does not outlive its focus', (
      WidgetTester tester,
    ) async {
      Future<void> pumpItem({
        CarbonFileStatus status = CarbonFileStatus.edit,
        bool disabled = false,
        bool removable = true,
      }) => tester.pumpWidget(
        _host(
          CarbonFileUploaderItem(
            name: 'a.pdf',
            status: status,
            disabled: disabled,
            onDelete: removable ? () {} : null,
          ),
        ),
      );
      bool ring() => _ringAround(tester, _closeIcon).visible;
      Future<void> focusRemove() async {
        Focus.of(tester.element(_closeIcon)).requestFocus();
        await tester.pumpAndSettle();
        expect(ring(), isTrue);
      }

      for (final CarbonFileStatus status in <CarbonFileStatus>[
        CarbonFileStatus.uploading,
        CarbonFileStatus.complete,
      ]) {
        await pumpItem();
        await focusRemove();
        await pumpItem(status: status);
        await pumpItem();
        expect(ring(), isFalse, reason: status.name);
      }

      // The ring goes in the same frame, before the focus change arrives.
      await focusRemove();
      await pumpItem(disabled: true);
      expect(ring(), isFalse);
      await pumpItem();
      await tester.pump();
      expect(ring(), isFalse);

      await focusRemove();
      await pumpItem(removable: false);
      expect(ring(), isFalse);
    });

    testWidgets('the remove control keeps focus when validity changes', (
      WidgetTester tester,
    ) async {
      Future<void> pumpItem({required bool invalid}) => tester.pumpWidget(
        _host(
          CarbonFileUploaderItem(
            name: 'a.pdf',
            invalid: invalid,
            errorSubject: 'File type invalid',
            onDelete: () {},
          ),
        ),
      );
      await pumpItem(invalid: false);
      Focus.of(tester.element(_closeIcon)).requestFocus();
      await tester.pumpAndSettle();

      for (final bool invalid in <bool>[true, false]) {
        await pumpItem(invalid: invalid);
        await tester.pumpAndSettle();
        expect(Focus.of(tester.element(_closeIcon)).hasPrimaryFocus, isTrue);
        expect(_ringAround(tester, _closeIcon).visible, isTrue);
      }
    });

    testWidgets('complete status shows the checkmark in interactive', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonFileUploaderItem(
            name: 'done.png',
            status: CarbonFileStatus.complete,
          ),
        ),
      );
      final CarbonIcon icon = tester.widget<CarbonIcon>(
        find.byType(CarbonIcon),
      );
      expect(icon.icon, CarbonIcons.checkmarkFilled);
      expect(icon.color, theme.interactive);
    });

    testWidgets('uploading status shows the spinner', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonFileUploaderItem(
            name: 'up.zip',
            status: CarbonFileStatus.uploading,
          ),
        ),
      );
      expect(find.byType(CarbonLoading), findsOneWidget);
    });

    testWidgets('sizes set the row height (xs 24 / sm 32 / md 40 / lg 48)', (
      WidgetTester tester,
    ) async {
      for (final (CarbonFieldSize size, double height)
          in <(CarbonFieldSize, double)>[
            (CarbonFieldSize.xs, 24),
            (CarbonFieldSize.sm, 32),
            (CarbonFieldSize.md, 40),
            (CarbonFieldSize.lg, 48),
          ]) {
        for (final CarbonFileStatus status in CarbonFileStatus.values) {
          // An invalid row without a message is as tall as a valid one.
          for (final bool invalid in <bool>[false, true]) {
            await tester.pumpWidget(
              _host(
                CarbonFileUploaderItem(
                  name: 'f',
                  size: size,
                  status: status,
                  invalid: invalid,
                ),
              ),
            );
            expect(
              tester.getSize(_item).height,
              height,
              reason: '${size.name} ${status.name} invalid: $invalid',
            );
          }
        }
      }
    });

    test('the default size is md', () {
      expect(const CarbonFileUploaderItem(name: 'f').size, CarbonFieldSize.md);
    });

    // _file-uploader.scss at v11.123.0: `$-file-row-gap` is the row gap and
    // the invalid `padding-block`; `.cds--form-requirement` has its own
    // `padding-block` below a 1px divider.
    for (final (CarbonFieldSize size, double gap, double top, double bottom)
        in <(CarbonFieldSize, double, double, double)>[
          (CarbonFieldSize.xs, 0, 3, 4),
          (CarbonFieldSize.sm, 4, 7, 0),
          (CarbonFieldSize.md, 8, 11, 0),
          (CarbonFieldSize.lg, 12, 16, 0),
        ]) {
      testWidgets('invalid spacing follows the row height at ${size.name}', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(_host(_invalidItem(size)));
        final Rect item = tester.getRect(_item);
        final Rect row = _nameRow(tester);
        final Rect requirement = _requirement(tester);
        final Rect title = tester.getRect(find.text('File type invalid'));
        final Rect body = tester.getRect(find.text('Only PDFs are allowed.'));

        expect(row.top - item.top, gap);
        expect(row.height, 24);
        expect(requirement.top - row.bottom, gap);
        expect(title.top - requirement.top, 1 + top);
        expect(requirement.bottom - body.bottom, bottom);
        expect(item.bottom - requirement.bottom, gap);
      });

      for (final TextDirection direction in TextDirection.values) {
        testWidgets('invalid ${size.name} row mirrors its content, '
            '${direction.name}', (WidgetTester tester) async {
          await tester.pumpWidget(
            _host(_invalidItem(size), direction: direction),
          );
          final Rect item = tester.getRect(_item);
          final Rect remove = tester.getRect(
            find.bySemanticsLabel('Remove file'),
          );
          final bool ltr = direction == TextDirection.ltr;
          double start(Rect rect) =>
              ltr ? rect.left - item.left : item.right - rect.right;

          expect(start(tester.getRect(find.text('bad.exe'))), 16);
          expect(start(tester.getRect(find.text('File type invalid'))), 16);
          expect(ltr ? item.right - remove.right : remove.left - item.left, 12);
        });

        for (final double scale in <double>[1.3, 2]) {
          testWidgets('${size.name} rows fit a long name at ${scale}x, '
              '${direction.name}', (WidgetTester tester) async {
            for (final CarbonFileUploaderItem widget
                in <CarbonFileUploaderItem>[
                  CarbonFileUploaderItem(
                    name: _longName,
                    size: size,
                    onDelete: () {},
                  ),
                  _invalidItem(size, name: _longName),
                ]) {
              await tester.pumpWidget(
                _host(widget, scale: scale, direction: direction),
              );
              expect(tester.takeException(), isNull);
              expectNoClippedTextAtScale(tester, scale);

              final Rect item = tester.getRect(_item);
              final Rect name = tester.getRect(find.text(_longName));
              final Rect remove = tester.getRect(
                find.bySemanticsLabel('Remove file'),
              );
              expect(item.height, greaterThanOrEqualTo(size.height));
              expect(name.top, greaterThanOrEqualTo(item.top));
              expect(name.bottom, lessThanOrEqualTo(item.bottom));
              expect(name.overlaps(remove), isFalse);
              if (widget.invalid) {
                expect(
                  _requirement(tester).top,
                  greaterThanOrEqualTo(name.bottom),
                );
              }
            }
          });
        }
      }

      testWidgets('${size.name} rows meet the label guideline', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        int removed = 0;
        for (final bool invalid in <bool>[false, true]) {
          await tester.pumpWidget(
            _host(
              CarbonFileUploaderItem(
                name: 'report.pdf',
                size: size,
                invalid: invalid,
                errorSubject: 'File type invalid',
                onDelete: () => removed++,
              ),
            ),
          );
          // The remove control is 24px at every size (`.cds--file-close
          // { block-size: $spacing-06; inline-size: $spacing-06 }`), and an xs
          // row is only 24px tall (`layout.use('size', $min: 'xs')`), so no
          // size can reach the 48dp guideline.
          // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/file-uploader/_file-uploader.scss
          await expectA11y(tester, tapTargets: false);
          final Finder remove = find.bySemanticsLabel('Remove file');
          expect(tester.getSize(remove), const Size.square(24));
          await tester.tap(remove);
        }
        expect(removed, 2);
        handle.dispose();
      });
    }

    testWidgets('invalid shows a warning, error text and a 1px error outline', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const CarbonFileUploaderItem(
            name: 'bad.exe',
            invalid: true,
            errorSubject: 'File type invalid',
            errorBody: 'Only PDFs are allowed.',
          ),
        ),
      );
      expect(find.text('File type invalid'), findsOneWidget);
      expect(find.text('Only PDFs are allowed.'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is CarbonIcon && w.icon == CarbonIcons.warningFilled,
        ),
        findsOneWidget,
      );
      final BoxDecoration deco =
          tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: find.byType(CarbonFileUploaderItem),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      expect((deco.border! as Border).top.color, theme.supportError);
      expect((deco.border! as Border).top.width, 1);
    });
  });

  group('uploader', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets('caps the drop zone and rows at 320px, ${direction.name}', (
        WidgetTester tester,
      ) async {
        for (final (double available, double expected) in <(double, double)>[
          (600, 320),
          (280, 280),
        ]) {
          await tester.pumpWidget(
            Directionality(
              textDirection: direction,
              child: MediaQuery(
                data: const MediaQueryData(),
                child: CarbonTheme(
                  data: CarbonThemeData.white,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: available,
                      child: CarbonFileUploader(
                        items: <CarbonFileUploaderItem>[
                          const CarbonFileUploaderItem(name: 'a.pdf'),
                          _invalidItem(CarbonFieldSize.md),
                        ],
                        child: const CarbonFileUploaderDropContainer(
                          label: 'Drop zone',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          for (final Finder box in <Finder>[
            _dropZone,
            _item.first,
            _item.last,
          ]) {
            final Rect rect = tester.getRect(box);
            expect(rect.width, expected);
            expect(
              direction == TextDirection.ltr ? rect.left : rect.right,
              direction == TextDirection.ltr ? 0 : available,
            );
          }
        }
      });
    }

    testWidgets('renders the title, description and the file list', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          CarbonFileUploader(
            labelTitle: 'Upload files',
            labelDescription: 'Max 5 files, 500kb each.',
            items: const <CarbonFileUploaderItem>[
              CarbonFileUploaderItem(
                name: 'a.pdf',
                status: CarbonFileStatus.complete,
              ),
              CarbonFileUploaderItem(name: 'b.pdf'),
            ],
            child: CarbonFileUploaderButton(label: 'Add', onPressed: () {}),
          ),
        ),
      );
      expect(find.text('Upload files'), findsOneWidget);
      expect(find.text('Max 5 files, 500kb each.'), findsOneWidget);
      expect(find.text('a.pdf'), findsOneWidget);
      expect(find.text('b.pdf'), findsOneWidget);
    });

    testWidgets('meets tap-target and label guidelines', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonFileUploader(
            labelTitle: 'Upload files',
            labelDescription: 'Max 5 files, 500kb each.',
            items: <CarbonFileUploaderItem>[
              CarbonFileUploaderItem(name: 'report.pdf', onDelete: () {}),
            ],
            child: CarbonFileUploaderButton(
              label: 'Add files',
              onPressed: () {},
            ),
          ),
        ),
      );
      // The md trigger button is 40px (`_button.scss` layout md) and the md
      // item row 40px (`_file-uploader.scss` `.cds--file__selected-file--md
      // { min-block-size: convert.to-rem(40px) }`), so the 48dp android
      // guideline is unattainable at the default size.
      // a11y-exception: https://github.com/carbon-design-system/carbon/blob/472442bb88ab79334bf413b51665615cb06d44bd/packages/styles/scss/components/file-uploader/_file-uploader.scss
      await expectA11y(tester, tapTargets: false);
      handle.dispose();
    });
  });

  group('keyboard (#231)', () {
    // Upstream: documentation/carbon-website/src/pages/components/
    // file-uploader/accessibility.mdx — "Both variants of the file uploader
    // provide buttons for uploading and removing files. The drop target
    // 'Drag and drop files here...' also provides conventional button
    // keyboard interaction (Tab to reach; Enter or Space to activate). Once
    // a file has been added, it can be removed by activating the delete
    // ('x') button after each file name."

    testWidgets('Enter and Space activate the focused trigger button', (
      WidgetTester tester,
    ) async {
      int opened = 0;
      await tester.pumpWidget(
        _host(
          CarbonFileUploaderButton(
            label: 'Add files',
            onPressed: () => opened++,
          ),
        ),
      );
      Focus.of(tester.element(find.text('Add files'))).requestFocus();
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(opened, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(opened, 2);
    });

    testWidgets('Tab reaches the remove button after the trigger; Enter '
        'and Space remove the file', (WidgetTester tester) async {
      int removed = 0;
      await tester.pumpWidget(
        _host(
          _tabTraversal(
            CarbonFileUploader(
              items: <CarbonFileUploaderItem>[
                CarbonFileUploaderItem(
                  name: 'report.pdf',
                  onDelete: () => removed++,
                ),
              ],
              child: CarbonFileUploaderButton(
                label: 'Add files',
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // First Tab stop: the trigger button.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
        Focus.of(tester.element(find.text('Add files'))).hasPrimaryFocus,
        isTrue,
      );

      // Second Tab stop: the item's remove ('x') button, with the ring.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(Focus.of(tester.element(_closeIcon)).hasPrimaryFocus, isTrue);
      expect(_ringAround(tester, _closeIcon).visible, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(removed, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(removed, 2);
    });

    for (final (String name, Widget control) in <(String, Widget)>[
      (
        'disabled drop zone',
        CarbonFileUploaderDropContainer(
          label: 'Drop zone',
          disabled: true,
          onPressed: () {},
        ),
      ),
      (
        'drop zone without a callback',
        const CarbonFileUploaderDropContainer(label: 'Drop zone'),
      ),
      (
        'remove control of a disabled row',
        CarbonFileUploaderItem(name: 'a.pdf', disabled: true, onDelete: () {}),
      ),
      (
        'remove control without a callback',
        const CarbonFileUploaderItem(name: 'a.pdf'),
      ),
    ]) {
      testWidgets('$name is not a focus stop', (WidgetTester tester) async {
        final FocusScopeNode scope = FocusScopeNode();
        addTearDown(scope.dispose);
        await tester.pumpWidget(
          _host(FocusScope(node: scope, autofocus: true, child: control)),
        );
        scope.nextFocus();
        await tester.pump();
        expect(scope.focusedChild, isNull);
        expect(
          tester
              .widgetList<CarbonFocusRing>(find.byType(CarbonFocusRing))
              .where((CarbonFocusRing ring) => ring.visible),
          isEmpty,
        );
      });
    }

    testWidgets('the drop zone and remove control report focus', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          CarbonFileUploader(
            items: <CarbonFileUploaderItem>[
              CarbonFileUploaderItem(name: 'a.pdf', onDelete: () {}),
            ],
            child: CarbonFileUploaderDropContainer(
              label: 'Drop zone',
              onPressed: () {},
            ),
          ),
        ),
      );
      for (final (String label, Finder child) in <(String, Finder)>[
        ('Drop zone', find.text('Drop zone')),
        (
          'Remove file',
          find.descendant(of: _item, matching: find.byType(CarbonIcon)),
        ),
      ]) {
        final Finder node = find.bySemanticsLabel(label);
        expect(
          tester.getSemantics(node),
          isSemantics(isFocusable: true, isFocused: false),
        );
        Focus.of(tester.element(child)).requestFocus();
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(node),
          isSemantics(isFocusable: true, isFocused: true),
        );
      }
      handle.dispose();
    });

    testWidgets('the drop zone is focusable; Enter and Space open the '
        'picker', (WidgetTester tester) async {
      int opened = 0;
      await tester.pumpWidget(
        _host(
          CarbonFileUploaderDropContainer(
            label: 'Drop zone',
            onPressed: () => opened++,
          ),
        ),
      );
      Focus.of(tester.element(find.text('Drop zone'))).requestFocus();
      await tester.pumpAndSettle();
      expect(_ringAround(tester, find.text('Drop zone')).visible, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(opened, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(opened, 2);
    });
  });

  group('goldens', () {
    testWidgets('file uploader across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'file_uploader',
        containsText: true,
        size: const Size(360, 470),
        directions: const <TextDirection>{TextDirection.ltr, TextDirection.rtl},
        builder: (BuildContext context) => const Align(
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(
            width: 320,
            child: CarbonFileUploader(
              labelTitle: 'Upload files',
              labelDescription: 'Max 5 files, 500kb each.',
              items: <CarbonFileUploaderItem>[
                CarbonFileUploaderItem(
                  name: 'quarter-report.pdf',
                  status: CarbonFileStatus.complete,
                ),
                CarbonFileUploaderItem(name: 'draft.pdf'),
                CarbonFileUploaderItem(
                  name: 'malware.exe',
                  invalid: true,
                  errorSubject: 'File type invalid',
                  errorBody: 'Only PDFs are allowed.',
                ),
              ],
              child: CarbonFileUploaderDropContainer(
                label: 'Drag and drop files here or click to upload',
              ),
            ),
          ),
        ),
      );
    });

    testWidgets('invalid xs item across themes', (WidgetTester tester) async {
      await expectThemeGoldens(
        tester,
        name: 'file_uploader_item_xs_invalid',
        containsText: true,
        size: const Size(320, 80),
        builder: (BuildContext context) => Align(
          child: SizedBox(width: 288, child: _invalidItem(CarbonFieldSize.xs)),
        ),
      );
    });

    for (final (String, CarbonFileUploaderItem Function(CarbonFieldSize)) entry
        in <(String, CarbonFileUploaderItem Function(CarbonFieldSize))>[
          (
            'uploading',
            (CarbonFieldSize size) => CarbonFileUploaderItem(
              name: 'draft.pdf',
              size: size,
              status: CarbonFileStatus.uploading,
            ),
          ),
          (
            'complete',
            (CarbonFieldSize size) => CarbonFileUploaderItem(
              name: 'quarter-report.pdf',
              size: size,
              status: CarbonFileStatus.complete,
            ),
          ),
          ('invalid', _invalidItem),
        ]) {
      final (
        String state,
        CarbonFileUploaderItem Function(CarbonFieldSize) item,
      ) = entry;
      testWidgets('$state items across sizes and themes', (
        WidgetTester tester,
      ) async {
        await expectThemeGoldens(
          tester,
          name: 'file_uploader_item_$state',
          containsText: true,
          size: Size(320, state == 'invalid' ? 380 : 190),
          builder: (BuildContext context) => Align(
            child: SizedBox(
              width: 288,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: CarbonSpacing.spacing03,
                children: <Widget>[
                  item(CarbonFieldSize.sm),
                  item(CarbonFieldSize.md),
                  item(CarbonFieldSize.lg),
                ],
              ),
            ),
          ),
          // The spinner never settles; every theme captures the same frame.
          pumpBeforeSnapshot: const Duration(milliseconds: 200),
        );
      });
    }
  });

  group('reading order', () {
    for (final TextDirection direction in TextDirection.values) {
      testWidgets(
        'title, trigger, then each file and its remove control, ${direction.name}',
        (tester) async {
          final SemanticsHandle handle = tester.ensureSemantics();
          await tester.pumpWidget(
            carbideSpecimenHost(
              direction: direction,
              child: SizedBox(
                width: 360,
                child: CarbonFileUploader(
                  labelTitle: 'Attachments',
                  labelDescription: 'PDF only',
                  items: <CarbonFileUploaderItem>[
                    CarbonFileUploaderItem(name: 'a.pdf', onDelete: () {}),
                    CarbonFileUploaderItem(
                      name: 'b.pdf',
                      invalid: true,
                      errorSubject: 'Too large',
                      errorBody: 'Choose a smaller file.',
                      onDelete: () {},
                    ),
                  ],
                  child: CarbonFileUploaderButton(onPressed: () {}),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(traversalLabels(tester), <String>[
            'Attachments',
            'PDF only',
            'Add file',
            'a.pdf',
            'Remove file',
            'b.pdf',
            'Remove file',
            'Too large',
            'Choose a smaller file.',
          ]);
          handle.dispose();
        },
      );
    }
  });
}
