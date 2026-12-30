#!/usr/bin/env python3
import copy
from pathlib import Path
import tempfile
import unittest
from carbon_parity import render, unrecorded_flags, upstream_snapshot, validate

class ParityTests(unittest.TestCase):
    def setUp(self):
        self.data = {'carbonCommit':'abc', 'carbonTag':'v11', 'modules': {'Button': {}},
            'components': {'Button': {'state':'Present','apis':['CarbonButton'],'tier':'curated story','story':'button','note':'Released family contract.'}}}
        self.reference = {'carbonCommit':'abc','carbonTag':'v11'}
    def check(self): validate(self.data, {'CarbonButton': {}}, {'button'}, self.reference)
    def test_valid_review_passes(self): self.check()
    def test_bump_checklist_names_the_scss_and_implementation_diff(self):
        self.data['modules']['Button'] = {'source': 'packages/react/src/components/Button/index.ts'}
        checklist = render(self.data).split('## Bump review checklist', 1)[1]
        self.assertIn('Diff the component SCSS and implementation files between the old and new tags', checklist)
        self.assertIn('packages/styles/scss/components packages/react/src/components', checklist)
        self.assertIn('a11y-exception:', checklist)
    def test_missing_module_decision_fails(self):
        self.data['modules']['New'] = {}
        with self.assertRaisesRegex(ValueError, 'decision'): self.check()
    def test_nonexistent_equivalent_fails(self):
        self.data['components']['Button']['apis'] = ['InventedAPI']
        with self.assertRaisesRegex(ValueError, 'nonexistent'): self.check()
    def test_partial_requires_tracking(self):
        self.data['components']['Button']['state'] = 'Partial'
        with self.assertRaisesRegex(ValueError, 'tracking'): self.check()
    def test_curated_claim_requires_real_story(self):
        self.data['components']['Button']['story'] = 'missing'
        with self.assertRaisesRegex(ValueError, 'curated'): self.check()
    def test_pin_change_requires_review(self):
        self.reference['carbonCommit'] = 'new'
        with self.assertRaisesRegex(ValueError, 'pin'): self.check()
    def test_type_only_and_commented_exports_do_not_add_components(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp); folder=root/'packages/react/src/components/Button';folder.mkdir(parents=True)
            index=root/'packages/react/src/index.ts'
            index.write_text("// export * from './components/Missing';\nexport type { Props } from './components/Props';\nexport * from './components/Button';\n")
            (folder/'index.ts').write_text('export { Button };\n')
            first=upstream_snapshot(root)
            self.assertEqual(set(first['modules']), {'Button'})
            (folder/'index.ts').write_text('export { Button, NewVariant };\n')
            self.assertNotEqual(first, upstream_snapshot(root))
    def test_deferred_rows_need_no_api_or_issue(self):
        self.data['components']['Button'] = {'state': 'Deferred', 'apis': [], 'tier': 'not implemented',
                                             'note': 'Released module, not implemented yet.', 'issue': 476}
        self.check()
        del self.data['components']['Button']['issue']
        self.check()

class FeatureFlagAdrTests(unittest.TestCase):
    REGISTRY = "feature-flags:\n  - name: enable-a\n    enabled: true\n  - name: enable-b\n    description: >\n      - name: not-a-flag\n    enabled: false\n"
    def test_every_flag_needs_a_row(self):
        adr = "| Flag | Decision |\n|---|---|\n| `enable-a` | Baseline |\n"
        self.assertEqual(unrecorded_flags(self.REGISTRY, adr), ['enable-b'])
    def test_alias_rows_and_prose_mentions(self):
        adr = "Prose names `enable-b` outside the table.\n| `enable-a`, `enable-b` | Aliases |\n"
        self.assertEqual(unrecorded_flags(self.REGISTRY, adr), [])
        self.assertEqual(unrecorded_flags(self.REGISTRY, "| `enable-a` | Mentions `enable-b` |\n"), ['enable-b'])
    def test_unreadable_registry_fails(self):
        with self.assertRaisesRegex(ValueError, 'registry'): unrecorded_flags('flags: []\n', '')

if __name__ == '__main__': unittest.main()
