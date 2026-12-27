"""Test installed Safe Code recovery on synthetic data only."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


class Recovery(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        home = Path(tmp.name).resolve()
        self.tool = shutil.copytree(ROOT/'skills/safe-code',home/'installed')/'scripts/health.py'
        self.root = home/'project'
        self.root.mkdir()
        subprocess.run(['git','init','-q'],cwd=self.root,check=True)
        self.ignore = self.root/'.gitignore'
        self.ignore.write_text('/.safe-code/backups/\n')
        self.notes = self.root/'.safe-code'
        self.notes.mkdir()
        self.session = self.notes/'SESSION.md'
        self.session.write_bytes(b'private fixture\r\n')
        self.store = self.notes/'backups'

    def cli(self, *args, code=0):
        proc = subprocess.run([sys.executable,'-I','-B',self.tool,*args], cwd=self.root,
                              text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
        self.assertNotIn('private fixture',proc.stdout)
        self.assertEqual(proc.returncode,code,proc.stdout)
        return proc.stdout.strip()

    def test_roundtrip(self):
        report = json.loads(self.cli('status',code=1))
        for name in report['missing']:
            p = self.notes/name
            p.parent.mkdir(exist_ok=True)
            p.write_text('note')
        self.assertEqual(json.loads(self.cli('status'))['present'],12)
        key = self.cli('snapshot')
        self.assertEqual(key,self.cli('snapshot'))
        self.session.unlink()
        active = self.notes/'ACTIVE.md'
        active.write_text('changed')
        self.assertIn('WOULD RESTORE SESSION.md',self.cli('restore',key))
        self.assertFalse(self.session.exists())
        self.cli('restore',key,'--apply')
        self.assertEqual(self.session.read_bytes(),b'private fixture\r\n')
        self.assertEqual(active.read_text(),'changed')
        self.assertNotIn('RESTORED',self.cli('restore',key,'--apply'))

    def test_no_ignore(self):
        self.ignore.unlink()
        self.cli('snapshot',code=2)
        self.assertFalse(self.store.exists())

    def test_tamper(self):
        key = self.cli('snapshot')
        self.session.unlink()
        (self.store/(key+'.json')).write_text('{}')
        self.cli('restore',key,'--apply',code=2)
        self.assertFalse(self.session.exists())

    def test_links(self):
        self.store.symlink_to(self.root)
        self.cli('snapshot',code=2)
        self.store.unlink()
        key = self.cli('snapshot')
        self.session.unlink()
        self.session.symlink_to(self.root/'missing')
        self.cli('restore',key,'--apply',code=2)
        self.assertFalse((self.root/'missing').exists())

    def test_private_exclusions(self):
        for name in ('security/report.md','context/current-issues.md','custom.md'):
            p = self.notes/name
            p.parent.mkdir(exist_ok=True)
            p.write_text('excluded')
        key = self.cli('snapshot')
        self.assertEqual(list(json.loads((self.store/(key+'.json')).read_bytes())),['SESSION.md'])
        self.cli('restore','../outside','--apply',code=2)

    def test_existing_backup_folder(self):
        # --save makes this folder with the default umask before any snapshot runs
        self.store.mkdir(mode=0o755)
        self.store.chmod(0o755)
        (self.store/'ACTIVE.md.20260101-0000').write_text('older copy')
        key = self.cli('snapshot')
        self.assertEqual(self.store.stat().st_mode & 0o777,0o700)
        self.session.unlink()
        self.cli('restore',key,'--apply')
        self.assertTrue(self.session.exists())

    def test_interrupted_snapshot(self):
        self.store.mkdir(mode=0o700)
        (self.store/'.pending').write_text('half written')
        key = self.cli('snapshot')
        self.assertTrue((self.store/(key+'.json')).exists())

    def test_outside_project_root(self):
        self.root = self.root/'sub'
        self.root.mkdir()
        self.assertNotIn('missing',self.cli('status',code=2))

    def test_empty_note(self):
        self.session.write_text(' ')
        self.assertEqual(json.loads(self.cli('status',code=1))['empty'],['SESSION.md'])


if __name__ == '__main__':
    unittest.main()
