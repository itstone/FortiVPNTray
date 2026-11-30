#!/usr/bin/env python3
"""Collect exact license texts from the locked macOS Helper dependency graph."""

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "THIRD_PARTY_NOTICES.md"


def render():
    metadata = json.loads(subprocess.check_output([
        "cargo", "metadata", "--manifest-path", str(ROOT / "macos/helper/Cargo.toml"),
        "--locked", "--offline", "--format-version", "1", "--filter-platform", "aarch64-apple-darwin",
    ], text=True))
    nodes = {node["id"]: node for node in metadata["resolve"]["nodes"]}
    reachable = set()
    pending = [metadata["resolve"]["root"]]
    while pending:
        package_id = pending.pop()
        if package_id not in reachable:
            reachable.add(package_id)
            pending.extend(nodes[package_id]["dependencies"])
    packages = sorted((p for p in metadata["packages"] if p["id"] in reachable and p["source"]),
                      key=lambda p: (p["name"], p["version"]))
    sections = {}
    rows = []
    for package in packages:
        directory = Path(package["manifest_path"]).parent
        files = {p for p in directory.iterdir() if p.is_file() and p.name.upper().startswith(
            ("LICENSE", "LICENCE", "COPYING", "NOTICE", "UNLICENSE", "AUTHORS", "COPYRIGHT"))}
        for name in ("licenses", "LICENSES"):
            if (directory / name).is_dir():
                files.update(p for p in (directory / name).rglob("*") if p.is_file())
        if package.get("license_file"):
            files.add(directory / package["license_file"])
        if not package.get("license") or not files:
            raise RuntimeError(f"Missing license metadata or texts for {package['name']} {package['version']}")
        references = []
        for filename in sorted(files):
            content = filename.read_text(encoding="utf-8")
            digest = hashlib.sha256(content.encode()).hexdigest()[:16]
            identifier = f"license-{digest}"
            sections.setdefault(identifier, {"text": content, "origins": []})["origins"].append(
                f"{package['name']} {package['version']} / {filename.relative_to(directory)}")
            references.append(f"[{filename.relative_to(directory)}](#{identifier})")
        source = package.get("repository") or f"https://crates.io/crates/{package['name']}"
        rows.append(f"| {package['name']} {package['version']} | {package['license']} | "
                    f"[source]({source}) · [version](https://crates.io/crates/{package['name']}/{package['version']}) | "
                    + ", ".join(references) + " |")
    text = """# fortivpntray — Open Source Notices

Author and maintainer: itstone — https://github.com/itstone
Source: https://github.com/itstone/FortiVPNTray

## Project license

fortivpntray is maintained by itstone. UI inspiration and acknowledgements are
recorded in the project's GitHub README. Existing copyright notices and MIT
terms are retained below. Our MIT license covers this project's own code;
other components retain their respective licenses.

"""
    text += "```text\n" + (ROOT / "LICENSE").read_text() + "```\n\n"
    text += """## External components — not included in the App archive

- **openfortivpn**, by Adrien Vergé and contributors: https://github.com/adrienverge/openfortivpn
  External VPN engine installed by the user through Homebrew. It is not copied into
  fortivpntray.app. Upstream uses GPL-3.0-or-later; consult its source headers,
  [LICENSE](https://github.com/adrienverge/openfortivpn/blob/master/LICENSE) and
  [OpenSSL terms](https://github.com/adrienverge/openfortivpn/blob/master/LICENSE.OpenSSL).
  This project's MIT license does not replace those terms. Homebrew manages this
  engine's external dependencies, including its TLS library.
- **Homebrew**: https://brew.sh / https://github.com/Homebrew/brew
  External installation tool; not included in the App archive.
- AppKit, SwiftUI, Security and other Apple system libraries are supplied by macOS.

## Rust standard library

The Helper is compiled with Rust. Each App build includes the full standard-library
copyright and third-party license document from that build's installed toolchain
as `Rust-Standard-Library-Notices.html`, and records the compiler in `RUST_TOOLCHAIN.txt`.
Open it from the App's Open Source & Licenses page. These texts retain the Rust
runtime's own licensing and exceptions; they are separate from our project license.
Rust source and contributors: https://github.com/rust-lang/rust / https://thanks.rust-lang.org

## Locked macOS Helper dependencies

Generated with `python3 macos/scripts/generate-notices.py` from Cargo.lock and the
resolved aarch64-apple-darwin graph. This includes build and procedural-macro
dependencies for completeness; they are not all separate runtime components.
Exact license/notice texts are copied from the resolved crate distributions.
Identical texts are stored once, with every origin listed. No license text is
replaced by its SPDX identifier, including additional Unicode terms.
Run the generator after changing dependencies or project attribution. The App
build checks this document before bundling it. Windows is not implemented and
requires its own inventory when its actual engine and dependencies are selected.

| Dependency | Declared license | Source | License and notice texts |
| --- | --- | --- | --- |
"""
    text += "\n".join(rows) + "\n\n## Full dependency license and notice texts\n\n"
    for identifier, section in sections.items():
        text += f'<a id="{identifier}"></a>\n\n### {identifier}\n\n'
        text += "Origins:\n\n" + "\n".join(f"- {origin}" for origin in section["origins"]) + "\n\n"
        text += "```text\n" + section["text"] + ("" if section["text"].endswith("\n") else "\n") + "```\n\n"
    return text.rstrip("\n") + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail if the checked-in notices need regeneration")
    args = parser.parse_args()
    content = render()
    if args.check:
        if not OUTPUT.exists() or OUTPUT.read_text() != content:
            sys.exit("Open-source notices are stale. Run: python3 macos/scripts/generate-notices.py")
        print("Open-source notices match the locked macOS dependency graph and license texts.")
    else:
        OUTPUT.write_text(content)
        print(f"Generated {OUTPUT.name} ({len(content.encode())} bytes).")


if __name__ == "__main__":
    main()
