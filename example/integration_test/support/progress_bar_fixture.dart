// Copyright 2026 Bizjak Tech OÜ
//
// This file is part of the Carbide gallery and is licensed under the Apache
// License, Version 2.0. See the LICENSE file in the project root.

import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized().ensureSemantics();
  final Map<String, String> parameters = Uri.base.queryParameters;
  runApp(
    progressBarHost(
      const ProgressBarFixture(),
      direction: parameters['rtl'] == 'true'
          ? TextDirection.rtl
          : TextDirection.ltr,
    ),
  );
}

/// Real app semantics host for the progress bar status contract.
Widget progressBarHost(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
}) => WidgetsApp(
  color: const Color(0xffffffff),
  onGenerateRoute: (RouteSettings settings) => PageRouteBuilder<void>(
    settings: settings,
    pageBuilder: (_, _, _) => child,
  ),
  builder: (BuildContext context, Widget? navigator) => Directionality(
    textDirection: direction,
    child: CarbonTheme(data: CarbonThemeData.white, child: navigator!),
  ),
);

/// A progress bar with helper text whose status the contract changes.
class ProgressBarFixture extends StatefulWidget {
  const ProgressBarFixture({super.key});

  /// The bar's label.
  static const String label = 'Upload';

  /// The bar's helper text, which is also its description.
  static const String helperText = 'Uploading files';

  @override
  State<ProgressBarFixture> createState() => ProgressBarFixtureState();
}

class ProgressBarFixtureState extends State<ProgressBarFixture> {
  CarbonProgressBarStatus _status = CarbonProgressBarStatus.active;
  double _value = 40;

  /// Moves the bar to [status].
  void showStatus(CarbonProgressBarStatus status) =>
      setState(() => _status = status);

  /// Changes the value without changing the status.
  void showValue(double value) => setState(() => _value = value);

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: CarbonTheme.of(context).background,
    child: Center(
      child: SizedBox(
        width: 280,
        child: CarbonProgressBar(
          label: ProgressBarFixture.label,
          value: _value,
          status: _status,
          helperText: ProgressBarFixture.helperText,
        ),
      ),
    ),
  );
}
