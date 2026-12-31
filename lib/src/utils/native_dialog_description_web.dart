// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of Carbide and is licensed under the Apache License,
// Version 2.0. See the LICENSE file in the project root.

// Browser-only implementation, selected by native_dialog_description.dart.
// ignore: avoid_web_libraries_in_flutter
import 'dart:js_interop';

/// Copies a modal dialog's semantics hint to its `aria-description`.
///
/// Flutter 3.50.4 maps `Semantics.hint` to `aria-description` through its
/// generic label behavior, which the engine's route and dialog roles do not
/// install: they render the name only. The engine never writes this attribute
/// on those roles, so the two cannot conflict.
/// [identifier] must have no CSS selector metacharacters.
void syncNativeDialogDescription(String identifier, String? description) {
  final _Element? dialog = _document.querySelector(
    '[flt-semantics-identifier="$identifier"]',
  );
  if (dialog == null ||
      dialog.getAttribute('aria-description') == description) {
    return;
  }
  if (description == null) {
    dialog.removeAttribute('aria-description');
  } else {
    dialog.setAttribute('aria-description', description);
  }
}

@JS('document')
external _Document get _document;

extension type _Document(JSObject _) implements JSObject {
  external _Element? querySelector(String selector);
}

extension type _Element(JSObject _) implements JSObject {
  external String? getAttribute(String name);
  external void setAttribute(String name, String value);
  external void removeAttribute(String name);
}
