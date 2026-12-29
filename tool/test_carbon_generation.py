#!/usr/bin/env python3
"""Regression tests for Carbon token and artwork source formats.

Every fixture is written here, so the tests run without the Carbon submodule.
DTCG 2025.10 (`tokens/*.tokens.json`) fixtures are permanent. Fixtures marked
legacy cover the temporary `src/dtcg` reader in carbon_legacy_dtcg.py; delete
them with that module in #444.
"""

import hashlib
import json
import re
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import carbon_legacy_dtcg
import generate_carbon_colors as colors
import generate_carbon_layout as layout
import generate_carbon_motion as motion
import generate_carbon_themes as themes
from carbon_svg import extract
from documentation_facts import artwork_count
from generate_carbon_icons import all_icons_source, index_source, rename_aliases
from generate_carbon_themes import ThemeValue, component_defaults, constant_color, resolve_token, theme_tokens
from generate_carbon_type import normalize_styles, style

SLUGS = ("white", "g10", "g90", "g100")
HEX = {
    "black": "#000000", "white": "#ffffff", "gray.10": "#f4f4f4",
    "gray.50": "#8d8d8d", "gray.80": "#393939", "gray.100": "#161616",
    "gray.80Hover": "#474747", "blue.60": "#0f62fe", "orange.40": "#ff832b",
    "orange.60": "#ba4e00",
}
SWATCHES = {path.replace(".", ""): value[1:].upper() for path, value in HEX.items()}


def srgb(hex_value, **extra):
    channels = [round(int(hex_value[i:i + 2], 16) / 255, 6) for i in (1, 3, 5)]
    return {"colorSpace": "srgb", "components": channels, "hex": hex_value, **extra}


def pointer(path, alpha):
    base = "#/" + path.replace(".", "/")
    return {"colorSpace": {"$ref": f"{base}/$value/colorSpace"},
            "components": {"$ref": f"{base}/$value/components"}, "alpha": alpha}


def nest(flat, leaf):
    tree = {}
    for path, value in flat.items():
        *groups, name = path.split(".")
        node = tree
        for group in groups:
            node = node.setdefault(group, {})
        node[name] = leaf(value)
    return tree


def palette_document():
    return nest(HEX, lambda value: {"$type": "color", "$value": srgb(value)})


def legacy_palette_document():
    return nest(HEX, lambda value: {"$type": "color", "$value": value})


def legacy_token(value, **extensions):
    return {"$extensions": {"carbon.themes": {"white": value}, **extensions}}


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data))


# One set of values, written in both formats. Dark themes omit the status
# outline and notification action hover, exercising the shared fallbacks.
THEME_VALUES = {
    "background": dict(zip(SLUGS, ("{white}", "{gray.10}", "{gray.80}", "{gray.100}"))),
    "background-hover": {slug: ("gray.50", 0.12) for slug in SLUGS},
    "layer-hover-01": dict(zip(SLUGS, ("{gray.10}", "{gray.10}", "{gray.80Hover}", "{gray.80Hover}"))),
    "ai-aura-end": dict(zip(SLUGS, (("white", 0), ("white", 0), ("black", 0), ("black", 0)))),
    "button-danger-hover": {slug: "#b81921" for slug in SLUGS},
    "button-primary": {slug: "#0f62fe" for slug in SLUGS},
    "notification-action-hover": {"white": "{blue.60}", "g10": "{blue.60}"},
    "status-orange": {slug: "{orange.40}" for slug in SLUGS},
    "status-orange-outline": {"white": "{orange.60}", "g10": "{orange.60}"},
}
PORTED = ["background", "backgroundHover", "layerHover01", "aiAuraEnd", "buttonDangerHover",
          "buttonPrimary", "notificationActionHover", "statusOrange", "statusOrangeOutline"]
FILE_OF = {"button": "button", "notification": "notification", "status": "status"}


def new_theme_value(value):
    if isinstance(value, tuple):
        return pointer(*value)
    return value if value.startswith("{") else srgb(value)


def write_new_packages(root):
    packages = root / "packages"
    write(packages / "colors/tokens/colors.tokens.json", palette_document())
    tokens = packages / "themes/tokens"
    files = ("theme", "button", "tag", "notification", "status", "content-switcher")
    contexts = {slug: [{"$ref": f"themes/{slug}/{name}.tokens.json"} for name in files] for slug in SLUGS}
    write(tokens / "themes.resolver.json", {
        "sets": {"palette": {"sources": [{"$ref": "../../colors/tokens/colors.tokens.json"}]}},
        "modifiers": {"theme": {"contexts": contexts, "default": "white"}},
        "resolutionOrder": [{"$ref": "#/sets/palette"}, {"$ref": "#/modifiers/theme"}],
    })
    for slug in SLUGS:
        documents = {name: {} for name in files}
        for name, values in THEME_VALUES.items():
            if slug in values:
                file = FILE_OF.get(name.split("-")[0], "theme")
                documents[file][name] = {"$type": "color", "$value": new_theme_value(values[slug])}
        for name, document in documents.items():
            write(tokens / f"themes/{slug}/{name}.tokens.json", document)
    # v12 OKLCH tokens are not a v11 theme and must never be read.
    write(tokens / "next/themes.resolver.json", {"broken": True})
    write(tokens / "next/themes/light/theme.tokens.json", {"background": {"$value": "oklch(1 0 0)"}})
    rem = lambda px: {"$type": "dimension", "$value": {"value": px / 16, "unit": "rem"}}
    vw = lambda value: {"$type": "number", "$value": value, "$extensions": {"com.ibm.carbon": {"layout": {"unit": "vw"}}}}
    write(packages / "layout/tokens/layout.tokens.json", {
        "spacing": {"$description": "Spacing", "spacing-01": rem(2), "spacing-05": rem(16)},
        "container": {"container-01": rem(24)},
        "size": {"size-xs": rem(24)},
        "icon-size": {"icon-size-01": rem(16), "icon-size-02": rem(20)},
        "border-radius": {"border-radius-max": {"$type": "dimension", "$value": {"value": 999999, "unit": "px"}}},
        "fluid-spacing": {"fluid-spacing-01": {"$type": "number", "$value": 0}, "fluid-spacing-02": vw(2),
                          "fluid-spacing-03": vw(5), "fluid-spacing-04": vw(10)},
    })
    write(packages / "motion/tokens/motion.tokens.json", MOTION)
    return packages


# Legacy fixture writers; #444 deletes them with carbon_legacy_dtcg.


def legacy_theme_value(value):
    if isinstance(value, tuple):
        path, alpha = value
        return {"value": "{" + {"white": "white.default", "black": "black.default"}.get(path, path) + "}", "alpha": alpha}
    return value


def write_legacy_packages(root):
    packages = root / "packages"
    write(packages / "colors/src/dtcg/colors.json", legacy_palette_document())
    dtcg = packages / "themes/src/dtcg"
    documents = {name: {} for name in carbon_legacy_dtcg.THEME_FILES}
    for name, values in THEME_VALUES.items():
        path = {"background-hover": "background.hover", "layer-hover-01": "layer.hover.01",
                "ai-aura-end": "ai.aura.end", "button-danger-hover": "button.danger.hover",
                "button-primary": "button.primary", "notification-action-hover": "notification.action-hover",
                "status-orange": "status.orange", "status-orange-outline": "status.orange-outline"}.get(name, name)
        group = FILE_OF.get(path.split(".")[0])
        document = documents[f"components/{group}.json" if group else "themes.json"]
        node = document
        for part in path.split("."):
            node = node.setdefault(part, {})
        converted = {slug: legacy_theme_value(value) for slug, value in values.items()}
        if name == "ai-aura-end":
            # Carbon <= v11.118.0 also expressed opacity as alpha modifiers.
            converted = {slug: value["value"] for slug, value in converted.items()}
            node["$extensions"] = {"org.carbon": {"alphaModifiers": {slug: 0 for slug in SLUGS}}}
        if name == "button-danger-hover":
            converted = {slug: srgb(value) for slug, value in converted.items()}
        node.setdefault("$extensions", {})["carbon.themes"] = converted
        node["$type"] = "color"
    for name, document in documents.items():
        write(dtcg / name, document)
    write(packages / "layout/src/dtcg/layout.json", {
        "spacing": {"$description": "Spacing", "spacing-01": legacy_dimension(0.25, "miniUnits"), "spacing-05": legacy_dimension(16, "rem")},
        "container": {"container-01": legacy_dimension(3, "miniUnits")},
        "size": {"size-xs": legacy_dimension(24, "rem")},
        "icon-size": {"icon-size-01": {"$type": "dimension", "$value": "1rem"}, "icon-size-02": {"$type": "dimension", "$value": "1.25rem"}},
        "border-radius": {"border-radius-max": {"$type": "dimension", "$value": "999999px"}},
        "fluid-spacing": {name: {"$type": "dimension", "$value": value} for name, value in zip(layout.NAMES, ("0", "2vw", "5vw", "10vw"))},
    })
    write(packages / "motion/src/dtcg/motion.json", {**MOTION, "$schema": "https://tr.designtokens.org/format/"})
    return packages


def legacy_dimension(value, converter):
    return {"$type": "dimension", "$value": value, "$extensions": {"carbon.layout": {"converter": converter}}}


MOTION = {
    "$schema": "https://www.designtokens.org/schemas/2025.10/format.json",
    "duration": {"fast": {"01": {"$type": "duration", "$value": {"value": 70, "unit": "ms"}}}},
    "easing": {"standard": {"productive": {"$type": "cubicBezier", "$value": [0.2, 0, 0.38, 0.9]}}},
}
LAYOUT_SOURCE = "\n".join(
    f"abstract final class {name} {{\n  static const double {field} = 0;\n}}"
    for name, field in [("CarbonSpacing", "spacing01"), ("CarbonContainer", "container01"),
                        ("CarbonSize", "xSmall"), ("CarbonIconSize", "iconSize01")]
).replace("spacing01 = 0;", "spacing01 = 0;\n  static const double spacing05 = 0;").replace(
    "iconSize01 = 0;", "iconSize01 = 0;\n  static const double iconSize02 = 0;")
MOTION_SOURCE = ("static const Duration fast01 = Duration(milliseconds: 0);\n"
                 "static const Cubic standardProductive = Cubic(0, 0, 0, 0);")


class LocaleFontFixtureTest(unittest.TestCase):
    def test_locale_fixture_bytes_match_recorded_provenance(self):
        root = Path(__file__).resolve().parent.parent / "test/support/fonts"
        manifest = json.loads((root / "manifest.json").read_text())
        self.assertEqual(manifest["sourceCommit"], "763c36ef9117782905ae010056dfbe8fd2653a25")
        for font in manifest["fonts"]:
            with self.subTest(font=font["file"]):
                data = (root / font["file"]).read_bytes()
                self.assertEqual(len(data), font["bytes"])
                self.assertEqual(hashlib.sha256(data).hexdigest(), font["sha256"])
                self.assertTrue(font["codePoints"])


class DualFormatOutputTest(unittest.TestCase):
    """The DTCG 2025.10 and legacy readers emit byte-identical Dart.

    #444 keeps the DTCG 2025.10 assertions and drops the legacy comparison.
    """

    def setUp(self):
        directory = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.new = write_new_packages(directory / "new")
        self.legacy = write_legacy_packages(directory / "legacy")
        self.grid = directory / "grid.scss"
        self.grid.write_text("$grid-breakpoints: (\n) !default;")

    def both(self, generate):
        return generate(self.new), generate(self.legacy)

    def test_carbon_colors_output_is_identical(self):
        new, legacy = self.both(lambda packages: colors.parse(colors.load(packages / "colors")))
        self.assertEqual(colors.emit_lib(new), colors.emit_lib(legacy))
        self.assertEqual(colors.emit_test(new), colors.emit_test(legacy))
        self.assertIn(("blue60", "0xFF0F62FE"), new)
        self.assertIn(("white0", "0xFFFFFFFF"), new)

    def test_carbon_theme_data_output_is_identical(self):
        with patch.object(themes, "PORTED_TOKENS", PORTED):
            new, legacy = self.both(lambda packages: themes.build(packages / "themes"))
        self.assertEqual(themes.emit_lib(*new), themes.emit_lib(*legacy))
        self.assertEqual(themes.emit_test(*new), themes.emit_test(*legacy))
        white, gray100 = new[2]["white"], new[2]["gray100"]
        self.assertEqual(white["background"], "CarbonColors.white")
        self.assertEqual(white["backgroundHover"], "_alpha(CarbonColors.gray50, 0.12)")
        self.assertEqual(gray100["aiAuraEnd"], "_alpha(CarbonColors.black, 0.0)")
        self.assertEqual(white["buttonDangerHover"], "const Color(0xFFB81921)")
        self.assertEqual(white["buttonPrimary"], "CarbonColors.blue60")
        self.assertEqual(gray100["notificationActionHover"], "CarbonColors.gray80Hover")
        self.assertEqual(gray100["statusOrangeOutline"], "null")
        self.assertIn("final Color? statusOrangeOutline;", themes.emit_lib(*new))

    def test_carbon_spacing_output_is_identical(self):
        new, legacy = self.both(lambda packages: layout.load(packages / "layout"))
        fixed = [layout.emit_fixed_layout(LAYOUT_SOURCE, data, self.grid) for data in (new, legacy)]
        self.assertEqual(fixed[0], fixed[1])
        self.assertIn("static const double spacing01 = 2;", fixed[0])
        self.assertIn("static const double iconSize02 = 20;", fixed[0])
        fluid = [layout.parse(data) for data in (new, legacy)]
        self.assertEqual(layout.emit_lib(fluid[0]), layout.emit_lib(fluid[1]))
        self.assertEqual(layout.emit_test(fluid[0]), layout.emit_test(fluid[1]))
        self.assertEqual(fluid[0], {"spacing01": 0.0, "spacing02": 2.0, "spacing03": 5.0, "spacing04": 10.0})

    def test_carbon_motion_output_is_identical(self):
        new, legacy = self.both(lambda packages: motion.emit(MOTION_SOURCE, *motion.parse(motion.load(packages / "motion"))))
        self.assertEqual(new, legacy)
        self.assertIn("Duration(milliseconds: 70)", new)
        self.assertIn("Cubic(0.2, 0, 0.38, 0.9)", new)

    def test_new_sources_win_and_next_tokens_are_ignored(self):
        def read():
            with patch.object(themes, "PORTED_TOKENS", PORTED):
                theme_data = themes.build(self.new / "themes")
            return (theme_data, colors.load(self.new / "colors"), layout.load(self.new / "layout"),
                    motion.load(self.new / "motion"))

        before = read()
        # A checkout with both formats reads only tokens/.
        for legacy in ("colors/src/dtcg/colors.json", "layout/src/dtcg/layout.json",
                       "motion/src/dtcg/motion.json", "themes/src/dtcg/themes.json"):
            write(self.new / legacy, {"blue": {"60": {"$value": "#000000"}}})
        self.assertEqual(read(), before)


class PaletteShapeTest(unittest.TestCase):
    def test_color_objects_use_hex_and_keep_public_aliases(self):
        palette = dict(colors.parse({"black": {"$value": srgb("#000000")}, "white": {"$value": srgb("#ffffff")},
                                     "blue": {"$description": "Blue", "60": {"$value": srgb("#0f62fe")}}}))
        self.assertEqual(len(palette), 5)
        self.assertEqual(palette["black100"], palette["black"])
        self.assertEqual(palette["white0"], palette["white"])
        self.assertEqual(palette["blue60"], "0xFF0F62FE")

    def test_unsupported_color_values_fail(self):
        for value in ("#0f62fe", {"colorSpace": "display-p3", "components": [0, 0, 1], "hex": "#0000ff"},
                      {"colorSpace": "srgb", "components": [0, 0, 1]}):
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, "unsupported color"):
                colors.parse({"blue": {"$value": value}})

    def test_legacy_hex_strings_match_color_objects(self):
        with tempfile.TemporaryDirectory() as directory:
            package = Path(directory)
            write(package / "src/dtcg/colors.json", legacy_palette_document())
            self.assertEqual(colors.parse(colors.load(package)), colors.parse(palette_document()))
            write(package / "src/dtcg/colors.json", {"blue": {"$value": "blue"}})
            with self.assertRaisesRegex(ValueError, "unsupported color"):
                colors.load(package)


class ThemeShapeTest(unittest.TestCase):
    def tokens(self, document):
        return theme_tokens([document], palette_document())

    def test_palette_aliases_and_pointer_alpha(self):
        tokens = self.tokens({"background": {"$value": "{white}"}, "background-hover": {"$value": pointer("gray.50", 0.12)},
                              "ai-aura-end": {"$value": pointer("white", 0)}})
        self.assertEqual(tokens["backgroundHover"], ThemeValue(reference="gray.50", alpha=0.12))
        self.assertEqual(resolve_token("background", "white", tokens, SWATCHES), "CarbonColors.white")
        self.assertEqual(resolve_token("backgroundHover", "white", tokens, SWATCHES), "_alpha(CarbonColors.gray50, 0.12)")
        self.assertEqual(resolve_token("aiAuraEnd", "white", tokens, SWATCHES), "_alpha(CarbonColors.white, 0.0)")

    def test_color_objects_resolve_to_palette_or_literal_colors(self):
        tokens = self.tokens({"caret": {"$value": srgb("#eaf1ff")}, "primary": {"$value": srgb("#0f62fe")},
                              "scrim": {"$value": srgb("#161616", alpha=0.5)}})
        self.assertEqual(resolve_token("caret", "white", tokens, SWATCHES), "const Color(0xFFEAF1FF)")
        self.assertEqual(resolve_token("primary", "white", tokens, SWATCHES), "CarbonColors.blue60")
        self.assertEqual(resolve_token("scrim", "white", tokens, SWATCHES), "_alpha(CarbonColors.gray100, 0.5)")

    def test_pointer_to_a_theme_token_keeps_both_opacities(self):
        tokens = self.tokens({"base": {"$value": pointer("white", 0.5)}, "alias": {"$value": "{base}"},
                              "dimmed": {"$value": pointer("base", 0.25)}})
        self.assertEqual(resolve_token("alias", "white", tokens, SWATCHES), "_alpha(CarbonColors.white, 0.5)")
        self.assertEqual(resolve_token("dimmed", "white", tokens, SWATCHES),
                         "_alpha(_alpha(CarbonColors.white, 0.5), 0.25)")

    def test_unsupported_pointers_and_duplicates_fail(self):
        cases = {
            "unresolved reference": pointer("gray.60", 0.5),
            "different tokens": {**pointer("gray.50", 0.5), "components": {"$ref": "#/white/$value/components"}},
            "unsupported colorSpace reference": {**pointer("gray.50", 0.5), "colorSpace": {"$ref": "#/gray/50"}},
            "unsupported components reference": {"colorSpace": {"$ref": "#/gray/50/$value/colorSpace"}, "alpha": 0.5},
            "unsupported color reference": {**pointer("gray.50", 0.5), "hex": "#8d8d8d"},
            "unsupported color": "#8d8d8d",
        }
        for message, value in cases.items():
            with self.subTest(message=message), self.assertRaisesRegex(ValueError, message):
                self.tokens({"token": {"$value": value}})
        with self.assertRaisesRegex(ValueError, "duplicate theme token"):
            theme_tokens([{"layer-01": {"$value": "{white}"}}, {"layer": {"01": {"$value": "{white}"}}}], {})
        with self.assertRaisesRegex(ValueError, "shadow the palette"):
            self.tokens({"white": {"$value": "{black}"}})

    def test_resolver_requires_every_theme_context(self):
        with tempfile.TemporaryDirectory() as directory:
            packages = write_new_packages(Path(directory))
            resolver = packages / "themes/tokens/themes.resolver.json"
            data = json.loads(resolver.read_text())
            del data["modifiers"]["theme"]["contexts"]["g100"]
            resolver.write_text(json.dumps(data))
            with self.assertRaisesRegex(ValueError, "no theme context"):
                themes.load_documents(packages / "themes")

    def test_dark_status_outlines_preserve_absence(self):
        for name in ("statusOrangeOutline", "statusYellowOutline"):
            for theme in ("g90", "g100"):
                with self.subTest(name=name, theme=theme):
                    self.assertEqual(resolve_token(name, theme, {}, {}), "null")
        with self.assertRaisesRegex(ValueError, "missing white"):
            resolve_token("statusOrangeOutline", "white", {}, {})
        with self.assertRaisesRegex(ValueError, "missing g90"):
            resolve_token("statusRed", "g90", {}, {})

    def test_dark_notification_fallback_uses_layer_hover(self):
        tokens = {"layerHover01": ThemeValue(reference="gray.80Hover")}
        self.assertEqual(resolve_token("notificationActionHover", "g90", tokens, SWATCHES), "CarbonColors.gray80Hover")

    def test_missing_values_and_cycles_fail_instead_of_silent_generation(self):
        with self.assertRaisesRegex(ValueError, "cyclic"):
            resolve_token("base", "white", {"base": ThemeValue(reference="alias"), "alias": ThemeValue(reference="base")}, {})
        with self.assertRaisesRegex(ValueError, "missing white value for gray99"):
            resolve_token("base", "white", {"base": ThemeValue(reference="gray.99")}, SWATCHES)
        with self.assertRaisesRegex(ValueError, "unsupported color"):
            resolve_token("base", "white", {"base": ThemeValue(hex="#fff")}, {})

    def test_const_alpha_defaults_keep_exact_palette_channels(self):
        with patch.object(themes, "parse_colors", return_value=[("gray50", "0xFF8D8D8D")]):
            code = constant_color("_alpha(CarbonColors.gray50, 0.12)")
        self.assertEqual(code, "const Color.from(alpha: 0.12, red: 141 / 255, green: 141 / 255, blue: 141 / 255)")
        self.assertEqual(constant_color("null"), "null")
        with self.assertRaisesRegex(ValueError, "unsupported const color"):
            constant_color("_alpha(_alpha(CarbonColors.gray50, 0.12), 0.5)")

    def test_compatibility_defaults_reject_theme_divergence(self):
        values = {theme: {"statusBlue": "CarbonColors.blue70"} for theme in ("white", "gray10", "gray90", "gray100")}
        self.assertEqual(component_defaults(values, "statusBlue"), ("CarbonColors.blue70", "CarbonColors.blue70"))
        values["gray10"]["statusBlue"] = "CarbonColors.blue50"
        with self.assertRaisesRegex(ValueError, "light compatibility defaults differ"):
            component_defaults(values, "statusBlue")
        values["gray10"]["statusBlue"] = values["white"]["statusBlue"]
        values["gray90"]["statusBlue"] = "CarbonColors.blue50"
        with self.assertRaisesRegex(ValueError, "dark compatibility defaults differ"):
            component_defaults(values, "statusBlue")


class LegacyThemeShapeTest(unittest.TestCase):
    """Legacy `src/dtcg` theme shapes; delete with carbon_legacy_dtcg (#444)."""

    def tokens(self, flat, theme="white"):
        documents = carbon_legacy_dtcg.theme_documents(flat, [theme])[theme]
        return theme_tokens(documents, palette_document())

    def test_dual_role_tokens_and_default_palette_aliases(self):
        root = {"background": {**legacy_token("{white.default}"), "hover": legacy_token("{gray.50}")}}
        flat = carbon_legacy_dtcg.flatten_tokens(root)
        self.assertEqual(set(flat), {"background", "background.hover"})
        tokens = self.tokens(flat)
        self.assertEqual(resolve_token("background", "white", tokens, SWATCHES), "CarbonColors.white")
        self.assertEqual(resolve_token("backgroundHover", "white", tokens, SWATCHES), "CarbonColors.gray50")

    def test_alpha_values_and_modifiers_become_pointer_alpha(self):
        tokens = self.tokens({
            "base": legacy_token({"value": "{white.default}", "alpha": 0}), "alias": legacy_token("{base}"),
            "disabled": legacy_token("{gray.50}", **{"org.carbon": {"alphaModifiers": {"white": 0.3}}}),
            "caret": legacy_token({"colorSpace": "srgb", "hex": "#eaf1ff", "components": [0.917647, 0.945098, 1]}),
        })
        self.assertEqual(tokens["base"], ThemeValue(reference="white", alpha=0))
        self.assertEqual(resolve_token("alias", "white", tokens, SWATCHES), "_alpha(CarbonColors.white, 0.0)")
        self.assertEqual(resolve_token("disabled", "white", tokens, SWATCHES), "_alpha(CarbonColors.gray50, 0.3)")
        self.assertEqual(resolve_token("caret", "white", tokens, SWATCHES), "const Color(0xFFEAF1FF)")

    def test_theme_token_aliases_follow_flattened_names(self):
        tokens = self.tokens({"layer.hover.01": legacy_token("{gray.10}"), "row": legacy_token("{layer.hover.01}"),
                              "faded": legacy_token({"value": "{layer.hover.01}", "alpha": 0.5})})
        self.assertEqual(resolve_token("row", "white", tokens, SWATCHES), "CarbonColors.gray10")
        self.assertEqual(resolve_token("faded", "white", tokens, SWATCHES), "_alpha(CarbonColors.gray10, 0.5)")

    def test_omitted_theme_values_stay_omitted(self):
        flat = {"status.orange-outline": legacy_token("#000000"), "status.red": legacy_token("#000000")}
        documents = carbon_legacy_dtcg.theme_documents(flat, ["white", "g90"])
        self.assertEqual(set(documents["white"][0]), {"status-orange-outline", "status-red"})
        self.assertEqual(documents["g90"], [{}])
        self.assertEqual(resolve_token("statusOrangeOutline", "g90", theme_tokens(documents["g90"], {}), {}), "null")

    def test_unsupported_literals_fail(self):
        with self.assertRaisesRegex(ValueError, "unsupported color"):
            self.tokens({"base": legacy_token("unknown")})


class LayoutShapeTest(unittest.TestCase):
    def test_dimensions_convert_rem_and_px(self):
        self.assertEqual(layout.dimension({"$type": "dimension", "$value": {"value": 1.25, "unit": "rem"}}), 20)
        self.assertEqual(layout.dimension({"$type": "dimension", "$value": {"value": 0.125, "unit": "rem"}}), 2)
        self.assertEqual(layout.dimension({"$type": "dimension", "$value": {"value": 999999, "unit": "px"}}), 999999)

    def test_unsupported_dimensions_fail(self):
        for value in ({"value": 2, "unit": "em"}, {"value": -1, "unit": "rem"}, {"value": float("inf"), "unit": "px"},
                      {"value": "1", "unit": "rem"}, {"value": True, "unit": "px"}, "1rem", 16):
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, "Unsupported layout"):
                layout.dimension({"$type": "dimension", "$value": value})
        with self.assertRaisesRegex(ValueError, "Expected layout dimension"):
            layout.dimension({"$type": "number", "$value": 2})

    def test_fluid_spacing_numbers_use_the_vw_unit(self):
        unit = {"com.ibm.carbon": {"layout": {"unit": "vw"}}}
        group = {"$description": "Viewport spacing", **{name: {"$type": "number", "$value": value, "$extensions": unit}
                                                       for name, value in zip(layout.NAMES, (0, 2, 5, 10.5))}}
        del group[layout.NAMES[0]]["$extensions"]
        self.assertEqual(layout.parse({"fluid-spacing": group}),
                         {"spacing01": 0.0, "spacing02": 2.0, "spacing03": 5.0, "spacing04": 10.5})

    def test_fluid_spacing_rejects_other_units_and_scope_changes(self):
        def data(value, extensions):
            group = {name: {"$type": "number", "$value": 0} for name in layout.NAMES}
            group[layout.NAMES[1]] = {"$type": "number", "$value": value, "$extensions": extensions}
            return {"fluid-spacing": group}

        for value, extensions in ((2, {}), (2, {"com.ibm.carbon": {"layout": {"unit": "px"}}}),
                                  (-1, {"com.ibm.carbon": {"layout": {"unit": "vw"}}}),
                                  ("2", {"com.ibm.carbon": {"layout": {"unit": "vw"}}})):
            with self.subTest(value=value, extensions=extensions), self.assertRaisesRegex(ValueError, "unsupported viewport"):
                layout.parse(data(value, extensions))
        changed = data(0, {})
        changed["fluid-spacing"][layout.NAMES[0]]["$type"] = "dimension"
        with self.assertRaisesRegex(ValueError, "expected number"):
            layout.parse(changed)
        del changed["fluid-spacing"][layout.NAMES[0]]
        with self.assertRaisesRegex(ValueError, "fluid spacing family changed"):
            layout.parse(changed)


class LegacyLayoutShapeTest(unittest.TestCase):
    """Legacy `src/dtcg` layout shapes; delete with carbon_legacy_dtcg (#444)."""

    def load(self, data):
        with tempfile.TemporaryDirectory() as directory:
            write(Path(directory) / "src/dtcg/layout.json", data)
            return layout.load(Path(directory))

    def test_converters_and_strings_match_dimensions(self):
        data = self.load({"spacing": {"a": legacy_dimension(0.25, "miniUnits"), "b": legacy_dimension(24, "rem"),
                                      "c": {"$type": "dimension", "$value": "1.25rem"},
                                      "d": {"$type": "dimension", "$value": "999999px"}}})
        self.assertEqual({name: layout.dimension(token) for name, token in data["spacing"].items()},
                         {"a": 2, "b": 24, "c": 20, "d": 999999})

    def test_viewport_strings_match_numbers(self):
        group = {name: {"$type": "dimension", "$value": value} for name, value in zip(layout.NAMES, ("0", "2vw", "5vw", "10vw"))}
        self.assertEqual(layout.parse(self.load({"fluid-spacing": group})),
                         {"spacing01": 0.0, "spacing02": 2.0, "spacing03": 5.0, "spacing04": 10.0})
        for value in ("2px", "2%", "-1vw", "bad", None):
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, "unsupported viewport dimension"):
                self.load({"fluid-spacing": {**group, layout.NAMES[1]: {"$type": "dimension", "$value": value}}})

    def test_unknown_conversions_and_negative_numbers_fail(self):
        with self.assertRaisesRegex(ValueError, "Unsupported layout conversion"):
            self.load({"spacing": {"a": {"$type": "dimension", "$value": "2em"}}})
        with self.assertRaisesRegex(ValueError, "Unsupported layout number"):
            layout.dimension(self.load({"spacing": {"a": legacy_dimension(-1, "miniUnits")}})["spacing"]["a"])


class IconAliasTest(unittest.TestCase):
    ICONS = {"new-name": {"namespace": "", "assets": {}}, "scan": {"namespace": "watson-health", "assets": {}}}
    IDENTS = {"new-name": "newName", "scan": "watsonHealthScan"}

    def test_rename_alias_is_identical_and_excluded_from_all_icons(self):
        aliases = rename_aliases(self.ICONS, self.IDENTS, {"old-name": "new-name", "old-scan": "scan"})
        self.assertEqual(aliases, [("oldName", "old-name", "newName"),
                                   ("watsonHealthOldScan", "old-scan", "watsonHealthScan")])
        entries = [("newName", "new-name", []), ("watsonHealthScan", "scan", [])]
        buckets = {"n": [entries[0]], "w": [entries[1]]}
        index = index_source(entries, aliases, {}, buckets)
        self.assertIn("  @Deprecated('Carbon renamed this icon to new-name. Use newName instead.')\n"
                      "  static const CarbonIconData oldName = n_.newName;\n", index)
        initializers = dict(re.findall(r"static const CarbonIconData (\w+) = ([\w.]+);", index))
        self.assertEqual(initializers["oldName"], initializers["newName"])
        self.assertEqual(initializers["watsonHealthOldScan"], initializers["watsonHealthScan"])
        self.assertLess(index.index(" newName ="), index.index(" oldName ="))
        listed = all_icons_source(entries, buckets)
        self.assertIn("  n_.newName,\n", listed)
        self.assertNotIn("old", listed.lower())
        self.assertEqual(artwork_count(index), 2)

    def test_rename_is_a_no_op_until_the_old_name_is_gone(self):
        icons = {**self.ICONS, "old-name": {"namespace": "", "assets": {}}}
        self.assertEqual(rename_aliases(icons, {**self.IDENTS, "old-name": "oldName"}, {"old-name": "new-name"}), [])
        self.assertEqual(rename_aliases(icons, {**self.IDENTS, "old-name": "oldName"}, {"old-name": "absent"}), [])

    def test_rename_without_either_icon_fails(self):
        with self.assertRaisesRegex(SystemExit, "neither icon exists"):
            rename_aliases(self.ICONS, self.IDENTS, {"old-name": "absent"})

    def test_deprecation_reasons_and_aliases_escape_dart_strings(self):
        index = index_source([("$4k", "4K", [])], [("$4kOld", "4K-old", "$4k")], {"4K": "Don't use $4K."}, {"num": []})
        self.assertIn(r"@Deprecated('Don\'t use \$4K.')", index)
        self.assertIn(r"Use \$4k instead.", index)
        self.assertIn("static const CarbonIconData $4kOld = num_.$4k;", index)


class TypeAndArtworkTest(unittest.TestCase):
    def test_named_type_exports_are_normalized_without_losing_values(self):
        normalized = normalize_styles("{fontFamily: mono, fontSize: /*#__PURE__*/ rem(scale23), fontWeight: semibold, lineHeight: 1.25, letterSpacing: /*#__PURE__*/ px(0.32)}")
        self.assertEqual(style(normalized, [12] * 22 + [156], {"semibold": 600}), {"family": "mono", "size": 156, "weight": 600, "height": "1.25", "spacing": "0.32"})

    def test_transparent_artboard_is_omitted_but_visible_rect_is_retained(self):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "sample.svg"
            source.write_text('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32.0007 32"><rect id="Transparent_Rectangle" style="opacity:0.01;fill:#FFFFFF;fill-opacity:0.01" width="32" height="32"/><rect width="5" height="7"/></svg>')
            width, height, shapes = extract(source)
        self.assertEqual((width, height), (32.0007, 32))
        self.assertEqual(len(shapes), 1)
        self.assertIn("h5", shapes[0][0])


if __name__ == "__main__":
    unittest.main()
