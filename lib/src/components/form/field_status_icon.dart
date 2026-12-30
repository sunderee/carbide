// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   react/src/internal/useNormalizedInputProps.tsx (icon = WarningFilled)
//   react/src/components/{Select,Dropdown,ComboBox,MultiSelect,
//     FilterableMultiSelect,DatePickerInput}

import 'package:flutter/widgets.dart';

import '../../icons/carbon_icon.dart';
import '../../icons/carbon_icons.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';
import 'carbon_form.dart' show CarbonFieldStatus;

/// The validation glyph a Carbon field draws at its inline end.
///
/// Every text-entry and picker field shares this glyph so the families can't
/// drift apart: invalid draws `WarningFilled` in `support-error`, and warning
/// draws `WarningAltFilled` in `support-warning`. Carbon reserves
/// `ErrorFilled` for notifications, progress and loading states. Renders
/// nothing for [CarbonFieldStatus.none]; callers that reserve spacing around
/// the icon check the status first.
class CarbonFieldStatusIcon extends StatelessWidget {
  /// Creates the status glyph for [status].
  const CarbonFieldStatusIcon(this.status, {super.key, this.size = 16});

  /// The validation status to draw.
  final CarbonFieldStatus status;

  /// The glyph size in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    return switch (status) {
      CarbonFieldStatus.invalid => CarbonIcon(
        CarbonIcons.warningFilled,
        size: size,
        color: theme.supportError,
      ),
      CarbonFieldStatus.warning => CarbonIcon(
        CarbonIcons.warningAltFilled,
        size: size,
        color: theme.supportWarning,
      ),
      CarbonFieldStatus.none => const SizedBox.shrink(),
    };
  }
}
