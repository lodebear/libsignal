"""Retain complete third-party source packages that cargo tree reports for the FFI build."""
import re
import shutil
import sys
import tomllib
from pathlib import Path

workspace, bundle = map(Path, sys.argv[1:])
third_party = bundle / "third-party"
third_party.mkdir()

# Use Cargo.lock to distinguish registry/Git packages from local crates.
lock = tomllib.loads((bundle / "Cargo.lock").read_text())
external = {(p["name"], p["version"]) for p in lock["package"] if p.get("source")}
required = set()
for report in workspace.glob("tree-*"):
    for entry in report.read_text().splitlines():
        match = re.fullmatch(r"([\w-]+) v([\w.+-]+)(?: .*)?", entry)
        if not match:
            raise ValueError(f"Unrecognized cargo tree entry: {entry}")
        if match.groups() in external:
            required.add(match.groups())
if not required:
    raise ValueError("No external dependencies found")

for name, version in sorted(required):
    folder = f"{name}-{version}"
    shutil.copytree(workspace / "vendor" / folder, third_party / folder, symlinks=True)
