// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/file-uploader/_file-uploader.scss
//   react/src/components/FileUploader/{FileUploader,FileUploaderButton,
//     FileUploaderDropContainer,FileUploaderItem,Filename}.tsx
//
// The file uploader family: a button (or dashed drop container) that opens the
// host's file picker, plus a list of selected-file rows showing per-file
// status (uploading / complete / edit-to-remove) and invalid errors. The
// picker and platform drag-and-drop are app-provided via callbacks; the
// widgets are pure presentation. Reuses Button (#43), Loading and the form
// primitives (#66).
//
// A truncated file name shows in full in a tooltip (#469), as
// FileUploaderItem.tsx `isEllipsisApplied` does at v11.123.0 (472442bb88ab).

import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../foundations/layout.dart';
import '../../foundations/typography.dart';
import '../../icons/carbon_icon.dart';
import '../../icons/carbon_icons.dart';
import '../../theme/carbon_layer.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';
import '../../utils/control_semantics.dart';
import '../../utils/control_state.dart';
import '../../utils/focus_ring.dart';
import '../../utils/truncation_observer.dart';
import '../button/carbon_button.dart';
import '../form/carbon_form.dart';
import '../loading/carbon_loading.dart';
import '../popover/carbon_popover.dart';
import '../tooltip/carbon_tooltip.dart';

/// The widest drop zone and file row (`max-inline-size: 320px`).
const double _maxWidth = 320;

/// The upload status of a [CarbonFileUploaderItem].
enum CarbonFileStatus {
  /// The file is uploading; shows a spinner.
  uploading,

  /// The file can be removed; shows a close control.
  edit,

  /// The upload finished; shows a checkmark.
  complete,
}

/// A button that opens the host's file picker.
///
/// The picker itself is app-provided: wire [onPressed] to your platform's
/// file-selection flow and feed the result back as [CarbonFileUploaderItem]s.
class CarbonFileUploaderButton extends StatelessWidget {
  /// Creates a file-uploader button.
  const CarbonFileUploaderButton({
    super.key,
    this.label = 'Add file',
    this.onPressed,
    this.kind = CarbonButtonKind.primary,
    this.size = CarbonButtonSize.md,
  });

  /// The button text.
  final String label;

  /// Opens the file picker; the button is disabled when null.
  final VoidCallback? onPressed;

  /// The button kind.
  final CarbonButtonKind kind;

  /// The button size.
  final CarbonButtonSize size;

  @override
  Widget build(BuildContext context) =>
      CarbonButton(label: label, onPressed: onPressed, kind: kind, size: size);
}

/// A dashed drag-and-drop zone that also opens the file picker on click.
///
/// Platform file drag-and-drop is app-provided: set [dragOver] from your drag
/// callbacks to show the highlight, and open the picker from [onPressed].
///
/// The zone fills the available width up to Carbon's 320px maximum. A parent
/// that forces a width, such as a stretched [Column], overrides that maximum.
class CarbonFileUploaderDropContainer extends StatefulWidget {
  /// Creates a drop container.
  const CarbonFileUploaderDropContainer({
    required this.label,
    super.key,
    this.onPressed,
    this.dragOver = false,
    this.disabled = false,
  });

  /// The instructional label, e.g. 'Drag and drop files here or click'.
  final String label;

  /// Opens the file picker.
  ///
  /// When null or [disabled], the zone cannot be activated or focused.
  final VoidCallback? onPressed;

  /// Whether a file is currently dragged over (drives the focus highlight).
  final bool dragOver;

  /// Whether the container is disabled.
  final bool disabled;

  /// The minimum drop-container height (`block-size: 6rem`).
  ///
  /// The zone grows when its label needs more room, such as with large text.
  static const double height = 96;

  @override
  State<CarbonFileUploaderDropContainer> createState() =>
      _CarbonFileUploaderDropContainerState();
}

class _CarbonFileUploaderDropContainerState
    extends State<CarbonFileUploaderDropContainer> {
  bool _focused = false;
  bool _hovered = false;
  bool _pressed = false;

  VoidCallback? get _action => widget.disabled ? null : widget.onPressed;

  @override
  void didUpdateWidget(CarbonFileUploaderDropContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Disabling during a press cancels the tap while this widget rebuilds, when
    // `setState` is not allowed. Ending the press here makes that a no-op.
    if (_action == null) _pressed = false;
  }

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final VoidCallback? action = _action;
    final bool enabled = action != null;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxWidth),
      child: CarbonControlSemantics(
        state: CarbonControlState.resolve(hasCallback: enabled),
        button: true,
        label: widget.label,
        readOnlyHint: '',
        onActivate: action,
        builder: (FocusNode focusNode) => ExcludeSemantics(
          child: MouseRegion(
            cursor: _cursor(action, disabled: widget.disabled),
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: action,
              onTapDown: enabled ? (_) => _setPressed(true) : null,
              onTapUp: enabled ? (_) => _setPressed(false) : null,
              onTapCancel: enabled ? () => _setPressed(false) : null,
              child: Focus(
                focusNode: focusNode,
                canRequestFocus: enabled,
                onKeyEvent: (_, KeyEvent event) =>
                    _activateOnKey(event, action),
                onFocusChange: (bool f) => setState(() => _focused = f),
                child: _DropZone(
                  label: widget.label,
                  disabled: widget.disabled,
                  active: enabled && (_hovered || _focused),
                  pressed: enabled && _pressed,
                  dragOver: widget.dragOver && !widget.disabled,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The cursor over a control that runs [action].
MouseCursor _cursor(VoidCallback? action, {required bool disabled}) {
  if (disabled) return SystemMouseCursors.forbidden;
  return action == null ? SystemMouseCursors.basic : SystemMouseCursors.click;
}

/// Runs [action] when [event] presses Enter or Space.
KeyEventResult _activateOnKey(KeyEvent event, VoidCallback? action) {
  if (action == null ||
      event is! KeyDownEvent ||
      (event.logicalKey != LogicalKeyboardKey.enter &&
          event.logicalKey != LogicalKeyboardKey.space)) {
    return KeyEventResult.ignored;
  }
  action();
  return KeyEventResult.handled;
}

/// The painted drop zone (`.cds--file__drop-container.cds--file-browse-btn`).
class _DropZone extends StatelessWidget {
  const _DropZone({
    required this.label,
    required this.disabled,
    required this.active,
    required this.pressed,
    required this.dragOver,
  });

  final String label;
  final bool disabled;

  /// Whether the zone is hovered or focused.
  final bool active;
  final bool pressed;
  final bool dragOver;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final Color color = disabled
        ? theme.textDisabled
        : pressed
        ? theme.textPrimary
        : theme.linkPrimary;

    // Hover, focus and drag-over all draw `outline: 2px solid $focus;
    // outline-offset: -2px`. Hover, focus and press underline the label.
    return CarbonFocusRing(
      visible: active || dragOver,
      child: CustomPaint(
        // `border: 1px dashed` — Flutter has no dashed border, so it is
        // stroked by hand.
        painter: _DashedBorderPainter(
          color: disabled ? theme.buttonDisabled : theme.borderStrong01,
        ),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(
            minHeight: CarbonFileUploaderDropContainer.height,
          ),
          padding: const EdgeInsets.all(CarbonSpacing.spacing05),
          child: Text(
            label,
            style: CarbonTypeStyles.bodyCompact01.copyWith(
              color: color,
              decoration: active || pressed ? TextDecoration.underline : null,
              decorationColor: color,
            ),
          ),
        ),
      ),
    );
  }
}

/// Strokes a 1px dashed rectangle around the drop container.
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color});

  final Color color;

  static const double _dash = 4;
  static const double _gap = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    // Inset by half the stroke so the dashes sit inside the bounds.
    final Path path = Path()
      ..addRect(Rect.fromLTWH(0.5, 0.5, size.width - 1, size.height - 1));
    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + _dash), paint);
        distance += _dash + _gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color;
}

/// The invalid-row spacing Carbon derives from the row height
/// (`_file-uploader.scss`, v11.123.0).
extension _FileRowSpacing on CarbonFieldSize {
  /// The gap between the filename row and the error message, and the block
  /// padding around both: 0, 4, 8 and 12px from `xs` to `lg`.
  ///
  /// `$-file-row-gap: clamp(0px, (height - $spacing-06) / 2, $spacing-04)`.
  double get rowGap => ((height - CarbonSpacing.spacing06) / 2).clamp(
    0,
    CarbonSpacing.spacing04,
  );

  /// The padding between the error message and its 1px divider: 3, 7, 11 and
  /// 16px from `xs` to `lg`.
  ///
  /// `max((height - $spacing-05) / 2 - 1px, height - $spacing-07)`.
  double get requirementPaddingTop => math.max(
    (height - CarbonSpacing.spacing05) / 2 - 1,
    height - CarbonSpacing.spacing07,
  );

  /// The padding below the error message: 4px at `xs`, otherwise 0.
  ///
  /// `max(0px, ($spacing-07 - height) / 2)`.
  double get requirementPaddingBottom =>
      math.max(0, (CarbonSpacing.spacing07 - height) / 2);
}

/// A selected-file row: the filename, a status icon, and (when [invalid]) an
/// error message.
///
/// The row fills the available width up to Carbon's 320px maximum. A parent
/// that forces a width, such as a stretched [Column], overrides that maximum.
///
/// A name too long for the row ends in an ellipsis. It then becomes a Tab stop,
/// and hovering or focusing it shows the full name in a tooltip placed by
/// [align] and [autoAlign]. Escape hides the tooltip. A name that fits has
/// neither. The tooltip needs an [Overlay] ancestor, such as the one in a
/// [Navigator].
///
/// ```dart
/// CarbonFileUploaderItem(
///   name: 'report.exe',
///   size: CarbonFieldSize.sm,
///   invalid: true,
///   errorSubject: 'File type not supported',
///   errorBody: 'Choose a PDF file.',
///   onDelete: removeFile,
/// )
/// ```
class CarbonFileUploaderItem extends StatefulWidget {
  /// Creates a selected-file row.
  const CarbonFileUploaderItem({
    required this.name,
    super.key,
    this.status = CarbonFileStatus.edit,
    this.size = CarbonFieldSize.md,
    this.invalid = false,
    this.errorSubject,
    this.errorBody,
    this.onDelete,
    this.disabled = false,
    this.align = CarbonPopoverAlignment.bottom,
    this.autoAlign = false,
  });

  /// The file name.
  final String name;

  /// The upload status.
  final CarbonFileStatus status;

  /// The minimum row height: 24, 32, 40 or 48px from [CarbonFieldSize.xs] to
  /// [CarbonFieldSize.lg].
  ///
  /// The row grows with scaled text. When [invalid], the spacing around the
  /// error message follows this size too. Defaults to [CarbonFieldSize.md],
  /// like Carbide's other fields; Carbon's own default is `lg`. The remove
  /// control is 24px at every size, below the 48px touch-target guideline.
  final CarbonFieldSize size;

  /// Whether the file failed validation.
  final bool invalid;

  /// The error title shown when [invalid].
  final String? errorSubject;

  /// The error detail shown when [invalid].
  final String? errorBody;

  /// Removes the file (shown for [CarbonFileStatus.edit]).
  ///
  /// When null or [disabled], the remove control cannot be focused.
  final VoidCallback? onDelete;

  /// Whether the row is disabled.
  ///
  /// A truncated [name] keeps its tooltip and its Tab stop.
  final bool disabled;

  /// Where the tooltip of a truncated [name] sits relative to the name.
  final CarbonPopoverAlignment align;

  /// Whether that tooltip flips and clamps within the available viewport.
  ///
  /// Defaults to false, as in Carbon v11.
  final bool autoAlign;

  @override
  State<CarbonFileUploaderItem> createState() => _CarbonFileUploaderItemState();
}

class _CarbonFileUploaderItemState extends State<CarbonFileUploaderItem> {
  /// Keeps the row's state, and with it the focused control, when [build]
  /// nests the row differently because `invalid` changed.
  final GlobalKey _rowKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final CarbonLayerTokens layer = CarbonLayer.of(context);
    final Color text = widget.disabled ? theme.textDisabled : theme.textPrimary;

    final Widget row = ConstrainedBox(
      key: _rowKey,
      // `min-block-size: layout.size('height')`. An invalid row reaches it
      // with its block padding around `grid-template-rows: minmax(24px, auto)`.
      constraints: BoxConstraints(
        minHeight: widget.invalid
            ? CarbonSpacing.spacing06
            : widget.size.height,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Padding(
              // Upstream caps the name at 280px of a 320px row, which leaves
              // 4px before the 36px status cell for the focus outline.
              padding: const EdgeInsetsDirectional.only(
                start: CarbonSpacing.spacing05,
                end: CarbonSpacing.spacing02,
              ),
              child: _FileName(
                name: widget.name,
                color: text,
                align: widget.align,
                autoAlign: widget.autoAlign,
              ),
            ),
          ),
          _StateContainer(
            status: widget.status,
            invalid: widget.invalid,
            disabled: widget.disabled,
            onDelete: widget.onDelete,
          ),
        ],
      ),
    );

    final Widget content = widget.invalid
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              row,
              if (widget.errorSubject != null || widget.errorBody != null)
                _ErrorRequirement(
                  size: widget.size,
                  subject: widget.errorSubject,
                  body: widget.errorBody,
                ),
            ],
          )
        : row;

    final Widget box = DecoratedBox(
      decoration: BoxDecoration(
        color: layer.layer,
        // `focus-outline('invalid')` — a 1px support-error outline.
        border: widget.invalid ? Border.all(color: theme.supportError) : null,
      ),
      child: widget.invalid
          ? Padding(
              padding: EdgeInsets.symmetric(vertical: widget.size.rowGap),
              child: content,
            )
          : content,
    );

    // A container so the row is one group, with explicit children so the
    // filename and the remove control stay separately discoverable.
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxWidth),
      child: Semantics(container: true, explicitChildNodes: true, child: box),
    );
  }
}

/// The file name, which gains a tooltip and a Tab stop while it is truncated.
class _FileName extends StatefulWidget {
  const _FileName({
    required this.name,
    required this.color,
    required this.align,
    required this.autoAlign,
  });

  final String name;
  final Color color;
  final CarbonPopoverAlignment align;
  final bool autoAlign;

  @override
  State<_FileName> createState() => _FileNameState();
}

class _FileNameState extends State<_FileName> {
  bool _truncated = false;

  @override
  Widget build(BuildContext context) {
    final Widget text = Text(
      widget.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
      style: CarbonTypeStyles.bodyCompact01.copyWith(color: widget.color),
    );
    return CarbonTruncationObserver(
      onChanged: (bool value) => setState(() => _truncated = value),
      child: _truncated
          ? CarbonTooltip(
              label: widget.name,
              align: widget.align,
              autoAlign: widget.autoAlign,
              // The text already carries the full name.
              excludeFromSemantics: true,
              child: _FileNameTrigger(child: text),
            )
          : text,
    );
  }
}

/// The focusable name (`.cds--file-filename-button`).
///
/// Upstream uses a button with no action. This one has no button role, so
/// assistive technology does not offer an activation that does nothing.
class _FileNameTrigger extends StatefulWidget {
  const _FileNameTrigger({required this.child});

  final Widget child;

  @override
  State<_FileNameTrigger> createState() => _FileNameTriggerState();
}

class _FileNameTriggerState extends State<_FileNameTrigger> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    child: Focus(
      onFocusChange: (bool focused) => setState(() => _focused = focused),
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: <Widget>[
          widget.child,
          // `:focus { outline: revert }` draws outside the text, so the ring
          // must not cover the first and last glyphs.
          if (_focused)
            const Positioned.fill(
              left: -2,
              top: -2,
              right: -2,
              bottom: -2,
              child: IgnorePointer(
                child: CarbonFocusRing(visible: true, child: SizedBox.expand()),
              ),
            ),
        ],
      ),
    ),
  );
}

/// The trailing status cell: spinner, checkmark, or remove control, with a
/// leading warning icon when the row is invalid.
class _StateContainer extends StatelessWidget {
  const _StateContainer({
    required this.status,
    required this.invalid,
    required this.disabled,
    required this.onDelete,
  });

  final CarbonFileStatus status;
  final bool invalid;
  final bool disabled;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);

    return Padding(
      // `padding-inline-end: 12px`; `min-inline-size: 1.5rem`.
      padding: const EdgeInsetsDirectional.only(end: 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 24),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (invalid) ...<Widget>[
              CarbonIcon(CarbonIcons.warningFilled, color: theme.supportError),
              const SizedBox(width: CarbonSpacing.spacing03),
            ],
            switch (status) {
              CarbonFileStatus.uploading => const CarbonLoading(
                small: true,
                description: 'Uploading',
              ),
              CarbonFileStatus.complete => CarbonIcon(
                CarbonIcons.checkmarkFilled,
                size: 16,
                color: theme.interactive,
              ),
              CarbonFileStatus.edit => _DeleteButton(
                disabled: disabled,
                onDelete: onDelete,
              ),
            },
          ],
        ),
      ),
    );
  }
}

/// The close (remove) control for an editable item.
class _DeleteButton extends StatefulWidget {
  const _DeleteButton({required this.disabled, required this.onDelete});

  final bool disabled;
  final VoidCallback? onDelete;

  @override
  State<_DeleteButton> createState() => _DeleteButtonState();
}

class _DeleteButtonState extends State<_DeleteButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final bool disabled = widget.disabled;
    final VoidCallback? action = disabled ? null : widget.onDelete;

    return CarbonControlSemantics(
      state: CarbonControlState.resolve(hasCallback: action != null),
      button: true,
      label: 'Remove file',
      readOnlyHint: '',
      onActivate: action,
      builder: (FocusNode focusNode) => ExcludeSemantics(
        child: MouseRegion(
          cursor: _cursor(action, disabled: disabled),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: action,
            child: Focus(
              focusNode: focusNode,
              canRequestFocus: action != null,
              onKeyEvent: (_, KeyEvent event) => _activateOnKey(event, action),
              onFocusChange: (bool f) => setState(() => _focused = f),
              child: CarbonFocusRing(
                visible: action != null && _focused,
                child: SizedBox.square(
                  dimension: CarbonSpacing.spacing06,
                  child: Center(
                    child: CarbonIcon(
                      CarbonIcons.close,
                      color: disabled ? theme.iconDisabled : theme.iconPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The invalid-item error block: a top divider then the error subject/body.
class _ErrorRequirement extends StatelessWidget {
  const _ErrorRequirement({
    required this.size,
    required this.subject,
    required this.body,
  });

  final CarbonFieldSize size;
  final String? subject;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final CarbonLayerTokens layer = CarbonLayer.of(context);

    return Container(
      margin: EdgeInsets.only(top: size.rowGap),
      padding: EdgeInsets.fromLTRB(
        CarbonSpacing.spacing05,
        size.requirementPaddingTop,
        CarbonSpacing.spacing05,
        size.requirementPaddingBottom,
      ),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: layer.borderSubtle)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (subject != null)
            Text(
              subject!,
              style: CarbonTypeStyles.helperText01.copyWith(
                color: theme.textError,
              ),
            ),
          if (body != null)
            Text(
              body!,
              style: CarbonTypeStyles.helperText01.copyWith(
                color: theme.textPrimary,
              ),
            ),
        ],
      ),
    );
  }
}

/// The labelled file-uploader container: an optional title and description, the
/// upload control ([CarbonFileUploaderButton] or
/// [CarbonFileUploaderDropContainer]), and the list of selected files.
///
/// This is a presentation container. The application owns file selection,
/// platform drag-and-drop events, validation, transport, cancellation, retries
/// and stable file identifiers. Supply each row's [CarbonFileUploaderItem.status],
/// invalid/error information and removal callback as that application state
/// changes. [CarbonFileStatus.edit] represents a removable selected file;
/// uploading shows a spinner and complete shows a checkmark. Errors use the
/// item's invalid flag, rather than a separate status enum value.
///
/// This widget neither reads files nor sends network requests. Client-side
/// type/size checks improve feedback; a receiving service must independently
/// validate uploads. The container's [disabled] flag styles its labels; callers
/// also disable their supplied selection control and item actions.
/// See the [integration recipes](https://github.com/sunderee/carbide/blob/master/docs/patterns/file-upload.md).
class CarbonFileUploader extends StatelessWidget {
  /// Creates a file uploader.
  const CarbonFileUploader({
    super.key,
    this.labelTitle,
    this.labelDescription,
    this.child,
    this.items = const <CarbonFileUploaderItem>[],
    this.disabled = false,
  });

  /// The bold heading above the control.
  final String? labelTitle;

  /// The secondary description below the heading.
  final String? labelDescription;

  /// The upload control.
  final Widget? child;

  /// The selected-file rows.
  final List<CarbonFileUploaderItem> items;

  /// Whether the whole uploader is disabled (affects the labels).
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (labelTitle != null)
          Padding(
            padding: const EdgeInsets.only(bottom: CarbonSpacing.spacing03),
            child: Text(
              labelTitle!,
              style: CarbonTypeStyles.headingCompact01.copyWith(
                color: disabled ? theme.textDisabled : theme.textPrimary,
              ),
            ),
          ),
        if (labelDescription != null)
          Padding(
            padding: const EdgeInsets.only(bottom: CarbonSpacing.spacing05),
            child: Text(
              labelDescription!,
              style: CarbonTypeStyles.bodyCompact01.copyWith(
                color: disabled ? theme.textDisabled : theme.textSecondary,
              ),
            ),
          ),
        ?child,
        if (items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: CarbonSpacing.spacing05),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (int i = 0; i < items.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: CarbonSpacing.spacing03),
                  items[i],
                ],
              ],
            ),
          ),
      ],
    );
  }
}
