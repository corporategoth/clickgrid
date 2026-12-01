#!/usr/bin/env python3
# Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

"""Decide what a release of a tag does, and say it before anything is uploaded.

  python3 tools/release_plan.py --tag 1.0.0-beta.1 [--dry-run] [--wowi-beta] [--allow-missing-tokens]

Reads which credentials are present in the environment (CF_API_KEY, WOWI_API_TOKEN, WAGO_API_TOKEN: only whether
each is non-empty; values are never read into output) and which project IDs ClickGrid.toc names. Prints key=value
lines for the workflow:

  type         release | beta | alpha                 (from the tag name, as the packager decides)
  prerelease   true | false                           (the forge release flag)
  sites        space-separated sites that will receive the file: curseforge wago wowinterface
  packager     arguments for tools/vendor/bigwigs-packager/release.sh

Rules:
  - a site receives files only once its project ID is in ClickGrid.toc; until then it is skipped and said so;
  - every tag goes to CurseForge and Wago, as release, beta or alpha files (the packager reads the tag);
  - WoWInterface has no beta channel: a beta or alpha tag is not uploaded there unless --wowi-beta
    (repository variable WOWI_UPLOAD_BETA=true), because it would become the current download for everyone;
  - a site that has a project ID and should receive the file but has no credential fails the plan, so a release
    never silently skips a site; --allow-missing-tokens turns that into a warning;
  - --dry-run builds the package and uploads nothing (the packager's -d).
"""
import argparse
import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
# site, credential, packager flag that skips it, the TOC field naming the project
SITES = (('curseforge', 'CF_API_KEY', '-p 0', 'X-Curse-Project-ID'),
         ('wago', 'WAGO_API_TOKEN', '-a 0', 'X-Wago-ID'),
         ('wowinterface', 'WOWI_API_TOKEN', '-w 0', 'X-WoWI-ID'))


def release_type(tag):
    lowered = tag.lower()
    return 'alpha' if 'alpha' in lowered else 'beta' if 'beta' in lowered else 'release'


def project_ids(toc_text):
    fields = {}
    for line in toc_text.splitlines():
        if line.startswith('## ') and ':' in line:
            key, value = line[3:].split(':', 1)
            fields[key.strip()] = value.strip()
    return {site: fields[field] for site, _, _, field in SITES if fields.get(field)}


def plan(tag, environ, projects, dry_run=False, wowi_beta=False, allow_missing=False):
    kind = release_type(tag)
    wanted = {'curseforge': True, 'wago': True, 'wowinterface': kind == 'release' or wowi_beta}
    sites, flags, problems, notes = [], ['-d'] if dry_run else [], [], []
    for site, variable, skip_flag, field in SITES:
        if site not in projects:
            flags.append(skip_flag)
            notes.append(f'{site}: not uploaded, ClickGrid.toc has no {field} yet')
        elif not wanted[site]:
            flags.append(skip_flag)
            notes.append(f'{site}: not uploaded for a {kind} tag (no beta channel there; set WOWI_UPLOAD_BETA=true '
                         'to upload anyway)')
        elif dry_run:
            sites.append(site)
            notes.append(f'{site}: would be uploaded (dry run)')
        elif environ.get(variable):
            sites.append(site)
            notes.append(f'{site}: will be uploaded ({variable} is set)')
        elif allow_missing:
            flags.append(skip_flag)
            notes.append(f'{site}: SKIPPED, {variable} is not set (--allow-missing-tokens)')
        else:
            problems.append(f'{site}: {variable} is not set; add it under repository Settings > Actions > Secrets')
    return {'type': kind, 'prerelease': 'false' if kind == 'release' else 'true', 'sites': sites,
            'packager': ' '.join(['-u', '-e', '-l', *flags]).strip(), 'notes': notes, 'problems': problems}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--tag', required=True)
    parser.add_argument('--dry-run', action='store_true')
    parser.add_argument('--wowi-beta', action='store_true', help='Upload beta and alpha tags to WoWInterface too.')
    parser.add_argument('--allow-missing-tokens', action='store_true')
    args = parser.parse_args(argv)
    projects = project_ids((ROOT / 'ClickGrid.toc').read_text(encoding='utf-8'))
    result = plan(args.tag, os.environ, projects, args.dry_run, args.wowi_beta, args.allow_missing_tokens)
    for note in result['notes']:
        print(f'# {note}', file=sys.stderr)
    for problem in result['problems']:
        print(f'ERROR {problem}', file=sys.stderr)
    for key in ('type', 'prerelease'):
        print(f'{key}={result[key]}')
    print(f'sites={" ".join(result["sites"])}')
    print(f'packager={result["packager"]}')
    return 1 if result['problems'] else 0


if __name__ == '__main__':
    sys.exit(main())
