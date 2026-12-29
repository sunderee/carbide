#!/usr/bin/env python3
from pathlib import Path
import tempfile
import unittest
from platform_support import (ROOT, check_web_split, chrome_family_gaps, classify, facts,
                              render, run_commands)
from run_pr_chrome import bridges, load

class PlatformSupportTests(unittest.TestCase):
    def setUp(self):
        workflow = ROOT / '.github/workflows'
        self.sources = [(workflow / p).read_text() for p in ['ci.yaml','verify.yaml','gallery-web.yaml','os-matrix.yaml']]
    def test_current_configuration_is_classified(self):
        result = classify(*self.sources)
        self.assertEqual(result['hosts'], ['macos-latest','windows-latest'])
        self.assertIn('integration_test/font_resolution_test.dart', result['nativeTargets'])
    def test_run_blocks_do_not_include_adjacent_steps(self):
        source = '    - run: |\n        flutter test\n    - uses: other/action\n    - run: dart analyze\n'
        self.assertEqual(run_commands(source), ['flutter test','dart analyze'])
    def test_comment_is_not_a_test_command(self):
        self.sources[1] = self.sources[1].replace('run: flutter test --coverage','run: echo skipped # flutter test --coverage')
        with self.assertRaisesRegex(ValueError, 'Linux'): classify(*self.sources)
    def test_missing_minimum_gallery_test_fails(self):
        self.sources[1] = self.sources[1].replace('          flutter test\n', '          echo skipped\n', 1)
        with self.assertRaisesRegex(ValueError, 'independent'): classify(*self.sources)
    def test_native_font_contract_removal_fails(self):
        self.sources[2] = self.sources[2].replace('integration_test/font_resolution_test.dart','integration_test/unrelated.dart')
        with self.assertRaisesRegex(ValueError, 'font'): classify(*self.sources)
    def test_wasm_build_removal_fails(self):
        self.sources[2] = self.sources[2].replace('--wasm','')
        with self.assertRaisesRegex(ValueError, 'WASM'): classify(*self.sources)
    def test_changed_host_matrix_requires_review(self):
        self.sources[3] = self.sources[3].replace('os: [macos-latest, windows-latest]', 'os: [ubuntu-latest]')
        with self.assertRaisesRegex(ValueError, 'platform set'): classify(*self.sources)
    def test_native_bridge_shards_are_classified(self):
        result = classify(*self.sources)
        self.assertEqual(result['nativeShards'], ['text-entry', 'focus', 'navigation'])
        self.assertIn('integration_test/date_picker_state_test.dart', result['weeklyTargets'])
        self.assertIn('test/components/tooltip', result['webSmoke'])
    def test_native_bridge_runner_removal_fails(self):
        self.sources[2] = self.sources[2].replace('run: python3 tool/run_pr_chrome.py --native-shard', 'run: echo skipped # python3 tool/run_pr_chrome.py --native-shard')
        with self.assertRaisesRegex(ValueError, 'native bridge'): classify(*self.sources)
    def test_shard_matrix_must_match_manifest(self):
        self.sources[2] = self.sources[2].replace('shard: [text-entry, focus, navigation]', 'shard: [text-entry, focus]')
        with self.assertRaisesRegex(ValueError, 'shard matrix'):
            check_web_split(classify(*self.sources), load(), ROOT)
    def test_pr_contract_repeated_weekly_fails(self):
        self.sources[3] = self.sources[3].replace(
            '              drive_native --target=integration_test/list_markers_test.dart\n',
            '              drive_native --target=integration_test/list_markers_test.dart\n'
            '              drive_native --target=integration_test/slider_state_test.dart\n')
        with self.assertRaisesRegex(ValueError, 'repeated in weekly'):
            check_web_split(classify(*self.sources), load(), ROOT)
    def test_omitted_chrome_directory_fails(self):
        self.sources[3] = self.sources[3].replace(' test/components/tooltip', '')
        with self.assertRaisesRegex(ValueError, "never run under Chrome: \\['tooltip'\\]"):
            check_web_split(classify(*self.sources), load(), ROOT)
    def test_dart_io_directories_are_exempt(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for family, source in {'vm_only': "import 'dart:io';", 'web': "// dart:io", 'covered': ''}.items():
                (root / 'test/components' / family).mkdir(parents=True)
                (root / 'test/components' / family / 'a_test.dart').write_text(source)
            self.assertEqual(chrome_family_gaps(root, ['test/components/covered']), ['web'])
    def test_report_lists_every_bridge_contract(self):
        report = render(facts())
        for bridge in bridges():
            self.assertRegex(report, rf'\| `{bridge}` \| `\w+_test`')
        directories = [path for path in (ROOT / 'test/components').iterdir() if path.is_dir()]
        self.assertIn(f'All {len(directories)} component test directories', report)
    def test_sdk_source_link_follows_package_floor(self):
        data = facts()
        data['floor'] = {'flutter': '9.8.7', 'sdk': '6.5.4'}
        report = render(data)
        self.assertIn('flutter/blob/9.8.7/packages/flutter_test/', report)
        self.assertIn('Flutter\n9.8.7 / Dart 6.5.4', report)
if __name__ == '__main__': unittest.main()
