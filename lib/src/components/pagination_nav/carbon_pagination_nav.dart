// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System; see NOTICE):
//   styles/scss/components/pagination-nav/_pagination-nav.scss
//   react/src/components/PaginationNav/PaginationNav.tsx
//
// PaginationNav is page-number navigation (‹ 1 2 … N ›), distinct from the
// item-range Pagination. When the pages exceed `itemsShown` the middle
// collapses into overflow menus of the hidden pages (Carbon's calculateCuts).
//
// The ellipsis sits 4px below the centre, near the baseline of the numbers:
// `__select-icon` is 16px tall and starts at `calc(50% - 4px)`.

import 'package:flutter/widgets.dart';

import '../../foundations/layout.dart';
import '../../foundations/typography.dart';
import '../../icons/carbon_icon.dart';
import '../../icons/carbon_icon_data.dart';
import '../../icons/carbon_icons.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';
import '../../utils/focus_ring.dart';
import '../../utils/interaction.dart';
import '../button/carbon_button.dart';
import '../icon_button/carbon_icon_button.dart';
import '../menu/carbon_menu.dart';
import '../overflow_menu/carbon_overflow_menu.dart';

/// The button height of a [CarbonPaginationNav].
enum CarbonPaginationNavSize {
  /// 32px.
  sm(32, CarbonButtonSize.sm),

  /// 40px.
  md(40, CarbonButtonSize.md),

  /// 48px — the default.
  lg(48, CarbonButtonSize.lg);

  const CarbonPaginationNavSize(this.height, this.buttonSize);

  /// The button edge length in logical pixels.
  final double height;

  /// The matching direction-button size.
  final CarbonButtonSize buttonSize;
}

/// The number of hidden pages on each side of the visible window.
typedef _Cuts = ({int front, int back});

/// Page-number navigation with previous/next arrows and overflow truncation.
///
/// Controlled: [page] is the 0-based current page and [onChange] reports the
/// requested page. When more than [itemsShown] pages exist, the middle
/// collapses into overflow menus.
///
/// ```dart
/// CarbonPaginationNav(
///   totalItems: 20,
///   page: _page,
///   onChange: (int p) => setState(() => _page = p),
/// )
/// ```
class CarbonPaginationNav extends StatelessWidget {
  /// Creates a pagination nav.
  const CarbonPaginationNav({
    required this.totalItems,
    required this.page,
    required this.onChange,
    super.key,
    this.itemsShown = 10,
    this.loop = false,
    this.size = CarbonPaginationNavSize.lg,
    this.disableOverflow = false,
  }) : assert(totalItems > 0, 'totalItems must be positive'),
       assert(
         page >= 0 && page < totalItems,
         'page must be within 0..totalItems-1',
       );

  /// The total number of pages.
  final int totalItems;

  /// The current page (0-based).
  final int page;

  /// Called with the requested page index.
  final ValueChanged<int> onChange;

  /// The number of page buttons to show before collapsing.
  ///
  /// Overflow buttons count towards it. As in Carbon, values below 4 and
  /// viewports of at most [CarbonBreakpoint.sm] use a count that depends on
  /// [size]: 4 for `lg`, 5 for `md` (or 4 when requested), and 4 to 7 for `sm`.
  final int itemsShown;

  /// Whether the arrows wrap around at the first/last page.
  final bool loop;

  /// The button size.
  final CarbonPaginationNavSize size;

  /// Whether to render overflow as a static ellipsis instead of a menu.
  final bool disableOverflow;

  /// Port of Carbon's `calculateCuts`: how many pages to hide front/back.
  static _Cuts _calculateCuts(int page, int total, int displayed) {
    if (displayed >= total) {
      return (front: 0, back: 0);
    }
    final int split = (displayed / 2).ceil() - 1;
    int front = page + 1 - split;
    int back = total - page - (displayed - split) + 1;
    if (front <= 1) {
      if (front <= 0) {
        back -= front.abs() + 1;
      }
      front = 0;
    }
    if (back <= 1) {
      if (back <= 0) {
        front -= back.abs() + 1;
      }
      back = 0;
    }
    return (front: front, back: back);
  }

  /// Port of Carbon's `itemsDisplayedOnPage`.
  int _displayedItems(BuildContext context) {
    final double viewport = MediaQuery.maybeSizeOf(context)?.width ?? 0;
    final bool small = viewport > 0 && viewport <= CarbonBreakpoint.sm.width;
    if (itemsShown >= 4 && !small) {
      return itemsShown;
    }
    return switch (size) {
      CarbonPaginationNavSize.sm => itemsShown.clamp(4, 7),
      CarbonPaginationNavSize.md => itemsShown == 4 ? 4 : 5,
      CarbonPaginationNavSize.lg => 4,
    };
  }

  void _go(int index) {
    if (index >= 0 && index < totalItems && index != page) {
      onChange(index);
    } else if (loop) {
      onChange((index + totalItems) % totalItems);
    }
  }

  @override
  Widget build(BuildContext context) {
    final int displayed = _displayedItems(context);
    final _Cuts cuts = _calculateCuts(page, totalItems, displayed);
    final int startOffset = (displayed <= 4 && page > 1) ? 0 : 1;

    // The prev/next carets point along the reading direction
    // (`[dir='rtl'] svg { rotate(0.5turn) }` upstream).
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final List<Widget> items = <Widget>[
      _arrow(
        icon: rtl ? CarbonIcons.caretRight : CarbonIcons.caretLeft,
        label: 'Previous page',
        onPressed: (loop || page > 0) ? () => _go(page - 1) : null,
      ),
    ];

    if (displayed >= 5 || (displayed <= 4 && page <= 1)) {
      items.add(_page(0));
    }
    if (cuts.front > 0) {
      items.add(_overflow(startOffset, cuts.front));
    }
    final int midEnd = totalItems - cuts.back - 1;
    for (int i = startOffset + cuts.front; i < midEnd; i++) {
      items.add(_page(i));
    }
    if (cuts.back > 0) {
      items.add(_overflow(totalItems - cuts.back - 1, cuts.back));
    }
    if (totalItems > 1) {
      items.add(_page(totalItems - 1));
    }

    items.add(
      _arrow(
        icon: rtl ? CarbonIcons.caretLeft : CarbonIcons.caretRight,
        label: 'Next page',
        onPressed: (loop || page < totalItems - 1) ? () => _go(page + 1) : null,
      ),
    );

    return _PageStatus(
      label: 'Page ${page + 1} of $totalItems',
      child: Row(mainAxisSize: MainAxisSize.min, children: items),
    );
  }

  Widget _arrow({
    required CarbonIconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) => CarbonIconButton(
    icon: icon,
    label: label,
    kind: CarbonButtonKind.ghost,
    size: size.buttonSize,
    onPressed: onPressed,
  );

  Widget _page(int index) => _PageButton(
    number: index + 1,
    active: index == page,
    height: size.height,
    onPressed: () => _go(index),
  );

  Widget _overflow(int fromIndex, int count) => disableOverflow
      ? _StaticEllipsis(height: size.height)
      : _PageOverflow(
          firstPage: fromIndex,
          count: count,
          height: size.height,
          onSelected: _go,
        );
}

/// The accessible name of the overflow control.
const String _overflowLabel = 'More pages';

/// Names the navigation and announces later page changes.
///
/// Platforms announce a live region when it first appears, so it only becomes
/// live once the page changes. Carbon's `aria-live` element is silent on load.
class _PageStatus extends StatefulWidget {
  const _PageStatus({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  State<_PageStatus> createState() => _PageStatusState();
}

class _PageStatusState extends State<_PageStatus> {
  bool _changed = false;

  @override
  void didUpdateWidget(_PageStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    _changed = _changed || widget.label != oldWidget.label;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    liveRegion: _changed,
    label: widget.label,
    child: widget.child,
  );
}

/// A single page-number button.
class _PageButton extends StatelessWidget {
  const _PageButton({
    required this.number,
    required this.active,
    required this.height,
    required this.onPressed,
  });

  final int number;
  final bool active;
  final double height;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    // The text below names this node; CarbonInteraction adds tap and focus.
    return Semantics(
      container: true,
      button: true,
      selected: active,
      child: _PageCell(
        height: height,
        showBar: active,
        onPressed: onPressed,
        child: Text(
          '$number',
          semanticsLabel: active ? 'Active, Page $number' : 'Page $number',
          style: CarbonTypeStyles.bodyCompact01.copyWith(
            height: 1,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: CarbonTheme.of(context).textPrimary,
          ),
        ),
      ),
    );
  }
}

/// The interactive surface shared by page numbers and overflow triggers.
class _PageCell extends StatelessWidget {
  const _PageCell({
    required this.height,
    required this.onPressed,
    required this.child,
    this.showBar = false,
    this.open = false,
    this.focusNode,
  });

  final double height;
  final VoidCallback onPressed;
  final Widget child;

  /// Whether to draw the current-page bar.
  final bool showBar;

  /// Whether the menu of an overflow trigger is open.
  final bool open;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    return CarbonInteraction(
      onPressed: onPressed,
      focusNode: focusNode,
      builder: (BuildContext context, Set<WidgetState> states) =>
          CarbonFocusRing(
            visible: states.contains(WidgetState.focused),
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: <Widget>[
                Container(
                  constraints: BoxConstraints(
                    minWidth: height,
                    minHeight: height,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: CarbonSpacing.spacing02,
                  ),
                  decoration: BoxDecoration(
                    color: switch (states.contains(WidgetState.hovered)) {
                      true => theme.backgroundHover,
                      false when open => theme.backgroundSelected,
                      false => const Color(0x00000000),
                    },
                  ),
                  child: Center(widthFactor: 1, heightFactor: 1, child: child),
                ),
                if (showBar)
                  SizedBox(
                    width: CarbonSpacing.spacing05,
                    height: CarbonSpacing.spacing02,
                    child: ColoredBox(color: theme.borderInteractive),
                  ),
              ],
            ),
          ),
    );
  }
}

/// An ellipsis that opens a menu of the hidden pages.
class _PageOverflow extends StatefulWidget {
  const _PageOverflow({
    required this.firstPage,
    required this.count,
    required this.height,
    required this.onSelected,
  });

  /// The 0-based index of the first hidden page.
  final int firstPage;
  final int count;
  final double height;
  final ValueChanged<int> onSelected;

  @override
  State<_PageOverflow> createState() => _PageOverflowState();
}

class _PageOverflowState extends State<_PageOverflow> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'Carbon page overflow');

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int firstPage = widget.firstPage;
    return CarbonOverflowMenu(
      iconDescription: _overflowLabel,
      focusNode: _focusNode,
      triggerBuilder: (BuildContext context, bool open, VoidCallback toggle) =>
          Semantics(
            container: true,
            button: true,
            expanded: open,
            label: _overflowLabel,
            child: _PageCell(
              height: widget.height,
              open: open,
              focusNode: _focusNode,
              onPressed: toggle,
              child: const _Ellipsis(),
            ),
          ),
      items: <Widget>[
        for (int page = firstPage; page < firstPage + widget.count; page++)
          CarbonMenuItem(
            label: '${page + 1}',
            onPressed: () => widget.onSelected(page),
          ),
      ],
    );
  }
}

/// A static overflow ellipsis (when overflow menus are disabled).
class _StaticEllipsis extends StatelessWidget {
  const _StaticEllipsis({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: false,
    label: _overflowLabel,
    child: SizedBox.square(
      dimension: height,
      child: const Center(child: _Ellipsis()),
    ),
  );
}

/// Carbon's horizontal ellipsis, 4px below the centre.
class _Ellipsis extends StatelessWidget {
  const _Ellipsis();

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(0, CarbonSpacing.spacing02),
    child: const CarbonIcon(CarbonIcons.overflowMenuHorizontal),
  );
}
