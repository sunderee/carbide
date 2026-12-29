#!/usr/bin/env python3
"""Verify bundled font bytes against their recorded IBM Plex provenance.

tool/plex_fonts.lock.json records, for every file under fonts/, the IBM/plex
path it was copied from, the upstream commit that last changed it, its git
blob id, SHA-256, size and (for fonts) the `head` font revision.

The default check needs no Plex checkout, so it runs in CI: it hashes fonts/,
rejects unrecorded or missing files and requires the lock to name the commit
pinned by the documentation/plex gitlink. Pass --upstream to also resolve
every recorded path in an IBM/plex clone with full history (a blob-less clone
is enough). That proves the files are byte-identical to upstream at the pin.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess

ROOT = Path(__file__).resolve().parents[1]
LOCK = ROOT / 'tool/plex_fonts.lock.json'
SUBMODULE = 'documentation/plex'


def git(*args, cwd=ROOT):
    return subprocess.run(['git', '-C', str(cwd), *args], capture_output=True,
                          text=True, check=True).stdout.strip()


def git_blob_id(data):
    """The object id git gives these bytes, as listed in IBM/plex trees."""
    return hashlib.sha1(b'blob %d\0' % len(data) + data).hexdigest()


def font_revision(data):
    """The `head` table fontRevision of a TrueType file, such as '3.006'."""
    for index in range(struct.unpack_from('>H', data, 4)[0]):
        tag, _, offset, _ = struct.unpack_from('>4sIII', data, 12 + index * 16)
        if tag == b'head':
            return f"{struct.unpack_from('>i', data, offset + 4)[0] / 65536:.3f}"
    raise ValueError('TrueType file has no head table')


def check_asset(path, data, entry):
    """Returns mismatches between one bundled file and its lock entry."""
    actual = {'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest(),
              'gitBlob': git_blob_id(data)}
    if path.endswith('.ttf'):
        actual['fontRevision'] = font_revision(data)
    return [f'{path}: {key} is {value}, lock records {entry.get(key)}'
            for key, value in actual.items() if entry.get(key) != value]


def check_assets(root, lock, gitlink):
    """Returns problems with fonts/ under [root] relative to [lock]."""
    if lock.get('schema') != 1:
        return ['Unknown font provenance lock schema']
    problems = []
    if lock['plexCommit'] != gitlink:
        problems.append(f"Lock records IBM/plex {lock['plexCommit']}, "
                        f'but {SUBMODULE} pins {gitlink}')
    recorded = set(lock['assets'])
    # Pub never publishes dotfiles, so editor/OS metadata is not an asset.
    present = {p.relative_to(root).as_posix() for p in (root / 'fonts').iterdir()
               if p.is_file() and not p.name.startswith('.')}
    problems += [f'{path} is bundled without recorded provenance'
                 for path in sorted(present - recorded)]
    problems += [f'{path} is recorded but missing from fonts/'
                 for path in sorted(recorded - present)]
    for path in sorted(recorded & present):
        data = (root / path).read_bytes()
        problems += check_asset(path, data, lock['assets'][path])
    return problems


def check_upstream_asset(plex, commit, path, entry):
    """Returns mismatches between one lock entry and an IBM/plex clone."""
    source = entry['sourcePath']
    package_dir = '/'.join(source.split('/')[:2])
    try:
        blob = git('rev-parse', f'{commit}:{source}', cwd=plex)
        changed = git('log', '-1', '--format=%H', commit, '--', source, cwd=plex)
        package = json.loads(git('show', f'{commit}:{package_dir}/package.json',
                                 cwd=plex))
    except subprocess.CalledProcessError as error:
        return [f'{path}: cannot resolve {source} at {commit}: '
                f'{error.stderr.strip()}']
    actual = {'gitBlob': blob, 'sourceCommit': changed,
              'package': f"{package['name']}@{package['version']}"}
    return [f'{path}: upstream {key} is {value}, lock records {entry.get(key)}'
            for key, value in actual.items() if entry.get(key) != value]


def check_upstream(plex, lock):
    """Returns problems resolving every recorded asset in an IBM/plex clone."""
    problems = []
    for path, entry in sorted(lock['assets'].items()):
        problems += check_upstream_asset(plex, lock['plexCommit'], path, entry)
    return problems


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--upstream', nargs='?', const=ROOT / SUBMODULE,
                        type=Path, metavar='PLEX_CLONE',
                        help=f'IBM/plex clone to resolve against '
                             f'(default: {SUBMODULE})')
    args = parser.parse_args()
    lock = json.loads(LOCK.read_text())
    problems = check_assets(ROOT, lock, git('rev-parse', f':{SUBMODULE}'))
    if args.upstream and not problems:
        problems = check_upstream(args.upstream, lock)
    if problems:
        raise SystemExit('Font provenance check failed:\n  '
                         + '\n  '.join(problems))
    scope = ('resolved in the IBM/plex clone' if args.upstream else
             'pass --upstream to resolve them in an IBM/plex clone')
    print(f"Font provenance: {len(lock['assets'])} files match the lock for "
          f"IBM/plex {lock['plexCommit'][:12]} ({scope}).")


if __name__ == '__main__':
    main()
