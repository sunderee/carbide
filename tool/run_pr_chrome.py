#!/usr/bin/env python3
"""Run the reviewed PR browser coverage from tool/pr_chrome_suites.json.

Without arguments, runs the explicit Chrome widget-suite subset; pixels stay
Linux-only. With --native-shard, drives that shard's gallery integration
contracts in a real browser (chromedriver must listen on port 4444). Both
modes validate the whole manifest first, so a thinned subset fails loudly.
"""

import argparse
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = 'tool/pr_chrome_suites.json'
MODES = {'debug': [], 'release': ['--release']}
CONTRACT_KEYS = {'shard', 'target', 'mode', 'bridges'}
# High-risk interactive families that must keep a PR Chrome suite (#441).
REQUIRED_FAMILIES = frozenset({
    'tabs', 'slider', 'text_area', 'number_input', 'select', 'combo_box',
    'multi_select', 'menu', 'tree_view', 'link'})
IMPORT = re.compile(r"""^\s*import\s+'(?:[^']*/)?(native_\w+)\.dart'""", re.M)


def bridges(root=ROOT):
    """Names of the browser bridges that have a web implementation."""
    return sorted(path.name.removesuffix('_web.dart')
                  for path in (root / 'lib/src/utils').glob('native_*_web.dart'))


def bridge_families(root=ROOT):
    """Map each component family to the bridges its own source imports."""
    components, known, result = root / 'lib/src/components', set(bridges(root)), {}
    for path in sorted(components.rglob('*.dart')):
        used = set(IMPORT.findall(path.read_text())) & known
        if used:
            family = path.relative_to(components).parts[0]
            result.setdefault(family, set()).update(used)
    return result


def suite_families(suites):
    """Component families with at least one listed suite."""
    return {suite.split('/')[2] for suite in suites
            if suite.startswith('test/components/') and suite.count('/') >= 3}


def shards(contracts):
    """Native shard names in manifest order."""
    return list(dict.fromkeys(contract['shard'] for contract in contracts))


def check_suites(suites, root=ROOT):
    if not isinstance(suites, list) or not suites or len(set(suites)) != len(suites):
        raise ValueError('Chrome subset must be nonempty and contain unique paths')
    for suite in suites:
        if not isinstance(suite, str) or not suite.startswith('test/') or not suite.endswith('_test.dart'):
            raise ValueError(f'unexpected suite path: {suite}')
        if not (root / suite).is_file():
            raise ValueError(f'missing Chrome suite: {suite}')
    covered = suite_families(suites)
    missing = sorted(set(bridge_families(root)) - covered)
    if missing:
        raise ValueError(f'bridge-consuming families lack a Chrome suite: {missing}')
    missing = sorted(REQUIRED_FAMILIES - covered)
    if missing:
        raise ValueError(f'required interactive families lack a Chrome suite: {missing}')


def check_contract(contract, known, root=ROOT):
    if not isinstance(contract, dict) or set(contract) != CONTRACT_KEYS:
        raise ValueError(f'native contract needs exactly {sorted(CONTRACT_KEYS)}: {contract}')
    target, mode, used = contract['target'], contract['mode'], contract['bridges']
    if not isinstance(contract['shard'], str) or not re.fullmatch(r'[a-z]+(?:-[a-z]+)*', contract['shard']):
        raise ValueError(f'unexpected native shard name: {contract["shard"]}')
    if not isinstance(target, str) or not re.fullmatch(r'integration_test/\w+_test\.dart', target):
        raise ValueError(f'unexpected native contract path: {target}')
    if not (root / 'example' / target).is_file():
        raise ValueError(f'missing native contract: {target}')
    if mode not in MODES:
        raise ValueError(f'native contract mode must be one of {sorted(MODES)}: {target}')
    if not isinstance(used, list) or len(set(used)) != len(used) or not set(used) <= known:
        raise ValueError(f'native contract names unknown or repeated bridges: {target}')


def check_contracts(contracts, root=ROOT):
    if not isinstance(contracts, list) or not contracts:
        raise ValueError('native contracts must be a nonempty list')
    known = set(bridges(root))
    for contract in contracts:
        check_contract(contract, known, root)
    targets = [contract['target'] for contract in contracts]
    if len(set(targets)) != len(targets):
        raise ValueError('native contract targets must be unique')
    missing = sorted(known - {name for contract in contracts for name in contract['bridges']})
    if missing:
        raise ValueError(f'web bridges lack a PR native contract: {missing}')


def load(root=ROOT):
    """Read and validate the manifest; raises ValueError on the first problem."""
    data = json.loads((root / MANIFEST).read_text())
    if not isinstance(data, dict) or set(data) != {'suites', 'nativeContracts'}:
        raise ValueError('manifest must contain exactly suites and nativeContracts')
    check_suites(data['suites'], root)
    check_contracts(data['nativeContracts'], root)
    return data


def run_native(contracts, shard):
    selected = [contract for contract in contracts if contract['shard'] == shard]
    if not selected:
        raise ValueError(f'unknown native shard {shard!r}; expected one of {shards(contracts)}')
    failed = []
    for contract in selected:
        print(f'Native contract ({contract["mode"]}): {contract["target"]}', flush=True)
        if subprocess.call([
            'flutter', 'drive', *MODES[contract['mode']],
            '--driver=test_driver/integration_test.dart',
            f'--target={contract["target"]}', '-d', 'web-server',
        ], cwd=ROOT / 'example'):
            failed.append(contract['target'])
    if failed:
        print('Failed native contracts:\n  ' + '\n  '.join(failed), file=sys.stderr)
    return 1 if failed else 0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--native-shard', metavar='SHARD',
                        help='drive this shard of native gallery contracts')
    args = parser.parse_args(argv)
    data = load()
    if args.native_shard:
        return run_native(data['nativeContracts'], args.native_shard)
    return subprocess.call([
        'flutter', 'test', '--platform', 'chrome',
        '--dart-define=CARBIDE_SKIP_GOLDENS=true', *data['suites'],
    ], cwd=ROOT)


if __name__ == '__main__':
    sys.exit(main())
