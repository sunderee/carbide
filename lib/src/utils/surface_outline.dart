// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:flutter/widgets.dart';

import '../theme/carbon_theme_data.dart';

/// Resolves a `$border-inverse` outline drawn on a normal surface.
///
/// This is `borderInverse`, except on a high-contrast theme. There
/// `borderInverse` is a mid-gray that contrasts with both the page and
/// `backgroundInverse`, but no single color reaches 3:1 against an inverse
/// surface and the deeper dark layers. It also cannot carry `textInverse`. The
/// boundary ink meets both on every layer.
Color surfaceOutlineColor(CarbonThemeData theme) =>
    // Derivation is cached and idempotent, so only a derived theme is its own
    // high-contrast adaptation.
    identical(CarbonThemeData.highContrast(theme), theme)
    ? theme.borderStrong01
    : theme.borderInverse;
