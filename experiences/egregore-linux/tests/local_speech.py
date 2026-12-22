#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Exercise the Linux host's speech pipe in a temporary, empty home."""
import argparse
import json
import os
from pathlib import Path
import select
import shutil
import struct
import subprocess
import tempfile
import time
import wave

SAMPLE = {
    "en": "Hello, Captain. Can you hear me?",
    "ru": "Привет, капитан. Ты меня слышишь?",
    "zh": "你好，船长。听得到我吗？",
    "es": "Hola, capitán. ¿Me oyes?",
    "pt": "Olá, capitão. Está me ouvindo?",
    "ja": "こんにちは、船長。聞こえますか？",
}


def frame(process):
    deadline = time.monotonic() + 10

    def read(length):
        out = bytearray()
        while len(out) < length:
            delay = max(0, deadline - time.monotonic())
            assert select.select([process.stdout], [], [], delay)[0], "worker timeout"
            part = os.read(process.stdout.fileno(), length - len(out))
            assert part, "unexpected EOF"
            out += part
        return out

    size, rate = struct.unpack("<II", read(8))
    assert size <= 2 * 1024 * 1024
    return rate, read(size)


def test(host, home, samples):
    start = time.monotonic()
    env = {"HOME": home, "QT_QPA_PLATFORM": "offscreen", "LANG": "C.UTF-8"}
    with subprocess.Popen([host, "--local-speech-v1"], cwd=home, env=env,
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE) as child:
        def request(data):
            child.stdin.write(json.dumps(data, ensure_ascii=False).encode() + b"\n")
            child.stdin.flush()
            return frame(child)

        try:
            rate, header = frame(child)
            report = json.loads(header)
            assert rate == 0 and report["abi"] == 1
            voices = report["voices"]
            assert isinstance(voices, list)
            print("probe", len(voices), "voices", round((time.monotonic() - start) * 1000), "ms")
            for voice in voices:
                code, key = voice["code"], voice["id"]
                assert code in SAMPLE and key and voice["name"]
                start = time.monotonic()
                rate, pcm = request({"code": code, "id": key, "text": SAMPLE[code]})
                elapsed = round((time.monotonic() - start) * 1000)
                assert 8000 <= rate <= 48000 and len(pcm) % 2 == 0 and any(pcm)
                print(code, key, rate, "Hz", len(pcm), "bytes", elapsed, "ms")
                if samples and key in ("flite:slt", "flite:rms"):
                    dest = samples / (key.replace(":", "-") + ".wav")
                    with wave.open(str(dest), "wb") as out:
                        out.setparams((1, 2, rate, 0, "NONE", "NONE"))
                        out.writeframes(pcm)
                for invalid in ({"code": "xx", "id": key, "text": "Hello"},
                                {"code": code, "id": key, "text": "x" * 701},
                                {"code": code, "id": key, "text": ""}):
                    assert request(invalid) == (0, b"")
            assert request({"code": "en", "id": "not-a-voice", "text": "Hello"}) == (0, b"")
            child.stdin.close()
            assert child.wait(timeout=3) == 0
            assert not list(Path(home).iterdir()), "worker must not create profile or audio files"
        finally:
            if child.poll() is None:
                child.kill()
    print("LOCAL SPEECH PASS")
    return bool(voices)


def test_adapter(parent, godot, folder, available):
    root = Path(__file__).resolve().parents[3]
    ship = root / "experiences/ship-home"
    app = folder / "fixture"
    game = app / "game"
    (game / "scripts").mkdir(parents=True)
    (game / "addons/avatar/comms").mkdir(parents=True)
    (game / "project.godot").write_text(
        'config_version=5\n[application]\negregore/desktop=true\nconfig/name="Local Speech Test"\n')
    shutil.copy2(root / "sdk/godot/comms/voice_queue.gd", game / "addons/avatar/comms")
    shutil.copy2(ship / "scripts/companion_voice.gd", game / "scripts")
    shutil.copy2(ship / "tests/companion_voice.gd", game / "test.gd")
    shutil.copy2(parent, app / "egregore")
    shutil.copy2(parent, app / "other-parent")
    engine = app / "godot"
    shutil.copy2(godot, engine)
    current = folder / "current"
    current.symlink_to(app, target_is_directory=True)
    env = {"HOME": str(folder), "LANG": "C.UTF-8"}

    def run(mode, binary="egregore"):
        result = subprocess.run([current / binary, mode], cwd=current, env=env, timeout=20,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        print(result.stdout.strip())
        assert result.returncode == 0 and "ERROR" not in result.stdout
        assert f"COMPANION VOICE {mode} PASS" in result.stdout

    run("foreign", "other-parent")
    for mode in ("legacy", "missing", "crash", "timeout", "malformed"):
        run(mode)
    if available:
        run("installed")
    # Recreate the handheld's shared-runtime link with a private copy.
    shared = folder / ".local/share/octofox/runtimes/godot-4.7.2/godot"
    shared.parent.mkdir(parents=True)
    engine.rename(shared)
    engine.symlink_to(shared)
    run("installed" if available else "missing")
    engine.unlink()
    foreign = folder / "other/godot"
    foreign.parent.mkdir()
    shared.rename(foreign)
    engine.symlink_to(foreign)
    run("foreign")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("host", type=Path)
    parser.add_argument("--samples", type=Path, help="Existing output directory for two optional PCM examples")
    parser.add_argument("--fixture", type=Path, help="Separately built speech_fixture.cpp")
    parser.add_argument("--godot", type=Path)
    args = parser.parse_args()
    if bool(args.fixture) != bool(args.godot):
        parser.error("Provide both --fixture and --godot to exercise the game adapter")
    with tempfile.TemporaryDirectory(dir=os.getenv("PC_SCRATCH")) as folder:
        have_voices = test(args.host.resolve(), folder, args.samples)
        if args.fixture:
            test_adapter(args.fixture, args.godot, Path(folder).resolve(), have_voices)
