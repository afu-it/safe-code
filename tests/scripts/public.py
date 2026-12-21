"""Offline release checks in isolated project trees."""
from pathlib import Path
import subprocess
import tempfile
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


if __name__ == '__main__':
    unittest.main()
