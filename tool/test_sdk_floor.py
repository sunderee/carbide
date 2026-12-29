#!/usr/bin/env python3
"""The minimum-SDK job installs whatever floor both packages agree on."""

from pathlib import Path
import tempfile
import unittest
from sdk_floor import ROOT, package_floor, read_floor

PUBSPEC = '''name: {name}
environment:
  sdk: "{sdk}"
  flutter: "{flutter}"

dependencies:
  flutter:
    sdk: flutter
'''


def pubspec(name, sdk='>=3.14.4 <4.0.0', flutter='>=3.50.4'):
    return PUBSPEC.format(name=name, sdk=sdk, flutter=flutter)


class SdkFloorTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        (self.root / 'example').mkdir()

    def tearDown(self):
        self.temporary.cleanup()

    def write(self, package, gallery):
        (self.root / 'pubspec.yaml').write_text(package)
        (self.root / 'example/pubspec.yaml').write_text(gallery)

    def test_matching_floors_are_reported(self):
        self.write(pubspec('carbide'), pubspec('carbide_gallery'))
        self.assertEqual(package_floor(self.root),
                         {'sdk': '3.14.4', 'flutter': '3.50.4'})

    def test_root_and_gallery_mismatch_fails(self):
        for changed in [{'sdk': '>=3.13.5 <4.0.0'}, {'flutter': '>=3.47.6'}]:
            with self.subTest(changed=changed):
                self.write(pubspec('carbide'), pubspec('carbide_gallery', **changed))
                with self.assertRaisesRegex(ValueError, 'floors differ'):
                    package_floor(self.root)

    def test_missing_constraint_fails(self):
        for name in ['sdk', 'flutter']:
            with self.subTest(name=name):
                source = '\n'.join(line for line in pubspec('carbide').splitlines()
                                   if not line.startswith(f'  {name}:')) + '\n'
                with self.assertRaisesRegex(ValueError, f'minimum {name}'):
                    read_floor(source)

    def test_upper_bound_only_is_not_a_floor(self):
        with self.assertRaisesRegex(ValueError, 'minimum sdk'):
            read_floor(pubspec('carbide', sdk='<4.0.0'))

    def test_missing_environment_fails(self):
        with self.assertRaisesRegex(ValueError, 'environment'):
            read_floor('name: carbide\n')

    def test_repository_packages_share_one_floor(self):
        floor = package_floor(ROOT)
        self.assertRegex(floor['flutter'], r'^\d+\.\d+\.\d+$')
        self.assertRegex(floor['sdk'], r'^\d+\.\d+\.\d+$')


if __name__ == '__main__':
    unittest.main()
