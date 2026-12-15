# SPDX-License-Identifier: GPL-3.0-or-later
"""Run with the private interpreter, passing the staged field_voice.py path."""
import asyncio
from collections import deque
import importlib.util
from pathlib import Path
import struct
import sys


async def check(worker):
    # Refuse to open a real audio device even on a developer workstation.
    worker.DEVICE["backends"] = [worker.ma.Backend.NULL]
    audio = worker.Audio()
    try:
        assert audio.input is None and audio.output is None
        audio.streams = {
            1: deque([struct.pack("<3h", 20000, -20000, 130)]),
            2: deque([struct.pack("<h", 20000), struct.pack("<h", -20000)]),
        }
        mixer = audio.mix()
        next(mixer)
        assert mixer.send(2) == struct.pack("<2h", 32767, -32768)
        assert mixer.send(2) == struct.pack("<2h", 130, 0)
        assert mixer.send(2) == bytes(4)
        audio.output = worker.ma.PlaybackDevice(**worker.DEVICE)
        audio.output.start(mixer)
        await audio.mute()
        for _ in range(2):
            await audio.unmute()
            assert audio.input is not None
            await asyncio.sleep(.12)
            assert audio.pump and not audio.pump.done()
            await audio.mute()
            assert audio.input is None and audio.pump is None
    finally:
        await audio.close()
    print("FIELD VOICE: PASS")


if __name__ == "__main__":
    spec = importlib.util.spec_from_file_location("voice", Path(sys.argv[1]))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    asyncio.run(check(mod))
