#!/usr/bin/env python3
"""Temporary reader for Carbon's legacy `src/dtcg` token sources.

Carbon v11.119-v11.121 moved its token sources from
`packages/<package>/src/dtcg/*.json` to DTCG 2025.10 files under
`packages/<package>/tokens/`. The color, theme, layout and motion generators
parse only the DTCG 2025.10 shape. When a package has no `tokens/` source, as
at the v11.118.0 pin, they call this module instead. It converts the legacy
documents into the DTCG 2025.10 shape in memory without changing any value:

  - palette `$value` hex strings become sRGB color objects;
  - the single legacy theme file and its component files, which carry every
    theme's value under `$extensions["carbon.themes"]`, become one flat token
    document per theme. Alpha modifiers become JSON-pointer `$ref` colors with
    `alpha`, and `{white.default}` aliases become `{white}`. A value a theme
    omits stays omitted, so the generator's missing-value fallbacks still
    apply;
  - layout `miniUnits`/`rem` converters and `rem`/`px` strings become
    `{value, unit}` dimensions, and `vw` strings become numbers with the
    `com.ibm.carbon` layout unit;
  - motion is already in the new shape; only its path differs.

TEMPORARY: delete this module, the four `carbon_legacy_dtcg` fallback calls in
tool/generate_carbon_{colors,themes,layout,motion}.py and the legacy fixtures
in tool/test_carbon_generation.py when #444 moves the pin past v11.118.0.
"""

from __future__ import annotations

import json
import re
from pathlib import Path

THEME_FILES = ("themes.json",) + tuple(
    f"components/{name}.json"
    for name in ("button", "tag", "notification", "status", "content-switcher")
)


def _read(path: Path) -> dict:
    return json.loads(path.read_text())


def color(hex_value: str, alpha=None) -> dict:
    """Returns a DTCG 2025.10 sRGB color object for a legacy hex string."""
    digits = hex_value[1:] if isinstance(hex_value, str) and hex_value.startswith("#") else ""
    expanded = "".join(c * 2 for c in digits) if len(digits) == 3 else digits
    if not re.fullmatch(r"[0-9a-fA-F]{6}", expanded):
        raise ValueError(f"unsupported color: {hex_value}")
    components = [round(int(expanded[i:i + 2], 16) / 255, 6) for i in (0, 2, 4)]
    value = {"colorSpace": "srgb", "components": components, "hex": hex_value}
    if alpha is not None:
        value["alpha"] = alpha
    return value


def palette(package: Path) -> dict:
    """Reads `colors/src/dtcg/colors.json` as a DTCG 2025.10 palette."""

    def upgrade(node: dict) -> dict:
        result = {}
        for key, child in node.items():
            if key == "$value":
                result[key] = color(child)
            elif not key.startswith("$") and isinstance(child, dict):
                result[key] = upgrade(child)
            else:
                result[key] = child
        return result

    return upgrade(_read(package / "src/dtcg/colors.json"))


def flatten_tokens(node: dict, path: tuple = ()) -> dict[str, dict]:
    """Keeps dual-role nodes: a legacy token may also contain child tokens."""
    tokens = {}
    if "carbon.themes" in node.get("$extensions", {}):
        tokens[".".join(path)] = node
    for key, child in node.items():
        if not key.startswith("$") and isinstance(child, dict):
            tokens.update(flatten_tokens(child, (*path, key)))
    return tokens


def _pointer_color(path: str, alpha) -> dict:
    pointer = "#/" + path.replace(".", "/")
    value = {
        "colorSpace": {"$ref": f"{pointer}/$value/colorSpace"},
        "components": {"$ref": f"{pointer}/$value/components"},
    }
    if alpha is not None:
        value["alpha"] = alpha
    return value


def _theme_value(value, alpha, names: dict[str, str]):
    """Converts one theme's legacy value into a DTCG 2025.10 `$value`."""
    if isinstance(value, dict):
        alpha = value.get("alpha", alpha)
        # A legacy color object's `hex` is authoritative, as before.
        value = value["value"] if "value" in value else value["hex"]
    if not isinstance(value, str) or not value.startswith("{"):
        return color(value, alpha)
    reference = value[1:-1].replace(".default", "")
    # Legacy theme tokens are nested; their 2025.10 names are flat.
    reference = names.get(reference, reference)
    return _pointer_color(reference, alpha) if alpha is not None else f"{{{reference}}}"


def themes(package: Path, slugs) -> dict[str, list[dict]]:
    """Reads `themes/src/dtcg` as one flat DTCG 2025.10 document per theme."""
    tokens = {}
    for name in THEME_FILES:
        tokens.update(flatten_tokens(_read(package / "src/dtcg" / name)))
    return theme_documents(tokens, slugs)


def theme_documents(tokens: dict[str, dict], slugs) -> dict[str, list[dict]]:
    """Converts flattened legacy theme tokens into per-theme documents."""
    names = {path: path.replace(".", "-") for path in tokens}
    if len(set(names.values())) != len(names):
        raise ValueError("legacy theme token names collide when flattened")
    documents = {slug: {} for slug in slugs}
    for path, node in tokens.items():
        extensions = node["$extensions"]
        values = extensions["carbon.themes"]
        modifiers = extensions.get("org.carbon", {}).get("alphaModifiers", {})
        for slug, document in documents.items():
            if slug in values:
                document[names[path]] = {
                    "$type": "color",
                    "$value": _theme_value(values[slug], modifiers.get(slug), names),
                }
    return {slug: [document] for slug, document in documents.items()}


def _layout_dimension(token: dict) -> dict:
    value = token["$value"]
    converter = token.get("$extensions", {}).get("carbon.layout", {}).get("converter")
    if type(value) in (int, float) and converter == "miniUnits":
        return {"value": value * 8, "unit": "px"}
    if type(value) in (int, float) and converter == "rem":
        return {"value": value, "unit": "px"}
    match = re.fullmatch(r"(\d+(?:\.\d+)?)(rem|px)", str(value))
    if match and converter is None:
        number = float(match[1])
        return {"value": int(number) if number.is_integer() else number, "unit": match[2]}
    raise ValueError(f"Unsupported layout conversion: {value}/{converter}")


def _viewport_number(token: dict) -> dict:
    raw = token["$value"]
    if raw == "0":
        return {"$type": "number", "$value": 0}
    match = re.fullmatch(r"(\d+(?:\.\d+)?)vw", str(raw))
    if not match:
        raise ValueError(f"unsupported viewport dimension: {raw}")
    number = float(match[1])
    return {
        "$type": "number",
        "$value": int(number) if number.is_integer() else number,
        "$extensions": {"com.ibm.carbon": {"layout": {"unit": "vw"}}},
    }


def layout(package: Path) -> dict:
    """Reads `layout/src/dtcg/layout.json` as DTCG 2025.10 layout tokens."""
    data = _read(package / "src/dtcg/layout.json")
    result = {}
    for group, members in data.items():
        if group.startswith("$"):
            result[group] = members
            continue
        result[group] = {}
        for name, token in members.items():
            if name.startswith("$") or token.get("$type") != "dimension":
                result[group][name] = token
            elif group == "fluid-spacing":
                result[group][name] = _viewport_number(token)
            else:
                result[group][name] = {"$type": "dimension", "$value": _layout_dimension(token)}
    return result


def motion(package: Path) -> dict:
    """Reads `motion/src/dtcg/motion.json`, already in the DTCG 2025.10 shape."""
    return _read(package / "src/dtcg/motion.json")
