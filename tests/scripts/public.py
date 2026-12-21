"""Offline release checks in isolated project trees."""
from pathlib import Path
import subprocess
import tempfile
import shutil
import unittest

ROOT = Path(__file__).resolve().parents[2]


class Public(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()

    def lint(self, code):
        result = subprocess.run(['bash', ROOT/'scripts/check-privacy.sh', self.root],
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        self.assertEqual(result.returncode, code)
        return result.stdout

    def test_redaction(self):
        docs = self.root/'docs'
        docs.mkdir()
        note = docs/'guide.md'
        note.write_text('person@example.org')
        self.lint(0)
        values = ['ghp_'+'a'*32+' privacy-lint: allow', '/home/'+'fixture',
                  'private'+'@sample.invalid', 'C:'+r'\Users'+'\\fixture']
        note.write_text('\n'.join(values))
        output = self.lint(1)
        for i, value in enumerate(values,1):
            self.assertIn(f'docs/guide.md:{i}', output)
            self.assertNotIn(value.split()[0], output)
        self.assertNotIn(str(self.root), output)

    def test_incomplete(self):
        self.lint(1)
        (self.root/'link').symlink_to('missing')
        self.lint(1)



class Installed(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        home = Path(tmp.name).resolve()
        self.scripts = shutil.copytree(ROOT/'skills/safe-code', home/'fresh skill')/'scripts'
        self.project = home/'old project'
        self.project.mkdir()
        self.old = self.project/'.agents'
        self.old.mkdir()
        (self.old/'ACTIVE.md').write_text('legacy')
        self.dest = self.project/'.safe-code'

    def migrate(self,*args,code=0):
        result = subprocess.run(['bash',self.scripts/'migrate.sh',*args],cwd=self.project,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.assertEqual(result.returncode,code,result.stdout)

    def test_install_upgrade_twice(self):
        self.migrate()
        self.assertFalse(self.dest.exists())
        self.migrate('--apply')
        self.migrate('--apply')
        self.assertEqual((self.dest/'ACTIVE.md').read_text(),'legacy')

    def test_wrong_project(self):
        for arg in ['missing','--unknown','']:
            self.migrate('--apply',arg,code=1)
        self.assertFalse(self.dest.exists())

    def test_conflict_stops_before_writes(self):
        self.dest.mkdir()
        (self.dest/'SESSION.md').write_text('current')
        (self.old/'SESSION.md').write_text('recent')
        self.migrate('--apply',code=1)
        self.assertTrue((self.old/'ACTIVE.md').exists())
        self.assertEqual((self.dest/'SESSION.md').read_text(),'current')

    def test_duplicate_sources(self):
        other = self.project/'.codex/agents'
        other.mkdir(parents=True)
        (other/'ACTIVE.md').write_text('other')
        self.migrate('--apply',code=1)
        self.assertFalse(self.dest.exists())

    def test_link_and_existing_backup(self):
        self.dest.symlink_to(self.old)
        self.migrate('--apply',code=1)
        self.dest.unlink()
        (self.project/'AGENTS.md.safe-code.bak').write_text('saved')
        self.migrate('--apply',code=1)
        self.assertFalse(self.dest.exists())


if __name__ == '__main__':
    unittest.main()
