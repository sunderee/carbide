#!/usr/bin/env python3
"""Independently compare fixed and fluid type with Carbon's JS exports.

`@carbon/type` ships no DTCG tokens, so this reads the JavaScript exports
captured by Carbon's committed Jest snapshots instead of `styles.ts`, which
the generators parse:

- `scale-test` and `fontWeight-test` for the scale and weights;
- `styles-test`, which prints every style export's base properties;
- the `@carbon/themes` public-API exports, which re-export the type style
  objects including their fluid `breakpoints`.

Fluid aliases such as `fluidDisplay01` are not re-exported there; their
breakpoints follow the alias the `@carbon/type` SCSS module declares. A
style without `font-family` or `font-weight` inherits Carbon's body reset:
IBM Plex Sans at the regular weight. No generator or generated test is read.
"""

import re

from independent_readers import (CARBON, ROOT, calls, class_body, dart_number,
                                 jest_exports, jest_snapshot, kebab_to_camel,
                                 named_arguments, rem_or_px, report, unquote)

TYPE = CARBON / 'type'
SNAPSHOTS = TYPE / 'src/__tests__/__snapshots__'
THEMES_SNAPSHOT = CARBON / 'themes/__tests__/__snapshots__/public-api-test.js.snap'
STYLES_SCSS = TYPE / 'scss/_styles.scss'
TYPOGRAPHY_DART = ROOT / 'lib/src/foundations/typography.dart'
FLUID_DART = ROOT / 'lib/src/foundations/fluid_typography.dart'
FONTS_DART = ROOT / 'lib/src/foundations/fonts.dart'
BODY_FAMILY = 'IBM Plex Sans'
BODY_WEIGHT = 400
PROPERTIES = {'fontFamily': 'family', 'fontSize': 'size', 'fontWeight': 'weight',
              'lineHeight': 'height', 'letterSpacing': 'spacing'}


def primary_family(stack):
    """Returns the first family of a CSS `font-family` stack."""
    return stack.split(',')[0].strip().strip('\'"')


def css_value(field, value):
    """Converts one CSS/JS type property value for comparison with Dart."""
    if field == 'family':
        return primary_family(value)
    if field in ('size', 'spacing'):
        return rem_or_px(value)
    if not re.fullmatch(r'\d+(?:\.\d+)?', value):
        raise ValueError(f'Unsupported {field} value: {value}')
    return float(value)


def snapshot_entries(body, title, brackets, pattern):
    """Returns the groups of every entry in a Jest array or object snapshot.

    Each line between the brackets must match [pattern], so an unknown entry
    fails instead of being skipped.
    """
    lines = body.splitlines()
    if len(lines) < 3 or (lines[0], lines[-1]) != brackets:
        raise ValueError(f'Jest snapshot reformatted: {title}')
    entries = []
    for line in lines[1:-1]:
        match = re.fullmatch(pattern, line)
        if match is None:
            raise ValueError(f'Unsupported Jest entry in {title}: {line}')
        entries.append(match.groups())
    return entries


def scale(source):
    """Returns the type scale from `scale-test.js.snap`."""
    title = 'scale should export the type scale 1'
    entries = snapshot_entries(jest_snapshot(source, title), title, ('[', ']'), r'  (\d+),')
    return [float(step) for step, in entries]


def weights(source):
    """Returns `{name: weight}` from `fontWeight-test.js.snap`."""
    title = 'fontWeight should export the supported font weights 1'
    entries = snapshot_entries(jest_snapshot(source, title), title, ('{', '}'), r'  "(\w+)": (\d+),')
    return {name: int(value) for name, value in entries}


def dart_scale(source):
    """Returns `CarbonTypeScale.steps` from the Dart typography source."""
    match = re.search(r'static const List<double> steps = <double>\[(.*?)\];',
                      class_body(source, 'CarbonTypeScale'), re.S)
    if match is None:
        raise ValueError('CarbonTypeScale.steps missing or reformatted')
    return [dart_number(step.strip()) for step in match[1].split(',') if step.strip()]


def printed_styles(source):
    """Returns `{style: {field: value}}` from `styles-test.js.snap`."""
    styles = {}
    for name, body in re.findall(r'^exports\[`styles (\w+) should be printable 1`\] = `\n"(.*?)"\n`;$', source, re.S | re.M):
        style = {}
        for line in body.splitlines():
            match = re.fullmatch(r'([a-z-]+): (.+);', line)
            field = PROPERTIES.get(kebab_to_camel(match[1])) if match else None
            if field is None or field in style:
                raise ValueError(f'{name}: unsupported printed property {line}')
            style[field] = css_value(field, match[2])
        styles[name] = style
    if not styles:
        raise ValueError('No printed type styles')
    return styles


def exported_breakpoints(source):
    """Returns `{style: {breakpoint: {field: value}}}` re-exported by themes."""
    styles = {}
    for key, value in jest_exports(source, '@carbon/themes public API JavaScript exports 1').items():
        match = re.fullmatch(r'(\w+)\.(?:breakpoints\.(\w+)\.)?(\w+)', key)
        if match is None or match[3] not in PROPERTIES:
            continue
        style = styles.setdefault(match[1], {})
        if match[2]:
            style.setdefault(match[2], {})[PROPERTIES[match[3]]] = css_value(PROPERTIES[match[3]], unquote(value))
    return styles


def scss_aliases(source):
    """Returns `{style: target}` for `$style: $target !default;` declarations."""
    return {kebab_to_camel(name): kebab_to_camel(target)
            for name, target in re.findall(r'^\$([a-z0-9-]+): \$([a-z0-9-]+) !default;$', source, re.M)}


def breakpoints_of(name, exported, aliases, seen=()):
    """Returns upstream breakpoints for [name], or None when no source names it."""
    if name in exported:
        return exported[name]
    if name in aliases and name not in seen:
        return breakpoints_of(aliases[name], exported, aliases, (*seen, name))
    return None


def dart_fonts(source):
    return dict(re.findall(r"static const String (\w+) = '([^']*)';", class_body(source, 'CarbonFontFamily')))


def dart_style(expression, fonts):
    """Evaluates a Dart `TextStyle(...)` expression to `{field: value}`."""
    match = re.fullmatch(r'(?:const\s+)?TextStyle\((.*)\)', expression.strip(), re.S)
    if match is None:
        raise ValueError(f'Unsupported Dart text style: {expression}')
    style = {}
    for name, value in named_arguments(match[1]).items():
        if name == 'fontFamily':
            text = re.sub(r'\s+', '', value)
            path = re.fullmatch(r"'packages/\$\{CarbonFontFamily\.package\}/\$\{CarbonFontFamily\.(\w+)\}'", text)
            if path is None or path[1] not in fonts or fonts.get('package') != 'carbide':
                raise ValueError(f'Unsupported Dart font family: {value}')
            style['family'] = fonts[path[1]]
        elif name == 'fontWeight':
            weight = re.fullmatch(r'FontWeight\.w(\d00)', value)
            if weight is None:
                raise ValueError(f'Unsupported Dart font weight: {value}')
            style['weight'] = float(weight[1])
        elif name in ('fontSize', 'height', 'letterSpacing'):
            style[{'fontSize': 'size', 'height': 'height', 'letterSpacing': 'spacing'}[name]] = dart_number(value)
        else:
            raise ValueError(f'Unsupported TextStyle argument: {name}')
    return style


def dart_declarations(body, type_name):
    """Returns `({name: argument body}, {alias: target})` for static constants."""
    declared = {match[1]: arguments for match, arguments in
                calls(body, rf'static const {type_name} (\w+) =\s*{type_name}\(')}
    aliases = dict(re.findall(rf'static const {type_name} (\w+) =\s*(\w+);', body))
    return declared, aliases


def resolve(name, declared, aliases):
    seen = set()
    while name in aliases:
        if name in seen:
            raise ValueError(f'Cyclic Dart alias: {name}')
        seen.add(name)
        name = aliases[name]
    if name not in declared:
        raise ValueError(f'Unknown Dart style: {name}')
    return declared[name]


def dart_fixed(source, fonts):
    """Returns `{style: fields}` for every `CarbonTypeStyles` member."""
    declared, aliases = dart_declarations(class_body(source, 'CarbonTypeStyles'), 'TextStyle')
    return {name: dart_style(f'TextStyle({resolve(name, declared, aliases)})', fonts)
            for name in [*declared, *aliases]}


def dart_fluid(source, fonts):
    """Returns `{style: (base fields, {breakpoint: fields})}` for fluid styles."""
    declared, aliases = dart_declarations(class_body(source, 'CarbonFluidTypeStyles'), 'CarbonFluidTextStyle')
    styles = {}
    for name in [*declared, *aliases]:
        arguments = named_arguments(resolve(name, declared, aliases))
        overrides = arguments.pop('overrides', None)
        if set(arguments) != {'base'}:
            raise ValueError(f'Unsupported CarbonFluidTextStyle arguments: {name}')
        entries = {}
        if overrides is not None:
            mapping = re.fullmatch(r'(?:const\s+)?<String, TextStyle>\{(.*)\}', overrides.strip(), re.S)
            if mapping is None:
                raise ValueError(f'Unsupported overrides for {name}')
            entries = {key: dart_style(value, fonts) for key, value in named_arguments(mapping[1]).items()}
        styles[name] = (dart_style(arguments['base'], fonts), entries)
    return styles


def with_reset(style):
    """Adds the family and weight a printed style inherits from the body reset."""
    return {'family': BODY_FAMILY, 'weight': float(BODY_WEIGHT), **style}


def compare_style(subject, dart, expected):
    keys = sorted(set(dart) | set(expected))
    return [f'{subject}.{key}: {dart.get(key)}, upstream {expected.get(key)}'
            for key in keys if dart.get(key) != expected.get(key)]


def compare(sources, typography_dart, fluid_dart, fonts_dart):
    """Returns the number of Dart type values that match upstream.

    [sources] maps `scale`, `weights`, `styles`, `themes` and `scss` to the
    upstream file contents. Raises a [ValueError] listing every difference.
    """
    fonts = dart_fonts(fonts_dart)
    printed = printed_styles(sources['styles'])
    exported = exported_breakpoints(sources['themes'])
    aliases = scss_aliases(sources['scss'])
    differences, count = [], 0

    dart_steps, upstream_steps = dart_scale(typography_dart), scale(sources['scale'])
    if dart_steps != upstream_steps:
        differences.append(f'CarbonTypeScale.steps: {dart_steps}, upstream {upstream_steps}')
    dart_weights = {name: int(weight) for name, weight in re.findall(
        r'static const FontWeight (\w+) = FontWeight\.w(\d+);', class_body(typography_dart, 'CarbonFontWeight'))}
    if dart_weights != weights(sources['weights']):
        differences.append(f'CarbonFontWeight: {dart_weights}, upstream {weights(sources["weights"])}')
    count += len(dart_steps) + len(dart_weights)

    fixed, fluid = dart_fixed(typography_dart, fonts), dart_fluid(fluid_dart, fonts)
    missing = set(printed) - set(fixed) - set(fluid)
    extra = (set(fixed) | set(fluid)) - set(printed)
    if missing or extra:
        differences.append(f'Type style exports differ: missing {sorted(missing)}, not upstream {sorted(extra)}')
    for name, style in fixed.items():
        if name in printed:
            differences += compare_style(f'CarbonTypeStyles.{name}', style, with_reset(printed[name]))
            if breakpoints_of(name, exported, aliases):
                differences.append(f'CarbonTypeStyles.{name}: upstream style is fluid')
            count += len(style)
    for name, (base, overrides) in fluid.items():
        if name not in printed:
            continue
        differences += compare_style(f'CarbonFluidTypeStyles.{name}', base, with_reset(printed[name]))
        expected = breakpoints_of(name, exported, aliases)
        if expected is None:
            differences.append(f'CarbonFluidTypeStyles.{name}: no upstream breakpoint source')
            continue
        if set(overrides) != set(expected):
            differences.append(f'CarbonFluidTypeStyles.{name} breakpoints: {sorted(overrides)}, upstream {sorted(expected)}')
            continue
        for breakpoint, fields in expected.items():
            differences += compare_style(f'CarbonFluidTypeStyles.{name}.{breakpoint}', overrides[breakpoint], fields)
        count += len(base) + sum(map(len, overrides.values()))
    report(differences, 'Type')
    return count


def upstream_sources():
    return {
        'scale': (SNAPSHOTS / 'scale-test.js.snap').read_text(),
        'weights': (SNAPSHOTS / 'fontWeight-test.js.snap').read_text(),
        'styles': (SNAPSHOTS / 'styles-test.js.snap').read_text(),
        'themes': THEMES_SNAPSHOT.read_text(),
        'scss': STYLES_SCSS.read_text(),
    }


def main():
    count = compare(upstream_sources(), TYPOGRAPHY_DART.read_text(), FLUID_DART.read_text(), FONTS_DART.read_text())
    print(f'Independent type check passes: {count} Dart type values match Carbon JS exports.')


if __name__ == '__main__':
    main()
