#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Validate and sign a compiled Egregore payload. No upload or repository access."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import struct
import subprocess
import tempfile

CHUNK = 4 * 1024 * 1024
SMALL = CHUNK // 16
MAX_INDEX = 8 * 1024 * 1024
MAX_SIZE = 8 * 1024**3
MAX_FILES = 16384
MIN_BUILD = 62
APP = "art.abysstail.Egregore"
FORMAT = "egregore-desktop-v1"
LINUX = "linux-x86_64"
ARMADA = "armada-aarch64"
WINDOWS = "windows-x86_64"
ELF_MACHINES = {LINUX: 62, ARMADA: 183}
TARGETS = (*ELF_MACHINES, WINDOWS)
RESERVED = {"con", "prn", "aux", "nul", *(f"{s}{n}" for s in ("com", "lpt") for n in range(10))}
COMPONENT = re.compile(r"[A-Za-z0-9._+()\[\]@',= \-]{1,128}")
SOURCE_EXTENSIONS = {
    ".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres", ".godot", ".gdc",
    ".c", ".cpp", ".hpp", ".qml", ".pdb", ".map", ".obj", ".key", ".pfx",
    ".ps1", ".bat", ".cmd", ".sh", ".p12", ".ini.bak",
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def validate_name(name):
    parts = name.split("/")
    require(len(name) <= 240 and len(parts) <= 16, f"Path too long: {name}")
    for part in parts:
        require(COMPONENT.fullmatch(part) and part[0] not in ". " and part[-1] not in ". "
                and part.split(".")[0].rstrip(" ").lower() not in RESERVED, f"Unsafe path: {name}")


def validate_file(name):
    lower = name.lower()
    # Autobahn reads these two unmodified vendor files even with native
    # extensions. Do not broaden the exception to any first-party source.
    if re.fullmatch(r"records/(?:packages|lib/python3[.]13/site-packages)/autobahn/nvx/"
                    r"(?:_utf8validator|_xormasker)[.]c", name):
        return
    ext = Path(lower).suffix
    require(ext not in SOURCE_EXTENSIONS and not lower.startswith(("egregore-launcher", "egregore-setup"))
            and not lower.startswith(("tests/", "src/", "tools/", "game/", "updates/")),
            f"Unexpected source, installer or development file: {name}")
    if ext in (".py", ".pyw", ".h"):
        # Only dependencies inside the isolated Python distribution may ship source.
        require(lower.startswith(("records/lib/python3.", "records/packages/"))
                and Path(lower).name not in ("field_voice.py", "secure-channel.py",
                                             "voice_presence.py", "voice_audio.py"),
                f"Compile project helper before packaging: {name}")


def checked_files(folder):
    canonical = {}
    files = []
    size = 0
    for node in sorted(folder.rglob("*")):
        name = node.relative_to(folder).as_posix()
        validate_name(name)
        require(name.lower() not in canonical, f"Case collision: {name}")
        canonical[name.lower()] = name
        info = node.lstat()
        if stat.S_ISDIR(info.st_mode):
            continue
        require(stat.S_ISREG(info.st_mode), f"Link or non-regular file: {name}")
        validate_file(name)
        size += info.st_size
        require(size <= MAX_SIZE and len(files) < MAX_FILES, "Game package too large")
        files.append((node, name, info))
    return files


def check_executable(path, target):
    with path.open("rb") as stream:
        header = stream.read(64)
        require(len(header) == 64, f"Invalid executable: {path.name}")
        if target == WINDOWS:
            require(header[:2] == b"MZ", f"Expected a Windows executable: {path.name}")
            stream.seek(struct.unpack_from("<I", header, 60)[0])
            require(stream.read(6) == b"PE\0\0\x64\x86", f"Expected PE x86-64: {path.name}")
        else:
            require(header[:6] == b"\x7fELF\x02\x01" and
                    struct.unpack_from("<H", header, 18)[0] == ELF_MACHINES.get(target),
                    f"Expected {target} ELF64: {path.name}")


def role_for(name, entry, engine, head, mode):
    if name == entry:
        return "entry"
    if name == engine or name.endswith(".exe") or (head.startswith(b"\x7fELF") and mode & 0o111):
        return "runtime"
    if name.startswith(("licenses/", "runtime-licenses/", "LICENSE", "THIRD_PARTY", "LICENSING")):
        return "notice"
    return "data"


def package(folder, objects, build, target=None):
    require(MIN_BUILD <= build <= 2**31 - 1, "Invalid build number")
    files = checked_files(folder)
    paths = {name for _, name, _ in files}
    # The two Linux clients share filenames. Keep existing PC invocations
    # working, but never infer an Armada release from the build machine.
    if target is None:
        target = WINDOWS if "egregore.exe" in paths else LINUX
    require(target in TARGETS, f"Unsupported target: {target}")
    windows = target == WINDOWS
    entry = "egregore.exe" if windows else "egregore"
    engine = "godot.exe" if windows else "godot"
    binaries = {"egregore", "egregore.exe", "godot", "godot.exe"}
    require("godot.pck" in paths and {p for p in paths if p.lower() in binaries} == {entry, engine},
            f"Expected only the {target} standalone executable, Godot player and godot.pck")
    require(not any(p.lower().startswith("voice/") for p in paths), "Unexpected external voice directory")
    if build >= 65 or any(p.lower().startswith("records/") for p in paths):
        python = "records/python.exe" if windows else "records/python3"
        modules = "records/packages" if windows else "records/lib/python3.13/site-packages"
        workers = {"records/secure-channel.pyc", "records/field_voice.pyc",
                   modules + "/voice_audio.pyc", modules + "/voice_presence.pyc"}
        require({python, *workers} <= paths and all((folder/p).stat().st_size for p in workers),
                "Incomplete multiplayer runtime")
        check_executable(folder / python, target)
        require(windows or (folder / python).stat().st_mode & 0o111, "Multiplayer runtime must be executable")
    require("LICENSE" in paths or any(name.startswith("licenses/") for name in paths),
            "Runtime license texts are required")
    for name in (entry, engine):
        check_executable(folder / name, target)
    with (folder / "godot.pck").open("rb") as stream:
        require(stream.read(4) == b"GDPC", "Expected a compiled Godot export")
    manifest = dict(format=FORMAT, app=APP, target=target, build=build, files=[], groups={})
    unique = set()
    bundled = bytearray()
    members = []
    transfer = count = 0

    def emit(sha, data):
        nonlocal transfer, count
        if objects is not None:
            (objects / sha).write_bytes(data)
        transfer += len(data)
        count += 1

    def flush():
        if not members:
            return
        digest = hashlib.sha256(bundled).hexdigest()
        if len(members) > 1:
            # Unambiguous grouping: no SHA is both a bundle name and a member.
            require(digest not in unique and digest not in manifest["groups"],
                    "Group digest overlaps with a file block")
            manifest["groups"][digest] = members.copy()
        emit(digest, bundled)
        bundled.clear()
        members.clear()

    for node, name, info in files:
        full = hashlib.sha256()
        chunks = []
        size = 0
        with node.open("rb") as stream:
            prefix = stream.read(128)
            require(b"PRIVATE KEY-----" not in prefix, f"Signing material in payload: {name}")
            # Shared libraries and helper binaries can lack an executable bit.
            if name not in (entry, engine) and prefix.startswith((b"\x7fELF", b"MZ")):
                check_executable(node, target)
            stream.seek(0)
            for data in iter(lambda: stream.read(CHUNK), b""):
                full.update(data)
                size += len(data)
                sha = hashlib.sha256(data).hexdigest()
                chunks.append(sha)
                if sha in unique:
                    continue
                require(sha not in manifest["groups"], "Block digest overlaps with group")
                unique.add(sha)
                if len(data) > SMALL:
                    emit(sha, data)
                else:
                    if len(bundled) + len(data) > CHUNK:
                        flush()
                    bundled.extend(data)
                    members.append(sha)
        require(size == info.st_size and node.stat().st_mtime_ns == info.st_mtime_ns,
                f"File changed during packaging: {name}")
        role = role_for(name, entry, engine, prefix, info.st_mode)
        manifest["files"].append(dict(name=name, role=role, bytes=size, sha256=full.hexdigest(),
                                      chunks=chunks))
    flush()
    return manifest, transfer, count


def encode(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":")).encode("ascii")


def sign(data, key, scratch):
    public = subprocess.check_output(["openssl", "pkey", "-in", key, "-pubout", "-outform", "DER"])
    require(len(public) == 44 and public.startswith(bytes.fromhex("302a300506032b6570032100")),
            "Expected an Ed25519 key")
    path = scratch / "payload"
    path.write_bytes(data)
    signature = subprocess.check_output(
        ["openssl", "pkeyutl", "-sign", "-inkey", key, "-rawin", "-in", path])
    require(len(signature) == 64, "Invalid Ed25519 signature")
    return signature


def build(source, output, version, key, target=None):
    require(source.is_dir() and not source.is_symlink(), "Expected compiled client directory")
    source = source.resolve()
    if output is not None:
        require(not output.exists() and not output.is_symlink(), "Use a new staging directory")
        output = output.resolve()
        require(not output.is_relative_to(source), "Keep staging separate from the game")
        require(key and key.is_file() and not key.resolve().is_relative_to(source),
                "Keep signing key separate from the game")
        output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent if output else None) as tmp:
        stage = Path(tmp) / "stage"
        objects = stage / "objects" if output else None
        if objects:
            objects.mkdir(parents=True)
        doc, download, count = package(source, objects, version, target)
        raw = encode(doc)
        signature = sign(raw, key, Path(tmp)) if output else bytes(64)
        index = encode(dict(payload=base64.b64encode(raw).decode("ascii"),
                            signature=base64.b64encode(signature).decode("ascii"))) + b"\n"
        require(len(index) <= MAX_INDEX, "Index too large")
        if output:
            (stage / "index.json").write_bytes(index)
            stage.rename(output)
    print(doc["target"], "build", version, len(doc["files"]), "files,", count,
          "objects,", download, "download bytes,", len(index), "index bytes")


if __name__ == "__main__":
    os.umask(0o077)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path, nargs="?")
    parser.add_argument("--build", type=int)
    parser.add_argument("--signing-key", type=Path)
    parser.add_argument("--target", choices=TARGETS, help="Required for Armada. Defaults to PC by entry filename.")
    parser.add_argument("--check", action="store_true", help="Validate a staging tree without signing")
    args = parser.parse_args()
    if args.check:
        if args.output or args.signing_key:
            parser.error("--check does not accept an output path or signing key")
    elif not args.output or not args.signing_key or not args.build:
        parser.error("Provide output, --build and --signing-key for signing")
    build(args.source, args.output, args.build if args.build is not None else MIN_BUILD, args.signing_key,
          args.target)
