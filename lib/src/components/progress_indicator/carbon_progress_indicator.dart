// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.
//
// Spec sources (Apache-2.0 Carbon Design System v11.123.0; see NOTICE):
//   styles/scss/components/progress-indicator/_progress-indicator.scss
//   react/src/components/ProgressIndicator/ProgressIndicator.tsx
//
// ProgressIndicator: a sequence of steps (complete / current / incomplete /
// invalid / disabled) with connecting lines, horizontal or vertical, with an
// optional interactive (clickable) mode.

import 'package:flutter/widgets.dart';

import '../../foundations/typography.dart';
import '../../icons/carbon_icon.dart';
import '../../icons/carbon_icons.dart';
import '../../theme/carbon_theme.dart';
import '../../theme/carbon_theme_data.dart';
import '../../utils/control_semantics.dart';
import '../../utils/control_state.dart';
import '../../utils/focus_ring.dart';
import '../../utils/interaction.dart';

/// A single step in a [CarbonProgressIndicator].
class CarbonProgressStep {
  /// Creates a progress step.
  const CarbonProgressStep({
    required this.label,
    this.secondaryLabel,
    this.invalid = false,
    this.disabled = false,
  });

  /// The step label.
  final String label;

  /// An optional secondary label beneath the label.
  final String? secondaryLabel;

  /// Whether the step is in an error state.
  final bool invalid;

  /// Whether the step is disabled.
  final bool disabled;
}

enum _StepState { complete, current, incomplete, invalid, disabled }

/// A stepper showing progress through a sequence of [steps].
///
/// When [interactive] and [onStepSelected] are supplied, enabled steps other
/// than the current one support pointer, Enter/Space, and assistive-technology
/// activation. As in Carbon, the step at [currentIndex] stays focusable and
/// announces its state, but it cannot be activated and shows the default mouse
/// cursor. The focus ring follows keyboard focus highlighting. Each step
/// announces its progress state on the same semantics node as its label and
/// activation action.
///
/// ```dart
/// CarbonProgressIndicator(
///   currentIndex: 1,
///   steps: const <CarbonProgressStep>[
///     CarbonProgressStep(label: 'Account'),
///     CarbonProgressStep(label: 'Details'),
///     CarbonProgressStep(label: 'Review'),
///   ],
/// )
/// ```
class CarbonProgressIndicator extends StatelessWidget {
  /// Creates a progress indicator.
  const CarbonProgressIndicator({
    required this.steps,
    required this.currentIndex,
    super.key,
    this.vertical = false,
    this.interactive = false,
    this.onStepSelected,
  });

  /// The steps.
  final List<CarbonProgressStep> steps;

  /// The index of the current step.
  final int currentIndex;

  /// Whether the steps stack vertically.
  ///
  /// Horizontal steps use a 128px grid and an 88px single-line label beside
  /// the glyph. Constrained hosts scroll horizontally instead of shrinking
  /// labels. Vertical steps wrap labels within 160px and grow beyond a 58px
  /// minimum when text scaling or supporting labels need more space.
  final bool vertical;

  /// Whether steps are clickable.
  final bool interactive;

  /// Called with the index of an activated step (when [interactive]).
  ///
  /// Never called for [currentIndex] or for a disabled step.
  final ValueChanged<int>? onStepSelected;

  _StepState _stateOf(int index) {
    final CarbonProgressStep step = steps[index];
    if (step.disabled) return _StepState.disabled;
    if (step.invalid) return _StepState.invalid;
    if (index < currentIndex) return _StepState.complete;
    if (index == currentIndex) return _StepState.current;
    return _StepState.incomplete;
  }

  @override
  Widget build(BuildContext context) {
    final ValueChanged<int>? onSelected = interactive ? onStepSelected : null;
    final List<Widget> children = <Widget>[
      for (int i = 0; i < steps.length; i++)
        _Step(
          step: steps[i],
          state: _stateOf(i),
          vertical: vertical,
          // Complete and current steps fill their leading line.
          lineComplete: i <= currentIndex,
          focusable: onSelected != null && !steps[i].disabled,
          // Carbon drops the current step's click handler, even when the
          // step is invalid (`ProgressIndicator.tsx:321`).
          onTap: onSelected != null && !steps[i].disabled && i != currentIndex
              ? () => onSelected(i)
              : null,
        ),
    ];

    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: vertical
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: children,
            )
          : SizedBox(
              width: steps.length * 128,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: children,
                ),
              ),
            ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.step,
    required this.state,
    required this.vertical,
    required this.lineComplete,
    required this.focusable,
    required this.onTap,
  });

  final CarbonProgressStep step;
  final _StepState state;
  final bool vertical;
  final bool lineComplete;

  /// Whether the step is a focusable step button.
  final bool focusable;

  /// Activates the step; null for an unclickable step.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    final Color lineColor = lineComplete
        ? theme.interactive
        : theme.borderSubtle00;

    final Color labelColor = state == _StepState.disabled
        ? theme.textDisabled
        : state == _StepState.invalid
        ? theme.supportError
        : theme.textPrimary;

    final Widget glyph = _StepGlyph(state: state);

    final Widget label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          step.label,
          maxLines: vertical ? null : 1,
          overflow: vertical ? TextOverflow.clip : TextOverflow.ellipsis,
          style: CarbonTypeStyles.bodyCompact01.copyWith(
            color: labelColor,
            height: 1.45,
          ),
        ),
        if (step.secondaryLabel != null)
          Text(
            step.secondaryLabel!,
            maxLines: vertical ? null : 1,
            overflow: vertical ? TextOverflow.clip : TextOverflow.ellipsis,
            style: CarbonTypeStyles.label01.copyWith(
              color: theme.textSecondary,
            ),
          ),
      ],
    );

    final Widget content = vertical
        ? ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Stack(
              children: <Widget>[
                PositionedDirectional(
                  start: 0,
                  top: 0,
                  bottom: 0,
                  width: 1,
                  child: ColoredBox(color: lineColor),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: glyph,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 160),
                          child: SizedBox(width: 160, child: label),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        : SizedBox(
            width: 128,
            child: Stack(
              children: <Widget>[
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  top: 0,
                  height: 2,
                  child: ColoredBox(color: lineColor),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: glyph,
                      ),
                      const SizedBox(width: 8),
                      SizedBox(width: 88, child: label),
                    ],
                  ),
                ),
              ],
            ),
          );

    final String progressState = switch (state) {
      _StepState.complete => 'Complete',
      _StepState.current => 'Current',
      _StepState.incomplete => 'Incomplete',
      _StepState.invalid => 'Invalid',
      _StepState.disabled => 'Disabled',
    };
    final bool selected = state == _StepState.current;
    if (onTap case final VoidCallback onTap?) {
      return CarbonControlSemantics(
        state: CarbonControlState.interactive,
        label: step.label,
        value: progressState,
        activeOptionHint: step.secondaryLabel,
        readOnlyHint: CarbonControlState.defaultReadOnlyHint,
        selected: selected,
        button: true,
        onActivate: onTap,
        builder: (FocusNode node) =>
            _StepButton(focusNode: node, onTap: onTap, child: content),
      );
    }
    if (focusable) {
      // Carbon keeps the current step an enabled, focusable button with no
      // click handler, styled `--progress-step-button--unclickable`
      // (`ProgressIndicator.tsx:314-321`).
      return Semantics(
        container: true,
        label: step.label,
        hint: step.secondaryLabel,
        value: progressState,
        selected: selected,
        enabled: true,
        button: true,
        child: _StepButton(child: content),
      );
    }
    return Semantics(
      container: true,
      label: step.label,
      hint: step.secondaryLabel,
      value: progressState,
      selected: selected,
      enabled: state != _StepState.disabled,
      child: ExcludeSemantics(child: content),
    );
  }
}

/// The focusable 48px hit region of an interactive step.
///
/// Without [onTap], the region is unclickable: it keeps focus and its focus
/// ring but ignores pointer and Enter/Space activation, shows the basic
/// cursor and has no hover state (`_progress-indicator.scss:227-247`). Its
/// own focus semantics merge into the enclosing step node.
class _StepButton extends StatelessWidget {
  const _StepButton({required this.child, this.focusNode, this.onTap});

  final Widget child;
  final FocusNode? focusNode;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: (bool focused) {
      if (focused) Scrollable.ensureVisible(context);
    },
    child: CarbonInteraction(
      focusNode: focusNode,
      readOnly: onTap == null,
      includeSemantics: onTap == null,
      onPressed: onTap,
      builder: (BuildContext context, Set<WidgetState> states) =>
          CarbonFocusRing(
            visible: states.contains(WidgetState.focused),
            inset: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: ExcludeSemantics(child: child),
            ),
          ),
    ),
  );
}

/// The 16px step glyph for a given [state].
class _StepGlyph extends StatelessWidget {
  const _StepGlyph({required this.state});

  final _StepState state;

  @override
  Widget build(BuildContext context) {
    final CarbonThemeData theme = CarbonTheme.of(context);
    switch (state) {
      case _StepState.complete:
        return CarbonIcon(
          CarbonIcons.checkmarkOutline,
          color: theme.interactive,
        );
      case _StepState.invalid:
        return CarbonIcon(CarbonIcons.warning, color: theme.supportError);
      case _StepState.current:
        return SizedBox.square(
          dimension: 16,
          child: CustomPaint(painter: _CirclePainter(theme.interactive, true)),
        );
      case _StepState.incomplete:
        return SizedBox.square(
          dimension: 16,
          child: CustomPaint(painter: _CirclePainter(theme.iconPrimary, false)),
        );
      case _StepState.disabled:
        return SizedBox.square(
          dimension: 16,
          child: CustomPaint(
            painter: _CirclePainter(theme.textDisabled, false),
          ),
        );
    }
  }
}

/// Paints a 16px step circle: an outline ring, plus a filled centre when
/// [filled] (the current step).
class _CirclePainter extends CustomPainter {
  const _CirclePainter(this.color, this.filled);

  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.width / 2 - 1;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    if (filled) {
      canvas.drawCircle(
        center,
        radius - 3,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(_CirclePainter old) =>
      old.color != color || old.filled != filled;
}
