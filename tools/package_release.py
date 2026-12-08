#!/usr/bin/env python3
# Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

"""Build and verify the ClickGrid release package, offline.

Reproduces what the BigWigs packager (vendored under tools/vendor/bigwigs-packager) makes from `.pkgmeta`,
without a network or a token, so a release can be tried locally and CI can keep the same zip as an artifact.
The packager remains what uploads; `--parity` proves the two agree.

  python3 tools/package_release.py --check                      build ClickGrid-<version>.zip and verify it
  python3 tools/package_release.py --tag 1.0.0-beta.1 --check   the same, as that tag would be packaged
  python3 tools/package_release.py --check-zip FILE             verify a zip someone else built
  python3 tools/package_release.py --parity                     compare with the real packager in a scratch clone

The package holds the files git tracks, minus dotfiles and the `.pkgmeta` ignore list, with `@project-version@`
replaced, under one ClickGrid/ folder. A CHANGELOG.md in the checkout (tools/release_notes.py writes it) is added.
"""
import argparse
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
NAME = 'ClickGrid'
INTERFACE = '16001'
TEXT = ('.lua', '.toc', '.xml', '.md', '.txt')
REQUIRED = ('ClickGrid.toc', 'embeds.xml', 'Bindings.xml', 'LICENSE', 'Libs/Ace3-LICENSE.txt',
            'Libs/LibSharedMedia-3.0/LICENSE.txt')
# What the game loads, plus the licences. Anything else in a package is a mistake.
ALLOWED = (re.compile(r'^(ClickGrid\.toc|embeds\.xml|Bindings\.xml|LICENSE|CHANGELOG\.md|ClickGrid\.lua)$'),
           re.compile(r'^(Core|Sources|UI|Options)/[\w.-]+\.lua$'),
           re.compile(r'^Libs/.+\.(lua|xml|txt)$'),
           re.compile(r'^Media/.+\.tga$'))


def git(root, *args):
    return subprocess.run(['git', '-C', str(root), *args], capture_output=True, check=True).stdout.decode('utf-8')


def ignored(root):
    """The `ignore:` list of .pkgmeta."""
    out, inside = [], False
    for line in (Path(root) / '.pkgmeta').read_text(encoding='utf-8').splitlines():
        if line.startswith('ignore:'):
            inside = True
        elif inside and line.startswith('  - '):
            out.append(line[4:].strip())
        elif line and not line.startswith((' ', '#')):
            inside = False
    return out


def selected(root):
    skip = ignored(root)
    names = [n for n in git(root, 'ls-files', '-z').split('\0') if n]
    return sorted(n for n in names
                  if not any(part.startswith('.') for part in n.split('/'))
                  and not any(n == entry or n.startswith(entry + '/') for entry in skip))


def version(root, tag=None):
    return tag or git(root, 'describe', '--tags', '--always').strip()


def contents(root, tag=None):
    """{path inside the package folder: bytes}"""
    number = version(root, tag)
    out = {}
    for name in selected(root):
        data = (Path(root) / name).read_bytes()
        if name.endswith(TEXT):
            # As the packager does with -u: Unix line endings, vendored files included.
            data = data.replace(b'\r\n', b'\n').replace(b'@project-version@', number.encode())
        out[name] = data
    changelog = Path(root) / 'CHANGELOG.md'
    if changelog.is_file():
        out['CHANGELOG.md'] = changelog.read_bytes()
    return out


def build(root, out_dir, tag=None):
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    path = out_dir / f'{NAME}-{version(root, tag)}.zip'
    with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED) as archive:
        for name, data in sorted(contents(root, tag).items()):
            info = zipfile.ZipInfo(f'{NAME}/{name}', date_time=(2020, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            archive.writestr(info, data)
    return path


def read_zip(path):
    with zipfile.ZipFile(path) as archive:
        return {i.filename: archive.read(i) for i in archive.infolist() if not i.is_dir()}


def references(files, name):
    """The files a TOC or XML file names, as package paths."""
    text = files[name].decode('utf-8', 'replace')
    base = name.rsplit('/', 1)[0] + '/' if '/' in name else ''
    if name.endswith('.toc'):
        found = [line.strip() for line in text.splitlines() if line.strip() and not line.startswith('#')]
    else:
        found = re.findall(r'file="([^"]+)"', re.sub(r'<!--.*?-->', '', text, flags=re.S))
    return [base + f.replace('\\', '/') for f in found]


def verify(entries):
    """Problems with a package given as {zip path: bytes}."""
    problems = [f'{n}: outside the {NAME}/ folder' for n in entries if not n.startswith(NAME + '/')]
    files = {n[len(NAME) + 1:]: d for n, d in entries.items() if n.startswith(NAME + '/')}
    problems += [f'{n}: missing' for n in REQUIRED if n not in files]
    problems += [f'{n}: not something the game loads' for n in files if not any(p.match(n) for p in ALLOWED)]
    queue, seen = [f for f in ('ClickGrid.toc', 'embeds.xml') if f in files], set()
    while queue:
        name = queue.pop()
        if name in seen:
            continue
        seen.add(name)
        for target in references(files, name):
            if target not in files:
                problems.append(f'{name}: names {target}, which is not in the package')
            elif target.endswith('.xml'):
                queue.append(target)
    listed = set(references(files, 'ClickGrid.toc')) if 'ClickGrid.toc' in files else set()
    problems += [f'{n}: not listed in ClickGrid.toc' for n in files
                 if n.endswith('.lua') and not n.startswith('Libs/') and n not in listed]
    toc = files.get('ClickGrid.toc', b'').decode('utf-8', 'replace')
    for field in (f'## Interface: {INTERFACE}', '## X-License: MIT + Attribution', '## SavedVariables: ClickGridDB'):
        if toc and field not in toc.splitlines():
            problems.append(f'ClickGrid.toc: no line "{field}"')
    if '@project-' in toc:
        problems.append('ClickGrid.toc: an @project-...@ keyword was not replaced')
    # Every picture the repository has: the code builds their names, so none can be spared.
    pictures = git(ROOT, 'ls-files', '-z', 'Media').split('\0')
    problems += [f'{n}: missing' for n in pictures if n.endswith('.tga') and n not in files]
    return sorted(problems)


def parity(root, tag):
    """Differences between this builder and the vendored packager, run on a scratch clone of HEAD."""
    with tempfile.TemporaryDirectory() as scratch:
        clone, release = Path(scratch) / 'src', Path(scratch) / 'release'
        subprocess.run(['git', 'clone', '--quiet', '--no-hardlinks', str(root), str(clone)], check=True)
        # The packager reads the project's address from the remote.
        git(clone, 'remote', 'set-url', 'origin', f'https://github.com/example/{NAME.lower()}.git')
        script = Path(root) / 'tools/vendor/bigwigs-packager/release.sh'
        # -z: stop at the staged folder, so no zip program is needed.
        done = subprocess.run(['bash', str(script), '-u', '-d', '-z', '-e', '-l', '-t', str(clone), '-r', str(release)],
                              capture_output=True, text=True)
        staged = release / NAME
        if done.returncode or not staged.is_dir():
            return [f'the packager failed: {(done.stdout + done.stderr)[-1500:]}']
        theirs = {f'{NAME}/{p.relative_to(staged).as_posix()}': p.read_bytes()
                  for p in staged.rglob('*') if p.is_file()}
        number = tag or git(clone, 'describe', '--tags', '--always').strip()
        ours = {f'{NAME}/{n}': d for n, d in contents(clone, number).items()}
    # Without a CHANGELOG.md in the checkout the packager writes one of its own.
    differences = [f'{n}: only the packager includes it' for n in theirs
                   if n not in ours and n != f'{NAME}/CHANGELOG.md']
    differences += [f'{n}: only this builder includes it' for n in ours if n not in theirs and
                    n != f'{NAME}/CHANGELOG.md']
    differences += [f'{n}: bytes differ' for n in ours if n in theirs and n != f'{NAME}/CHANGELOG.md'
                    and ours[n] != theirs[n]]
    return sorted(differences)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--tag')
    parser.add_argument('--out', type=Path, help='keep the zip here (default: a temporary folder)')
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--check-zip', type=Path)
    parser.add_argument('--parity', action='store_true')
    args = parser.parse_args(argv)
    if args.parity:
        problems = parity(ROOT, args.tag)
    elif args.check_zip:
        problems = verify(read_zip(args.check_zip))
    else:
        with tempfile.TemporaryDirectory() as scratch:
            path = build(ROOT, args.out or scratch, args.tag)
            print(path.name if not args.out else path)
            problems = verify(read_zip(path)) if args.check else []
    for problem in problems:
        print(problem)
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
