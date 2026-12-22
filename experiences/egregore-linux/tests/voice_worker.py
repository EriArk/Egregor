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
        # Gains are per account, before clipping the sum of all streams.
        audio.owners = {1: "11", 2: "22"}
        audio.controls.configure({"gains": {"11": 50, "22": 200}})
        audio.streams[1].append(struct.pack("<2h", 2000, -2000))
        audio.streams[2].append(struct.pack("<2h", 3000, 2000))
        assert mixer.send(2) == struct.pack("<2h", 7000, 3000)
        assert audio.controls.playback(struct.pack("<2h", 25000, -24000), "22", 100) == struct.pack("<2h", 32767, -32768)
        audio.controls.configure({"gains": {"11": 0}, "suppress": True})
        audio.streams[1].append(struct.pack("<h", 8000))
        audio.streams[2].append(struct.pack("<h", 234))
        assert mixer.send(1) == struct.pack("<h", 234)
        np = worker.np
        pcm = np.random.default_rng(23).integers(-1400, 1400, 48000, dtype="<i2")
        frames = [bytes(f.data) for i in range(0, len(pcm), 960)
                  for f in audio.controls.capture(pcm[i:i+960].tobytes())]
        out = np.frombuffer(b"".join(frames), dtype="<i2")
        assert len(out) == len(pcm)
        ratio = out[-24000:].std()/pcm[-24000:].std()
        assert 0 < ratio < .7, ratio
        print(f"Noise RMS ratio: {ratio:.3f}")
        pending = audio.controls.capture(pcm[:960].tobytes())
        assert next(pending).samples_per_channel == 480
        audio.controls.configure({"suppress": False})
        assert next(pending).samples_per_channel == 480
        assert bytes(next(audio.controls.capture(pcm[:960].tobytes())).data) == pcm[:960].tobytes()
        audio.controls.configure({"suppress": True})
        audio.output = worker.ma.PlaybackDevice(**worker.DEVICE)
        audio.output.start(mixer)
        await audio.mute()
        # The NULL backend provides real device handles without physical sound.
        inputs = worker.devices(True)
        outputs = worker.devices(False)
        assert inputs and outputs
        source, sink = next(iter(inputs)), next(iter(outputs))
        await audio.route({"input": source, "output": sink})
        assert audio.output is not None and audio.input is None
        await audio.unmute()
        assert audio.input is not None
        await audio.route({"input": source, "output": ""})
        assert audio.input is not None
        await audio.route({"input": "missing", "output": ""})
        assert audio.input is None
        try:
            await audio.unmute()
        except RuntimeError:
            pass
        else:
            raise AssertionError("Missing mic fell back to the default input")
        await audio.route({"input": "", "output": ""})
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
