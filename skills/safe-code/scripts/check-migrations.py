"""Offline gate for ordered SQLite and D1 migrations. Run with python3 -I -B."""
import os
import re
import sqlite3
import stat
import sys
import time
from pathlib import Path


def statements(text):
    start = 0
    for end in re.finditer(';', text):
        chunk = text[start:end.end()]
        if sqlite3.complete_statement(chunk):
            yield chunk
            start = end.end()
    if text[start:].strip():
        yield text[start:]


def authorize(action, arg, value, database, source):
    # Numeric SQLite authorizer codes also work on older Python versions.
    if action in (22, 24, 25, 32):  # transactions, attach, detach, savepoints
        return 1
    if action == 31 and (value or '').lower() in ('load_extension', 'writefile', 'readfile'):
        return 1
    if action == 19 and arg.lower() not in {
        'quick_check', 'foreign_keys', 'defer_foreign_keys', 'table_info',
        'table_xinfo', 'index_list', 'index_info', 'foreign_key_list',
    }:
        return 1
    return 0


def main():
    directory = Path(sys.argv[1] if len(sys.argv) > 1 else 'migrations')
    if directory.is_absolute() or '..' in directory.parts or directory.resolve() != Path.cwd()/directory:
        raise ValueError('unsafe directory')
    files = sorted(p for p in directory.iterdir() if p.suffix.lower() == '.sql')
    # Drizzle keeps JSON snapshots in meta/. Only a folder that holds SQL would be skipped.
    if not files or any(p.suffix.lower() == '.sql' for p in directory.glob('*/**/*')):
        raise ValueError('expected flat SQL directory')
    db = sqlite3.connect(':memory:', isolation_level=None, cached_statements=0)
    db.executescript('PRAGMA temp_store=MEMORY; PRAGMA trusted_schema=OFF; PRAGMA foreign_keys=ON;')
    deadline = time.monotonic() + 90
    db.set_progress_handler(lambda: int(time.monotonic() > deadline), 10000)
    previous = -1
    for i, path in enumerate(files):
        match = re.fullmatch(r'([0-9]+)[_-][\w.-]+\.sql', path.name)
        if not match or int(match[1]) <= previous:
            raise ValueError('non-monotonic or duplicate migration number')
        previous = int(match[1])
        try:
            with os.fdopen(os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK), 'rb') as f:
                info = os.fstat(f.fileno())
                if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1 or info.st_size > 8*1024*1024:
                    raise ValueError('unsafe SQL file')
                sql = f.read().decode('utf-8-sig')
            if not re.sub(r'--[^\n]*|/\*.*?\*/|[;\s]', '', sql, flags=re.S):
                raise ValueError('empty migration')
            db.execute('BEGIN')
            db.set_authorizer(authorize)
            try:
                for stmt in statements(sql):
                    db.execute(stmt)
            finally:
                db.set_authorizer(lambda *_: 0)
            db.execute('COMMIT')
        except Exception:
            if db.in_transaction:
                db.rollback()
            print('FAIL migration', match[1], file=sys.stderr)
            raise
    if db.execute('PRAGMA foreign_key_check').fetchone() or db.execute('PRAGMA integrity_check').fetchall() != [('ok',)]:
        raise ValueError('integrity check failed')
    print('PASS', len(files), 'migrations on SQLite', sqlite3.sqlite_version)


if __name__ == '__main__':
    try:
        main()
    except Exception as exc:
        # Never echo statement contents or database values into CI logs.
        sys.exit('Migration gate blocked deployment (' + type(exc).__name__ + ')')
