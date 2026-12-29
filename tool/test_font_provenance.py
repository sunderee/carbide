#!/usr/bin/env python3
"""Self-tests for the bundled font provenance check (run in CI)."""
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import tempfile
import unittest

from check_font_provenance import (check_assets, check_upstream, font_revision,
                                   git_blob_id)

COMMIT = 'a' * 40
SOURCE = 'packages/plex-sans/fonts/complete/ttf/Sample.ttf'


def tiny_font(revision):
    """A table directory with only a `head` table carrying [revision]."""
    head = struct.pack('>Ii', 0x10000, round(revision * 65536))
    directory = struct.pack('>IHHHH', 0x10000, 1, 16, 0, 0)
    return directory + struct.pack('>4sIII', b'head', 0, 28, len(head)) + head


def entry(data, **overrides):
    values = {'package': '@ibm/plex-sans@2.0.0', 'sourcePath': SOURCE,
              'sourceCommit': COMMIT, 'gitBlob': git_blob_id(data),
              'sha256': hashlib.sha256(data).hexdigest(), 'bytes': len(data),
              'fontRevision': font_revision(data)}
    return {**values, **overrides}


class FontBytesTests(unittest.TestCase):
    def test_blob_id_matches_git(self):
        self.assertEqual(git_blob_id(b'hello\n'),
                         'ce013625030ba8dba906f756967f9e9ca394464a')

    def test_font_revision_reads_head(self):
        self.assertEqual(font_revision(tiny_font(3.006)), '3.006')

    def test_font_without_head_fails(self):
        with self.assertRaisesRegex(ValueError, 'head'):
            font_revision(struct.pack('>IHHHH', 0x10000, 0, 0, 0, 0))


class AssetTests(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        (self.root / 'fonts').mkdir()
        self.font = tiny_font(3.006)
        (self.root / 'fonts/Sample.ttf').write_bytes(self.font)
        (self.root / 'fonts/.DS_Store').write_bytes(b'ignored')
        self.lock = {'schema': 1, 'plexCommit': COMMIT,
                     'assets': {'fonts/Sample.ttf': entry(self.font)}}

    def test_recorded_files_pass(self):
        self.assertEqual(check_assets(self.root, self.lock, COMMIT), [])

    def test_changed_bytes_fail(self):
        (self.root / 'fonts/Sample.ttf').write_bytes(tiny_font(3.005))
        problems = '\n'.join(check_assets(self.root, self.lock, COMMIT))
        for key in ['sha256', 'gitBlob', 'fontRevision']:
            self.assertIn(key, problems)

    def test_unrecorded_and_missing_files_fail(self):
        (self.root / 'fonts/Extra.ttf').write_bytes(self.font)
        self.lock['assets']['fonts/Gone.ttf'] = entry(self.font)
        problems = check_assets(self.root, self.lock, COMMIT)
        self.assertIn('fonts/Extra.ttf is bundled without recorded provenance',
                      problems)
        self.assertIn('fonts/Gone.ttf is recorded but missing from fonts/',
                      problems)

    def test_gitlink_drift_and_unknown_schema_fail(self):
        self.assertRegex(check_assets(self.root, self.lock, 'b' * 40)[0],
                         'documentation/plex pins')
        self.lock['schema'] = 2
        self.assertEqual(check_assets(self.root, self.lock, COMMIT),
                         ['Unknown font provenance lock schema'])


class UpstreamTests(unittest.TestCase):
    def setUp(self):
        self.plex = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.font = tiny_font(3.006)
        self.write(SOURCE, self.font)
        self.write('packages/plex-sans/package.json', json.dumps(
            {'name': '@ibm/plex-sans', 'version': '2.0.0'}).encode())
        self.commit = self.git_commit('add sans')
        self.write('README.md', b'later change\n')
        self.pin = self.git_commit('unrelated')
        self.lock = {'plexCommit': self.pin, 'assets': {
            'fonts/Sample.ttf': entry(self.font, sourceCommit=self.commit)}}

    def write(self, path, data):
        (self.plex / path).parent.mkdir(parents=True, exist_ok=True)
        (self.plex / path).write_bytes(data)

    def git_commit(self, message):
        def git(*args):
            return subprocess.run(
                ['git', '-C', str(self.plex), '-c', 'user.name=Test',
                 '-c', 'user.email=test@example.com', *args],
                check=True, capture_output=True, text=True).stdout.strip()
        if not (self.plex / '.git').exists():
            git('init', '-q')
        git('add', '-A')
        git('commit', '-q', '-m', message)
        return git('rev-parse', 'HEAD')

    def test_matching_clone_passes(self):
        self.assertEqual(check_upstream(self.plex, self.lock), [])

    def test_wrong_blob_commit_and_package_fail(self):
        self.lock['assets']['fonts/Sample.ttf'].update(
            gitBlob='0' * 40, sourceCommit=self.pin,
            package='@ibm/plex-sans@1.1.0')
        problems = '\n'.join(check_upstream(self.plex, self.lock))
        for key in ['gitBlob', 'sourceCommit', 'package']:
            self.assertIn(f'upstream {key}', problems)

    def test_missing_source_path_fails(self):
        self.lock['assets']['fonts/Sample.ttf']['sourcePath'] = (
            'packages/plex-sans/fonts/complete/ttf/Missing.ttf')
        self.assertRegex(check_upstream(self.plex, self.lock)[0],
                         'cannot resolve')


if __name__ == '__main__':
    unittest.main()
