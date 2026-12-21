"""Offline checks and missing-file recovery for Safe Code project notes."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys
import tempfile

BRAIN = Path('.safe-code')
STORE = BRAIN / 'backups'
NOTES = ('ACTIVE', 'SESSION', 'LOG', 'BACKLOG', 'MEMORY', 'safe-refactor-code',
         'context/project-overview', 'context/architecture', 'context/user-preferences',
         'context/code-standards', 'context/ai-workflow-rules', 'context/progress-tracker')
NAMES = tuple(name + '.md' for name in NOTES)
LIMIT = 2 ** 20


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def check_dirs():
    for path in (BRAIN, BRAIN/'context', STORE):
        require(not path.is_symlink() and (not path.exists() or path.is_dir()),
                'Unexpected directory or symbolic link')


def read(path, limit):
    with os.fdopen(os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK), 'rb') as f:
        info = os.fstat(f.fileno())
        require(stat.S_ISREG(info.st_mode) and info.st_nlink == 1, 'Expected one regular file')
        data = f.read(limit + 1)
        require(len(data) <= limit, 'File exceeds size limit')
        return data


def inspect():
    notes = {}
    for name in NAMES:
        p = BRAIN/name
        require(not p.is_symlink(), 'Linked note')
        if p.exists():
            notes[name] = read(p, LIMIT).decode('utf-8')
    return notes


def save(notes):
    require(notes, 'No notes to save')
    git = ['git', '-C', str(Path.cwd())]
    # Require Git to ignore the actual destination before writing private data.
    raw = json.dumps(notes, sort_keys=True, ensure_ascii=False).encode()
    key = hashlib.sha256(raw).hexdigest()
    dest = STORE/(key + '.json')
    for candidate in (dest, STORE/'.pending'):
        result = subprocess.run(git + ['check-ignore','-q',str(candidate)],
                                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        require(result.returncode == 0, 'Use a Git project with ignored .safe-code/backups/')
    STORE.mkdir(mode=0o700, exist_ok=True)
    require(STORE.stat().st_uid == os.getuid() and not STORE.stat().st_mode & 0o077,
            'Backup directory must be private (0700)')
    if not dest.exists():
        # A hard link publishes a complete file without replacing an earlier backup.
        pending = STORE/'.pending'
        with pending.open('xb') as f:
            try:
                f.write(raw)
                f.flush()
                os.fsync(f.fileno())
                os.link(pending, dest)
            finally:
                pending.unlink()
    require(read(dest, len(raw)) == raw, 'Backup verification failed')
    print(key)


def recover(key, current, apply):
    require(re.fullmatch('[a-f0-9]{64}', key), 'Invalid snapshot ID')
    raw = read(STORE/(key + '.json'), LIMIT * 6 * len(NAMES) + 4096)
    require(hashlib.sha256(raw).hexdigest() == key, 'Snapshot checksum mismatch')
    saved = json.loads(raw)
    require(isinstance(saved,dict) and saved and set(saved) <= set(NAMES),
            'Invalid snapshot contents')
    missing = []
    for name, text in saved.items():
        require(isinstance(text,str) and len(text.encode()) <= LIMIT, 'Invalid note')
        if name not in current:
            missing.append(name)
        elif current[name] != text:
            print('KEEP', name)
    for name in missing:
        if apply:
            check_dirs()
            p = BRAIN/name
            p.parent.mkdir(mode=0o700, exist_ok=True)
            data = saved[name].encode()
            with tempfile.NamedTemporaryFile(dir=p.parent,delete=False) as tmp:
                try:
                    tmp.write(data)
                    tmp.flush()
                    os.fsync(tmp.fileno())
                    os.link(tmp.name,p)
                finally:
                    Path(tmp.name).unlink()
            require(read(p,LIMIT) == data, 'Restored file verification failed')
        print('RESTORED' if apply else 'WOULD RESTORE', name)
    print('Missing before recovery:', len(missing))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='command',required=True)
    commands.add_parser('status')
    commands.add_parser('snapshot')
    restore = commands.add_parser('restore')
    restore.add_argument('id')
    restore.add_argument('--apply',action='store_true')
    args = parser.parse_args()
    os.umask(0o077)
    check_dirs()
    notes = inspect()
    if args.command == 'snapshot':
        save(notes)
    elif args.command == 'restore':
        recover(args.id, notes, args.apply)
    else:
        missing = [n for n in NAMES if n not in notes]
        empty = [n for n in notes if not notes[n].strip()]
        print(json.dumps(dict(present=len(notes), missing=missing, empty=empty)))
        return int(bool(missing or empty))
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError,ValueError,RecursionError) as exc:
        # Never echo project content or exception details from the filesystem.
        print(str(exc) if type(exc) is ValueError else 'Check project and backup files', file=sys.stderr)
        sys.exit(2)
