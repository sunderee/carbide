// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/data-table/action/_data-table-action.scss
//   react/src/components/DataTable/TableToolbarSearch.tsx

import 'package:flutter/widgets.dart';

/// Marks descendant expandable searches as a table toolbar search.
///
/// Upstream `TableToolbarSearch` renders a `Search` without `onExpand`, so it
/// never receives the `ExpandableSearch` magnifier states or tooltip. Its
/// collapsed container keeps the `$field-hover` fill and the default
/// `$icon-secondary` magnifier, with no pressed fill and no tooltip. This
/// scope is internal and is not exported from the package barrel.
class TableToolbarSearchScope extends InheritedWidget {
  /// Applies the table toolbar treatment to searches within [child].
  const TableToolbarSearchScope({super.key, required super.child});

  /// Whether [context] is inside a table toolbar search.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TableToolbarSearchScope>() !=
      null;

  @override
  bool updateShouldNotify(TableToolbarSearchScope oldWidget) => false;
}
