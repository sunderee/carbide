#!/usr/bin/env python3
"""Independent upstream readers and unsupported token-source regressions.

Each independent reader gets a small fixture that runs without the Carbon
submodule, including a deliberately corrupted Dart value it must report.
"""

import ast
import json
from pathlib import Path
import tempfile
import unittest
from check_upstream_colors import compare, parse_snapshot
import check_upstream_layout
import check_upstream_motion
import check_upstream_themes
import check_upstream_type
from generate_carbon_layout import dimension, emit_fixed_layout
from generate_carbon_motion import parse as parse_motion, emit as emit_motion

TOOL = Path(__file__).resolve().parent
READERS = ['check_upstream_colors', 'check_upstream_themes', 'check_upstream_type',
           'check_upstream_layout', 'check_upstream_motion', 'independent_readers']

SNAPSHOT = '''exports[`@carbon/colors public API JavaScript exports 1`] = `
[
  "blue60: "#0f62fe"",
  "blue.60: "#0f62fe"",
]
`;'''


class IndependentColorsTest(unittest.TestCase):
    def test_wrong_generated_value_fails_independent_reader(self):
        self.assertEqual(compare(SNAPSHOT, 'static const Color blue60 = Color(0xFF0F62FE);'), 1)
        with self.assertRaisesRegex(ValueError, 'blue60'):
            compare(SNAPSHOT, 'static const Color blue60 = Color(0xFF000000);')
        with self.assertRaisesRegex(ValueError, 'Color API differs'):
            compare(SNAPSHOT, '')

    def test_unknown_snapshot_expression_fails_closed(self):
        with self.assertRaisesRegex(ValueError, 'Unsupported JS snapshot'):
            parse_snapshot(SNAPSHOT.replace('#0f62fe', 'rgb(1, 2, 3)'))


class TokenUnitsTest(unittest.TestCase):
    def test_layout_unit_conversions_and_unknown_units(self):
        self.assertEqual(dimension({'$type': 'dimension', '$value': {'value': 1.25, 'unit': 'rem'}}), 20)
        self.assertEqual(dimension({'$type': 'dimension', '$value': {'value': 24, 'unit': 'px'}}), 24)
        with self.assertRaisesRegex(ValueError, 'Unsupported layout'):
            dimension({'$type': 'dimension', '$value': {'value': 2, 'unit': 'em'}})

    def test_unknown_motion_unit_fails(self):
        data = {'duration': {'fast': {'01': {'$type': 'duration', '$value': {'unit': 's', 'value': 70}}}}, 'easing': {}}
        with self.assertRaisesRegex(ValueError, 'Unsupported duration'):
            parse_motion(data)

    def test_new_motion_family_requires_public_api_review(self):
        source = 'static const Duration fast01 = Duration(milliseconds: 70);'
        with self.assertRaisesRegex(ValueError, 'Duration family changed'):
            emit_motion(source, {'fast01': 70, 'fast03': 180}, {})

    def test_layout_family_and_grid_expression_changes_fail(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            token = lambda pixels: {'$type': 'dimension', '$value': {'value': pixels / 16, 'unit': 'rem'}}
            data = {'spacing': {'spacing-01': token(2)}, 'container': {'container-01': token(24)}, 'size': {'size-xs': token(24)}, 'icon-size': {'icon-size-01': token(16)}}
            source = '\n'.join(f'abstract final class {name} {{\n  static const double {field} = {value};\n}}' for name, field, value in [('CarbonSpacing', 'spacing01', 2), ('CarbonContainer', 'container01', 24), ('CarbonSize', 'xSmall', 24), ('CarbonIconSize', 'iconSize01', 16)])
            changed = json.loads(json.dumps(data))
            changed['spacing']['spacing-14'] = token(160)
            with self.assertRaisesRegex(ValueError, 'family changed'):
                emit_fixed_layout(source, changed)
            grid = directory / 'grid.scss'
            grid.write_text('$grid-breakpoints: (\n  sm: (\n    columns: 4,\n    margin: 0,\n    width: calc(20rem + 1px),\n  ),\n) !default;')
            with self.assertRaisesRegex(ValueError, 'Unsupported breakpoint expression'):
                emit_fixed_layout(source, data, grid)



class ReaderIndependenceTest(unittest.TestCase):
    def test_readers_import_no_generator(self):
        for reader in READERS:
            tree = ast.parse((TOOL / f'{reader}.py').read_text())
            modules = {alias.name for node in ast.walk(tree) if isinstance(node, ast.Import) for alias in node.names}
            modules |= {node.module for node in ast.walk(tree) if isinstance(node, ast.ImportFrom)}
            forbidden = {module for module in modules if module.startswith('generate_carbon') or module == 'generation_check'}
            self.assertEqual(forbidden, set(), reader)


def srgb(hex_value, **extra):
    components = [round(int(hex_value[index:index + 2], 16) / 255, 6) for index in (1, 3, 5)]
    return {'$type': 'color', '$value': {'colorSpace': 'srgb', 'components': components, 'hex': hex_value, **extra}}


def pointer(path, **extra):
    return {'$type': 'color', '$value': {'colorSpace': {'$ref': f'#/{path}/$value/colorSpace'},
                                         'components': {'$ref': f'#/{path}/$value/components'}, **extra}}


PALETTE = {'white': srgb('#ffffff'), 'gray': {'50': srgb('#8d8d8d'), '100': srgb('#161616')}}
COLORS_DART = """abstract final class CarbonColors {
  static const Color white = Color(0xFFFFFFFF);
  static const Color gray50 = Color(0xFF8D8D8D);
  static const Color gray100 = Color(0xFF161616);
}"""
THEME_DART = """class CarbonThemeData {
  final Brightness brightness;
  final Color background;
  final Color backgroundActive;
  final Color focus;
  final Color? statusRed;

  const CarbonThemeData({
    required this.brightness,
    Color? statusRed,
  }) : statusRed =
           statusRed ??
           (brightness == Brightness.dark
               ? const Color.from(
                   alpha: 1.0,
                   red: 22 / 255,
                   green: 22 / 255,
                   blue: 22 / 255,
                 )
               : CarbonColors.white);
""" + ''.join(f"""
  static final CarbonThemeData {field} = CarbonThemeData(
    brightness: Brightness.{'dark' if dark else 'light'},
    background: CarbonColors.{'gray100' if dark else 'white'},
    backgroundActive: _alpha(
      CarbonColors.gray50,
      0.5,
    ),
    focus: const Color(0xFF8D8D8D),
    statusRed: CarbonColors.{'gray100' if dark else 'white'},
  );
""" for field, dark in [('white', False), ('gray10', False), ('gray90', True), ('gray100', True)]) + '}\n'


def theme_documents(dark):
    theme = {'$extensions': {'com.ibm.carbon': {'color-scheme': 'dark' if dark else 'light'}},
             'background': {'$type': 'color', '$value': '{gray.100}' if dark else '{white}'},
             'background-active': pointer('gray/50', alpha=0.5),
             'focus': srgb('#8d8d8d')}
    status = {'status-red': {'$type': 'color', '$value': '{background}'}}
    return [theme, status]


def themes(**changes):
    documents = {slug: theme_documents(slug in ('g90', 'g100')) for slug in ('white', 'g10', 'g90', 'g100')}
    for slug, (index, token, value) in changes.items():
        documents[slug][index][token] = value
    return documents


class IndependentThemesTest(unittest.TestCase):
    def test_fixture_values_defaults_and_brightness_match(self):
        self.assertEqual(check_upstream_themes.compare(PALETTE, themes(), COLORS_DART, THEME_DART), 20)

    def test_corrupted_dart_values_are_reported(self):
        corruptions = {
            'backgroundActive: #8D8D8D@0.4': THEME_DART.replace('      0.5,', '      0.4,', 1),
            'focus: #8D8D8E@1': THEME_DART.replace('Color(0xFF8D8D8D)', 'Color(0xFF8D8D8E)', 1),
            'gray90.brightness': THEME_DART.replace('brightness: Brightness.dark', 'brightness: Brightness.light', 1),
            'default statusRed for g90': THEME_DART.replace('red: 22 / 255', 'red: 23 / 255'),
            'shadow: no upstream white token': THEME_DART.replace('    focus:', '    shadow: CarbonColors.white,\n    focus:', 1),
            r"white: no value or default for \['focus'\]": THEME_DART.replace('    focus: const Color(0xFF8D8D8D),\n', '', 1),
        }
        for message, source in corruptions.items():
            with self.subTest(message), self.assertRaisesRegex(ValueError, message):
                check_upstream_themes.compare(PALETTE, themes(), COLORS_DART, source)

    def test_pointer_colors_are_opaque_without_their_own_alpha(self):
        changed = themes(white=(0, 'background-active', pointer('gray/50')))
        with self.assertRaisesRegex(ValueError, r'white.backgroundActive: #8D8D8D@0.5, upstream #8D8D8D@1'):
            check_upstream_themes.compare(PALETTE, changed, COLORS_DART, THEME_DART)

    def test_inconsistent_or_unknown_upstream_values_fail_closed(self):
        bad_hex = srgb('#8d8d8d')
        bad_hex['$value']['hex'] = '#8d8d8e'
        cases = {
            'disagrees with components': themes(g10=(0, 'focus', bad_hex)),
            'Unsupported color string': themes(g10=(0, 'focus', {'$type': 'color', '$value': 'rgb(1, 2, 3)'})),
            'Unresolved token': themes(g10=(0, 'background', {'$type': 'color', '$value': '{gray.200}'})),
            'Cyclic token reference': themes(g10=(1, 'status-red', {'$type': 'color', '$value': '{status-red}'})),
        }
        for message, documents in cases.items():
            with self.subTest(message), self.assertRaisesRegex(ValueError, message):
                check_upstream_themes.compare(PALETTE, documents, COLORS_DART, THEME_DART)


def rem(value):
    return {'$type': 'dimension', '$value': {'value': value, 'unit': 'rem'}}


LAYOUT_TOKENS = {
    'spacing': {'spacing-01': rem(0.125), 'spacing-02': rem(0.25)},
    'container': {'container-01': rem(1.5)},
    'size': {'size-xs': rem(1.5)},
    'icon-size': {'icon-size-01': rem(1)},
    'fluid-spacing': {'fluid-spacing-01': {'$type': 'number', '$value': 0},
                      'fluid-spacing-02': {'$type': 'number', '$value': 2,
                                           '$extensions': {'com.ibm.carbon': {'layout': {'unit': 'vw'}}}}},
    'border-radius': {'border-radius-00': {'$type': 'dimension', '$value': {'value': 0, 'unit': 'px'}}},
}
LAYOUT_SNAPSHOT = """exports[`@carbon/layout public API JavaScript exports 1`] = `
[
  "breakpoint: [Function]",
  "breakpoints.sm.width: "20rem"",
  "breakpoints.sm.columns: 4",
  "breakpoints.sm.margin: "0"",
  "borderRadius.border-radius-00: "0px"",
]
`;"""
LAYOUT_DART = """abstract final class CarbonSpacing {
  /// Carbon's smallest step.
  static const double spacing01 = 2;
  static const double spacing02 = 4;
  static const List<double> steps = <double>[spacing01, spacing02];
}
abstract final class CarbonSize {
  static const double xSmall = 24;
}
abstract final class CarbonContainer {
  static const double container01 = 24;
}
abstract final class CarbonIconSize {
  static const double iconSize01 = 16;
}
class CarbonBreakpoint {
  static const CarbonBreakpoint sm = CarbonBreakpoint(
    name: 'sm',
    width: 320,
    columns: 4,
    margin: 0,
  );
}"""
FLUID_SPACING_DART = """enum CarbonFluidSpacing {
  spacing01(0),
  spacing02(2);

  const CarbonFluidSpacing(this.viewportPercent);
}"""


class IndependentLayoutTest(unittest.TestCase):
    def compare(self, tokens=LAYOUT_TOKENS, snapshot=LAYOUT_SNAPSHOT, layout=LAYOUT_DART, fluid=FLUID_SPACING_DART):
        return check_upstream_layout.compare(tokens, snapshot, layout, fluid)

    def test_fixture_matches(self):
        self.assertEqual(self.compare(), 10)

    def test_corrupted_dart_values_are_reported(self):
        corruptions = {
            'CarbonSpacing.spacing02: 6, upstream 4': {'layout': LAYOUT_DART.replace('spacing02 = 4', 'spacing02 = 6')},
            'CarbonBreakpoint.sm.margin: 16, upstream 0': {'layout': LAYOUT_DART.replace('margin: 0', 'margin: 16')},
            'CarbonFluidSpacing.spacing02: 3, upstream 2': {'fluid': FLUID_SPACING_DART.replace('spacing02(2)', 'spacing02(3)')},
            'steps does not list': {'layout': LAYOUT_DART.replace('<double>[spacing01, spacing02]', '<double>[spacing02, spacing01]')},
            'CarbonSize members differ': {'layout': LAYOUT_DART.replace('xSmall', 'extraSmall')},
        }
        for message, change in corruptions.items():
            with self.subTest(message), self.assertRaisesRegex(ValueError, message):
                self.compare(**change)

    def test_unknown_groups_units_and_breakpoint_fields_fail_closed(self):
        tokens = json.loads(json.dumps(LAYOUT_TOKENS))
        tokens['gap'] = {'gap-01': rem(1)}
        with self.assertRaisesRegex(ValueError, 'need review'):
            self.compare(tokens=tokens)
        tokens = json.loads(json.dumps(LAYOUT_TOKENS))
        tokens['spacing']['spacing-01']['$value']['unit'] = 'em'
        with self.assertRaisesRegex(ValueError, 'Unsupported dimension'):
            self.compare(tokens=tokens)
        with self.assertRaisesRegex(ValueError, 'Unsupported CSS length'):
            self.compare(snapshot=LAYOUT_SNAPSHOT.replace('"20rem"', '"20vw"'))


MOTION_TOKENS = {
    'duration': {'fast': {'01': {'$type': 'duration', '$value': {'value': 70, 'unit': 'ms'}}}},
    'easing': {'standard': {'productive': {'$type': 'cubicBezier', '$value': [0.2, 0, 0.38, 0.9]}}},
}
MOTION_DART = """abstract final class CarbonDuration {
  static const Duration fast01 = Duration(milliseconds: 70);
}
abstract final class CarbonEasing {
  static const Cubic standardProductive = Cubic(0.2, 0, 0.38, 0.9);
}"""


class IndependentMotionTest(unittest.TestCase):
    def test_fixture_matches_including_second_units(self):
        self.assertEqual(check_upstream_motion.compare(MOTION_TOKENS, MOTION_DART), 2)
        seconds = json.loads(json.dumps(MOTION_TOKENS))
        seconds['duration']['fast']['01']['$value'] = {'value': 0.07, 'unit': 's'}
        self.assertEqual(check_upstream_motion.compare(seconds, MOTION_DART), 2)

    def test_corrupted_dart_values_are_reported(self):
        for message, source in {
            r'CarbonDuration.fast01: 110.0, upstream 70': MOTION_DART.replace('milliseconds: 70', 'milliseconds: 110'),
            r'CarbonEasing.standardProductive: \[0.2, 0.0, 0.4, 0.9\]': MOTION_DART.replace('0.38', '0.4'),
            'CarbonEasing members differ': MOTION_DART.replace('standardProductive', 'standardSmooth'),
        }.items():
            with self.subTest(message), self.assertRaisesRegex(ValueError, message):
                check_upstream_motion.compare(MOTION_TOKENS, source)

    def test_unknown_groups_and_values_fail_closed(self):
        changed = {**MOTION_TOKENS, 'delay': {}}
        with self.assertRaisesRegex(ValueError, 'groups changed'):
            check_upstream_motion.compare(changed, MOTION_DART)
        changed = json.loads(json.dumps(MOTION_TOKENS))
        changed['easing']['standard']['productive']['$value'] = [1.2, 0, 0.38, 0.9]
        with self.assertRaisesRegex(ValueError, r'x values'):
            check_upstream_motion.compare(changed, MOTION_DART)


TYPE_SOURCES = {
    'scale': "exports[`scale should export the type scale 1`] = `\n[\n  12,\n  14,\n]\n`;",
    'weights': 'exports[`fontWeight should export the supported font weights 1`] = `\n{\n  "light": 300,\n  "regular": 400,\n  "semibold": 600,\n}\n`;',
    'styles': '\n\n'.join(f'exports[`styles {name} should be printable 1`] = `\n"{body}"\n`;' for name, body in [
        ('label01', 'font-size: 0.75rem;\nline-height: 1.33333;\nletter-spacing: 0.32px;'),
        ('code01', "font-family: 'IBM Plex Mono', 'Menlo', monospace;\nfont-size: 0.75rem;\nfont-weight: 400;\nline-height: 1.33333;\nletter-spacing: 0.32px;"),
        ('display01', 'font-size: 2.625rem;\nfont-weight: 300;\nline-height: 1.19;\nletter-spacing: 0;'),
        ('fluidDisplay01', 'font-size: 2.625rem;\nfont-weight: 300;\nline-height: 1.19;\nletter-spacing: 0;'),
    ]),
    'themes': """exports[`@carbon/themes public API JavaScript exports 1`] = `
[
  "background: "#ffffff"",
  "display01.fontSize: "2.625rem"",
  "display01.breakpoints.md.fontSize: "3.375rem"",
  "display01.breakpoints.md.lineHeight: 1.17",
  "label01.fontSize: "0.75rem"",
]
`;""",
    'scss': '$display-01: (\n  font-size: 1rem,\n) !default;\n$fluid-display-01: $display-01 !default;\n',
}
FONTS_DART = """abstract final class CarbonFontFamily {
  static const String package = 'carbide';
  static const String sans = 'IBM Plex Sans';
  static const String mono = 'IBM Plex Mono';
}"""
TYPOGRAPHY_DART = """abstract final class CarbonFontWeight {
  static const FontWeight light = FontWeight.w300;
  static const FontWeight regular = FontWeight.w400;
  static const FontWeight semibold = FontWeight.w600;
}
abstract final class CarbonTypeScale {
  static const List<double> steps = <double>[12, 14];
}
abstract final class CarbonTypeStyles {
  static const TextStyle label01 = TextStyle(
    fontFamily: 'packages/${CarbonFontFamily.package}/${CarbonFontFamily.sans}',
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.33333,
    letterSpacing: 0.32,
  );

  static const TextStyle code01 = TextStyle(
    fontFamily: 'packages/${CarbonFontFamily.package}/${CarbonFontFamily.mono}',
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.33333,
    letterSpacing: 0.32,
  );
}"""
FLUID_TYPE_DART = """abstract final class CarbonFluidTypeStyles {
  static const CarbonFluidTextStyle display01 = CarbonFluidTextStyle(
    base: TextStyle(
      fontFamily:
          'packages/${CarbonFontFamily.package}/${CarbonFontFamily.sans}',
      fontSize: 42,
      fontWeight: FontWeight.w300,
      height: 1.19,
      letterSpacing: 0,
    ),
    overrides: <String, TextStyle>{
      'md': TextStyle(fontSize: 54, height: 1.17),
    },
  );

  /// The `fluidDisplay01` fluid type style (an alias of [display01]).
  static const CarbonFluidTextStyle fluidDisplay01 = display01;
}"""


class IndependentTypeTest(unittest.TestCase):
    def compare(self, sources=None, typography=TYPOGRAPHY_DART, fluid=FLUID_TYPE_DART):
        return check_upstream_type.compare(sources or TYPE_SOURCES, typography, fluid, FONTS_DART)

    def test_fixture_matches_through_reset_defaults_and_aliases(self):
        self.assertEqual(self.compare(), 29)

    def test_corrupted_dart_values_are_reported(self):
        corruptions = {
            'display01.md.height: 1.15, upstream 1.17': {'fluid': FLUID_TYPE_DART.replace('height: 1.17', 'height: 1.15')},
            'label01.spacing: 0.16, upstream 0.32': {'typography': TYPOGRAPHY_DART.replace('letterSpacing: 0.32', 'letterSpacing: 0.16', 1)},
            'code01.family: IBM Plex Sans, upstream IBM Plex Mono': {'typography': TYPOGRAPHY_DART.replace('CarbonFontFamily.mono}', 'CarbonFontFamily.sans}')},
            r'CarbonTypeScale.steps: \[12.0, 16.0\]': {'typography': TYPOGRAPHY_DART.replace('<double>[12, 14]', '<double>[12, 16]')},
            "semibold': 700": {'typography': TYPOGRAPHY_DART.replace('w600', 'w700')},
            "not upstream \\['label02'\\]": {'typography': TYPOGRAPHY_DART.replace('TextStyle code01', 'TextStyle label02')},
            r"display01 breakpoints: \['lg', 'md'\]": {'fluid': FLUID_TYPE_DART.replace("},\n  );", "  'lg': TextStyle(fontSize: 60),\n    },\n  );", 1)},
        }
        for message, change in corruptions.items():
            with self.subTest(message), self.assertRaisesRegex(ValueError, message):
                self.compare(**change)

    def test_alias_without_an_upstream_breakpoint_source_fails(self):
        sources = {**TYPE_SOURCES, 'scss': ''}
        with self.assertRaisesRegex(ValueError, 'fluidDisplay01: no upstream breakpoint source'):
            self.compare(sources)

    def test_unknown_scale_weight_and_step_entries_fail_closed(self):
        cases = {
            'Unsupported Jest entry in scale': ({**TYPE_SOURCES, 'scale': TYPE_SOURCES['scale'].replace('  14,', '  "14px",')}, TYPOGRAPHY_DART),
            'Unsupported Jest entry in fontWeight': ({**TYPE_SOURCES, 'weights': TYPE_SOURCES['weights'].replace('300,', '"300",')}, TYPOGRAPHY_DART),
            'Jest snapshot reformatted: scale': ({**TYPE_SOURCES, 'scale': TYPE_SOURCES['scale'].replace('[\n', '[ \n')}, TYPOGRAPHY_DART),
            r'Unsupported Dart number: 14\.sp': (TYPE_SOURCES, TYPOGRAPHY_DART.replace('<double>[12, 14]', '<double>[12, 14.sp]')),
            'CarbonTypeScale.steps missing': (TYPE_SOURCES, TYPOGRAPHY_DART.replace('List<double> steps', 'List<num> steps')),
        }
        for message, (sources, typography) in cases.items():
            with self.subTest(message), self.assertRaisesRegex(ValueError, message):
                self.compare(sources, typography)

    def test_unknown_printed_properties_fail_closed(self):
        sources = {**TYPE_SOURCES, 'styles': TYPE_SOURCES['styles'].replace('line-height: 1.19;', 'font-style: italic;', 1)}
        with self.assertRaisesRegex(ValueError, 'unsupported printed property'):
            self.compare(sources)


if __name__ == '__main__':
    unittest.main()
