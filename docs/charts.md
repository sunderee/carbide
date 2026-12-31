# Charts

Carbon Charts are out of scope for `package:carbide`. The package has no chart
widgets and won't gain them one at a time. To draw a chart in a Carbide app, use
a Flutter chart library and give it Carbon's tokens, as described below.

## Why charts are out of scope

Upstream, charts are a separate product. [`@carbon/charts`][carbon-charts] has
its own repository and release cadence, and it depends on D3. Its surface area
is comparable to the entire component library that Carbide ports.

A later milestone remains open for a charts port. It has no date, and whether it
would ship as a separate package, such as `carbide_charts`, is undecided. That
work needs its own proposal covering scope, staging and maintenance cost. The
decision is recorded in [#357](https://github.com/sunderee/carbide/issues/357).

## Theme a third-party chart library

Most Flutter chart libraries accept a `Color` for each mark and a `TextStyle`
for each label. Read the colors from `CarbonTheme.of(context)` in `build`, so
the chart follows theme changes and the high-contrast preference.

### Axes, labels and tooltips

These roles follow the styles in `@carbon/charts` v1.27.28:

| Chart part | Color | Text style |
| --- | --- | --- |
| Title | `textPrimary` | `CarbonTypeStyles.headingCompact02` |
| Axis title | `textPrimary` | `CarbonTypeStyles.label01`, semibold |
| Tick and legend labels | `textSecondary` | `CarbonTypeStyles.label01` |
| Axis line and zero line | `borderStrong01` | |
| Grid lines | `layerAccent01` | |
| Tooltip surface | `layer02` | |
| Tooltip text | `textPrimary` | `CarbonTypeStyles.label01` |

Upstream sets tick and legend labels in IBM Plex Sans Condensed. Carbide doesn't
bundle that family, so the table uses IBM Plex Sans.

`CarbonTypeStyles` carry no color. Add one with `copyWith`. They already name
the bundled font with its package prefix, so they work in any library that takes
a `TextStyle`.

### Series colors

`CarbonThemeData` has no chart color tokens. Take series colors from
`CarbonColors`, using Carbon's [categorical palette][palettes]. Apply it in
order: the sequence is chosen to maximize contrast between neighbors.

```dart
import 'package:carbide/carbide.dart';
import 'package:flutter/widgets.dart';

const List<Color> _lightSeries = [
  CarbonColors.purple70,
  CarbonColors.cyan50,
  CarbonColors.teal70,
  CarbonColors.magenta70,
  CarbonColors.red50,
  CarbonColors.red90,
  CarbonColors.green60,
  CarbonColors.blue80,
  CarbonColors.magenta50,
  CarbonColors.yellow50,
  CarbonColors.teal50,
  CarbonColors.cyan90,
  CarbonColors.orange70,
  CarbonColors.purple50,
];

const List<Color> _darkSeries = [
  CarbonColors.purple60,
  CarbonColors.cyan40,
  CarbonColors.teal60,
  CarbonColors.magenta40,
  CarbonColors.red50,
  CarbonColors.red10,
  CarbonColors.green30,
  CarbonColors.blue50,
  CarbonColors.magenta60,
  CarbonColors.yellow40,
  CarbonColors.teal40,
  CarbonColors.cyan20,
  CarbonColors.orange60,
  CarbonColors.purple30,
];

/// Carbon's categorical chart colors for [theme], in the required order.
List<Color> chartSeriesColors(CarbonThemeData theme) =>
    switch (theme.brightness) {
      Brightness.light => _lightSeries,
      Brightness.dark => _darkSeries,
    };
```

Carbon also publishes shorter palettes for a known number of categories, plus
sequential and diverging ones. Use `supportError`, `supportWarning` and
`supportSuccess` only when a color reports status.

### Example

This line chart uses [`fl_chart`](https://pub.dev/packages/fl_chart) 1.3.2 as an
illustration. Carbide doesn't depend on it, and its CI doesn't test it.

```dart
import 'package:carbide/carbide.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/widgets.dart';

class RequestsChart extends StatelessWidget {
  const RequestsChart({required this.series, super.key});

  final List<List<FlSpot>> series;

  @override
  Widget build(BuildContext context) {
    final theme = CarbonTheme.of(context);
    final colors = chartSeriesColors(theme);
    final axisLine = BorderSide(color: theme.borderStrong01);
    final gridLine = FlLine(color: theme.layerAccent01, strokeWidth: 1);
    final tickStyle = CarbonTypeStyles.label01.copyWith(
      color: theme.textSecondary,
    );
    final ticks = AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 40,
        getTitlesWidget: (value, meta) => SideTitleWidget(
          meta: meta,
          child: Text(meta.formattedValue, style: tickStyle),
        ),
      ),
    );

    return LineChart(
      LineChartData(
        backgroundColor: theme.background,
        gridData: FlGridData(
          getDrawingHorizontalLine: (_) => gridLine,
          getDrawingVerticalLine: (_) => gridLine,
        ),
        borderData: FlBorderData(
          border: Border(left: axisLine, bottom: axisLine),
        ),
        titlesData: FlTitlesData(
          leftTitles: ticks,
          bottomTitles: ticks,
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => theme.layer02,
            getTooltipItems: (spots) => [
              for (final spot in spots)
                LineTooltipItem(
                  '${spot.y}',
                  CarbonTypeStyles.label01.copyWith(color: theme.textPrimary),
                ),
            ],
          ),
        ),
        lineBarsData: [
          for (final (index, spots) in series.indexed)
            LineChartBarData(
              spots: spots,
              color: colors[index % colors.length],
              dotData: const FlDotData(show: false),
            ),
        ],
      ),
    );
  }
}
```

### Contrast and accessibility

On the page `background`, every categorical color reaches 3:1 in all four
themes. Raised dark surfaces are different. On Gray 90's `layer01` and Gray
100's `layer02`, purple 60, teal 60, magenta 60 and orange 60 drop to 2.3:1, so
keep dark charts on the page background.

The series colors are palette constants and don't change under high contrast.
Axis lines and labels do, because they come from the theme.

Don't rely on color alone. Label the data directly where there's room, or add
texture to the marks; Carbon's [legend guidance][legends] recommends both.
Semantics, keyboard access and text scaling depend on the chart library you
choose, and Carbide's accessibility checks don't cover them.

[carbon-charts]: https://github.com/carbon-design-system/carbon-charts
[palettes]: https://carbondesignsystem.com/data-visualization/color-palettes/
[legends]: https://carbondesignsystem.com/data-visualization/legends/
