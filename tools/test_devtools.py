#!/usr/bin/env python3
# Copyright 2018-2026 Preston A. Elder <prez@neuromancy.net>. Released under a modified MIT license (MIT + Attribution); see the LICENSE file for details.

"""Tests for the development tools: the packager, the release plan, the library pins and the commit guards."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

import libs  # noqa: E402
import package_release as pack  # noqa: E402
import precommit_hygiene as hygiene  # noqa: E402
import release_notes  # noqa: E402
import release_plan  # noqa: E402

ALL = {'curseforge': '1', 'wago': 'a', 'wowinterface': '2'}


class Package(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.files = {f'ClickGrid/{n}': d for n, d in pack.contents(pack.ROOT, '9.9.9').items()}

    def test_the_package_is_clean(self):
        self.assertEqual(pack.verify(self.files), [])

    def test_development_files_stay_out_and_the_version_is_filled_in(self):
        for name in self.files:
            self.assertFalse(name.startswith(('ClickGrid/tests/', 'ClickGrid/tools/', 'ClickGrid/docs/')), name)
            self.assertFalse(name.endswith('.py'), name)
        self.assertIn(b'## Version: 9.9.9', self.files['ClickGrid/ClickGrid.toc'])

    def test_a_missing_file_and_a_stray_one_are_reported(self):
        broken = dict(self.files)
        del broken['ClickGrid/Core/Keys.lua']
        broken['ClickGrid/tests/run.lua'] = b''
        problems = '\n'.join(pack.verify(broken))
        self.assertIn('Core/Keys.lua, which is not in the package', problems)
        self.assertIn('tests/run.lua: not something the game loads', problems)


class Plan(unittest.TestCase):
    def test_no_project_means_no_upload_and_no_failure(self):
        result = release_plan.plan('1.0.0', {}, {})
        self.assertEqual((result['sites'], result['problems']), ([], []))
        for flag in ('-p 0', '-a 0', '-w 0'):
            self.assertIn(flag, result['packager'])

    def test_betas_are_marked_and_kept_off_wowinterface_which_has_no_beta_channel(self):
        env = {'CF_API_KEY': 'x', 'WAGO_API_TOKEN': 'x', 'WOWI_API_TOKEN': 'x'}
        beta = release_plan.plan('1.0.0-beta.1', env, ALL)
        self.assertEqual((beta['type'], beta['prerelease'], beta['sites']), ('beta', 'true', ['curseforge', 'wago']))
        self.assertIn('-w 0', beta['packager'])
        self.assertEqual(release_plan.plan('1.0.0-alpha.1', env, ALL)['type'], 'alpha')
        full = release_plan.plan('1.0.0', env, ALL)
        self.assertEqual((full['prerelease'], full['sites']), ('false', ['curseforge', 'wago', 'wowinterface']))
        self.assertNotIn('-w 0', full['packager'])
        self.assertIn('wowinterface', release_plan.plan('1.0.0-beta.1', env, ALL, wowi_beta=True)['sites'])

    def test_a_stable_release_needs_the_wowinterface_credential(self):
        env = {'CF_API_KEY': 'x', 'WAGO_API_TOKEN': 'x'}
        self.assertIn('WOWI_API_TOKEN', release_plan.plan('1.0.0', env, ALL)['problems'][0])
        self.assertEqual(release_plan.plan('1.0.0-beta.1', env, ALL)['problems'], [])

    def test_a_project_without_its_credential_fails(self):
        result = release_plan.plan('1.0.0', {}, {'curseforge': '1'})
        self.assertEqual(len(result['problems']), 1)
        self.assertIn('CF_API_KEY', result['problems'][0])

    def test_project_ids_come_from_the_toc(self):
        self.assertEqual(release_plan.project_ids('## X-Wago-ID: abc\n## X-Curse-Project-ID: \n'), {'wago': 'abc'})


class Guards(unittest.TestCase):
    def test_planning_documents_and_key_material_are_refused(self):
        bad = ['docs/superpowers/specs/x.md', 'docs/roadmap.md', '.env', 'key.pem', '.claude/settings.local.json']
        self.assertEqual(len(hygiene.check_forbidden(bad)), len(bad))
        self.assertEqual(hygiene.check_forbidden(['docs/behavior.md', 'Core/Keys.lua']), [])

    def test_a_changed_library_is_noticed(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / 'Libs').mkdir()
            (root / 'Libs/a.lua').write_text('one')
            (root / libs.MANIFEST).write_text('{"files": {}}')
            self.assertEqual(libs.check(root), ['Libs/a.lua: not recorded in Libs/UPSTREAM.json'])


class Notes(unittest.TestCase):
    def test_release_type_agrees_with_the_plan(self):
        for tag in ('1.0.0', '1.0.0-beta.2', '1.0.0-alpha.1', '1.0.0-rc.1'):
            self.assertEqual(release_notes.release_type(tag), release_plan.release_type(tag))


if __name__ == '__main__':
    unittest.main()
