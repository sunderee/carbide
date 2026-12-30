// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of the Carbide gallery and is licensed under the Apache
// License, Version 2.0. See the LICENSE file in the project root.

import 'dart:js_interop';

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/failure_diagnostics.dart';
import 'support/progress_bar_fixture.dart';

// Carbon v11.123.0 sets aria-invalid on an error bar, reports a value of 0
// and announces Done or Error through a polite live region
// (ProgressBar.tsx:93-97, :170-172, :178-189). Flutter web renders the
// validation result as aria-invalid and the hint as aria-description, and
// speaks live regions through its own polite and assertive aria-live elements.
void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  retainIntegrationFailureDetails(binding);
  for (final TextDirection direction in TextDirection.values) {
    testWidgets('native progress bar status ${direction.name} (#455)', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final GlobalKey<ProgressBarFixtureState> key =
          GlobalKey<ProgressBarFixtureState>();
      final _Announcements announcements = _Announcements.observe();
      String stage = 'mount';
      try {
        await tester.pumpWidget(
          progressBarHost(ProgressBarFixture(key: key), direction: direction),
        );
        await _settle(tester);
        stage = 'active';
        final _Element active = _progress();
        expect(active.getAttribute('aria-invalid'), isNull);
        expect(_label(active), 'Upload 40%');
        expect(announcements.polite, isEmpty);

        stage = 'error';
        key.currentState!.showStatus(CarbonProgressBarStatus.error);
        await _settle(tester);
        final _Element error = _progress();
        expect(error.getAttribute('aria-invalid'), 'true');
        expect(_label(error), 'Upload 0%');
        expect(announcements.polite, <String>['Error']);

        stage = 'error update';
        key.currentState!.showValue(80);
        await _settle(tester);
        expect(_label(_progress()), 'Upload 0%');
        expect(announcements.polite, <String>['Error']);

        stage = 'finished';
        key.currentState!.showStatus(CarbonProgressBarStatus.finished);
        await _settle(tester);
        final _Element finished = _progress();
        expect(finished.getAttribute('aria-invalid'), isNull);
        expect(_label(finished), 'Upload 100%');
        expect(announcements.polite, <String>['Error', 'Done']);
        expect(announcements.assertive, isEmpty);
        expect(tester.takeException(), isNull);
      } catch (error, stack) {
        Error.throwWithStackTrace(
          StateError('Progress bar $stage: $error'),
          stack,
        );
      } finally {
        announcements.disconnect();
        await tester.pumpWidget(const SizedBox.shrink());
        await _settle(tester);
        semantics.dispose();
      }
    });
  }
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 5),
  );
}

/// The native progress node: the one described by the helper text.
_Element _progress() {
  final _NodeList nodes = _document.querySelectorAll('flt-semantics');
  final List<_Element> matches = <_Element>[];
  for (int i = 0; i < nodes.length; i++) {
    final _Element node = nodes.item(i)!;
    if (_description(node) == ProgressBarFixture.helperText) {
      matches.add(node);
    }
  }
  if (matches.length != 1) {
    throw StateError('Expected one described progress node: $matches');
  }
  return matches.single;
}

/// Flutter web writes a hint as aria-description where the browser supports
/// it and through aria-describedby otherwise.
String? _description(_Element node) {
  final String? description = node.getAttribute('aria-description');
  if (description != null) {
    return description;
  }
  final String? id = node.getAttribute('aria-describedby');
  return id == null ? null : _document.getElementById(id)?.textContent;
}

String _label(_Element node) =>
    (node.getAttribute('aria-label') ?? node.textContent ?? '').trim();

/// Records every message Flutter web writes to its aria-live elements.
///
/// The engine clears each message after 300ms, so polling could miss one.
/// Messages alternate a trailing no-break space to defeat a VoiceOver
/// repetition bug; it is stripped here.
class _Announcements {
  _Announcements._();

  factory _Announcements.observe() {
    final _Announcements result = _Announcements._();
    result._observer =
        _MutationObserver(
          ((JSAny? records, JSAny? observer) => result._sample()).toJS,
        )..observe(
          _document.body!,
          _ObserveOptions(childList: true, subtree: true),
        );
    return result;
  }

  late final _MutationObserver _observer;
  final List<String> polite = <String>[];
  final List<String> assertive = <String>[];
  String _lastPolite = '';
  String _lastAssertive = '';

  void _sample() {
    _lastPolite = _record('flt-announcement-polite', _lastPolite, polite);
    _lastAssertive = _record(
      'flt-announcement-assertive',
      _lastAssertive,
      assertive,
    );
  }

  static String _record(String tag, String last, List<String> heard) {
    final String text = _document.querySelector(tag)?.textContent ?? '';
    if (text.isNotEmpty && text != last) {
      heard.add(text.replaceAll('\u00A0', '').trim());
    }
    return text;
  }

  void disconnect() => _observer.disconnect();
}

@JS('document')
external _Document get _document;

extension type _Document(JSObject _) implements JSObject {
  external _NodeList querySelectorAll(String selector);
  external _Element? querySelector(String selector);
  external _Element? getElementById(String id);
  external _Element? get body;
}

extension type _NodeList(JSObject _) implements JSObject {
  external int get length;
  external _Element? item(int index);
}

extension type _Element(JSObject _) implements JSObject {
  external String? getAttribute(String name);
  external String? get textContent;
}

@JS('MutationObserver')
extension type _MutationObserver._(JSObject _) implements JSObject {
  external factory _MutationObserver(JSFunction callback);
  external void observe(_Element target, _ObserveOptions options);
  external void disconnect();
}

extension type _ObserveOptions._(JSObject _) implements JSObject {
  external factory _ObserveOptions({bool childList, bool subtree});
}
