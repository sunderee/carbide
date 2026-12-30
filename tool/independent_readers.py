#!/usr/bin/env python3
"""Shared parsing for the independent upstream token readers.

The `check_upstream_*` readers compare generated Dart constants with Carbon's
own sources through code paths of their own. Nothing here, or in a reader,
imports a `generate_carbon_*` script or `generation_check`; regeneration
consistency cannot catch a parser bug that a generator shares with the tests
it writes.

Every helper fails closed: an unknown source shape raises a [ValueError]
instead of being skipped.
"""

from pathlib import Path
import json
import math
import re

ROOT = Path(__file__).resolve().parents[1]
CARBON = ROOT / 'documentation/carbon/packages'
_PAIRS = {'(': ')', '[': ']', '{': '}'}


def read_json(path):
    """Reads one JSON document, naming the file when it is missing."""
    if not path.is_file():
        raise ValueError(f'Upstream source missing: {path}')
    return json.loads(path.read_text())


def token_nodes(group, path=()):
    """Yields `(path, token)` for every DTCG token below [group]."""
    if '$value' in group:
        yield path, group
        return
    for key, child in group.items():
        if key.startswith('$'):
            continue
        if not isinstance(child, dict):
            raise ValueError(f'Unsupported DTCG member: {".".join((*path, key))}')
        yield from token_nodes(child, (*path, key))


def finite(value):
    """Whether [value] is a JSON number other than a boolean, NaN or infinity."""
    return type(value) in (int, float) and math.isfinite(value)


def kebab_to_camel(name):
    """Converts a Carbon token name such as `layer-hover-01` to `layerHover01`."""
    return re.sub(r'-([a-z0-9])', lambda match: match[1].upper(), name)


def jest_snapshot(source, title):
    """Returns the body of the Jest snapshot named [title]."""
    pattern = r'^exports\[`' + re.escape(title) + r'`\] = `\n(.*?)\n`;$'
    match = re.search(pattern, source, re.S | re.M)
    if match is None:
        raise ValueError(f'Jest snapshot missing or reformatted: {title}')
    return match[1]


def jest_exports(source, title):
    """Returns `{dotted.name: raw value}` from a Jest public-API export list."""
    lines = jest_snapshot(source, title).splitlines()
    if not lines or lines[0] != '[' or lines[-1] != ']':
        raise ValueError(f'Jest export list reformatted: {title}')
    exports = {}
    for line in lines[1:-1]:
        match = re.fullmatch(r'  "([\w.-]+): (.*)",?', line)
        if match is None:
            raise ValueError(f'Unsupported Jest export entry: {line}')
        if match[1] in exports:
            raise ValueError(f'Duplicate Jest export: {match[1]}')
        exports[match[1]] = match[2]
    return exports


def unquote(value):
    """Strips the double quotes Jest prints around a string export."""
    match = re.fullmatch(r'"(.*)"', value)
    return match[1] if match else value


def rem_or_px(value):
    """Returns a CSS `rem`/`px` length (or unitless 0) in logical pixels."""
    match = re.fullmatch(r'(-?\d+(?:\.\d+)?)(rem|px)?', value)
    if match is None or (match[2] is None and float(match[1]) != 0):
        raise ValueError(f'Unsupported CSS length: {value}')
    return float(match[1]) * (16 if match[2] == 'rem' else 1)


def _scan(text, start):
    """Yields `(index, character)` for Dart code outside strings and comments."""
    quote, index = None, start
    while index < len(text):
        character = text[index]
        if quote:
            if character == '\\':
                index += 1
            elif text.startswith(quote, index):
                index += len(quote) - 1
                quote = None
        elif text.startswith('//', index):
            index = text.find('\n', index)
            if index == -1:
                return
        elif text.startswith('/*', index):
            index = text.find('*/', index)
            if index == -1:
                raise ValueError('Unterminated Dart block comment')
            index += 1
        elif character in '\'"':
            quote = text[index:index + 3] if text[index:index + 3] in ("'''", '"""') else character
            index += len(quote) - 1
        else:
            yield index, character
        index += 1


def closing(text, start):
    """Returns the index of the bracket that closes the one at [start].

    Dart strings and comments are skipped, so `'${…}'` interpolation and
    punctuation inside them do not count.
    """
    stack = []
    for index, character in _scan(text, start):
        if character in _PAIRS:
            stack.append(_PAIRS[character])
        elif character in ')]}':
            if not stack or stack.pop() != character:
                raise ValueError(f'Unbalanced Dart source near: {text[start:index + 1][-80:]}')
            if not stack:
                return index
    raise ValueError(f'Unterminated Dart expression: {text[start:start + 80]}')


def split_top_level(text, separator=','):
    """Splits Dart source at [separator] outside brackets, strings and comments.

    A `<` directly followed by a letter opens a type-argument list such as
    `<String, TextStyle>`; formatted Dart always spaces a binary `<`.
    """
    parts, start, depth, angles = [], 0, 0, 0
    for index, character in _scan(text, 0):
        if character in _PAIRS:
            depth += 1
        elif character in ')]}':
            depth -= 1
        elif character == '<' and text[index + 1:index + 2].isalpha():
            angles += 1
        elif character == '>' and angles:
            angles -= 1
        elif character == separator and depth == 0 and not angles:
            parts.append(text[start:index])
            start = index + 1
    parts.append(text[start:])
    return [part.strip() for part in parts if part.strip()]


def named_arguments(text):
    """Returns `{name: expression}` for a Dart named-argument or map body."""
    arguments = {}
    for argument in split_top_level(text):
        match = re.fullmatch(r"(\w+|'\w+'):\s*(.+)", argument, re.S)
        if match is None:
            raise ValueError(f'Unsupported Dart argument: {argument}')
        name = match[1].strip("'")
        if name in arguments:
            raise ValueError(f'Duplicate Dart argument: {name}')
        arguments[name] = match[2].strip()
    return arguments


def calls(source, pattern):
    """Yields `(match, argument body)` for each [pattern] match ending in `(`."""
    for match in re.finditer(pattern, source):
        if not match.group().endswith('('):
            raise ValueError(f'Pattern must end at an opening parenthesis: {pattern}')
        end = closing(source, match.end() - 1)
        yield match, source[match.end():end]


def class_body(source, name):
    """Returns the body of the Dart class, enum or extension type [name]."""
    match = re.search(rf'^(?:abstract final class|final class|class|enum) {name}\b[^{{]*\{{', source, re.M)
    if match is None:
        raise ValueError(f'Dart declaration missing: {name}')
    return source[match.end():closing(source, match.end() - 1)]


def dart_number(expression):
    """Evaluates a Dart numeric literal."""
    if not re.fullmatch(r'-?\d+(?:\.\d+)?', expression.strip()):
        raise ValueError(f'Unsupported Dart number: {expression}')
    return float(expression)


def report(differences, subject):
    """Raises one [ValueError] listing every difference, if there are any."""
    if differences:
        listed = '\n  '.join(differences)
        raise ValueError(f'{subject} differs from upstream ({len(differences)}):\n  {listed}')
