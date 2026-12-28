import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

GATE=Path(__file__).resolve().parents[2]/'skills/safe-code/scripts/check-migrations.py'

class Gate(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name).resolve()
        self.d=self.root/'migrations'
        self.d.mkdir()
        (self.d/'001_init.sql').write_text("CREATE TABLE a(id INTEGER PRIMARY KEY);INSERT INTO a VALUES(1);")

    def verify(self,ok):
        p=subprocess.run(['sh','-c','"$1" -I -B "$2" migrations && touch mock-deploy','test',sys.executable,str(GATE)],
                         cwd=self.root,capture_output=True)
        self.assertEqual(p.returncode==0,ok)
        self.assertEqual((self.root/'mock-deploy').exists(),ok)

    def test_valid(self):
        (self.d/'002_index.sql').write_text('CREATE INDEX ix ON a(id);')
        self.verify(True)

    def test_predeploy(self):
        def run():
            return subprocess.run(['bash',str(GATE.with_name('predeploy.sh'))],
                                  cwd=self.root,capture_output=True).returncode
        self.assertEqual(run(),0)
        (self.root/'db/migrations').mkdir(parents=True)
        self.assertNotEqual(run(),0)
        self.d.rename(self.root/'old')
        self.assertNotEqual(run(),0)
        (self.root/'db/migrations').rmdir()
        self.assertNotEqual(run(),0)

    def test_drizzle_layout(self):
        (self.d/'meta').mkdir()
        (self.d/'meta/_journal.json').write_text('{}')
        self.verify(True)

    def test_nested_sql(self):
        (self.d/'later').mkdir()
        (self.d/'later/002_more.sql').write_text('CREATE TABLE b(id);')
        self.verify(False)

    def test_bad_sql(self):
        for sql in ('INSERT INTO missing VALUES(1);', 'BEGIN; COMMIT;', 'ATTACH DATABASE "bad.db" AS other;',
                    'CREATE TABLE b(aid REFERENCES a(id)); INSERT INTO b VALUES(99);',
                    'PRAGMA writable_schema=ON;', '-- empty'):
            (self.d/'002_bad.sql').write_text(sql)
            self.verify(False)
            self.assertFalse((self.root/'bad.db').exists())

    def test_duplicate(self):
        (self.d/'001_other.sql').write_text('SELECT 1;')
        self.verify(False)

    def test_link(self):
        (self.d/'002_link.sql').symlink_to(self.d/'001_init.sql')
        self.verify(False)

if __name__=='__main__':unittest.main()
