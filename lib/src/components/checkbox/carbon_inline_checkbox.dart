// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   react/src/components/InlineCheckbox/InlineCheckbox.tsx
//   styles/scss/components/checkbox/_checkbox.scss (`--checkbox--inline`)
//   styles/scss/components/data-table/_data-table.scss
//     (`--table-column-checkbox .--checkbox-label`)

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import '../../foundations/layout.dart';
import '../../utils/pointer_focus.dart';
import 'carbon_checkbox.dart';

/// A compact Carbon checkbox without a visible label, for table cells.
///
/// It draws the same 16px box as [CarbonCheckbox] and exposes
/// [semanticsLabel] as its accessible name. `CarbonDataTable` uses it for row
/// selection and select-all; use it directly for a boolean column. Where there
/// is room for a visible label, use [CarbonCheckbox] instead.
///
/// The box is centered in [targetSize], and the whole target responds to taps.
/// Activation also moves keyboard focus to the checkbox, as a click does on
/// the web. A null [onChanged] or [disabled] prevents focus and editing.
///
/// Carbon's inline target is 24px high, which meets the 24px minimum of WCAG
/// 2.2 SC 2.5.8 but not the 48px touch guideline. Pass a larger [targetSize]
/// for touch.
///
/// ```dart
/// CarbonInlineCheckbox(
///   semanticsLabel: 'Enable backups for Load balancer 1',
///   value: _backups,
///   onChanged: (bool value) => setState(() => _backups = value),
/// )
/// ```
class CarbonInlineCheckbox extends StatefulWidget {
  /// Creates an inline checkbox.
  const CarbonInlineCheckbox({
    super.key,
    required this.semanticsLabel,
    required this.value,
    this.onChanged,
    this.indeterminate = false,
    this.indeterminateLabel = 'Partially selected',
    this.disabled = false,
    this.focusNode,
    this.targetSize = const Size.square(minTargetDimension),
  });

  /// The accessible name. Name the record as well as the setting, because the
  /// column header is not part of the checkbox's name.
  final String semanticsLabel;

  /// Whether the box is checked. Ignored when [indeterminate].
  final bool value;

  /// Called with the toggled [value]; null disables the checkbox.
  final ValueChanged<bool>? onChanged;

  /// Shows a dash and reports the mixed state instead of [value].
  final bool indeterminate;

  /// The localizable text that announces [indeterminate] on the web.
  ///
  /// Flutter's web engine reports a mixed checkbox as unchecked, so the state
  /// is added to the checkbox's value there. Other platforms announce the
  /// mixed state themselves and ignore this text.
  final String indeterminateLabel;

  /// Disables focus and editing, independently of callback availability.
  final bool disabled;

  /// An optional focus node.
  final FocusNode? focusNode;

  /// The interactive area around the 16px box.
  ///
  /// Neither dimension may be smaller than [minTargetDimension].
  final Size targetSize;

  /// The smallest target edge (`min-block-size: $spacing-06`).
  static const double minTargetDimension = CarbonSpacing.spacing06;

  @override
  State<CarbonInlineCheckbox> createState() => _CarbonInlineCheckboxState();
}

class _CarbonInlineCheckboxState extends State<CarbonInlineCheckbox> {
  FocusNode? _ownFocus;
  late FocusNode _focus;

  bool get _enabled => widget.onChanged != null && !widget.disabled;

  @override
  void initState() {
    super.initState();
    _attachFocus();
  }

  @override
  void didUpdateWidget(CarbonInlineCheckbox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode == oldWidget.focusNode) return;
    _focus.removeListener(_focusChanged);
    _ownFocus?.dispose();
    _ownFocus = null;
    _attachFocus();
  }

  @override
  void dispose() {
    _focus.removeListener(_focusChanged);
    _ownFocus?.dispose();
    super.dispose();
  }

  void _attachFocus() {
    _focus =
        widget.focusNode ??
        (_ownFocus = FocusNode(debugLabel: 'Carbon inline checkbox'));
    _focus.addListener(_focusChanged);
  }

  void _focusChanged() {
    if (mounted) setState(() {});
  }

  void _requestFocus() {
    if (mounted && _enabled) _focus.requestFocus();
  }

  void _activate() {
    if (!mounted || !_enabled) return;
    _focus.requestFocus();
    widget.onChanged!(!widget.value);
  }

  /// Handles taps beside the box, which the inner checkbox does not receive.
  void _handleTap() {
    PointerFocus.instance.request(_focus);
    _activate();
  }

  @override
  Widget build(BuildContext context) {
    assert(
      widget.targetSize.shortestSide >= CarbonInlineCheckbox.minTargetDimension,
      'An inline checkbox target must be at least 24px on each side.',
    );
    final bool enabled = _enabled;
    final bool mixed = widget.indeterminate;
    return MergeSemantics(
      child: Semantics(
        label: widget.semanticsLabel,
        checked: mixed ? null : widget.value,
        mixed: mixed,
        // Flutter 3.50.4's SemanticCheckable writes aria-checked="false" for a
        // mixed node. Drop this once the engine writes "mixed".
        value: kIsWeb && mixed ? widget.indeterminateLabel : null,
        enabled: enabled,
        focusable: enabled,
        focused: enabled && _focus.hasPrimaryFocus,
        onFocus: enabled ? _requestFocus : null,
        onTap: enabled ? _activate : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? _handleTap : null,
          child: SizedBox.fromSize(
            size: widget.targetSize,
            child: Center(
              child: CarbonCheckbox(
                label: '',
                focusNode: _focus,
                value: widget.value,
                indeterminate: mixed,
                onChanged: enabled ? (_) => _activate() : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
