#!/usr/bin/env python3
"""Consistent SQLite snapshot; never overwrite an existing destination."""
import argparse
import os
import sqlite3
from pathlib import Path
from contextlib import closing


def backup(source: Path, destination: Path):
    source = source.resolve(strict=True)
    destination = destination.absolute()
    if not source.is_file():
        raise ValueError('source must be a database file')
    fd = os.open(destination, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
    os.close(fd)
    try:
        with closing(sqlite3.connect(source.as_uri() + '?mode=ro', uri=True)) as src:
            with closing(sqlite3.connect(destination)) as dst:
                src.backup(dst)
                if dst.execute('PRAGMA integrity_check').fetchall() != [('ok',)]:
                    raise RuntimeError('snapshot integrity check failed')
        with destination.open('rb') as f:
            os.fsync(f.fileno())
    except BaseException:
        destination.unlink(missing_ok=True)
        raise


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('source', type=Path)
    p.add_argument('destination', type=Path)
    a = p.parse_args()
    backup(a.source, a.destination)
    print('Snapshot created and integrity checked')
