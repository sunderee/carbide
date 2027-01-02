// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/search/_search.scss
//   styles/scss/components/fluid-search/_fluid-search.scss
//   react/src/components/{Search,ExpandableSearch}

import 'dart:math' as math;

import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../../foundations/motion.dart';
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
import '../../utils/text_control_semantics.dart';
import '../form/carbon_form.dart';
import '../popover/carbon_popover.dart' show CarbonPopoverAlignment;
import '../tooltip/carbon_tooltip.dart';
import 'table_toolbar_search_scope.dart';

/// A Carbon search field.
///
/// A leading magnifier, an `EditableText`, and a trailing clear button shown
/// only when there is content. The leading/trailing controls are
/// height-square; the field reads `field` with a `border-strong` bottom
/// border, per `_search.scss`. See [CarbonExpandableSearch] for the
/// collapse-to-an-icon variant.
///
/// See the [forms pattern](https://github.com/sunderee/carbide/blob/master/docs/patterns/forms.md#disabled-and-read-only-controls)
/// for the shared disabled and read-only contract.
class CarbonSearch extends StatefulWidget {
  /// Creates a search field.
  const CarbonSearch({
    super.key,
    this.labelText = 'Search',
    this.controller,
    this.initialValue,
    this.onChanged,
    this.onClear,
    this.placeholder = 'Search',
    this.size = CarbonFieldSize.md,
    this.disabled = false,
    this.readOnly = false,
    this.readOnlyHint = CarbonControlState.defaultReadOnlyHint,
    this.closeButtonLabel = 'Clear search input',
    this.fluid = false,
    this.focusNode,
    this.autofocus = false,
  }) : assert(
         controller == null || initialValue == null,
         'provide controller or initialValue, not both',
       );

  /// The accessible label (visually hidden).
  final String labelText;

  /// A caller-owned controller, rebound when this property changes.
  ///
  /// Removing it creates an internal controller seeded with its text, selection,
  /// and composing range. Caller-owned controllers are never disposed here.
  final TextEditingController? controller;

  /// The initial query.
  final String? initialValue;

  /// Called when the query changes.
  final ValueChanged<String>? onChanged;

  /// Called when the clear button is pressed.
  final VoidCallback? onClear;

  /// Placeholder shown when empty.
  final String placeholder;

  /// The field size.
  final CarbonFieldSize size;

  /// Whether disabled.
  final bool disabled;

  /// Keeps the value focusable while preventing editing and popup activation.
  final bool readOnly;

  /// The localizable announcement for read-only mode.
  final String readOnlyHint;

  /// The clear button's accessible label.
  final String closeButtonLabel;

  /// Uses the fluid treatment.
  final bool fluid;

  /// A caller-owned focus node, rebound when this property changes.
  ///
  /// Current focus transfers to the replacement when it can request focus.
  /// Removing it creates an internal node. Caller-owned nodes are never disposed
  /// here.
  final FocusNode? focusNode;

  /// Whether to request focus when first built.
  final bool autofocus;

  @override
  State<CarbonSearch> createState() => _CarbonSearchState();
}

class _CarbonSearchState extends State<CarbonSearch> {
  /// The effective fluid flag: the widget's own, or an enclosing
  /// [CarbonFluidForm] scope.
  bool get _fluid => widget.fluid || CarbonFluidForm.of(context);

  CarbonControlState get _controlState => CarbonControlState.resolve(
    // Search owns its query and can edit without an external change callback.
    hasCallback: true,
    disabled: widget.disabled,
    readOnly: widget.readOnly,
  );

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
      onChanged: _rebuild,
    );
    _focusOwner = OwnedFocusNode(
      external: widget.focusNode,
      onChanged: _rebuild,
    );
  }

  @override
  void didUpdateWidget(CarbonSearch oldWidget) {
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

  void _rebuild() {
    if (mounted) {
      setState(() {});
    }
  }

  void _clear() {
    if (!mounted || !_controlState.canActivate) return;
    _controller.clear();
    widget.onChanged?.call('');
    widget.onClear?.call();
    _focus.requestFocus();
  }

  void _onChanged(String value) {
    if (mounted && _controlState.canActivate) widget.onChanged?.call(value);
  }

  /// Escape clears a non-empty query (`search/accessibility.mdx`: users
  /// "press Esc to clear it"). An empty query ignores the key so it can
  /// bubble — [CarbonExpandableSearch] collapses on it, like upstream.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_controlState.canActivate &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _controller.text.isNotEmpty) {
      _clear();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    // The ancestor Focus sees keys before the EditableText's own
    // Shortcuts/Actions, so Escape is intercepted here (the combo box
    // uses the same mechanism).
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: _CarbonSearchField(
        controller: _controller,
        focusNode: _focus,
        selectAllOnFocus: _focusOwner.selectAllOnFocus,
        placeholder: widget.placeholder,
        labelText: widget.labelText,
        size: widget.size,
        state: _controlState,
        readOnlyHint: widget.readOnlyHint,
        fluid: _fluid,
        autofocus: widget.autofocus,
        onChanged: _onChanged,
        onClear: _clear,
        closeButtonLabel: widget.closeButtonLabel,
      ),
    );
  }
}

/// The shared search field surface (magnifier + editable + clear).
class _CarbonSearchField extends StatelessWidget {
  const _CarbonSearchField({
    required this.controller,
    required this.focusNode,
    required this.selectAllOnFocus,
    required this.placeholder,
    required this.labelText,
    required this.size,
    required this.state,
    required this.readOnlyHint,
    required this.fluid,
    required this.autofocus,
    required this.onChanged,
    required this.onClear,
    required this.closeButtonLabel,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool? selectAllOnFocus;
  final String placeholder;
  final String labelText;
  final CarbonFieldSize size;
  final CarbonControlState state;
  final String readOnlyHint;
  final bool fluid;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final VoidCallback onClear;
  final String closeButtonLabel;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final CarbonLayerTokens layer = CarbonLayer.of(context);
    final bool disabled = state.isDisabled;
    final double h = size.height;
    final bool hasContent = controller.text.isNotEmpty;

    final Widget magnifier = SizedBox(
      width: h,
      height: h,
      child: Center(
        child: CarbonIcon(
          CarbonIcons.search,
          size: 16,
          color: disabled ? theme.iconDisabled : theme.iconSecondary,
        ),
      ),
    );

    final Widget editable = CarbonTextControlSemantics(
      state: state,
      label: labelText,
      value: controller.text,
      readOnlyHint: readOnlyHint,
      focusNode: focusNode,
      child: Stack(
        alignment: AlignmentDirectional.centerStart,
        children: <Widget>[
          if (!hasContent)
            ExcludeSemantics(
              child: IgnorePointer(
                child: Text(
                  placeholder,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CarbonTypeStyles.bodyCompact01.copyWith(
                    color: theme.textPlaceholder,
                  ),
                ),
              ),
            ),
          EditableText(
            controller: controller,
            focusNode: focusNode,
            selectAllOnFocus: selectAllOnFocus,
            readOnly: !state.canActivate,
            autofocus: autofocus,
            onChanged: onChanged,
            style: CarbonTypeStyles.bodyCompact01.copyWith(
              color: disabled ? theme.textDisabled : theme.textPrimary,
            ),
            cursorColor: theme.focus,
            backgroundCursorColor: theme.textPlaceholder,
            selectionColor: theme.focus.withValues(alpha: 0.2),
            cursorWidth: 1,
            maxLines: 1,
          ),
        ],
      ),
    );

    final Widget clear = AnimatedOpacity(
      duration: carbonDuration(context, CarbonDuration.fast01),
      opacity: hasContent && !state.isReadOnly ? 1 : 0,
      child: IgnorePointer(
        ignoring: !hasContent || !state.canActivate,
        child: Semantics(
          button: true,
          label: closeButtonLabel,
          child: CarbonInteraction(
            enabled: hasContent && state.canActivate,
            onPressed: onClear,
            builder: (BuildContext context, Set<WidgetState> states) {
              final bool hovered = states.contains(WidgetState.hovered);
              return ColoredBox(
                color: hovered ? layer.fieldHover : const Color(0x00000000),
                child: SizedBox(
                  width: h,
                  height: h,
                  child: Center(
                    child: CarbonIcon(
                      CarbonIcons.close,
                      size: 16,
                      color: disabled ? theme.iconDisabled : theme.iconPrimary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    final Widget searchRow = Row(
      children: <Widget>[
        magnifier,
        Expanded(child: editable),
        clear,
      ],
    );

    // Preserve the fluid label/row positions at 1x. Under scaling the row
    // moves below the complete label and grows from its contents. A bottom-
    // positioned row in a fixed 64px stack cannot provide that space.
    final TextScaler scaler =
        MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    const TextStyle labelStyle = CarbonTypeStyles.label01;
    const TextStyle valueStyle = CarbonTypeStyles.bodyCompact01;
    final double labelHeight =
        scaler.scale(labelStyle.fontSize!) * labelStyle.height!;
    final double valueHeight =
        scaler.scale(valueStyle.fontSize!) * valueStyle.height!;
    final double baseLabelHeight = labelStyle.fontSize! * labelStyle.height!;
    final double baseValueHeight = valueStyle.fontSize! * valueStyle.height!;
    final double rowHeight = math.max(h, valueHeight);
    final double labelGap = math.max(
      0,
      64 - (h + baseValueHeight) / 2 - 13 - baseLabelHeight,
    );
    final double rowTop = math.max(
      64 - h,
      13 + labelHeight + labelGap - (rowHeight - valueHeight) / 2,
    );

    Widget box = DecoratedBox(
      decoration: BoxDecoration(
        color: state.isReadOnly ? const Color(0x00000000) : layer.field,
        border: Border(
          bottom: BorderSide(
            color: disabled
                ? const Color(0x00000000)
                : state.isReadOnly
                ? layer.borderSubtle
                : theme.borderStrong01,
          ),
        ),
      ),
      child: fluid
          // The fluid treatment puts the label inside a 64px box above the
          // search row (the magnifier stays leading — Carbon moves it trailing
          // in fluid; a deliberate simplification for a coherent widget).
          ? ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Stack(
                children: <Widget>[
                  PositionedDirectional(
                    top: 13,
                    start: CarbonField.paddingInline,
                    end: CarbonField.paddingInline,
                    child: ExcludeSemantics(
                      child: Text(
                        labelText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CarbonTypeStyles.label01.copyWith(
                          color: disabled
                              ? theme.textDisabled
                              : theme.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(top: rowTop),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: h),
                      child: searchRow,
                    ),
                  ),
                ],
              ),
            )
          : ConstrainedBox(
              constraints: BoxConstraints(minHeight: h),
              child: searchRow,
            ),
    );
    box = CarbonFocusRing(visible: focusNode.hasFocus, child: box);
    // Keep the editable's semantics parent stable when the clear button fades
    // out. Reparenting its native web input would otherwise drop browser focus.
    return Semantics(container: true, explicitChildNodes: true, child: box);
  }
}

/// A search that collapses to a single magnifier button and expands to the
/// full field on tap/focus, collapsing again on blur when empty.
///
/// The collapsed magnifier fills with `background-hover` on hover and
/// `background-selected` while pressed, and draws its icon in `icon-primary`
/// (`_search.scss` at Carbon v11.123.0). Hovering or focusing it shows a
/// [CarbonTooltip] with [tooltipLabel]. The tooltip is hidden while the search
/// is disabled, read-only or expanded. It shows and hides instantly, because
/// Carbon defines no tooltip motion, so reduced motion needs no handling.
///
/// See the [forms pattern](https://github.com/sunderee/carbide/blob/master/docs/patterns/forms.md#disabled-and-read-only-controls)
/// for the shared disabled and read-only contract. Like any [CarbonTooltip]
/// trigger, the collapsed search needs an [Overlay] ancestor, which
/// `WidgetsApp` provides.
class CarbonExpandableSearch extends StatefulWidget {
  /// Creates an expandable search.
  const CarbonExpandableSearch({
    super.key,
    this.labelText = 'Search',
    this.controller,
    this.onChanged,
    this.onClear,
    this.placeholder = 'Search',
    this.size = CarbonFieldSize.md,
    this.disabled = false,
    this.readOnly = false,
    this.readOnlyHint = CarbonControlState.defaultReadOnlyHint,
    this.expandLabel = 'Expand search',
    this.tooltipLabel = 'Search',
    this.tooltipAlignment = CarbonPopoverAlignment.top,
    this.closeButtonLabel = 'Clear search input',
  });

  /// The accessible label.
  final String labelText;

  /// A caller-owned controller, rebound when this property changes.
  ///
  /// Removing it creates an internal controller seeded with its text, selection,
  /// and composing range. Caller-owned controllers are never disposed here.
  final TextEditingController? controller;

  /// Called when the query changes.
  final ValueChanged<String>? onChanged;

  /// Called when cleared.
  final VoidCallback? onClear;

  /// Placeholder shown when expanded.
  final String placeholder;

  /// The field size.
  final CarbonFieldSize size;

  /// Whether disabled.
  final bool disabled;

  /// Keeps the value focusable while preventing editing and popup activation.
  final bool readOnly;

  /// The localizable announcement for read-only mode.
  final String readOnlyHint;

  /// The collapsed magnifier button's accessible label.
  ///
  /// This is the only name the button announces.
  final String expandLabel;

  /// The localizable text of the collapsed magnifier's tooltip.
  ///
  /// The default matches upstream's "Search". The tooltip is visual only and
  /// is excluded from semantics, so the button does not announce it twice.
  /// When localizing, keep this text within [expandLabel] so speech-input users
  /// can say what they see (WCAG 2.5.3, Label in Name). The defaults "Search"
  /// and "Expand search" already do.
  final String tooltipLabel;

  /// Where the collapsed magnifier's tooltip sits relative to the button.
  ///
  /// Defaults to above the button, like upstream `tooltipAlignment`. As in
  /// Carbon v11, the tooltip does not flip to stay within the viewport.
  final CarbonPopoverAlignment tooltipAlignment;

  /// The clear button's accessible label.
  final String closeButtonLabel;

  @override
  State<CarbonExpandableSearch> createState() => _CarbonExpandableSearchState();
}

class _CarbonExpandableSearchState extends State<CarbonExpandableSearch> {
  CarbonControlState get _controlState => CarbonControlState.resolve(
    hasCallback: true,
    disabled: widget.disabled,
    readOnly: widget.readOnly,
  );
  late final OwnedTextEditingController _controllerOwner;
  TextEditingController get _controller => _controllerOwner.value;
  final FocusNode _focus = FocusNode();
  final FocusNode _buttonFocus = FocusNode(
    debugLabel: 'CarbonExpandableSearch.button',
  );
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _controllerOwner = OwnedTextEditingController(external: widget.controller);
    _focus.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(CarbonExpandableSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controllerOwner.update(widget.controller);
    if (widget.readOnly && !oldWidget.readOnly && _buttonFocus.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controlState.canFocus && widget.readOnly) {
          _focus.requestFocus();
        }
      });
    } else if (oldWidget.readOnly && !widget.readOnly && _focus.hasFocus) {
      _expanded = true;
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _controllerOwner.dispose();
    _focus.dispose();
    _buttonFocus.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    // Collapse when focus leaves and the field is empty.
    if (_controlState.canActivate &&
        !_focus.hasFocus &&
        _controller.text.isEmpty) {
      setState(() => _expanded = false);
    }
  }

  void _expand() {
    if (!mounted || !_controlState.canActivate) return;
    setState(() => _expanded = true);
    _focus.requestFocus();
  }

  /// Escape on an expanded empty search collapses it and hands focus back
  /// to the magnifier button (react `ExpandableSearch.tsx` handleKeyDown;
  /// `Search.tsx` focuses the expand button). A non-empty query never
  /// reaches this handler — the inner [CarbonSearch] clears it instead.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_controlState.canActivate &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _controller.text.isEmpty) {
      setState(() => _expanded = false);
      // The button mounts on the next frame, replacing the field.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_expanded) _buttonFocus.requestFocus();
      });
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    if (!_expanded && !widget.readOnly) {
      return _CollapsedMagnifier(
        size: widget.size,
        enabled: _controlState.canActivate,
        label: widget.expandLabel,
        tooltipLabel: widget.tooltipLabel,
        tooltipAlignment: widget.tooltipAlignment,
        toolbar: TableToolbarSearchScope.of(context),
        focusNode: _buttonFocus,
        onPressed: _expand,
      );
    }

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: CarbonSearch(
        labelText: widget.labelText,
        controller: _controller,
        focusNode: _focus,
        placeholder: widget.placeholder,
        size: widget.size,
        disabled: widget.disabled,
        readOnly: widget.readOnly,
        readOnlyHint: widget.readOnlyHint,
        autofocus: _expanded,
        onChanged: widget.onChanged,
        onClear: widget.onClear,
        closeButtonLabel: widget.closeButtonLabel,
      ),
    );
  }
}

/// The collapsed [CarbonExpandableSearch] magnifier button and its tooltip.
///
/// Upstream `_search.scss` (v11.123.0, lines 383-420) styles the expandable
/// magnifier: `$background-hover` on hover, `$background-selected` while
/// active, and an `$icon-primary` icon. `Search.tsx` wraps the collapsed,
/// enabled button in a top-aligned "Search" tooltip. The button keeps its own
/// accessible name, because upstream's trigger `aria-labelledby` takes
/// precedence over the tooltip's.
class _CollapsedMagnifier extends StatelessWidget {
  const _CollapsedMagnifier({
    required this.size,
    required this.enabled,
    required this.label,
    required this.tooltipLabel,
    required this.tooltipAlignment,
    required this.toolbar,
    required this.focusNode,
    required this.onPressed,
  });

  static const Color _transparent = Color(0x00000000);

  final CarbonFieldSize size;
  final bool enabled;
  final String label;
  final String tooltipLabel;
  final CarbonPopoverAlignment tooltipAlignment;

  /// Whether to keep the table toolbar treatment (see
  /// [TableToolbarSearchScope]).
  final bool toolbar;
  final FocusNode focusNode;
  final VoidCallback onPressed;

  Color _fill(
    Set<WidgetState> states,
    CarbonThemeData theme,
    CarbonLayerTokens layer,
  ) {
    final bool hovered = states.contains(WidgetState.hovered);
    if (toolbar) return hovered ? layer.fieldHover : _transparent;
    if (states.contains(WidgetState.pressed)) return theme.backgroundSelected;
    return hovered ? theme.backgroundHover : _transparent;
  }

  Color _iconColor(CarbonThemeData theme) {
    if (!enabled) return theme.iconDisabled;
    return toolbar ? theme.iconSecondary : theme.iconPrimary;
  }

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final CarbonLayerTokens layer = CarbonLayer.of(context);
    final double h = size.height;
    final Widget button = Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: CarbonInteraction(
        enabled: enabled,
        focusNode: focusNode,
        onPressed: onPressed,
        builder: (BuildContext context, Set<WidgetState> states) =>
            CarbonFocusRing(
              visible: states.contains(WidgetState.focused),
              child: ColoredBox(
                color: _fill(states, theme, layer),
                child: SizedBox(
                  width: h,
                  height: h,
                  child: Center(
                    child: CarbonIcon(
                      CarbonIcons.search,
                      size: 16,
                      color: _iconColor(theme),
                    ),
                  ),
                ),
              ),
            ),
      ),
    );
    if (!enabled || toolbar) return button;
    return CarbonTooltip.icon(
      label: tooltipLabel,
      align: tooltipAlignment,
      excludeFromSemantics: true,
      child: button,
    );
  }
}
