#!/usr/bin/env python3
"""Independently compare layout constants with Carbon's upstream exports.

Reads `layout/tokens/layout.tokens.json` (DTCG 2025.10) for spacing,
container, size, icon-size and viewport-relative fluid spacing. Breakpoints
are not DTCG tokens; they come from the committed `@carbon/layout` JavaScript
public-API snapshot, while the generator reads `@carbon/grid` SCSS. A new
upstream token group fails until it is ported or listed as out of scope. No
generator, generated test or `src/dtcg` file is read.
"""

import re

from independent_readers import (CARBON, ROOT, calls, class_body, dart_number,
                                 finite, jest_exports, kebab_to_camel,
                                 named_arguments, read_json, rem_or_px, report,
                                 token_nodes, unquote)

TOKENS = CARBON / 'layout/tokens/layout.tokens.json'
SNAPSHOT = CARBON / 'layout/__tests__/__snapshots__/public-api-test.js.snap'
LAYOUT_DART = ROOT / 'lib/src/foundations/layout.dart'
FLUID_DART = ROOT / 'lib/src/foundations/fluid_spacing.dart'
CLASSES = {'spacing': 'CarbonSpacing', 'container': 'CarbonContainer',
           'size': 'CarbonSize', 'icon-size': 'CarbonIconSize'}
SIZE_NAMES = {'size-xs': 'xSmall', 'size-sm': 'small', 'size-md': 'medium',
              'size-lg': 'large', 'size-xl': 'xLarge', 'size-2xl': 'xxLarge'}
# Deprecated v10 `layout-*` steps and corner radii have no Carbide API yet.
NOT_PORTED = {'border-radius', 'layout'}


def dimension(token, name):
    """Returns a DTCG 2025.10 `{value, unit}` dimension in logical pixels."""
    value = token.get('$value')
    if token.get('$type') != 'dimension' or not isinstance(value, dict) or set(value) != {'value', 'unit'}:
        raise ValueError(f'Unsupported dimension token: {name}')
    scale = {'rem': 16, 'px': 1}.get(value['unit'])
    if scale is None or not finite(value['value']):
        raise ValueError(f"Unsupported dimension for {name}: {value}")
    return value['value'] * scale


def viewport_percent(token, name):
    """Returns a `number` token in the `com.ibm.carbon` `vw` unit."""
    unit = token.get('$extensions', {}).get('com.ibm.carbon', {}).get('layout', {}).get('unit')
    value = token.get('$value')
    if token.get('$type') != 'number' or not finite(value) or unit not in ('vw', None) or (unit is None and value != 0):
        raise ValueError(f'Unsupported viewport token: {name}')
    return float(value)


def upstream(tokens, snapshot):
    """Returns `({class: {member: pixels}}, {fluid member: percent}, breakpoints)`."""
    groups = {key for key in tokens if not key.startswith('$')}
    unknown = groups - set(CLASSES) - NOT_PORTED - {'fluid-spacing'}
    if unknown:
        raise ValueError(f'New upstream layout groups need review: {sorted(unknown)}')
    fixed = {}
    for group, class_name in CLASSES.items():
        members = {}
        for (name,), token in token_nodes(tokens[group]):
            member = SIZE_NAMES.get(name) if group == 'size' else kebab_to_camel(name)
            if member is None:
                raise ValueError(f'Unmapped size token: {name}')
            members[member] = dimension(token, name)
        fixed[class_name] = members
    fluid = {kebab_to_camel(name.removeprefix('fluid-')): viewport_percent(token, name)
             for (name,), token in token_nodes(tokens['fluid-spacing'])}
    return fixed, fluid, breakpoints(snapshot)


def breakpoints(snapshot):
    """Returns `{name: {width, columns, margin}}` from the JS export snapshot."""
    result = {}
    for key, value in jest_exports(snapshot, '@carbon/layout public API JavaScript exports 1').items():
        match = re.fullmatch(r'breakpoints\.(\w+)\.(\w+)', key)
        if match is None:
            continue
        name, field = match.groups()
        if field == 'columns':
            if not re.fullmatch(r'\d+', value):
                raise ValueError(f'Unsupported column count: {key}')
            result.setdefault(name, {})[field] = float(value)
        elif field in ('width', 'margin'):
            result.setdefault(name, {})[field] = rem_or_px(unquote(value))
        else:
            raise ValueError(f'Unknown breakpoint field: {key}')
    if not result or any(set(fields) != {'width', 'columns', 'margin'} for fields in result.values()):
        raise ValueError('Breakpoint exports are incomplete')
    return result


def dart_fixed(source):
    """Returns `{class: {member: value}}` for the generated layout constants."""
    result = {}
    for class_name in CLASSES.values():
        body = class_body(source, class_name)
        result[class_name] = {name: dart_number(value) for name, value in
                              re.findall(r'static const double (\w+) = ([\d.]+);', body)}
    return result


def dart_steps(source):
    """Returns the member names listed in `CarbonSpacing.steps`."""
    match = re.search(r'static const List<double> steps = <double>\[(.*?)\];', class_body(source, 'CarbonSpacing'), re.S)
    if match is None:
        raise ValueError('CarbonSpacing.steps missing')
    return re.findall(r'\w+', match[1])


def dart_breakpoints(source):
    """Returns `{name: {width, columns, margin}}` for `CarbonBreakpoint` constants."""
    result = {}
    for match, body in calls(class_body(source, 'CarbonBreakpoint'), r'static const CarbonBreakpoint (\w+) = CarbonBreakpoint\('):
        arguments = named_arguments(body)
        if arguments.pop('name', None) != f"'{match[1]}'" or set(arguments) != {'width', 'columns', 'margin'}:
            raise ValueError(f'Unsupported CarbonBreakpoint declaration: {match[1]}')
        result[match[1]] = {field: dart_number(value) for field, value in arguments.items()}
    return result


def dart_fluid(source):
    """Returns `{member: percent}` for the `CarbonFluidSpacing` enum values."""
    body = class_body(source, 'CarbonFluidSpacing').split(';', 1)[0]
    return {name: dart_number(value) for name, value in re.findall(r'(\w+)\(([\d.]+)\)', body)}


def differences_between(subject, dart, expected):
    if set(dart) != set(expected):
        return [f'{subject} members differ: {sorted(set(dart) ^ set(expected))}']
    return [f'{subject}.{name}: {dart[name]:g}, upstream {expected[name]:g}'
            for name in expected if dart[name] != expected[name]]


def compare(tokens, snapshot, layout_dart, fluid_dart):
    """Returns the number of Dart layout values that match upstream.

    Raises a [ValueError] listing every difference otherwise.
    """
    fixed, fluid, expected_breakpoints = upstream(tokens, snapshot)
    dart = dart_fixed(layout_dart)
    differences = []
    for class_name, members in fixed.items():
        differences += differences_between(class_name, dart[class_name], members)
    if dart_steps(layout_dart) != list(fixed['CarbonSpacing']):
        differences.append('CarbonSpacing.steps does not list every upstream spacing token in order')
    differences += differences_between('CarbonFluidSpacing', dart_fluid(fluid_dart), fluid)
    actual_breakpoints = dart_breakpoints(layout_dart)
    if set(actual_breakpoints) != set(expected_breakpoints):
        differences.append(f'CarbonBreakpoint members differ: {sorted(set(actual_breakpoints) ^ set(expected_breakpoints))}')
    else:
        for name, fields in expected_breakpoints.items():
            differences += differences_between(f'CarbonBreakpoint.{name}', actual_breakpoints[name], fields)
    report(differences, 'Layout')
    return sum(map(len, fixed.values())) + len(fluid) + 3 * len(expected_breakpoints)


def main():
    count = compare(read_json(TOKENS), SNAPSHOT.read_text(), LAYOUT_DART.read_text(), FLUID_DART.read_text())
    print(f'Independent layout check passes: {count} Dart layout values match Carbon tokens and JS exports.')


if __name__ == '__main__':
    main()
