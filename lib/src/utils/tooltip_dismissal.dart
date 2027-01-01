// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:flutter/widgets.dart';

/// Asks the enclosing tooltip to close because its trigger was activated.
///
/// Mirrors `closeOnActivation`, which Carbon's `IconButton` passes to its
/// tooltip. The tooltip stays closed until the pointer re-enters the trigger or
/// focus leaves it.
class TooltipDismissNotification extends Notification {
  /// Creates the request; dispatch it from a context below the tooltip.
  const TooltipDismissNotification();
}
