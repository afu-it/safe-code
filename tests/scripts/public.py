"""Offline release checks in isolated project trees."""
import base64
from pathlib import Path
import re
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

    def test_push_once_command_hides_token(self):
        # Every user on the machine can read a command's arguments in the process list.
        text = (ROOT/'skills/safe-code/references/git-identity.md').read_text()
        command = next(l for l in text.splitlines() if 'gh auth token --user' in l and 'push origin' in l)
        command = command.strip().replace('<owner>','fixture').replace('<branch>','main')
        tools = self.root/'tools'
        tools.mkdir()
        (tools/'gh').write_text('#!/bin/sh\necho fixture-token\n')
        (tools/'git').write_text('#!/bin/sh\nprintf "%s\\n" "$@" >args\nprintf %s "$GH_TOKEN" >env\n')
        for tool in tools.iterdir():
            tool.chmod(0o755)
        subprocess.run(['bash','-c',command],cwd=self.root,check=True,
                       env={'PATH':f'{tools}:/usr/bin:/bin'})
        args = (self.root/'args').read_text()
        self.assertIn('push\norigin\nmain',args)
        self.assertNotIn('fixture-token',args)
        self.assertNotIn(base64.b64encode(b'fixture:fixture-token').decode(),args)
        self.assertEqual((self.root/'env').read_text(),'fixture-token')

    def test_incomplete(self):
        self.lint(1)
        (self.root/'link').symlink_to('missing')
        self.lint(1)



class Version(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        for name in ('README.md','CHANGELOG.md'):
            shutil.copy(ROOT/name,self.root/name)
        for name in ('SKILL.md','references/examples.md'):
            target = self.root/'skills/safe-code'/name
            target.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy(ROOT/'skills/safe-code'/name,target)

    def version(self, code):
        result = subprocess.run(['bash',ROOT/'scripts/check-version.sh',self.root],
                                stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
        self.assertEqual(result.returncode,code,result.stdout)

    def test_removed_mention(self):
        self.version(0)
        readme = self.root/'README.md'
        text = readme.read_text()
        for old in ('badge/version-','# safe-code v',"## What's New"):
            readme.write_text(text.replace(old,'gone '))
            self.version(1)
        readme.write_text(text)
        self.version(0)

    def test_missing_changelog_entry(self):
        log = self.root/'CHANGELOG.md'
        lines = log.read_text().splitlines()
        lines.remove(next(l for l in lines if l.startswith('**v')))
        log.write_text('\n'.join(lines))
        self.version(1)


class Guide(unittest.TestCase):
    def test_every_shipped_script_is_listed(self):
        section = (ROOT/'CLAUDE.md').read_text().split('### Shipped scripts\n')[1].split('\n## ')[0]
        listed = re.findall(r'^- `([^`]+)`', section, re.M)
        folder = [p.name for p in (ROOT/'skills/safe-code/scripts').iterdir()
                  if p.is_file() and p.name != '.DS_Store']
        self.assertEqual(sorted(listed), sorted(folder))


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

    def test_package_root(self):
        # check.sh names a package's legacy folder, so migrate.sh must look there too
        subprocess.run(['git','init','-q',self.project],check=True)
        package = self.project/'pkg'
        (package/'.safe-code').mkdir(parents=True)
        (package/'.agents').mkdir()
        (package/'.agents/ACTIVE.md').write_text('package')
        self.project = package
        self.migrate('--apply')
        self.assertEqual((package/'.safe-code/ACTIVE.md').read_text(),'package')
        self.assertEqual((self.old/'ACTIVE.md').read_text(),'legacy')

    def test_linked_entry_point(self):
        (self.old/'ACTIVE.md').unlink()
        (self.project/'CLAUDE.md').write_text('notes')
        (self.project/'AGENTS.md').symlink_to('CLAUDE.md')
        self.migrate()
        (self.old/'ACTIVE.md').write_text('legacy')
        self.migrate('--apply',code=1)
        self.assertFalse(self.dest.exists())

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
