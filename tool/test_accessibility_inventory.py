#!/usr/bin/env python3
"""Regression checks for uncited exceptions and missing family coverage."""

import json
import unittest
import tempfile
from pathlib import Path
from check_accessibility_inventory import check_exceptions, check_inventory, pinned_commit

PINNED = 'a' * 40
CARBON = 'https://github.com/carbon-design-system/carbon/blob/{}/packages/styles/scss/components/menu/_menu.scss'


def waiver(*urls):
    citations = ''.join(f'// a11y-exception: {url}\n' for url in urls)
    return f'// Upstream menu rows are 32px.\n{citations}await expectA11y(tester, tapTargets: false);'


class AccessibilityInventoryTest(unittest.TestCase):
    def test_uncited_and_conditional_axis_overrides_fail(self):
        for option in ['tapTargets: false', 'labeled: false', 'tapTargets: size.height >= 48']:
            with self.assertRaisesRegex(ValueError, 'citation'):
                check_exceptions(f'await expectA11y(tester, {option});', 'fixture.dart', PINNED)

    def test_pinned_reason_and_issue_are_accepted(self):
        for url in [CARBON.format(PINNED), 'https://github.com/sunderee/carbide/issues/342']:
            check_exceptions(waiver(url), 'fixture.dart', PINNED)
        check_exceptions('await expectA11y(tester);', 'fixture.dart', PINNED)

    def test_citation_of_another_carbon_commit_fails(self):
        stale = 'b' * 40
        with self.assertRaisesRegex(ValueError, r'fixture\.dart:2: .*cites Carbon bbbbbbbbbbbb, not the pinned carbonCommit aaaaaaaaaaaa'):
            check_exceptions(waiver(CARBON.format(stale)), 'fixture.dart', PINNED)

    def test_every_citation_in_a_block_must_be_pinned(self):
        check_exceptions(waiver(CARBON.format(PINNED), CARBON.format(PINNED)), 'fixture.dart', PINNED)
        source = waiver(CARBON.format(PINNED), CARBON.format('b' * 40))
        with self.assertRaisesRegex(ValueError, r'fixture\.dart:3: .*cites Carbon bbbbbbbbbbbb, not the pinned'):
            check_exceptions(source, 'fixture.dart', PINNED)

    def test_citations_away_from_an_override_are_checked(self):
        cases = {
            r'fixture\.dart:2: .*cites Carbon bbbbbbbbbbbb': CARBON.format('b' * 40),
            r'fixture\.dart:2: .*must cite a Carbon SCSS file': 'https://example.com/menu.scss',
        }
        for message, url in cases.items():
            with self.subTest(message), self.assertRaisesRegex(ValueError, message):
                check_exceptions(f'void main() {{\n  // a11y-exception: {url}\n}}', 'fixture.dart', PINNED)

    def test_stale_citation_fails_the_repository_sweep(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / 'test').mkdir()
            (root / 'test/menu_test.dart').write_text(waiver(CARBON.format('b' * 40)))
            with self.assertRaisesRegex(ValueError, r'test/menu_test\.dart:2: .*not the pinned'):
                check_inventory({}, {}, PINNED, root)
            check_inventory({}, {}, 'b' * 40, root)

    def test_lock_must_pin_a_full_commit(self):
        with tempfile.TemporaryDirectory() as temporary:
            lock = Path(temporary) / 'carbon_reference.lock.json'
            lock.write_text(json.dumps({'carbonCommit': PINNED}))
            self.assertEqual(pinned_commit(lock), PINNED)
            for commit in ['', 'abc123', 'A' * 40]:
                lock.write_text(json.dumps({'carbonCommit': commit}))
                with self.assertRaisesRegex(ValueError, '40-character SHA'):
                    pinned_commit(lock)

    def test_new_family_requires_review(self):
        with self.assertRaisesRegex(ValueError, 'new_widget'):
            check_inventory({'new_widget': {}}, {}, PINNED)
        with self.assertRaisesRegex(ValueError, 'missing guideline'):
            check_inventory({'button': {}}, {'button': {}}, PINNED)

    def test_missing_helper_and_missing_matrix_entry_fail(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            suite = root / 'suite.dart'
            policy = {'button': {'suites': ['suite.dart'], 'matrix': True}}
            suite.write_text('void main() {}')
            with self.assertRaisesRegex(ValueError, 'guideline helper'):
                check_inventory({'button': {}}, policy, PINNED, root)
            suite.write_text('await expectA11y(tester);')
            with self.assertRaisesRegex(ValueError, 'state-matrix entry'):
                check_inventory({'button': {}}, policy, PINNED, root)


if __name__ == '__main__':
    unittest.main()
