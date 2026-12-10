#!/usr/bin/env python3
"""Writes THIRD-PARTY-NOTICES.txt: the licence of every open-source package built into Differ.

Run after `swift package resolve` (or `swift test`), which checks the packages out in .build/checkouts:

    scripts/generate-third-party-notices.py
"""
import json
import pathlib
import subprocess

ROOT = pathlib.Path(__file__).resolve().parent.parent
CHECKOUTS = ROOT / ".build" / "checkouts"
VENDORED = ROOT / "Sources" / "Grammars"

# Grammars kept in Sources/Grammars: where they come from and which release.
VENDORED_SOURCES = {
    "TreeSitterCSS": ("https://github.com/tree-sitter/tree-sitter-css", "0.25.0"),
    "TreeSitterJavaScript": ("https://github.com/tree-sitter/tree-sitter-javascript", "0.25.0"),
    "TreeSitterLua": ("https://github.com/tree-sitter-grammars/tree-sitter-lua", "0.5.0"),
    "TreeSitterPython": ("https://github.com/tree-sitter/tree-sitter-python", "0.25.0"),
    "TreeSitterYAML": ("https://github.com/tree-sitter-grammars/tree-sitter-yaml", "0.7.2"),
}


def licence_text(folder: pathlib.Path) -> str:
    for name in sorted(p.name for p in folder.iterdir()):
        if name.lower().startswith(("license", "licence", "copying")):
            return (folder / name).read_text(encoding="utf-8").strip()
    raise SystemExit(f"No licence file in {folder}")


def main() -> None:
    resolved = json.loads((ROOT / "Package.resolved").read_text(encoding="utf-8"))
    entries = []
    for pin in resolved["pins"]:
        folder = CHECKOUTS / pin["identity"]
        if not folder.is_dir():
            # Checkout folders keep the repository's own capitalisation.
            matches = [p for p in CHECKOUTS.iterdir() if p.name.lower() == pin["identity"]]
            if not matches:
                raise SystemExit(f"{pin['identity']} isn't checked out: run `swift package resolve` first")
            folder = matches[0]
        version = pin["state"].get("version") or pin["state"].get("revision", "")[:12]
        entries.append((pin["location"].rstrip("/").rsplit("/", 1)[-1].removesuffix(".git"), pin["location"], version, licence_text(folder)))
    for name, (url, version) in VENDORED_SOURCES.items():
        entries.append((url.rsplit("/", 1)[-1], url, version, licence_text(VENDORED / name)))
    entries.sort(key=lambda entry: entry[0].lower())

    parts = [
        "Differ includes the following open-source software, used under the licences below.\n"
        "The highlight queries in Sources/DifferSyntax/Queries come from the same grammar repositories.\n"
    ]
    for name, url, version, text in entries:
        parts.append(f"{'=' * 72}\n{name} {version}\n{url}\n{'=' * 72}\n\n{text}\n")
    (ROOT / "THIRD-PARTY-NOTICES.txt").write_text("\n".join(parts), encoding="utf-8")
    print(f"Wrote {len(entries)} notices to THIRD-PARTY-NOTICES.txt")


if __name__ == "__main__":
    main()
