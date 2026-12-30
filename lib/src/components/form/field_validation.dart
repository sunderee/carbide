// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   react/src/internal/useNormalizedInputProps.tsx
//   react/src/components/TextArea/TextArea.tsx (showValidation)
//   react/src/components/{Select,Dropdown,ComboBox,MultiSelect,
//     FilterableMultiSelect,DatePickerInput,Slider}

import 'package:flutter/widgets.dart';

import '../../utils/control_state.dart';
import 'carbon_form.dart';

/// Carbon's field precedence: disabled > read-only > invalid > warning.
///
/// Every text-entry field, picker and the slider value box resolve their
/// validation here, so the families can't drift apart. Upstream normalizes
/// `invalid: !readOnly && !disabled && invalid` and lets invalid win over
/// warn; [CarbonControlState.resolve] already lets disabled win over
/// read-only.
extension CarbonFieldValidation on CarbonControlState {
  /// The validation status a field in this state draws.
  ///
  /// Only an interactive field shows feedback, and [invalid] beats [warn].
  CarbonFieldStatus fieldStatus({bool invalid = false, bool warn = false}) =>
      !showsValidation
      ? CarbonFieldStatus.none
      : invalid
      ? CarbonFieldStatus.invalid
      : warn
      ? CarbonFieldStatus.warning
      : CarbonFieldStatus.none;
}

/// The text beneath a field: the requirement for [status], else the helper.
///
/// Pass the status from [CarbonFieldValidation.fieldStatus]. A read-only or
/// disabled field then shows its [helperText] instead of the suppressed
/// message, in `text-disabled` when [disabled]. Renders nothing when there is
/// no text to show.
class CarbonFieldMessage extends StatelessWidget {
  /// Creates the message slot of a field.
  const CarbonFieldMessage({
    super.key,
    required this.status,
    this.invalidText,
    this.warnText,
    this.helperText,
    this.disabled = false,
  });

  /// The resolved validation status.
  final CarbonFieldStatus status;

  /// The message shown when [status] is invalid.
  final String? invalidText;

  /// The message shown when [status] is warning.
  final String? warnText;

  /// The helper text shown when no requirement message applies.
  final String? helperText;

  /// Renders the helper text in the disabled color.
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final String? invalid = invalidText;
    final String? warning = warnText;
    final String? helper = helperText;
    return switch (status) {
      CarbonFieldStatus.invalid when invalid != null => CarbonFieldRequirement(
        invalid,
      ),
      CarbonFieldStatus.warning when warning != null => CarbonFieldRequirement(
        warning,
        status: CarbonFieldStatus.warning,
      ),
      _ when helper != null => CarbonHelperText(helper, disabled: disabled),
      _ => const SizedBox.shrink(),
    };
  }
}
