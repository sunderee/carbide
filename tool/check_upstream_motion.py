#!/usr/bin/env python3
"""Independently compare motion constants with Carbon's DTCG 2025.10 tokens.

Reads `motion/tokens/motion.tokens.json` and compares every duration and
easing curve with `CarbonDuration` and `CarbonEasing`. The surface transition
compositions in `surfaces.tokens.json` only reference these tokens and have
no Carbide API yet. No generator, generated test or `src/dtcg` file is read.
"""

import re

from independent_readers import (CARBON, ROOT, class_body, dart_number, finite,
                                 read_json, report, token_nodes)

TOKENS = CARBON / 'motion/tokens/motion.tokens.json'
MOTION_DART = ROOT / 'lib/src/foundations/motion.dart'
GROUPS = {'duration', 'easing'}


def duration(token, name):
    """Returns a DTCG 2025.10 duration in milliseconds."""
    value = token.get('$value')
    if token.get('$type') != 'duration' or not isinstance(value, dict) or set(value) != {'value', 'unit'}:
        raise ValueError(f'Unsupported duration token: {name}')
    scale = {'ms': 1, 's': 1000}.get(value['unit'])
    if scale is None or not finite(value['value']) or value['value'] < 0:
        raise ValueError(f'Unsupported duration for {name}: {value}')
    return value['value'] * scale


def cubic_bezier(token, name):
    """Returns the four control values of a DTCG `cubicBezier` token."""
    value = token.get('$value')
    if token.get('$type') != 'cubicBezier' or not isinstance(value, list) or len(value) != 4 or not all(map(finite, value)):
        raise ValueError(f'Unsupported easing token: {name}')
    if not (0 <= value[0] <= 1 and 0 <= value[2] <= 1):
        raise ValueError(f'Easing x values must lie in [0, 1]: {name}')
    return [float(number) for number in value]


def upstream(tokens):
    """Returns `({duration member: ms}, {easing member: controls})`."""
    groups = {key for key in tokens if not key.startswith('$')}
    if groups != GROUPS:
        raise ValueError(f'Motion token groups changed: {sorted(groups ^ GROUPS)}')
    durations = {f'{speed}{step}': duration(token, f'{speed}.{step}')
                 for (speed, step), token in token_nodes(tokens['duration'])}
    easings = {f'{style}{mode.capitalize()}': cubic_bezier(token, f'{style}.{mode}')
               for (style, mode), token in token_nodes(tokens['easing'])}
    return durations, easings


def dart(source):
    """Returns the Dart duration and easing constants."""
    durations = {name: dart_number(ms) for name, ms in re.findall(
        r'static const Duration (\w+) = Duration\(milliseconds: (\d+)\);', class_body(source, 'CarbonDuration'))}
    easings = {name: [dart_number(part) for part in values.split(',')] for name, values in re.findall(
        r'static const Cubic (\w+) = Cubic\(([^)]*)\);', class_body(source, 'CarbonEasing'))}
    return durations, easings


def compare(tokens, motion_dart):
    """Returns the number of Dart motion values that match upstream.

    Raises a [ValueError] listing every difference otherwise.
    """
    expected = upstream(tokens)
    differences = []
    for subject, actual, values in zip(('CarbonDuration', 'CarbonEasing'), dart(motion_dart), expected):
        if set(actual) != set(values):
            differences.append(f'{subject} members differ: {sorted(set(actual) ^ set(values))}')
            continue
        differences += [f'{subject}.{name}: {actual[name]}, upstream {values[name]}'
                        for name in values if actual[name] != values[name]]
    report(differences, 'Motion')
    return sum(map(len, expected))


def main():
    count = compare(read_json(TOKENS), MOTION_DART.read_text())
    print(f'Independent motion check passes: {count} Dart motion values match Carbon DTCG 2025.10 tokens.')


if __name__ == '__main__':
    main()
