// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/text-input/_text-input.scss
//   styles/scss/components/fluid-text-input/_fluid-text-input.scss
//   react/src/components/{TextInput,PasswordInput}
//
// Built on `EditableText` (Flutter's base text editor) — no Material — with
// the Carbon field chrome from CarbonField (#66).

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../foundations/layout.dart';
import '../../foundations/typography.dart';
import '../../icons/carbon_icon.dart';
import '../../icons/carbon_icons.dart';
import '../../theme/carbon_layer.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';
import '../../utils/control_state.dart';
import '../../utils/focus_ring.dart';
import '../../utils/interaction.dart';
import '../../utils/owned_listenable.dart';
import '../form/carbon_form.dart';
import '../form/field_status_icon.dart';
import '../form/field_validation.dart';

/// A Carbon text input.
///
/// ```dart
/// CarbonTextInput(labelText: 'Email', placeholder: 'you@example.com');
/// ```
///
/// Renders the [CarbonField] chrome (sized `field` background, `border-strong`
/// bottom border, focus ring, status icon) around an `EditableText`. Supports
/// the full state matrix — disabled, read-only, invalid, warning — plus the
/// [inline] (label beside the field) and [fluid] (label inside the field)
/// layouts. Disabled takes precedence over read-only, and either hides the
/// invalid and warning feedback in favor of [helperText].
class CarbonTextInput extends StatefulWidget {
  /// Creates a text input.
  const CarbonTextInput({
    super.key,
    required this.labelText,
    this.controller,
    this.initialValue,
    this.onChanged,
    this.placeholder,
    this.helperText,
    this.size = CarbonFieldSize.md,
    this.disabled = false,
    this.readOnly = false,
    this.invalid = false,
    this.invalidText,
    this.warn = false,
    this.warnText,
    this.hideLabel = false,
    this.inline = false,
    this.fluid = false,
    this.obscureText = false,
    this.keyboardType,
    this.trailing,
    this.aiLabel,
    this.aiRevert = false,
    this.focusNode,
    this.autofocus = false,
  }) : assert(
         controller == null || initialValue == null,
         'provide controller or initialValue, not both',
       ),
       assert(!(inline && fluid), 'inline and fluid are mutually exclusive');

  /// The field label.
  final String labelText;

  /// A caller-owned controller, rebound when this property changes.
  ///
  /// Removing it creates an internal controller seeded with its text, selection,
  /// and composing range. Caller-owned controllers are never disposed here.
  final TextEditingController? controller;

  /// The initial text when no [controller] is given.
  final String? initialValue;

  /// Called when the text changes.
  final ValueChanged<String>? onChanged;

  /// Placeholder shown when the field is empty.
  final String? placeholder;

  /// Helper text beneath the field, replaced by the invalid or warning
  /// message while the field is editable.
  final String? helperText;

  /// The field size.
  final CarbonFieldSize size;

  /// Whether the field is disabled. Takes precedence over [readOnly].
  final bool disabled;

  /// Whether the field is read-only.
  final bool readOnly;

  /// Whether the field is invalid.
  final bool invalid;

  /// The error message shown when [invalid].
  final String? invalidText;

  /// Whether the field is in a warning state.
  final bool warn;

  /// The warning message shown when [warn].
  final String? warnText;

  /// Visually hides the label (still announced).
  final bool hideLabel;

  /// Lays the label beside the field instead of above.
  final bool inline;

  /// Uses the fluid treatment (label inside the field).
  ///
  /// The field is 64px tall at 1.0x and grows with scaled text. A read-only
  /// fluid value reads in `text-secondary`, as upstream.
  final bool fluid;

  /// Obscures the text (used by [CarbonPasswordInput]).
  final bool obscureText;

  /// The keyboard type.
  final TextInputType? keyboardType;

  /// An optional trailing widget inside the field (e.g. a toggle button).
  ///
  /// The [fluid] treatment sizes it to the field's 48px end slot for the
  /// full field height (`_fluid-text-input.scss`); the value then stops
  /// `spacing-08` from the end.
  final Widget? trailing;

  /// An optional AI presence decorator (a `CarbonAILabel`), rendered in
  /// the field per upstream's `decorator` prop; adds the AI aura treatment.
  ///
  /// The [fluid] treatment draws it on the value line, 16px (`spacing-05`)
  /// from the end, or 8px before the slot when [trailing] is set. The value
  /// stops before the label. A read-only field keeps the label without the
  /// aura.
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

  /// The fluid field height (`4rem`).
  static const double fluidHeight = 64;

  @override
  State<CarbonTextInput> createState() => _CarbonTextInputState();
}

class _CarbonTextInputState extends State<CarbonTextInput> {
  /// The effective fluid flag: the widget's own, or an enclosing
  /// [CarbonFluidForm] scope.
  bool get _fluid => widget.fluid || CarbonFluidForm.of(context);

  late final OwnedTextEditingController _controllerOwner;
  late final OwnedFocusNode _focusOwner;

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
      onChanged: _onChange,
    );
  }

  @override
  void didUpdateWidget(CarbonTextInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controllerOwner.update(widget.controller);
    _focusOwner.update(widget.focusNode);
  }

  @override
  void dispose() {
    _controllerOwner.dispose();
    _focusOwner.dispose();
    super.dispose();
  }

  void _onChange() {
    if (mounted) {
      setState(() {});
    }
  }

  CarbonControlState get _state => CarbonControlState.resolve(
    hasCallback: true,
    disabled: widget.disabled,
    readOnly: widget.readOnly,
  );

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final CarbonControlState state = _state;
    final CarbonFieldStatus status = state.fieldStatus(
      invalid: widget.invalid,
      warn: widget.warn,
    );
    final bool enabled = state.canActivate;
    final bool fluid = _fluid;
    // _fluid-text-input.scss:58-62: a read-only fluid value reads in
    // text-secondary; the default treatment keeps text-primary.
    final Color valueColor = state.isDisabled
        ? theme.textDisabled
        : fluid && state.isReadOnly
        ? theme.textSecondary
        : theme.textPrimary;

    // The accessible label is merged onto the editable itself (the textField
    // node), so a trailing button (e.g. the password toggle) stays a
    // separate, discoverable node.
    final Widget editable = MergeSemantics(
      child: Semantics(
        label: widget.labelText,
        enabled: !widget.disabled,
        child: _Editable(
          controller: _controller,
          focusNode: _focus,
          selectAllOnFocus: _focusOwner.selectAllOnFocus,
          placeholder: widget.placeholder,
          enabled: enabled,
          readOnly: widget.readOnly,
          obscureText: widget.obscureText,
          keyboardType: widget.keyboardType,
          autofocus: widget.autofocus,
          onChanged: widget.onChanged,
          color: valueColor,
          placeholderColor: theme.textPlaceholder,
          cursorColor: theme.focus,
          selectionColor: theme.focus.withValues(alpha: 0.2),
        ),
      ),
    );

    final Widget message = CarbonFieldMessage(
      status: status,
      invalidText: widget.invalidText,
      warnText: widget.warnText,
      helperText: widget.helperText,
      disabled: state.isDisabled,
    );

    if (fluid) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _FluidField(
            label: widget.labelText,
            status: status,
            disabled: state.isDisabled,
            readOnly: state.isReadOnly,
            focused: _focus.hasFocus,
            editable: editable,
            trailing: widget.trailing,
            aiLabel: widget.aiLabel,
            aiRevert: widget.aiRevert,
          ),
          message,
        ],
      );
    }

    final Widget field = CarbonField(
      size: widget.size,
      status: status,
      disabled: state.isDisabled,
      readOnly: state.isReadOnly,
      focused: _focus.hasFocus,
      trailing: widget.trailing,
      aiLabel: widget.aiLabel,
      aiRevert: widget.aiRevert,
      child: editable,
    );

    final Widget? label = widget.hideLabel
        ? null
        : CarbonFormLabel(widget.labelText, disabled: widget.disabled);

    final Widget core = widget.inline
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (label != null)
                Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: CarbonSpacing.spacing05,
                    // Centers the 16px label line in the 24px field.
                    top: widget.size == CarbonFieldSize.xs
                        ? CarbonSpacing.spacing02
                        : CarbonSpacing.spacing03,
                  ),
                  child: ExcludeSemantics(child: label),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[field, message],
                ),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (label != null) ExcludeSemantics(child: label),
              field,
              message,
            ],
          );

    return core;
  }
}

/// `EditableText` with Carbon defaults and a placeholder overlay.
class _Editable extends StatelessWidget {
  const _Editable({
    required this.controller,
    required this.focusNode,
    required this.selectAllOnFocus,
    required this.placeholder,
    required this.enabled,
    required this.readOnly,
    required this.obscureText,
    required this.keyboardType,
    required this.autofocus,
    required this.onChanged,
    required this.color,
    required this.placeholderColor,
    required this.cursorColor,
    required this.selectionColor,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool? selectAllOnFocus;
  final String? placeholder;
  final bool enabled;
  final bool readOnly;
  final bool obscureText;
  final TextInputType? keyboardType;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final Color color;
  final Color placeholderColor;
  final Color cursorColor;
  final Color selectionColor;

  @override
  Widget build(BuildContext context) {
    final TextStyle style = CarbonTypeStyles.bodyCompact01.copyWith(
      color: color,
    );
    return Stack(
      alignment: AlignmentDirectional.centerStart,
      children: <Widget>[
        if (placeholder != null && controller.text.isEmpty)
          ExcludeSemantics(
            child: IgnorePointer(
              child: Text(
                placeholder!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style.copyWith(color: placeholderColor),
              ),
            ),
          ),
        EditableText(
          controller: controller,
          focusNode: focusNode,
          selectAllOnFocus: selectAllOnFocus,
          readOnly: readOnly || !enabled,
          obscureText: obscureText,
          autofocus: autofocus,
          keyboardType: keyboardType,
          onChanged: onChanged,
          style: style,
          cursorColor: cursorColor,
          backgroundCursorColor: placeholderColor,
          selectionColor: selectionColor,
          cursorWidth: 1,
          maxLines: 1,
        ),
      ],
    );
  }
}

/// The fluid field's vertical geometry at the ambient text scale.
///
/// At 1.0x this is the 64px box of `_fluid-text-input.scss`: the label 13px
/// from the top, the value 2px below it and the 32px password button 26px
/// from the top. Scaled text grows the box by as much as the label and value
/// lines grow (docs/text-scaling.md), and the button follows the value line.
class _FluidMetrics {
  const _FluidMetrics._({required this.labelGrowth, required this.valueGrowth});

  factory _FluidMetrics.of(BuildContext context) {
    final TextScaler scaler =
        MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    if (scaler == TextScaler.noScaling) {
      return const _FluidMetrics._(labelGrowth: 0, valueGrowth: 0);
    }
    // Measure the laid-out line boxes: the paragraph rounds scaled lines
    // (a 20.8px label line lays out at 21px), so `fontSize * height` would
    // drift. Both styles set `height`, so the line box doesn't depend on
    // which font has loaded.
    double line(TextStyle style, TextScaler scaler) {
      final TextPainter painter = TextPainter(
        text: TextSpan(style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      );
      final double height = painter.preferredLineHeight;
      painter.dispose();
      return height;
    }

    double growth(TextStyle style) =>
        line(style, scaler) - line(style, TextScaler.noScaling);
    return _FluidMetrics._(
      labelGrowth: growth(CarbonTypeStyles.label01),
      valueGrowth: growth(CarbonTypeStyles.bodyCompact01),
    );
  }

  /// How much the label line grows beyond its 16px spec height.
  final double labelGrowth;

  /// How much the value line grows beyond its 18px spec height.
  final double valueGrowth;

  /// The label's distance from the top of the box.
  static const double labelTop = 13;

  /// The width of the trailing slot at the end edge: the 48px
  /// `.cds--toggle-password-tooltip` box.
  static const double trailingWidth = 48;

  /// The visible password button (`2rem` square).
  static const double toggleSize = 32;

  /// The value's distance from the top of the box.
  double get valueTop => 31 + labelGrowth;

  /// The box height.
  double get height => CarbonTextInput.fluidHeight + labelGrowth + valueGrowth;

  /// The password button's distance from the top of the box.
  double get toggleTop => 26 + labelGrowth + valueGrowth / 2;

  /// The AI label's center from the top of the box: `inset-block-start:
  /// 2.625rem` with `translateY(-50%)`, level with the password button.
  double get aiLabelCenter => toggleTop + toggleSize / 2;
}

/// The parts of the fluid field's value line.
enum _FluidSlot { value, statusIcon, aiLabel }

/// Lays out the fluid value line: the value, then the status icon and the AI
/// label at the end.
///
/// The label's width varies with its size, text and revert state, so the icon
/// and the value are placed from its measured width.
class _FluidValueLine extends MultiChildLayoutDelegate {
  _FluidValueLine({
    required this.valueTop,
    required this.aiLabelCenter,
    required this.hasTrailing,
    required this.textDirection,
  });

  final double valueTop;
  final double aiLabelCenter;
  final bool hasTrailing;
  final TextDirection textDirection;

  @override
  void performLayout(Size size) {
    const double start = CarbonSpacing.spacing05;

    void place(_FluidSlot slot, Size child, double end, double top) =>
        positionChild(
          slot,
          Offset(switch (textDirection) {
            TextDirection.ltr => size.width - end - child.width,
            TextDirection.rtl => end,
          }, top),
        );

    // The end inset of the next part, moving inward from the end edge.
    double end = hasTrailing
        ? _FluidMetrics.trailingWidth
        : CarbonSpacing.spacing05;

    final bool hasLabel = hasChild(_FluidSlot.aiLabel);
    if (hasLabel) {
      if (hasTrailing) end += CarbonSpacing.spacing03;
      final Size label = layoutChild(
        _FluidSlot.aiLabel,
        BoxConstraints(
          maxWidth: math.max(0, size.width - start - end),
          maxHeight: size.height,
        ),
      );
      // Labels taller than Carbon's `mini` stay inside the box, so they
      // remain fully tappable.
      final double top = (aiLabelCenter - label.height / 2)
          .clamp(0, size.height - label.height)
          .toDouble();
      place(_FluidSlot.aiLabel, label, end, top);
      end += label.width;
    }

    // Upstream's value insets: `spacing-08` beside a label or the password
    // button, and `spacing-10` beside a `mini` label with a status icon.
    double valueEnd = hasLabel || hasTrailing ? CarbonSpacing.spacing08 : end;
    if (hasLabel) valueEnd = math.max(valueEnd, end);
    if (hasChild(_FluidSlot.statusIcon)) {
      final Size icon = layoutChild(
        _FluidSlot.statusIcon,
        BoxConstraints.loose(size),
      );
      // Beside a label the two share a center, as in CarbonField.
      final double top = hasLabel ? aiLabelCenter - icon.height / 2 : valueTop;
      place(_FluidSlot.statusIcon, icon, end, top);
      valueEnd =
          end +
          icon.width +
          (hasLabel ? CarbonSpacing.spacing03 : CarbonSpacing.spacing05);
    }

    final Size value = layoutChild(
      _FluidSlot.value,
      BoxConstraints.tightFor(
        width: math.max(0, size.width - start - valueEnd),
      ),
    );
    place(_FluidSlot.value, value, valueEnd, valueTop);
  }

  @override
  bool shouldRelayout(_FluidValueLine oldDelegate) =>
      valueTop != oldDelegate.valueTop ||
      aiLabelCenter != oldDelegate.aiLabelCenter ||
      hasTrailing != oldDelegate.hasTrailing ||
      textDirection != oldDelegate.textDirection;
}

/// The fluid field box: label inside, editable below, bottom border, focus
/// ring, status icon, an optional AI label and an optional trailing slot
/// (`fluid-text-input/_fluid-text-input.scss`).
///
/// The [trailing] widget fills the 48px-wide end slot for the whole box
/// height, as upstream's password tooltip host does (`inline-size: 3rem`,
/// `block-size: 4rem`, `inset-block-start: 0`, `inset-inline-end: 0`). The
/// value then stops `spacing-08` from the end, like `.cds--password-input`,
/// and the status icon moves inside the slot's start edge.
///
/// The [aiLabel] adds the AI aura and the `ai-border-strong` bottom border,
/// which [aiRevert] and [readOnly] suppress, as in [CarbonField].
class _FluidField extends StatelessWidget {
  const _FluidField({
    required this.label,
    required this.status,
    required this.disabled,
    required this.readOnly,
    required this.focused,
    required this.editable,
    required this.trailing,
    required this.aiLabel,
    required this.aiRevert,
  });

  final String label;
  final CarbonFieldStatus status;
  final bool disabled;
  final bool readOnly;
  final bool focused;
  final Widget editable;
  final Widget? trailing;
  final Widget? aiLabel;
  final bool aiRevert;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final CarbonLayerTokens layer = CarbonLayer.of(context);
    final _FluidMetrics metrics = _FluidMetrics.of(context);
    final bool invalid = status == CarbonFieldStatus.invalid;
    final bool ai = aiLabel != null && !aiRevert && !readOnly;
    final Color border = disabled
        ? const Color(0x00000000)
        : ai
        ? theme.aiBorderStrong
        : theme.borderStrong01;

    // The value line keeps its place in the stack and its parts are keyed by
    // slot, so a status, label, revert or trailing change never remounts the
    // editable.
    Widget box = DecoratedBox(
      decoration: BoxDecoration(
        color: layer.field,
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: SizedBox(
        height: metrics.height,
        child: Stack(
          children: <Widget>[
            // The aura is translucent, and a BoxDecoration gradient replaces
            // its color, so it draws over the field background and stops
            // above the 1px bottom border.
            Positioned.fill(
              bottom: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: ai ? CarbonField.aiFieldGradient(theme) : null,
                ),
              ),
            ),
            PositionedDirectional(
              top: _FluidMetrics.labelTop,
              start: CarbonSpacing.spacing05,
              child: ExcludeSemantics(
                child: Text(
                  label,
                  style: CarbonTypeStyles.label01.copyWith(
                    color: disabled ? theme.textDisabled : theme.textSecondary,
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: CustomMultiChildLayout(
                delegate: _FluidValueLine(
                  valueTop: metrics.valueTop,
                  aiLabelCenter: metrics.aiLabelCenter,
                  hasTrailing: trailing != null,
                  textDirection: Directionality.of(context),
                ),
                children: <Widget>[
                  LayoutId(id: _FluidSlot.value, child: editable),
                  if (status != CarbonFieldStatus.none)
                    LayoutId(
                      id: _FluidSlot.statusIcon,
                      child: CarbonFieldStatusIcon(status),
                    ),
                  if (aiLabel case final Widget aiLabel)
                    LayoutId(id: _FluidSlot.aiLabel, child: aiLabel),
                ],
              ),
            ),
            if (trailing case final Widget trailing)
              PositionedDirectional(
                top: 0,
                bottom: 0,
                end: 0,
                width: _FluidMetrics.trailingWidth,
                child: trailing,
              ),
          ],
        ),
      ),
    );

    // Keep the editor's ancestors stable when focus or validation changes;
    // replacing this wrapper would remount EditableText and close its input.
    box = CarbonFocusRing(
      visible: focused,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: invalid && !focused
              ? Border.all(color: theme.supportError, width: 2)
              : null,
        ),
        child: box,
      ),
    );
    return box;
  }
}

/// A password input: a [CarbonTextInput] that obscures its text with a
/// show/hide toggle (`View` / `ViewOff`).
///
/// The visibility button follows the editor in keyboard traversal. Enter,
/// Space, pointer and accessibility actions toggle the localized label while
/// preserving the field value. Read-only fields can reveal their value;
/// disabled fields disable the visibility button.
///
/// The fluid treatment ([fluid], or an enclosing [CarbonFluidForm]) keeps the
/// button, per upstream's `FluidTextInput isPassword`:
///
/// ```dart
/// CarbonFluidForm(child: CarbonPasswordInput(labelText: 'Password'));
/// ```
class CarbonPasswordInput extends StatefulWidget {
  /// Creates a password input.
  const CarbonPasswordInput({
    super.key,
    required this.labelText,
    this.controller,
    this.initialValue,
    this.onChanged,
    this.placeholder,
    this.helperText,
    this.size = CarbonFieldSize.md,
    this.disabled = false,
    this.readOnly = false,
    this.invalid = false,
    this.invalidText,
    this.warn = false,
    this.warnText,
    this.fluid = false,
    this.showPasswordLabel = 'Show password',
    this.hidePasswordLabel = 'Hide password',
    this.aiLabel,
    this.aiRevert = false,
    this.focusNode,
    this.autofocus = false,
  });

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

  /// Helper text.
  final String? helperText;

  /// The field size.
  final CarbonFieldSize size;

  /// Whether disabled.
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

  /// Uses the fluid treatment (label inside the 64px field).
  ///
  /// The visibility button fills the field's 48px end slot and draws its
  /// 32px focus ring on the value line (`_fluid-text-input.scss`). [size]
  /// does not apply.
  final bool fluid;

  /// The toggle's accessible label when the password is hidden.
  final String showPasswordLabel;

  /// The toggle's accessible label when the password is shown.
  final String hidePasswordLabel;

  /// An optional AI presence decorator (a `CarbonAILabel`), rendered in
  /// the field per upstream's `decorator` prop; adds the AI aura treatment.
  ///
  /// The label sits 8px before the visibility button in both treatments and
  /// precedes it in keyboard traversal. Upstream's `PasswordInput` takes no
  /// decorator, so this placement is Carbide's.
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

  @override
  State<CarbonPasswordInput> createState() => _CarbonPasswordInputState();
}

class _CarbonPasswordInputState extends State<CarbonPasswordInput> {
  bool _obscured = true;

  void _toggleVisibility() {
    if (!mounted || widget.disabled) return;
    setState(() => _obscured = !_obscured);
  }

  @override
  Widget build(BuildContext context) {
    final Widget toggle = _VisibilityToggle(
      obscured: _obscured,
      disabled: widget.disabled,
      fluid: widget.fluid || CarbonFluidForm.of(context),
      size: widget.size,
      label: _obscured ? widget.showPasswordLabel : widget.hidePasswordLabel,
      onPressed: _toggleVisibility,
    );

    return Semantics(
      // Keep the editor and visibility button a local reading group, including
      // when this RTL field is embedded in a page with another text direction.
      container: true,
      explicitChildNodes: true,
      textDirection: Directionality.of(context),
      child: CarbonTextInput(
        labelText: widget.labelText,
        controller: widget.controller,
        initialValue: widget.initialValue,
        onChanged: widget.onChanged,
        placeholder: widget.placeholder,
        helperText: widget.helperText,
        size: widget.size,
        disabled: widget.disabled,
        readOnly: widget.readOnly,
        invalid: widget.invalid,
        invalidText: widget.invalidText,
        warn: widget.warn,
        warnText: widget.warnText,
        fluid: widget.fluid,
        obscureText: _obscured,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        trailing: toggle,
        aiLabel: widget.aiLabel,
        aiRevert: widget.aiRevert,
      ),
    );
  }
}

/// The `View` / `ViewOff` button that reveals or hides a password.
///
/// By default it is a square the field's height, with the icon centered
/// (`_text-input.scss`: full height, `aspect-ratio: 1`). Carbon's 24/32/40px
/// densities are below the 48px guideline; the large density provides a
/// 48px target.
///
/// In the [fluid] treatment it fills the field's 48px end slot, the
/// `.cds--toggle-password-tooltip` box upstream marks as clickable, so the
/// target meets 48px. The focus ring draws on the 32px button
/// (`.cds--btn.cds--text-input--password__visibility__toggle`: `2rem`
/// square, `inset-inline-end: $spacing-03`), which follows the value line.
class _VisibilityToggle extends StatelessWidget {
  const _VisibilityToggle({
    required this.obscured,
    required this.disabled,
    required this.fluid,
    required this.size,
    required this.label,
    required this.onPressed,
  });

  final bool obscured;
  final bool disabled;
  final bool fluid;
  final CarbonFieldSize size;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    // A press on the button counts as inside the editor's tap region, so web
    // and desktop don't blur the editor, and commit its composition, when
    // the value is revealed.
    return TextFieldTapRegion(
      child: Semantics(
        button: true,
        enabled: !disabled,
        label: label,
        child: CarbonInteraction(
          enabled: !disabled,
          onPressed: onPressed,
          builder: (BuildContext context, Set<WidgetState> states) {
            final Widget button = CarbonFocusRing(
              visible: states.contains(WidgetState.focused),
              child: SizedBox.square(
                dimension: fluid ? _FluidMetrics.toggleSize : size.height,
                child: Center(
                  child: CarbonIcon(
                    obscured ? CarbonIcons.view : CarbonIcons.viewOff,
                    size: 16,
                    color: disabled ? theme.iconDisabled : theme.iconPrimary,
                  ),
                ),
              ),
            );
            if (!fluid) return button;
            return Padding(
              padding: EdgeInsets.only(
                top: _FluidMetrics.of(context).toggleTop,
              ),
              child: Align(alignment: Alignment.topCenter, child: button),
            );
          },
        ),
      ),
    );
  }
}
