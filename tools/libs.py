#!/usr/bin/env python3
# Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

"""Pin the vendored libraries in Libs/ to their exact bytes.

  python3 tools/libs.py --check    every file matches Libs/UPSTREAM.json and none is added or missing
  python3 tools/libs.py --write    record the files as they are now (only after a deliberate library update)
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = 'Libs/UPSTREAM.json'
NOTE = 'Ace3 (Ace3-LICENSE.txt), LibStub, CallbackHandler-1.0 and LibSharedMedia-3.0 (LGPL 2.1), unmodified.'


def hashes(root):
    return {p.relative_to(root).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted((Path(root) / 'Libs').rglob('*'))
            if p.is_file() and p.relative_to(root).as_posix() != MANIFEST}


def check(root=ROOT):
    recorded = json.loads((Path(root) / MANIFEST).read_text())['files']
    actual = hashes(Path(root))
    problems = [f'{name}: not recorded in {MANIFEST}' for name in actual if name not in recorded]
    problems += [f'{name}: recorded but missing' for name in recorded if name not in actual]
    problems += [f'{name}: bytes differ from the pinned copy' for name in actual
                 if name in recorded and actual[name] != recorded[name]]
    return sorted(problems)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument('--check', action='store_true')
    mode.add_argument('--write', action='store_true')
    args = parser.parse_args()
    if args.write:
        (ROOT / MANIFEST).write_text(json.dumps({'note': NOTE, 'files': hashes(ROOT)}, indent=2) + '\n')
        return 0
    problems = check()
    for problem in problems:
        print(problem)
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
