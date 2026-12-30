#!/usr/bin/env python3
import json
from pathlib import Path
import tempfile
import unittest
from documentation_facts import artwork_count, check_claims, font_facts

PUBSPEC = 'fonts:\n  - asset: fonts/A.ttf\n    weight: 400\n'

class DocumentationFactsTests(unittest.TestCase):
    def test_dart_dollar_names_and_wrapped_declarations_count(self):
        self.assertEqual(artwork_count('static const CarbonIconData $4K = a;\nstatic const CarbonIconData\n longName = b;'), 2)
    def test_comments_and_strings_are_not_artwork(self):
        self.assertEqual(artwork_count('// static const CarbonIconData fake = a;\nconst s = "static const CarbonIconData fake = a;";'), 0)
    def test_duplicate_names_fail(self):
        with self.assertRaisesRegex(ValueError, 'Duplicate'):
            artwork_count('static const CarbonIconData a = a;\nstatic const CarbonIconData a = b;')
    def test_deprecated_rename_aliases_are_not_unique_artwork(self):
        source = '''
  static const CarbonIconData newName = n_.newName;
  /// Upstream deprecation keeps its own artwork.
  @Deprecated('Use something (else).')
  static const CarbonIconData retired = r_.retired;
  /// The former Carbon `old-name` icon.
  @Deprecated(
    'Carbon renamed this icon to new-name. Use newName instead.',
  )
  static const CarbonIconData oldName =
      n_.newName;
'''
        self.assertEqual(artwork_count(source), 2)
        check_claims('2 Carbon icons', {'icons': artwork_count(source)})
        with self.assertRaisesRegex(ValueError, 'Stale icons count 3'):
            check_claims('3 Carbon icons', {'icons': artwork_count(source)})
    def test_undeprecated_aliases_and_unparsed_declarations_fail(self):
        with self.assertRaisesRegex(ValueError, 'must be deprecated'):
            artwork_count('static const CarbonIconData a = x_.a;\nstatic const CarbonIconData b = x_.a;')
        with self.assertRaisesRegex(ValueError, 'Unsupported artwork declaration'):
            artwork_count("static const CarbonIconData a = CarbonIconData(name: 'a');")
    def test_stale_counts_and_theme_names_fail(self):
        for text in ['2,673 Carbon icons', '1,564 Carbon pictograms', 'CarbideThemeData']:
            with self.subTest(text=text), self.assertRaises(ValueError):
                check_claims(text, {'icons': 2775, 'pictograms': 1576})
    def test_widgets_only_claim_fails_but_sdk_import_example_is_valid(self):
        with self.assertRaises(ValueError):
            check_claims('Built only on package:flutter/widgets.dart', {})
        check_claims("import 'package:flutter/widgets.dart';", {})
    def test_correct_counts_pass(self):
        check_claims('2,775 Carbon icons and 1,576 Carbon pictograms', {'icons': 2775, 'pictograms': 1576})
    def font_root(self, assets):
        root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        (root / 'fonts').mkdir()
        (root / 'tool').mkdir()
        (root / 'fonts/A.ttf').write_bytes(b'font')
        (root / 'tool/plex_fonts.lock.json').write_text(json.dumps({'plexCommit': 'c', 'assets': assets}))
        return root
    def test_fonts_carry_recorded_provenance(self):
        root = self.font_root({'fonts/A.ttf': {'package': '@ibm/plex-sans@2.0.0'}})
        lock, fonts = font_facts(root, PUBSPEC)
        self.assertEqual(lock['plexCommit'], 'c')
        self.assertEqual(fonts, [('fonts/A.ttf', '400', {'package': '@ibm/plex-sans@2.0.0'})])
    def test_fonts_without_provenance_or_declaration_fail(self):
        with self.assertRaisesRegex(ValueError, 'provenance'):
            font_facts(self.font_root({}), PUBSPEC)
        with self.assertRaisesRegex(ValueError, 'differ'):
            font_facts(self.font_root({}), 'fonts:\n')
if __name__ == '__main__': unittest.main()
