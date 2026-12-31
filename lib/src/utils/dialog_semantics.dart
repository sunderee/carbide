// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'native_dialog_description.dart';

/// Marks the title that names an enclosing [CarbonDialogSemantics].
class CarbonDialogNameSource extends StatelessWidget {
  /// Creates a name source.
  const CarbonDialogNameSource({
    required this.name,
    required this.child,
    super.key,
  });

  /// The name the title contributes.
  final String name;

  /// The visible title.
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MetaData(metaData: _NameMarker(name), child: child);
}

/// Marks the body whose text can describe a [CarbonDialogSemantics].
class CarbonDialogDescriptionSource extends StatelessWidget {
  /// Creates a description source.
  const CarbonDialogDescriptionSource({required this.child, super.key});

  /// The visible body.
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MetaData(metaData: const _DescriptionMarker(), child: child);
}

class _NameMarker {
  const _NameMarker(this.name);
  final String name;
}

class _DescriptionMarker {
  const _DescriptionMarker();
}

/// The semantics node of a dialog surface: its name and description.
///
/// A modal surface is a named route; a non-modal surface is a named group that
/// does not scope a route.
///
/// Neither sets `SemanticsRole.dialog`. On the web that role adds `aria-modal`,
/// and Flutter 3.50.4 then moves its live region into the dialog for each
/// announcement. Overlapping announcements, such as arrowing through a picker,
/// leave it there, so closing the dialog silences the rest of the app. The
/// page behind a modal is already blocked from semantics.
///
/// Titles and bodies are caller-composed, so both fallbacks are read from the
/// render tree when semantics are assembled. That names the route in the same
/// frame it appears, which is when platforms announce it.
class CarbonDialogSemantics extends SingleChildRenderObjectWidget {
  /// Creates the semantics node of a dialog surface.
  const CarbonDialogSemantics({
    required this.modal,
    required Widget super.child,
    super.key,
    this.label,
    this.description,
    this.describedByBody = false,
  });

  /// Whether the surface scopes a route.
  final bool modal;

  /// The name; when blank, the first [CarbonDialogNameSource] is used.
  final String? label;

  /// The description. An empty string suppresses [describedByBody].
  final String? description;

  /// Whether a null [description] falls back to the text of the
  /// [CarbonDialogDescriptionSource].
  final bool describedByBody;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDialogSemantics(this, Directionality.of(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderDialogSemantics).update(
        this,
        Directionality.of(context),
      );
}

class _RenderDialogSemantics extends RenderProxyBox {
  _RenderDialogSemantics(this._widget, this._textDirection);

  static int _nextId = 0;

  final String _identifier = 'carbide-dialog-${_nextId++}';
  CarbonDialogSemantics _widget;
  TextDirection _textDirection;
  (String?, String?)? _reported;
  bool _watching = false;

  void update(CarbonDialogSemantics widget, TextDirection textDirection) {
    _widget = widget;
    _textDirection = textDirection;
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _watch();
  }

  /// Follows title and body changes that rebuild only the caller's subtree.
  ///
  /// Post-frame callbacks run only after frames that were needed anyway.
  void _watch() {
    if (_watching) return;
    _watching = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _watching = false;
      if (!attached) return;
      if (owner?.semanticsOwner != null) _reconcile();
      _watch();
    });
  }

  void _reconcile() {
    final (String?, String?) current = (_name, _description);
    if (_reported != current) {
      _reported = current;
      markNeedsSemanticsUpdate();
    }
    if (kIsWeb && _widget.modal) {
      syncNativeDialogDescription(_identifier, current.$2);
    }
  }

  String? get _name =>
      _nonBlank(_widget.label) ?? _nonBlank(_find<_NameMarker>(this)?.$1.name);

  String? get _description {
    if (_widget.description != null || !_widget.describedByBody) {
      return _nonBlank(_widget.description);
    }
    final RenderObject? body = _find<_DescriptionMarker>(this)?.$2;
    if (body == null) return null;
    final List<String> parts = <String>[];
    _collectText(body, parts);
    return _nonBlank(parts.join(' '));
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    final (String? name, String? description) = _reported = (
      _name,
      _description,
    );
    config
      ..isSemanticBoundary = true
      ..explicitChildNodes = true
      ..identifier = _identifier
      ..textDirection = _textDirection;
    if (_widget.modal) {
      config
        ..scopesRoute = true
        ..namesRoute = name != null;
    }
    if (name != null) config.label = name;
    if (description != null) config.hint = description;
  }
}

String? _nonBlank(String? text) =>
    text == null || text.trim().isEmpty ? null : text.trim();

/// The first [MetaData] marker of type [T] below [root], in tree order.
(T, RenderObject)? _find<T extends Object>(RenderObject root) {
  (T, RenderObject)? found;
  void visit(RenderObject node) {
    if (found != null) return;
    if (node case RenderMetaData(:final T metaData)) {
      found = (metaData, node);
    } else {
      node.visitChildren(visit);
    }
  }

  root.visitChildren(visit);
  return found;
}

/// Collects the text that assistive technology can read below [node].
void _collectText(RenderObject node, List<String> parts) {
  final String? text = switch (node) {
    RenderSemanticsAnnotations() => node.properties.label,
    RenderParagraph() => node.text.toPlainText(includePlaceholders: false),
    _ => null,
  };
  if (_nonBlank(text) case final String readable) parts.add(readable);
  node.visitChildrenForSemantics(
    (RenderObject child) => _collectText(child, parts),
  );
}
