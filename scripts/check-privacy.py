"""Scan the public tree without sending matching values to CI logs."""
import os
import re
import sys
from pathlib import Path

RULES = {
    'path': re.compile(r'/(?:Users|home)/[\w.-]|[A-Za-z]:[\\/]Users[\\/][\w.-]'),
    'email': re.compile(r'[\w.%+-]+@[\w-]+(?:\.[\w-]+)*\.[A-Za-z]{2,}'),
    'token': re.compile(r'gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|'
                        r'(?<![A-Za-z0-9])sk-[A-Za-z0-9_-]{20,}|xox[abposr]-[A-Za-z0-9-]{10,}|'
                        r'AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----')
}


def example(email):
    name, host = email.lower().split('@')
    return (host in {'example.com', 'example.org', 'example.net', 'users.noreply.github.com'}
            or name in {'noreply','user','you','name','your-name','yourname','me','someone','anda','git'})


def fail(error):
    raise error


def scan(root):
    count = hits = 0
    for folder, dirs, names in os.walk(root, onerror=fail):
        dirs[:] = sorted(d for d in dirs if d != '.git')
        for name in dirs + sorted(names):
            p = Path(folder) / name
            if p.is_symlink():
                raise ValueError()
            if name in dirs or name in {'.git', '.DS_Store'}:
                continue
            if not p.is_file():
                raise ValueError()
            count += 1
            rel = p.relative_to(root).as_posix()
            label = rel if re.fullmatch(r'[\w./-]+', rel) and not any(
                rule.search(rel) for rule in RULES.values()) else f'file-{count}'
            with p.open('rb') as stream:
                for number, line in enumerate(stream, 1):
                    text = line.decode('utf-8', 'replace')
                    for kind, rule in RULES.items():
                        if kind != 'token' and 'privacy-lint: allow' in text:
                            continue
                        if any(kind != 'email' or not example(m[0]) for m in rule.finditer(text)):
                            print(f'[FAIL] {kind} {label}:{number}')
                            hits += 1
    print(f'Privacy check. {count} files, {hits} findings.')
    return int(bool(hits) or not count)


if __name__ == '__main__':
    try:
        if len(sys.argv)>2:
            raise ValueError()
        sys.exit(scan(Path(sys.argv[1]) if len(sys.argv)==2 else Path(__file__).resolve().parents[1]))
    except (OSError,ValueError):
        sys.exit('Privacy scan incomplete. Check files and links locally.')
