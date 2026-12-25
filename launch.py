"""Populate a writable NZ:P installation and refresh unmodified files on upgrade."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def populate(source, root):
    root.mkdir(parents=True, exist_ok=True)
    manifest = root / ".installed.json"
    with (root / ".install.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        old = json.loads(manifest.read_text()) if manifest.exists() else {}
        if old.get("source") == str(source) and (root / "nzp").is_dir():
            return

        previous = old.get("files", {})
        current = {}
        for directory, dirs, files in source.walk():
            target = root / directory.relative_to(source)
            if target.is_symlink() or (target.exists() and not target.is_dir()):
                dirs.clear()
                continue
            target.mkdir(exist_ok=True)
            for name in files:
                src, dst = directory / name, target / name
                rel = src.relative_to(source)
                if dst.is_symlink():
                    continue
                key = str(rel)
                current[key] = digest(src)
                if dst.exists():
                    if key == "nzp/config.cfg" or not dst.is_file() or previous.get(key) != digest(dst):
                        continue
                    if current[key] == previous[key]:
                        continue
                with tempfile.NamedTemporaryFile(dir=dst.parent, delete=False) as tmp:
                    with src.open("rb") as stream:
                        shutil.copyfileobj(stream, tmp)
                os.replace(tmp.name, dst)

        with tempfile.NamedTemporaryFile(mode="w", dir=root, delete=False) as tmp:
            json.dump({"source": str(source), "files": current}, tmp)
        os.replace(tmp.name, manifest)


if __name__ == "__main__":
    source, engine, *args = sys.argv[1:]
    root = Path.home() / ".private/state/gay.nzp.nzportable"
    populate(Path(source), root)
    os.chdir(root)
    os.execv(engine, [engine, "-basedir", str(root), *args])
