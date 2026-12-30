#!/usr/bin/env python3
"""Independently compare CarbonThemeData with Carbon's DTCG 2025.10 themes.

Reads `themes/tokens/themes.resolver.json`, the theme and component token
files it lists, and `colors/tokens/colors.tokens.json`. Colors resolve from
their sRGB `components` (the generator reads `hex`; both must agree), through
`{alias}` references and `$ref` JSON pointers with their own `alpha`, as
DTCG 2025.10 specifies: a pointer-built color is opaque unless it names an
`alpha`. Each built-in theme, its brightness and the constructor's light and
dark component defaults are compared value by value with the Dart source
evaluated here. No generator, generated test or `src/dtcg` file is read.
"""

import re

from independent_readers import (CARBON, ROOT, calls, class_body, closing,
                                 finite, kebab_to_camel, named_arguments,
                                 read_json, report, split_top_level,
                                 token_nodes)

THEMES = {'white': 'white', 'gray10': 'g10', 'gray90': 'g90', 'gray100': 'g100'}
BRIGHTNESS = {'light': 'Brightness.light', 'dark': 'Brightness.dark'}
RESOLVER = CARBON / 'themes/tokens/themes.resolver.json'
COLORS_DART = ROOT / 'lib/src/foundations/colors.dart'
THEME_DART = ROOT / 'lib/src/theme/carbon_theme_data.dart'
ALPHA_TOLERANCE = 1e-6


def load(resolver=RESOLVER):
    """Returns the palette document and each theme's documents and color scheme."""
    spec = read_json(resolver)
    if spec.get('version') != '2025.10':
        raise ValueError(f"Unsupported resolver version: {spec.get('version')}")

    def documents(sources, context):
        if not sources or any(set(source) != {'$ref'} for source in sources):
            raise ValueError(f'Unsupported resolver sources for {context}')
        return [read_json(resolver.parent / source['$ref']) for source in sources]

    palette = merge(documents(spec['sets']['palette']['sources'], 'palette'))
    contexts = spec['modifiers']['theme']['contexts']
    themes = {}
    for slug in THEMES.values():
        if slug not in contexts:
            raise ValueError(f'Resolver has no {slug} theme')
        themes[slug] = documents(contexts[slug], slug)
    return palette, themes


def merge(documents):
    """Deep-merges token documents, rejecting a token defined twice."""
    merged = {}

    def into(target, source, path):
        for key, value in source.items():
            if key.startswith('$'):
                continue
            if key in target:
                if '$value' in value or '$value' in target[key]:
                    raise ValueError(f"Token defined twice: {'.'.join((*path, key))}")
                into(target[key], value, (*path, key))
            else:
                target[key] = value

    for document in documents:
        into(merged, document, ())
    return merged


def color_scheme(documents, slug):
    """Returns the `com.ibm.carbon` color scheme declared by a theme."""
    schemes = {document.get('$extensions', {}).get('com.ibm.carbon', {}).get('color-scheme')
               for document in documents} - {None}
    if len(schemes) != 1 or not schemes <= set(BRIGHTNESS):
        raise ValueError(f'{slug}: expected one light/dark color scheme, found {sorted(schemes)}')
    return schemes.pop()


class Resolver:
    """Resolves one theme's tokens to `(red, green, blue, alpha)`."""

    def __init__(self, palette, documents):
        self.tree = merge([palette, *documents])
        self.cache = {}

    def node(self, path):
        current = self.tree
        for part in path:
            if not isinstance(current, dict) or part not in current:
                raise ValueError(f"Unresolved token: {'.'.join(path)}")
            current = current[part]
        if not isinstance(current, dict) or '$value' not in current:
            raise ValueError(f"Not a token: {'.'.join(path)}")
        return current

    def color(self, path, visiting=()):
        if path in visiting:
            raise ValueError(f"Cyclic token reference: {'.'.join(path)}")
        if path not in self.cache:
            token = self.node(path)
            if token.get('$type', 'color') != 'color':
                raise ValueError(f"Not a color token: {'.'.join(path)}")
            self.cache[path] = self.value(token['$value'], (*visiting, path))
        return self.cache[path]

    def value(self, value, visiting):
        if isinstance(value, str):
            alias = re.fullmatch(r'\{([\w.-]+)\}', value)
            if alias is None:
                raise ValueError(f'Unsupported color string: {value}')
            return self.color(tuple(alias[1].split('.')), visiting)
        if not isinstance(value, dict) or not {'colorSpace', 'components'} <= set(value) <= {'colorSpace', 'components', 'alpha', 'hex'}:
            raise ValueError(f'Unsupported color value: {value}')
        space = self.member(value['colorSpace'], 'colorSpace', visiting)
        components = self.member(value['components'], 'components', visiting)
        if space != 'srgb':
            raise ValueError(f'Unsupported color space: {space}')
        if not isinstance(components, list) or len(components) != 3 or not all(finite(c) and 0 <= c <= 1 for c in components):
            raise ValueError(f'Unsupported sRGB components: {components}')
        rgb = tuple(round(component * 255) for component in components)
        if 'hex' in value and value['hex'].lower() != '#{:02x}{:02x}{:02x}'.format(*rgb):
            raise ValueError(f"hex {value['hex']} disagrees with components {components}")
        alpha = value.get('alpha', 1)
        if not finite(alpha) or not 0 <= alpha <= 1:
            raise ValueError(f'Unsupported alpha: {alpha}')
        return (*rgb, float(alpha))

    def member(self, member, name, visiting):
        """Returns a literal color member or the member a `$ref` selects."""
        if not isinstance(member, dict):
            return member
        if set(member) != {'$ref'}:
            raise ValueError(f'Unsupported {name} member: {member}')
        parts = [part.replace('~1', '/').replace('~0', '~') for part in member['$ref'].split('/')]
        if parts[0] != '#' or parts[-2:] != ['$value', name]:
            raise ValueError(f"Unsupported {name} pointer: {member['$ref']}")
        path = tuple(parts[1:-2])
        red, green, blue, _ = self.color(path, visiting)
        return 'srgb' if name == 'colorSpace' else [red / 255, green / 255, blue / 255]


def upstream(palette, themes):
    """Returns `{slug: (color scheme, {camelName: rgba})}` for every theme token."""
    result = {}
    for slug, documents in themes.items():
        resolver = Resolver(palette, documents)
        colors = {}
        for document in documents:
            for path, _ in token_nodes(document):
                if len(path) != 1:
                    raise ValueError(f"{slug}: unsupported nested theme token {'.'.join(path)}")
                name = kebab_to_camel(path[0])
                if name in colors:
                    raise ValueError(f'{slug}: two tokens map to {name}')
                colors[name] = resolver.color(path)
        result[slug] = (color_scheme(documents, slug), colors)
    return result


def dart_palette(source):
    """Returns `{name: rgba}` for every `CarbonColors` constant."""
    palette = {name: rgba(int(value, 16)) for name, value in re.findall(
        r'static const Color (\w+) = Color\(0x([0-9A-Fa-f]{8})\);', class_body(source, 'CarbonColors'))}
    if not palette:
        raise ValueError('No CarbonColors constants')
    return palette


def rgba(argb):
    return ((argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF, ((argb >> 24) & 0xFF) / 255)


def dart_color(expression, palette):
    """Evaluates one generated Dart color expression to `(r, g, b, alpha)`."""
    text = re.sub(r'\s+', '', expression)
    if match := re.fullmatch(r'(?:const)?Color\(0x([0-9A-Fa-f]{8})\)', text):
        return rgba(int(match[1], 16))
    if match := re.fullmatch(r'CarbonColors\.(\w+)', text):
        if match[1] not in palette:
            raise ValueError(f'Unknown palette color: {match[1]}')
        return palette[match[1]]
    if match := re.fullmatch(r'_alpha\((.+),(\d+(?:\.\d+)?),?\)', text):
        red, green, blue, alpha = dart_color(match[1], palette)
        if alpha != 1:
            raise ValueError(f'_alpha of a translucent color: {expression}')
        return red, green, blue, float(match[2])
    if match := re.fullmatch(r'(?:const)?Color\.from\(alpha:(\d+(?:\.\d+)?),red:(\d+)/255,green:(\d+)/255,blue:(\d+)/255,?\)', text):
        return int(match[2]), int(match[3]), int(match[4]), float(match[1])
    raise ValueError(f'Unsupported Dart color expression: {expression}')


def dart_themes(source, palette):
    """Returns `{field: (brightness, {token: rgba})}` for the built-in themes."""
    themes = {}
    for match, body in calls(source, r'static final CarbonThemeData (\w+) = CarbonThemeData\('):
        arguments = named_arguments(body)
        brightness = arguments.pop('brightness', None)
        themes[match[1]] = (brightness, {name: dart_color(value, palette) for name, value in arguments.items()})
    if set(themes) != set(THEMES):
        raise ValueError(f'Built-in themes differ: {sorted(set(themes) ^ set(THEMES))}')
    return themes


def declared_colors(source):
    """Returns the color fields `CarbonThemeData` declares."""
    fields = set(re.findall(r'^\s*final Color\?? (\w+);', class_body(source, 'CarbonThemeData'), re.M))
    if not fields:
        raise ValueError('CarbonThemeData declares no color fields')
    return fields


def dart_defaults(source, palette):
    """Returns `{token: (light rgba, dark rgba)}` from constructor defaults."""
    constructor = re.search(r'const CarbonThemeData\(', source)
    if constructor is None:
        raise ValueError('CarbonThemeData constructor missing')
    after = closing(source, constructor.end() - 1) + 1
    initializers = re.match(r'\s*:(.*?);', source[after:], re.S)
    if initializers is None:
        return {}
    defaults = {}
    for initializer in split_top_level(initializers[1]):
        text = re.sub(r'\s+', '', initializer)
        match = re.fullmatch(r'(\w+)=\1\?\?\(brightness==Brightness\.dark\?(.+)\)', text)
        branches = split_top_level(match[2], ':') if match else []
        if len(branches) != 2:
            raise ValueError(f'Unsupported constructor default: {initializer}')
        defaults[match[1]] = (dart_color(branches[1], palette), dart_color(branches[0], palette))
    return defaults


def same(dart, expected):
    return dart[:3] == expected[:3] and abs(dart[3] - expected[3]) <= ALPHA_TOLERANCE


def describe(color):
    return '#{:02X}{:02X}{:02X}@{:g}'.format(*color[:3], round(color[3], 6))


def compare(palette, themes, colors_dart, theme_dart):
    """Returns the number of Dart theme values that match upstream.

    Raises a [ValueError] listing every difference otherwise.
    """
    expected = upstream(palette, themes)
    dart_colors = dart_palette(colors_dart)
    declared = declared_colors(theme_dart)
    defaults = dart_defaults(theme_dart, dart_colors)
    differences, count = [], 0
    for field, (brightness, tokens) in dart_themes(theme_dart, dart_colors).items():
        slug = THEMES[field]
        scheme, values = expected[slug]
        if brightness != BRIGHTNESS[scheme]:
            differences.append(f'{field}.brightness: {brightness}, upstream {scheme}')
        if unset := sorted(declared - set(tokens) - set(defaults)):
            differences.append(f'{field}: no value or default for {unset}')
        for name, color in tokens.items():
            if name not in values:
                differences.append(f'{field}.{name}: no upstream {slug} token')
            elif not same(color, values[name]):
                differences.append(f'{field}.{name}: {describe(color)}, upstream {describe(values[name])}')
            count += 1
    for name, (light, dark) in defaults.items():
        for color, slugs in ((light, ('white', 'g10')), (dark, ('g90', 'g100'))):
            for slug in slugs:
                value = expected[slug][1].get(name)
                if value is None or not same(color, value):
                    shown = describe(value) if value else 'missing'
                    differences.append(f'default {name} for {slug}: {describe(color)}, upstream {shown}')
                count += 1
    report(differences, 'CarbonThemeData')
    return count


def main():
    palette, themes = load()
    count = compare(palette, themes, COLORS_DART.read_text(), THEME_DART.read_text())
    print(f'Independent theme check passes: {count} Dart theme values match Carbon DTCG 2025.10 tokens.')


if __name__ == '__main__':
    main()
