#!/usr/bin/env python3
"""Read and cross-check both independent packages' declared SDK floors."""

from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]


def read_floor(source):
    environment = re.search(r"^environment:\n((?:[ \t].*\n|\n)+)", source, re.M)
    if not environment:
        raise ValueError("missing environment SDK constraints")
    result = {}
    for name in ["sdk", "flutter"]:
        match = re.search(rf"^  {name}:\s*[\"']?>=(\d+\.\d+\.\d+)(?:\s|[\"']|$)",
                          environment[1], re.M)
        if not match:
            raise ValueError(f"missing explicit minimum {name} version")
        result[name] = match[1]
    return result


def package_floor(root=ROOT):
    """Return the shared floor, failing when the root and gallery packages differ."""
    package = read_floor((root / "pubspec.yaml").read_text())
    gallery = read_floor((root / "example/pubspec.yaml").read_text())
    if package != gallery:
        raise ValueError(f"package SDK floors differ: {package} vs {gallery}")
    return package


def main():
    floor = package_floor()
    print(f"flutter={floor['flutter']}")
    print(f"dart={floor['sdk']}")


if __name__ == "__main__":
    main()
