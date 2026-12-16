#!/usr/bin/env python3
"""Restore the VODKA pre-GITC snapshot. Run after closing VODKA."""
import datetime
import hashlib
import os
import shutil
import sys
from pathlib import Path

ROOT = Path.home() / 'Code/vodka'
BACKUP = Path.home() / '.local/state/vodka/backups/pre-gitc-20261215-2111'
ORIGINAL = BACKUP / 'original'
OLD = ['dlssnr-linux.addon64', 'nvngx.dll_nrfwd.dll', 'nvngx_dlssnr.dll']
SHARED = ['linux/local.env', 'play-desktop.sh', 'ReShade.ini']
ADDED = ['gitc-uplift.addon64', 'gitc-uplift.addon32', 'gitc-uplift-helper64.exe',
         'Uplift.fx', 'UpliftMask.fx', 'GITC-Uplift']

def digest(path):
    with path.open('rb') as f:
        h = hashlib.sha256()
        for chunk in iter(lambda: f.read(1024 * 1024), b''):
            h.update(chunk)
        return h.hexdigest()

def check_closed():
    for proc in Path('/proc').glob('[0-9]*'):
        try:
            if proc.stat().st_uid != os.getuid():
                continue
            cmd = (proc / 'cmdline').read_bytes().lower().replace(b'\\', b'/').split(b'\0')
            if any(arg.endswith(b'/vodka.exe') or arg == b'vodka.exe' for arg in cmd):
                raise SystemExit('Close VODKA, wait for it to exit and run this again.')
            if str(ROOT / 'vodka.exe') in (proc / 'maps').read_text(errors='replace'):
                raise SystemExit('VODKA is still running. Close it before restoring.')
        except (OSError, ProcessLookupError):
            continue

def restore():
    hashes = {name: sha for sha, name in (line.split('  ', 1) for line in
              (BACKUP / 'SHA256SUMS').read_text().splitlines())}
    for name, value in hashes.items():
        if digest(ORIGINAL / name) != value:
            raise SystemExit('Backup checksum failed for ' + name)
    if not (ROOT / 'vodka.exe').is_file() or (ROOT / 'linux').is_symlink():
        raise SystemExit('VODKA installation path has changed.')
    if sys.argv[1:] == ['--verify']:
        print('Backup verified. No changes made.')
        return
    if sys.argv[1:]:
        raise SystemExit('Usage: Restore-DLSSNR.py [--verify]')
    check_closed()
    if not any((ROOT / name).exists() for name in ADDED) and all(
        (ROOT / name).is_file() and digest(ROOT / name) == hashes[name] for name in OLD):
        print('DLSSNR Linux is already restored.')
        return
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    save = BACKUP / ('before-restore-' + stamp)
    stage = save / 'staging'
    stage.mkdir(parents=True)
    for name in OLD + SHARED:
        dest = stage / name
        dest.parent.mkdir(exist_ok=True)
        shutil.copy2(ORIGINAL / name, dest)
        if digest(dest) != hashes[name]:
            raise SystemExit('Staged copy verification failed for ' + name)
    check_closed()
    moves = []
    def move(src, dst):
        dst.parent.mkdir(exist_ok=True)
        src.rename(dst)
        moves.append((dst, src))
    try:
        for name in ADDED + OLD + SHARED:
            src = ROOT / name
            if src.exists() or src.is_symlink():
                move(src, save / name)
        for name in OLD + SHARED:
            move(stage / name, ROOT / name)
        for name in OLD + SHARED:
            if digest(ROOT / name) != hashes[name]:
                raise RuntimeError('Restored file checksum failed for ' + name)
    except BaseException:
        for src, dst in reversed(moves):
            src.rename(dst)
        raise
    print('DLSSNR Linux and the original launch settings restored. GITC files saved in', save)

if __name__ == '__main__':
    restore()
