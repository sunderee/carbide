#!/usr/bin/env python3
"""The PR browser manifest must stay well-formed and cover every web bridge."""

import copy
import json
from pathlib import Path
import re
import tempfile
import unittest
from run_pr_chrome import (
    MANIFEST, REQUIRED_FAMILIES, ROOT, bridge_families, bridges, check_contracts,
    check_suites, load, run_native, shards, suite_families)


class PrChromeSuitesTest(unittest.TestCase):
    def setUp(self):
        self.data = json.loads((ROOT / MANIFEST).read_text())

    def without(self, key, predicate):
        data = copy.deepcopy(self.data)
        data[key] = [entry for entry in data[key] if not predicate(entry)]
        return data[key]

    def test_current_manifest_is_valid(self):
        self.assertEqual(load()['suites'], self.data['suites'])

    def test_issue_families_are_required(self):
        self.assertEqual(REQUIRED_FAMILIES, {
            'tabs', 'slider', 'text_area', 'number_input', 'select', 'combo_box',
            'multi_select', 'menu', 'tree_view', 'link'})
        self.assertLessEqual(REQUIRED_FAMILIES, suite_families(self.data['suites']))

    def test_every_bridge_consumer_runs_in_chrome(self):
        consumers = bridge_families()
        self.assertIn('popover', consumers)
        self.assertIn('ui_shell', consumers)
        self.assertLessEqual(set(consumers), suite_families(self.data['suites']))

    def test_every_web_bridge_has_a_pr_native_contract(self):
        self.assertEqual(len(bridges()), 8)
        covered = {name for contract in self.data['nativeContracts'] for name in contract['bridges']}
        self.assertEqual(covered, set(bridges()))

    def test_gallery_workflow_drives_every_shard(self):
        source = (ROOT / '.github/workflows/gallery-web.yaml').read_text()
        matrix = re.search(r'shard:\s*\[([^\]]+)\]', source)
        self.assertIsNotNone(matrix)
        self.assertEqual([name.strip() for name in matrix[1].split(',')],
                         shards(self.data['nativeContracts']))
        self.assertIn('python3 tool/run_pr_chrome.py --native-shard', source)

    def test_uncovered_bridge_consumer_fails(self):
        suites = self.without('suites', lambda suite: '/popover/' in suite)
        with self.assertRaisesRegex(ValueError, "bridge-consuming.*'popover'"):
            check_suites(suites)

    def test_dropping_a_required_family_fails(self):
        suites = self.without('suites', lambda suite: '/select/' in suite)
        with self.assertRaisesRegex(ValueError, "required interactive.*'select'"):
            check_suites(suites)

    def test_malformed_suites_fail(self):
        suites = self.data['suites']
        for broken, message in [
            ([], 'nonempty'),
            (suites + suites[:1], 'unique'),
            (suites + ['lib/carbide.dart'], 'unexpected suite'),
            (suites + ['test/components/link/absent_test.dart'], 'missing Chrome suite'),
        ]:
            with self.subTest(message), self.assertRaisesRegex(ValueError, message):
                check_suites(broken)

    def test_bridge_without_contract_fails(self):
        contracts = self.without('nativeContracts',
                                 lambda contract: 'native_link_semantics' in contract['bridges'])
        with self.assertRaisesRegex(ValueError, 'native_link_semantics'):
            check_contracts(contracts)

    def test_malformed_contracts_fail(self):
        def edited(**changes):
            contracts = copy.deepcopy(self.data['nativeContracts'])
            contracts[0].update(changes)
            return contracts
        missing_key = copy.deepcopy(self.data['nativeContracts'])
        del missing_key[0]['mode']
        for broken, message in [
            ([], 'nonempty'),
            (missing_key, 'exactly'),
            (edited(mode='profile'), 'mode'),
            (edited(shard='Focus Group'), 'shard name'),
            (edited(target='test/absent_test.dart'), 'unexpected native contract path'),
            (edited(target='integration_test/absent_test.dart'), 'missing native contract'),
            (edited(bridges=['native_unknown']), 'unknown or repeated'),
            (edited(bridges=['native_text_value', 'native_text_value']), 'unknown or repeated'),
            (self.data['nativeContracts'] + self.data['nativeContracts'][:1], 'unique'),
        ]:
            with self.subTest(message), self.assertRaisesRegex(ValueError, message):
                check_contracts(broken)

    def test_unknown_shard_is_rejected(self):
        with self.assertRaisesRegex(ValueError, 'unknown native shard'):
            run_native(self.data['nativeContracts'], 'absent')

    def test_consumers_are_read_from_imports(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            utils = root / 'lib/src/utils'
            utils.mkdir(parents=True)
            for name in ['native_alpha_web.dart', 'native_alpha.dart', 'native_beta_stub.dart']:
                (utils / name).write_text('')
            for family, source in {
                'direct': "import '../../utils/native_alpha.dart';",
                'packaged': "import 'package:carbide/src/utils/native_alpha.dart';",
                'commented': "// import '../../utils/native_alpha.dart';",
                'stub_only': "import '../../utils/native_beta.dart';",
            }.items():
                folder = root / 'lib/src/components' / family
                folder.mkdir(parents=True)
                (folder / 'widget.dart').write_text(source)
            self.assertEqual(bridges(root), ['native_alpha'])
            self.assertEqual(bridge_families(root),
                             {'direct': {'native_alpha'}, 'packaged': {'native_alpha'}})


if __name__ == '__main__':
    unittest.main()
