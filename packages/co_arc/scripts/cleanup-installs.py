#!/usr/bin/env python3
"""Remove idle, unconfigured copies of a known runner distribution."""
import argparse
import fcntl
import filecmp
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import time


# The files in a pristine Linux/macOS actions/runner archive. Anything else
# (including .runner, credentials, diagnostics and _work) disqualifies it.
PAYLOAD = {
    "config.sh", "env.sh", "run.sh", "safe_sleep.sh",
    "run-helper.cmd.template", "run-helper.sh.template", "bin", "externals",
}


def identical(source, reference, payload_root):
    mode = source.lstat().st_mode
    ref_mode = reference.lstat().st_mode
    if stat.S_ISLNK(mode):
        link = os.readlink(source)
        target = source.resolve(strict=True)
        if os.path.isabs(link) or payload_root not in target.parents:
            return False
        if stat.S_ISLNK(ref_mode):
            return link == os.readlink(reference)
        # Runner updates can materialize the archive's internal Node symlinks.
        return stat.S_ISREG(ref_mode) and identical(target, reference, payload_root)
    if mode != ref_mode:
        return False
    if stat.S_ISREG(mode):
        return filecmp.cmp(source, reference, shallow=False)
    if stat.S_ISDIR(mode):
        names = set(os.listdir(source))
        return names == set(os.listdir(reference)) and all(
            identical(source / name, reference / name, payload_root) for name in names
        )
    return False


def matches_payload(candidate, configured):
    for name in sorted(PAYLOAD):
        ref = configured / name
        if name in ("bin", "externals") and ref.is_symlink():
            # The updater links these two to versioned sibling directories.
            ref = ref.resolve(strict=True)
            if ref.parent != configured or not ref.name.startswith(name + "."):
                return False
        if not identical(candidate / name, ref, candidate):
            return False
    return True


def clean(root, host, dry_run):
    if not root.is_dir() or root.is_symlink():
        return
    root = root.resolve()
    directories = [p for p in root.iterdir() if not p.is_symlink() and p.is_dir()]
    references = [p for p in directories if (p / ".runner").is_file()]
    generated_name = re.compile(re.escape(host) + r"-[a-z]+(?:-[0-9]+)?")
    for candidate in directories:
        if not generated_name.fullmatch(candidate.name):
            continue
        try:
            if candidate.stat().st_uid != os.getuid() or set(os.listdir(candidate)) != PAYLOAD:
                continue
            # Older installers don't take a lock. Give recent downloads time to
            # finish and also check for open files immediately before removal.
            if time.time() - candidate.stat().st_mtime < 3600:
                continue
            fd = os.open(candidate, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
            try:
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
                for reference in references:
                    try:
                        if matches_payload(candidate, reference):
                            break
                    except (OSError, RuntimeError):
                        continue
                else:
                    continue
                opened = subprocess.run(
                    ["lsof", "-t", "+D", str(candidate)],
                    capture_output=True, text=True,
                )
                if (opened.returncode not in (0, 1) or opened.stderr or
                        set(opened.stdout.split()) - {str(os.getpid())}):
                    continue
                if (not os.path.samestat(os.fstat(fd), candidate.lstat()) or
                        set(os.listdir(candidate)) != PAYLOAD):
                    continue
                if not dry_run:
                    shutil.rmtree(candidate)
                print(("정리 대상" if dry_run else "실패한 러너 설치 정리") + f": {candidate}")
            finally:
                os.close(fd)
        except OSError:
            # A changed path, a busy lock or an unavailable lsof is not evidence
            # that an installation is safe to remove.
            continue


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("host")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    clean(args.root, args.host, args.dry_run)
