// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/text-area/_text-area.scss
//   styles/scss/components/fluid-text-area/_fluid-text-area.scss
//   react/src/components/TextArea/TextArea.tsx

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../foundations/layout.dart';
import '../../foundations/typography.dart';
import '../../theme/carbon_layer.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';
import '../../utils/control_state.dart';
import '../../utils/focus_ring.dart';
import '../../utils/native_text_composition.dart';
import '../../utils/owned_listenable.dart';
import '../form/carbon_form.dart';
import '../form/field_status_icon.dart';
import '../form/field_validation.dart';
import 'text_area_limit.dart';

/// The unit used by the text-area input limit and counter.
enum CarbonCounterMode {
  /// Counts user-perceived characters (Unicode grapheme clusters).
  character,

  /// Counts whitespace-separated words.
  word,
}

/// A Carbon multi-line text area.
///
/// A growing field (min-height 40px, 11px/16px padding) on `field` with a
/// `border-strong` bottom border, per `_text-area.scss`. Supports the full
/// state matrix plus an optional character/word counter ([enableCounter])
/// shown beside the label, and the [fluid] layout (label inside the box).
/// Disabled takes precedence over read-only, and either hides the invalid
/// and warning feedback in favor of [helperText] (Carbon v11.123.0).
///
/// The default treatment draws the status icon 12px from the top and 16px
/// from the inline end: `WarningFilled` in `support-error` when [invalid],
/// `WarningAltFilled` in `support-warning` when [warn]. Text wraps before
/// the icon, and an [aiLabel] moves to `spacing-08` to make room for it.
/// The fluid treatment draws no icon, as upstream.
///
/// ```dart
/// CarbonTextArea(
///   labelText: 'Description',
///   invalid: description.isEmpty,
///   invalidText: 'A description is required',
/// )
/// ```
class CarbonTextArea extends StatefulWidget {
  /// Creates a text area.
  const CarbonTextArea({
    super.key,
    required this.labelText,
    this.controller,
    this.initialValue,
    this.onChanged,
    this.placeholder,
    this.helperText,
    this.rows = 4,
    this.disabled = false,
    this.readOnly = false,
    this.invalid = false,
    this.invalidText,
    this.warn = false,
    this.warnText,
    this.hideLabel = false,
    this.fluid = false,
    this.enableCounter = false,
    this.maxCount,
    this.counterMode = CarbonCounterMode.character,
    this.wordCountHint,
    this.aiLabel,
    this.aiRevert = false,
    this.focusNode,
    this.autofocus = false,
  }) : assert(
         controller == null || initialValue == null,
         'provide controller or initialValue, not both',
       ),
       assert(
         !enableCounter || maxCount != null,
         'enableCounter requires maxCount',
       ),
       assert(
         maxCount == null || maxCount >= 0,
         'maxCount must be non-negative',
       );

  /// The field label.
  final String labelText;

  /// A caller-owned controller, rebound when this property changes.
  ///
  /// Removing it creates an internal controller seeded with its text, selection,
  /// and composing range. Caller-owned controllers are never disposed here.
  final TextEditingController? controller;

  /// The initial text.
  final String? initialValue;

  /// Called when the text changes.
  final ValueChanged<String>? onChanged;

  /// Placeholder shown when empty.
  final String? placeholder;

  /// Helper text, replaced by the invalid or warning message while the field
  /// is editable.
  final String? helperText;

  /// The minimum visible rows.
  final int rows;

  /// Whether disabled. Takes precedence over [readOnly].
  final bool disabled;

  /// Whether read-only.
  final bool readOnly;

  /// Whether invalid.
  final bool invalid;

  /// The error message.
  final String? invalidText;

  /// Whether in warning.
  final bool warn;

  /// The warning message.
  final String? warnText;

  /// Visually hides the label.
  final bool hideLabel;

  /// Uses the fluid treatment (label inside the box).
  final bool fluid;

  /// Shows the character/word counter beside the label.
  final bool enableCounter;

  /// Limits committed user input, even when [enableCounter] is false.
  ///
  /// Must be non-negative, or null for unlimited input. Required when
  /// [enableCounter] is true. [CarbonCounterMode.character] counts Unicode
  /// grapheme clusters: emoji, flags, ZWJ sequences and combining accents each
  /// count as one user-perceived character. [CarbonCounterMode.word] counts
  /// whitespace-separated words. Pasted content is truncated to fit while
  /// preserving surrounding text and whole graphemes/words.
  ///
  /// Active IME composition may temporarily exceed the limit; it is enforced
  /// when composition commits. The counter always reflects the actual text.
  /// Initial and programmatic controller values are not rewritten, including
  /// when this limit decreases. The next committed user edit enforces the new
  /// limit, truncating the whole value if surrounding text alone exceeds it.
  final int? maxCount;

  /// The unit used by both [maxCount] and the optional counter.
  ///
  /// Character capacity is exposed as semantic max/current lengths. Word
  /// capacity is announced in the field hint instead of a character limit;
  /// localize that hint with [wordCountHint].
  final CarbonCounterMode counterMode;

  /// Builds the localized semantic hint that announces the word count.
  ///
  /// Receives the current word count and [maxCount], and defaults to English:
  /// "3 of 50 words". Used only when [counterMode] is
  /// [CarbonCounterMode.word] and [maxCount] is set, whether or not
  /// [enableCounter] shows the visible counter. Character limits need no hint
  /// because the platform localizes their semantic lengths. The count can
  /// exceed [maxCount] during IME composition or after a programmatic edit.
  ///
  /// ```dart
  /// CarbonTextArea(
  ///   labelText: 'Beschreibung',
  ///   counterMode: CarbonCounterMode.word,
  ///   maxCount: 50,
  ///   wordCountHint: (int count, int maxCount) =>
  ///       '$count von $maxCount Wörtern',
  /// )
  /// ```
  final String Function(int count, int maxCount)? wordCountHint;

  /// An optional AI presence decorator (a `CarbonAILabel`), anchored to the
  /// area's top end per upstream's `decorator` prop; adds the AI aura.
  final Widget? aiLabel;

  /// Suppresses the aura while the AI label shows its revert control.
  final bool aiRevert;

  /// A caller-owned focus node, rebound when this property changes.
  ///
  /// Current focus transfers to the replacement when it can request focus.
  /// Removing it creates an internal node. Caller-owned nodes are never disposed
  /// here.
  final FocusNode? focusNode;

  /// Whether to request focus when first built.
  final bool autofocus;

  /// The minimum box height (`min-block-size: 40px`).
  static const double minHeight = 40;

  @override
  State<CarbonTextArea> createState() => _CarbonTextAreaState();
}

class _CarbonTextAreaState extends State<CarbonTextArea> {
  /// The effective fluid flag: the widget's own, or an enclosing
  /// [CarbonFluidForm] scope.
  bool get _fluid => widget.fluid || CarbonFluidForm.of(context);

  late final OwnedTextEditingController _controllerOwner;
  late final OwnedFocusNode _focusOwner;
  late final TextAreaLimitFormatter _limit;
  late final NativeTextComposition _nativeComposition;
  final GlobalKey<EditableTextState> _editableKey =
      GlobalKey<EditableTextState>();

  TextEditingController get _controller => _controllerOwner.value;
  FocusNode get _focus => _focusOwner.value;

  @override
  void initState() {
    super.initState();
    _controllerOwner = OwnedTextEditingController(
      external: widget.controller,
      initialText: widget.initialValue,
      onChanged: _onChange,
    );
    _focusOwner = OwnedFocusNode(
      external: widget.focusNode,
      onChanged: _onFocusChange,
    );
    _nativeComposition = NativeTextComposition(
      isFocused: () => _focus.hasFocus,
      onCommit: _commitComposition,
    );
    _limit = TextAreaLimitFormatter(
      maxCount: widget.maxCount,
      words: widget.counterMode == CarbonCounterMode.word,
      resolveComposition: _nativeComposition.resolve,
    );
  }

  @override
  void didUpdateWidget(CarbonTextArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    _limit
      ..maxCount = widget.maxCount
      ..words = widget.counterMode == CarbonCounterMode.word;
    _controllerOwner.update(widget.controller);
    _focusOwner.update(widget.focusNode);
  }

  @override
  void dispose() {
    _nativeComposition.dispose();
    _controllerOwner.dispose();
    _focusOwner.dispose();
    super.dispose();
  }

  void _onChange() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onFocusChange() {
    _onChange();
    if (!_focus.hasFocus && !_controller.value.composing.isCollapsed) {
      final String composingText = _controller.text;
      // EditableText may clear composing metadata while closing its input
      // connection. Finish the known composition after that focus transition.
      scheduleMicrotask(() {
        if (mounted && !_focus.hasFocus) {
          _commitComposition(composingText);
        }
      });
    }
  }

  void _commitComposition([String? expectedText]) {
    if (mounted &&
        !widget.disabled &&
        !widget.readOnly &&
        (expectedText == null || expectedText == _controller.text)) {
      _editableKey.currentState?.userUpdateTextEditingValue(
        _limit.commit(_controller.value),
        SelectionChangedCause.keyboard,
      );
    }
  }

  int get _count => countTextAreaText(
    _controller.text,
    words: widget.counterMode == CarbonCounterMode.word,
  );

  /// The word-capacity hint, or null when the limit is not in words.
  String? get _wordCountHint {
    final int? maxCount = widget.maxCount;
    if (widget.counterMode != CarbonCounterMode.word || maxCount == null) {
      return null;
    }
    return widget.wordCountHint?.call(_count, maxCount) ??
        '$_count of $maxCount words';
  }

  CarbonControlState get _state => CarbonControlState.resolve(
    hasCallback: true,
    disabled: widget.disabled,
    readOnly: widget.readOnly,
  );

  /// The editor's inline-end padding, reserving room for the status icon.
  ///
  /// Beside an AI label this is upstream's `padding-inline-end: $spacing-10`.
  /// Upstream reserves nothing for the icon alone, so text runs under it;
  /// `spacing-08` keeps the 16px icon at its 16px inset with an 8px gap.
  double _endInset({required bool showsIcon}) => !showsIcon
      ? CarbonField.paddingInline
      : widget.aiLabel == null
      ? CarbonSpacing.spacing08
      : CarbonSpacing.spacing10;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final CarbonLayerTokens layer = CarbonLayer.of(context);
    final CarbonControlState state = _state;
    final CarbonFieldStatus status = state.fieldStatus(
      invalid: widget.invalid,
      warn: widget.warn,
    );
    final bool enabled = state.canActivate;
    final bool invalid = status == CarbonFieldStatus.invalid;
    final bool fluid = _fluid;
    // Upstream draws the icon only on the default treatment
    // (`normalizedInvalid && !isFluid`, TextArea.tsx).
    final bool showsIcon = !fluid && status != CarbonFieldStatus.none;

    final TextStyle style = CarbonTypeStyles.bodyCompact01.copyWith(
      color: widget.disabled ? theme.textDisabled : theme.textPrimary,
    );
    final Widget editable = MergeSemantics(
      child: Semantics(
        label: widget.labelText,
        enabled: !widget.disabled,
        maxValueLength: widget.counterMode == CarbonCounterMode.character
            ? widget.maxCount
            : null,
        currentValueLength: _controller.text.characters.length,
        hint: _wordCountHint,
        child: Stack(
          children: <Widget>[
            if (widget.placeholder != null && _controller.text.isEmpty)
              ExcludeSemantics(
                child: IgnorePointer(
                  child: Text(
                    widget.placeholder!,
                    style: style.copyWith(color: theme.textPlaceholder),
                  ),
                ),
              ),
            EditableText(
              key: _editableKey,
              controller: _controller,
              focusNode: _focus,
              selectAllOnFocus: _focusOwner.selectAllOnFocus,
              readOnly: !enabled,
              autofocus: widget.autofocus,
              onChanged: widget.onChanged,
              inputFormatters: <TextInputFormatter>[_limit],
              style: style,
              cursorColor: theme.focus,
              backgroundCursorColor: theme.textPlaceholder,
              selectionColor: theme.focus.withValues(alpha: 0.2),
              cursorWidth: 1,
              maxLines: null,
              minLines: widget.rows,
            ),
          ],
        ),
      ),
    );

    // The AI treatment: aura gradient + ai-border-strong bottom border.
    final bool ai =
        widget.aiLabel != null && !widget.aiRevert && !state.isReadOnly;

    Widget box = DecoratedBox(
      decoration: BoxDecoration(
        color: state.isReadOnly ? const Color(0x00000000) : layer.field,
        gradient: ai ? CarbonField.aiFieldGradient(theme) : null,
        border: Border(
          bottom: BorderSide(
            color: state.isDisabled
                ? const Color(0x00000000)
                : state.isReadOnly
                ? layer.borderSubtle
                : ai
                ? theme.aiBorderStrong
                : theme.borderStrong01,
          ),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: CarbonTextArea.minHeight),
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: CarbonField.paddingInline,
            end: _endInset(showsIcon: showsIcon),
            top: 11,
            bottom: 11,
          ),
          child: fluid
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // The label sits inside the box for the fluid treatment.
                    _LabelRow(
                      label: widget.hideLabel ? null : widget.labelText,
                      disabled: widget.disabled,
                      counter: widget.enableCounter
                          ? '$_count/${widget.maxCount}'
                          : null,
                    ),
                    editable,
                  ],
                )
              : editable,
        ),
      ),
    );
    // The Stack is unconditional and the icon comes last, so toggling the
    // validation never remounts the editor or the AI label.
    box = Stack(
      children: <Widget>[
        box,
        // inset-block-start: 12px, inset-inline-end: 16px, or 40px beside
        // the status icon (`_text-area.scss` --decorator placement).
        if (widget.aiLabel case final Widget aiLabel)
          PositionedDirectional(
            top: CarbonSpacing.spacing04,
            end: showsIcon ? CarbonSpacing.spacing08 : CarbonSpacing.spacing05,
            child: aiLabel,
          ),
        // inset-block-start: $spacing-04, inset-inline-end: the field's
        // padding-inline (`.cds--text-area__invalid-icon`).
        if (showsIcon)
          PositionedDirectional(
            top: CarbonSpacing.spacing04,
            end: CarbonField.paddingInline,
            child: CarbonFieldStatusIcon(status),
          ),
      ],
    );
    // Keep the editor's ancestors stable when focus or validation changes;
    // replacing this wrapper would remount EditableText and close its input.
    box = CarbonFocusRing(
      visible: _focus.hasFocus,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: invalid && !_focus.hasFocus
              ? Border.all(color: theme.supportError, width: 2)
              : null,
        ),
        child: box,
      ),
    );

    final Widget message = CarbonFieldMessage(
      status: status,
      invalidText: widget.invalidText,
      warnText: widget.warnText,
      helperText: widget.helperText,
      disabled: state.isDisabled,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!fluid && (!widget.hideLabel || widget.enableCounter))
          _LabelRow(
            label: widget.hideLabel ? null : widget.labelText,
            disabled: widget.disabled,
            counter: widget.enableCounter ? '$_count/${widget.maxCount}' : null,
          ),
        box,
        message,
      ],
    );
  }
}

/// The label row: the label on the start and the optional counter at the end.
class _LabelRow extends StatelessWidget {
  const _LabelRow({
    required this.label,
    required this.disabled,
    required this.counter,
  });

  final String? label;
  final bool disabled;
  final String? counter;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: CarbonSpacing.spacing03),
      child: Row(
        children: <Widget>[
          if (label != null)
            ExcludeSemantics(
              child: Text(
                label!,
                style: CarbonTypeStyles.label01.copyWith(
                  color: disabled ? theme.textDisabled : theme.textSecondary,
                ),
              ),
            ),
          const Spacer(),
          if (counter != null)
            Text(
              counter!,
              style: CarbonTypeStyles.label01.copyWith(
                color: disabled ? theme.textDisabled : theme.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}
