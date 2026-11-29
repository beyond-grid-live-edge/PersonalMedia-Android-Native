#!/usr/bin/env python3
"""Collect vcpkg source evidence for the M05e ARM64 native dependency chain.

Contains ONLY vcpkg checkout, downloaded upstream archives, patched source
trees, installed notices, and a generated ARM64 triplet. No PersonalMedia app
files, private credentials, binaries, build logs, or signing keys are collected.

This produces a source CANDIDATE, not complete corresponding source, and does
not prove that a newly rebuilt native dependency is byte-identical to M05e.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import zipfile


PINNED_VCPKG = "177e8175121536d414f405ed8b3099b325a42638"
EXPECTED_TRIPLET = "pm-arm64-android.cmake"
ARCHIVE_NAME = "PersonalMedia-M05e-vcpkg-arm64-source-candidate.zip"
ARCHIVE_EXTENSIONS = (".zip", ".tar", ".tar.gz", ".tar.xz", ".tar.bz2", ".tgz", ".tbz2", ".gz", ".xz", ".bz2", ".7z")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as reader:
        for block in iter(lambda: reader.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def source_port(name: str) -> bool:
    return name in ("libtorrent", "openssl") or name.startswith("boost-")


def add_file(archive: zipfile.ZipFile, source: Path, name: str, manifest: list[dict]) -> None:
    # Never follow or dereference symlinks outside the source evidence tree.
    if source.is_symlink():
        raise ValueError(f"Review symlink before archiving: {name}")
    if not source.is_file():
        raise ValueError(f"Not a regular source file: {name}")
    digest = sha256_file(source)
    archive.write(source, arcname=name)
    manifest.append({"path": name, "sha256": digest, "bytes": source.stat().st_size})


def add_directory(
    archive: zipfile.ZipFile,
    directory: Path,
    prefix: str,
    manifest: list[dict],
) -> int:
    if not directory.is_dir():
        return 0
    count = 0
    for path in sorted(directory.rglob("*")):
        if ".git" in path.relative_to(directory).parts:
            continue
        relative = path.relative_to(directory).as_posix()
        if path.is_symlink():
            raise ValueError(f"Review symlink before archiving: {prefix}/{relative}")
        if path.is_file():
            add_file(archive, path, f"{prefix}/{relative}", manifest)
            count += 1
    return count


def package(root: Path, triplet: Path, out_dir: Path) -> tuple[Path, dict]:
    root = root.resolve(strict=True)
    triplet = triplet.resolve(strict=True)
    if triplet.name != EXPECTED_TRIPLET:
        raise ValueError(f"Wrong triplet: {triplet.name}")

    current = subprocess.check_output(
        ["git", "-C", str(root), "rev-parse", "HEAD"], text=True
    ).strip()
    if current != PINNED_VCPKG:
        raise ValueError(f"vcpkg revision mismatch: {current}")

    source_root = root / "buildtrees"
    installed = root / "installed" / "pm-arm64-android" / "share"
    downloads = root / "downloads"
    if not source_root.is_dir() or not installed.is_dir():
        raise ValueError("Expected vcpkg buildtrees and installed notices are missing")

    ports = sorted(
        path.name for path in source_root.iterdir()
        if path.is_dir() and source_port(path.name) and (path / "src").is_dir()
    )
    if "libtorrent" not in ports or "openssl" not in ports:
        raise ValueError("Missing patched libtorrent or OpenSSL source trees")
    if not any(name.startswith("boost-") for name in ports):
        raise ValueError("Missing Boost source component trees")

    output = out_dir / ARCHIVE_NAME
    output.parent.mkdir(parents=True, exist_ok=True)
    files: list[dict] = []
    per_port: dict[str, int] = {}
    notice_count = 0
    downloads_count = 0
    try:
        with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=True) as z:
            add_file(z, triplet, f"triplets/{EXPECTED_TRIPLET}", files)

            for name in ports:
                count = add_directory(z, source_root / name / "src", f"patched-sources/{name}", files)
                if count == 0:
                    raise ValueError(f"Empty patched source tree for {name}")
                per_port[name] = count
                recipe = root / "ports" / name
                if not recipe.is_dir():
                    raise ValueError(f"Missing vcpkg recipe for {name}")
                if add_directory(z, recipe, f"vcpkg-port-recipes/{name}", files) == 0:
                    raise ValueError(f"Empty vcpkg port recipe for {name}")

            if downloads.is_dir():
                for file in sorted(downloads.iterdir()):
                    if file.is_file() and file.name.lower().endswith(ARCHIVE_EXTENSIONS):
                        add_file(z, file, f"downloaded-upstream-archives/{file.name}", files)
                        downloads_count += 1

            for entry in sorted(installed.iterdir()):
                if not entry.is_dir():
                    continue
                for name in ("copyright", "vcpkg.spdx.json"):
                    file = entry / name
                    if file.is_file():
                        add_file(z, file, f"installed-notices/{entry.name}/{name}", files)
                        if name == "copyright":
                            notice_count += 1

            if notice_count < 3:
                raise ValueError("Expected libtorrent, Boost and OpenSSL notices not found")
            if downloads_count == 0:
                raise ValueError("No original downloaded upstream source archives found")

            readme = (
                "PersonalMedia Android M05e / ARM64 vcpkg source EVIDENCE CANDIDATE\n\n"
                "REVIEW ONLY: This is not complete corresponding source or legal clearance.\n"
                "Sources were freshly fetched/built using the recorded vcpkg commit,\n"
                "triplet and NDK. Their correspondence to the historical tested APK\n"
                "has NOT been established. Upstream release sources and build flags\n"
                "for MPV/FFmpeg and the first-party Android app are separate tasks.\n"
                "Review the contents and notices before any public redistribution.\n"
            )
            z.writestr("README-REVIEW-ONLY.txt", readme)
            metadata = {
                "status": "CANDIDATE_NOT_RELEASE_READY",
                "project": "PersonalMedia-Android-Native / M05e",
                "native_abi": "arm64-v8a",
                "android_api": 26,
                "android_ndk": "27.0.12077973",
                "cxx_stl": "c++_static",
                "requested_dependency": "libtorrent[core]:pm-arm64-android",
                "vcpkg_revision": current,
                "patched_source_files_per_port": per_port,
                "downloaded_archive_count": downloads_count,
                "copyright_notice_count": notice_count,
                "individual_file_hashes": files,
                "warnings": [
                    "Newly built source candidate, not proven identical to historical APK build",
                    "Does not include first-party Android/MPV corresponding source",
                    "Review and scan all contents before making an artifact public",
                ],
            }
            z.writestr("source-evidence-manifest.json", json.dumps(metadata, indent=2, sort_keys=True) + "\n")

        digest = sha256_file(output)
        (out_dir / (ARCHIVE_NAME + ".sha256")).write_text(f"{digest}  {ARCHIVE_NAME}\n", encoding="ascii")
        return output, metadata
    except Exception:
        # Never leave a misleading partial candidate in the output directory.
        if output.exists():
            output.unlink()
        raise


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--vcpkg-root", type=Path, required=True)
    p.add_argument("--triplet", type=Path, required=True)
    p.add_argument("--out-dir", type=Path, required=True)
    args = p.parse_args()
    try:
        output, manifest = package(args.vcpkg_root, args.triplet, args.out_dir)
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        print(f"SOURCE EVIDENCE COLLECTION FAILED: {exc}", file=sys.stderr)
        return 1
    print(f"PASS: review-only source candidate: {output}")
    print(f"Ports with patched source: {len(manifest['patched_source_files_per_port'])}")
    print(f"Downloaded upstream archives: {manifest['downloaded_archive_count']}")
    print(f"Installed copyright notices: {manifest['copyright_notice_count']}")
    print("WARNING: This is NOT legally reviewed or proven exact historical corresponding source.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
