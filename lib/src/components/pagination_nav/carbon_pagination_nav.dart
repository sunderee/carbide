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
// The visible window only moves when the current page would be hidden.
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
class CarbonPaginationNav extends StatefulWidget {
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
  ///
  /// As in Carbon, this includes activating the button of the current page.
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

  @override
  State<CarbonPaginationNav> createState() => _CarbonPaginationNavState();
}

class _CarbonPaginationNavState extends State<CarbonPaginationNav> {
  /// The number of page and overflow buttons, or 0 before the first layout.
  int _displayed = 0;

  /// The hidden pages. Kept between builds so that visible pages stay put.
  _Cuts _cuts = (front: 0, back: 0);

  final FocusNode _frontFocus = FocusNode(debugLabel: 'Carbon front overflow');
  final FocusNode _backFocus = FocusNode(debugLabel: 'Carbon back overflow');

  /// Whether the current page takes focus from an overflow that disappeared.
  bool _focusCurrentPage = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final int displayed = _displayedItems();
    if (displayed != _displayed) {
      _centerWindow(displayed);
    }
    _updateFocusTarget();
  }

  @override
  void didUpdateWidget(CarbonPaginationNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int displayed = _displayedItems();
    if (displayed != _displayed || widget.totalItems != oldWidget.totalItems) {
      _centerWindow(displayed);
    } else if (widget.page != oldWidget.page && _isHidden(widget.page)) {
      _revealPage(forward: widget.page > oldWidget.page);
    }
    _updateFocusTarget();
  }

  void _updateFocusTarget() {
    _focusCurrentPage =
        (_frontFocus.hasFocus && !_hasMenu(_cuts.front)) ||
        (_backFocus.hasFocus && !_hasMenu(_cuts.back));
  }

  @override
  void dispose() {
    _frontFocus.dispose();
    _backFocus.dispose();
    super.dispose();
  }

  bool _hasMenu(int hiddenPages) => hiddenPages > 0 && !widget.disableOverflow;

  void _centerWindow(int displayed) {
    _displayed = displayed;
    _cuts = _calculateCuts((displayed / 2).ceil() - 1);
  }

  /// Moves the window so that the current page is near the edge it came from.
  void _revealPage({required bool forward}) {
    final int backwardSplit = _displayed > 4 ? 2 : 1;
    _cuts = _calculateCuts(forward ? _displayed - 3 : backwardSplit);
  }

  /// Port of Carbon's `calculateCuts`: how many pages to hide front/back.
  ///
  /// [split] is the number of buttons before the current page.
  _Cuts _calculateCuts(int split) {
    final int total = widget.totalItems;
    if (_displayed >= total) {
      return (front: 0, back: 0);
    }
    int front = widget.page + 1 - split;
    int back = total - widget.page - (_displayed - split) + 1;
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

  /// The index of the first page that can be in the front overflow.
  int _startOffset(int page) => _displayed <= 4 && page > 1 ? 0 : 1;

  /// Port of Carbon's `pageWouldBeHidden`.
  ///
  /// The first page counts as hidden, so choosing it always moves the window
  /// back to the start.
  bool _isHidden(int page) {
    final int total = widget.totalItems;
    final bool inFront = page >= _startOffset(page) && page <= _cuts.front;
    final bool inBack = page >= total - _cuts.back - 1 && page <= total - 2;
    return page == 0 || inFront || inBack;
  }

  /// Port of Carbon's `itemsDisplayedOnPage`.
  int _displayedItems() {
    final double viewport = MediaQuery.maybeSizeOf(context)?.width ?? 0;
    final bool small = viewport > 0 && viewport <= CarbonBreakpoint.sm.width;
    final int itemsShown = widget.itemsShown;
    if (itemsShown >= 4 && !small) {
      return itemsShown;
    }
    return switch (widget.size) {
      CarbonPaginationNavSize.sm => itemsShown.clamp(4, 7),
      CarbonPaginationNavSize.md => itemsShown == 4 ? 4 : 5,
      CarbonPaginationNavSize.lg => 4,
    };
  }

  /// Requests the page [delta] away, around the ends when looping.
  void _step(int delta) =>
      widget.onChange((widget.page + delta) % widget.totalItems);

  @override
  Widget build(BuildContext context) {
    final CarbonPaginationNav(:int totalItems, :int page, :bool loop) = widget;
    final _Cuts cuts = _cuts;
    final int startOffset = _startOffset(page);

    // The prev/next carets point along the reading direction
    // (`[dir='rtl'] svg { rotate(0.5turn) }` upstream).
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final List<Widget> items = <Widget>[
      _arrow(
        icon: rtl ? CarbonIcons.caretRight : CarbonIcons.caretLeft,
        label: 'Previous page',
        onPressed: (loop || page > 0) ? () => _step(-1) : null,
      ),
    ];

    if (_displayed >= 5 || page <= 1) {
      items.add(_page(0));
    }
    if (cuts.front > 0) {
      items.add(_overflow(_frontFocus, startOffset, cuts.front));
    }
    final int midEnd = totalItems - cuts.back - 1;
    for (int i = startOffset + cuts.front; i < midEnd; i++) {
      items.add(_page(i));
    }
    if (cuts.back > 0) {
      items.add(_overflow(_backFocus, totalItems - cuts.back - 1, cuts.back));
    }
    if (totalItems > 1) {
      items.add(_page(totalItems - 1));
    }

    items.add(
      _arrow(
        icon: rtl ? CarbonIcons.caretLeft : CarbonIcons.caretRight,
        label: 'Next page',
        onPressed: (loop || page < totalItems - 1) ? () => _step(1) : null,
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
    size: widget.size.buttonSize,
    onPressed: onPressed,
  );

  // The keys keep focus on a page or an overflow when the window moves.
  Widget _page(int index) => _PageButton(
    key: ValueKey<int>(index),
    number: index + 1,
    active: index == widget.page,
    takesFocus: index == widget.page && _focusCurrentPage,
    height: widget.size.height,
    onPressed: () => widget.onChange(index),
  );

  Widget _overflow(FocusNode focusNode, int fromIndex, int count) {
    final Key key = ObjectKey(focusNode);
    return _hasMenu(count)
        ? _PageOverflow(
            key: key,
            firstPage: fromIndex,
            count: count,
            height: widget.size.height,
            focusNode: focusNode,
            onSelected: widget.onChange,
          )
        : _StaticEllipsis(key: key, height: widget.size.height);
  }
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
class _PageButton extends StatefulWidget {
  const _PageButton({
    required this.number,
    required this.active,
    required this.takesFocus,
    required this.height,
    required this.onPressed,
    super.key,
  });

  final int number;
  final bool active;

  /// Requests focus when it becomes true.
  final bool takesFocus;
  final double height;
  final VoidCallback onPressed;

  @override
  State<_PageButton> createState() => _PageButtonState();
}

class _PageButtonState extends State<_PageButton> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'Carbon page');

  @override
  void initState() {
    super.initState();
    if (widget.takesFocus) {
      _focusNode.requestFocus();
    }
  }

  @override
  void didUpdateWidget(_PageButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.takesFocus && !oldWidget.takesFocus) {
      _focusNode.requestFocus();
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int number = widget.number;
    final bool active = widget.active;
    // The text below names this node; CarbonInteraction adds tap and focus.
    return Semantics(
      container: true,
      button: true,
      selected: active,
      child: _PageCell(
        height: widget.height,
        showBar: active,
        focusNode: _focusNode,
        onPressed: widget.onPressed,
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
class _PageOverflow extends StatelessWidget {
  const _PageOverflow({
    required this.firstPage,
    required this.count,
    required this.height,
    required this.focusNode,
    required this.onSelected,
    super.key,
  });

  /// The 0-based index of the first hidden page.
  final int firstPage;
  final int count;
  final double height;
  final FocusNode focusNode;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return CarbonOverflowMenu(
      iconDescription: _overflowLabel,
      focusNode: focusNode,
      triggerBuilder: (BuildContext context, bool open, VoidCallback toggle) =>
          Semantics(
            container: true,
            button: true,
            expanded: open,
            label: _overflowLabel,
            child: _PageCell(
              height: height,
              open: open,
              focusNode: focusNode,
              onPressed: toggle,
              child: const _Ellipsis(),
            ),
          ),
      items: <Widget>[
        for (int page = firstPage; page < firstPage + count; page++)
          CarbonMenuItem(
            label: '${page + 1}',
            onPressed: () => onSelected(page),
          ),
      ],
    );
  }
}

/// A static overflow ellipsis (when overflow menus are disabled).
class _StaticEllipsis extends StatelessWidget {
  const _StaticEllipsis({required this.height, super.key});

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
