#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Rebuild the receiver effects and Russian dialogue offline. See the audio README."""
import argparse
import hashlib
import subprocess
import wave
from pathlib import Path

import numpy as np

RATE = 22050
VOICE = "879bc365cb14d1380e3f5ed6044162ccf54c99f6161871569b7f830aec3ce841"
CONFIG = "5891b94580ae739a8cdc5d17591db6800333f85164d13599aca893883d99b9eb"

# Pronunciation, sample count and Piper timing. The player displays the original
# wording and punctuation. The extra stress marks are only for the synthesizer.
TAKES = {
    "receiver": ("Если ты это слышишь, значит... приёмник всё-таки работает.", 86016, 1.085, .42, .42, .08),
    "time": ("Хорошо. Тогда у нас ещё есть время.", 81701, 1.1, .47, .38, .21),
    "ticket": ("Когда будешь возвращаться, купи билет.", 65536, 1.15, .48, .5, .10),
    "window": ("У́ окна́. С левой стороны.", 62180, 1.085, .42, .42, .08),
    "one-more": ("И ещё…", 23296, 1.1, .47, .38, .21),
    "question": ("Ты ведь пока не знаешь, кто я?", 50688, 1.1, .47, .38, .21),
    "boarding": ("…объявляется посадка…", 43776, 1.1, .47, .38, .21),
}


def synthesize(model, folder):
    from piper_tts import PiperVoice, SynthesisConfig

    for path, expected in [(model, VOICE), (Path(str(model) + ".json"), CONFIG)]:
        if hashlib.sha256(path.read_bytes()).hexdigest() != expected:
            raise ValueError(f"Unexpected voice or config in {path}")
    voice = PiperVoice.load(model)
    folder.mkdir()
    for name, (line, _, length, noise, noise_w, silence) in TAKES.items():
        config = SynthesisConfig(length_scale=length, noise_scale=noise,
                                 noise_w_scale=noise_w, sentence_silence=silence)
        with wave.open(str(folder / (name + ".wav")), "wb") as out:
            voice.synthesize_wav(line, out, config)


def read(folder, name):
    with wave.open(str(folder / (name + ".wav"))) as audio:
        if (audio.getframerate(), audio.getnchannels(), audio.getsampwidth()) != (RATE, 1, 2):
            raise ValueError(f"Expected mono PCM16 at {RATE} Hz in {name}")
        d = np.frombuffer(audio.readframes(audio.getnframes()), dtype="<i2") / 32768.
    count = TAKES[name][1]
    if len(d) == count:
        return d
    # Fresh Piper takes vary slightly. Keep the original subtitle windows.
    return np.interp(np.linspace(0, len(d) - 1, count), np.arange(len(d)), d)


def encode(path, track):
    samples = (np.clip(track, -1, 1) * 32766).astype("<i2")
    subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-n", "-f", "s16le",
                    "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis",
                    "-q:a", "5", str(path)], input=samples.tobytes(), check=True)


def times(length):
    return np.arange(round(RATE * length)) / RATE


def sine(t, hz):
    return np.sin(2 * np.pi * t * hz)


def band(d, lo, hi):
    freq = np.fft.rfftfreq(len(d), 1 / RATE)
    weight = (1 / (1 + ((freq + 1) / hi) ** 12)) * (1 / (1 + (lo / (freq + 1)) ** 8))
    return np.fft.irfft(np.fft.rfft(d) * weight, n=len(d))


def ramp(t, start, span=.08):
    return .5 - .5 * np.cos(np.pi * np.clip((t - start) / span, 0, 1))


def radio(d):
    # Small loudspeaker. Soft saturation and a moving high cut.
    t = np.arange(len(d)) / RATE
    signal = np.tanh(2.1 * d) * .72
    clear = band(signal, 175, 5800)
    narrow = band(signal, 330, 3200)
    m = .31 + .09 * sine(t, .65) + .04 * sine(t, 4.1)
    signal = (1 - m) * clear + m * narrow
    return signal * ramp(t, .04, .05) * (1 - ramp(t, t[-1] - .10, .09))


def archive(output):
    # Reuse the two opening catches and the ticket punch in the timetable
    # reader. Leave the pilot's spoken message in the emergency recording.
    filters = ("[0:a]asplit=2[start][stamp];"
               "[start]atrim=end=0.18,afade=t=out:st=0.17:d=0.01,"
               "apad=pad_dur=0.15,asetpts=PTS-STARTPTS[a];"
               "[stamp]atrim=start=7.585:end=9.08,asetpts=PTS-STARTPTS,"
               "afade=t=in:st=0:d=0.01,afade=t=out:st=1.18:d=0.31[b];"
               "[a][b]concat=n=2:v=0:a=1[out]")
    subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-n",
                    "-i", str(output / "signal.ogg"), "-filter_complex", filters,
                    "-map", "[out]", "-c:a", "libvorbis", "-q:a", "5",
                    str(output / "archive.ogg")], check=True)


def render(takes, output):
    rng = np.random.default_rng(295)

    def add(offset, track, gain=1):
        start = round(offset * RATE)
        end = min(len(mix), start + len(track))
        mix[start:end] += gain * track[:end - start]

    def burst(offset, gain, span=.07):
        t = times(span)
        noise = band(rng.normal(0, 1, len(t)), 850, 5900)
        add(offset, noise * np.exp(-7 * t / span) * ramp(t, 0, .002), gain)

    def key(offset, pitch):
        t = times(.143)
        attack = ramp(t, 0, .0015)
        note = sine(t, 534 * pitch) + .58 * sine(t, 1720 * pitch) + .43 * sine(t, 932 * pitch)
        clack = attack * (.125 * note * np.exp(-55 * t) + .08 * sine(t, 128 * pitch) * np.exp(-42 * t))
        add(offset, clack)
        burst(offset, .28, .065)
        burst(offset + .013, .06, .055)

    def hiss(t, volume):
        noise = band(rng.normal(0, 1, len(t)), 630, 7000)
        return volume * noise * (1 + .09 * sine(t, 4.87) + .12 * sine(t, 10.4))

    t = times(20.25)
    bed = .003 * sine(t, 73.4) + .001 * sine(t, 146.8) + .0014 * sine(t, 884.3)
    mix = bed + hiss(t, .009) * (1 + .13 * sine(t, .7))
    for at in (.08, .17, 3.9, 7.88, 12.75, 15.79, 16.27, 16.36, 19.85):
        burst(at, .042)
    for start, name in [(.18, "receiver"), (4.08, "time"), (9.27, "ticket"),
                        (14.81, "one-more"), (17.62, "question")]:
        voice = radio(read(takes, name))
        for delay, gain in [(0, .9), (.036, .044), (.078, .028), (.124, .012)]:
            add(start + delay, voice, gain)
    window = radio(read(takes, "window"))
    for start, gain in [(12.040, .96), (12.076, .044), (12.118, .028)]:
        add(start, window, gain)

    # A ticket punch, its ratchet and the edge of a boarding announcement.
    key(7.72, .88)
    key(7.83, 1.27)
    burst(7.61, .037, .21)
    burst(7.87, .056, .15)
    announce = read(takes, "boarding")
    announce = np.interp(np.arange(0, len(announce) - 1, 1.11), np.arange(len(announce)), announce)
    u = np.arange(len(announce)) / RATE
    announce = band(announce, 470, 2600) * ramp(u, .24, .16) * (1 - ramp(u, u[-1] - .34, .18))
    for i in range(7):
        add(7.92 + i * .092, announce, .57 * .6 ** i)

    # Leave the carrier open after «И ещё…».
    mix += .018 * hiss(t, 1.) * ramp(t, 15.66, .15) * (1 - ramp(t, 17.77, .18))
    mix += .007 * sine(t, 513.5) * ramp(t, 15.52, .23) * (1 - ramp(t, 17.76, .17))
    mix *= ramp(t, 0, .04) * (1 - ramp(t, 19.92, .31))
    mix = .91 * np.tanh(mix * 1.48)
    encode(output / "signal.ogg", mix)
    cut = mix[:round(RATE * 1.99)].copy()
    u = np.arange(len(cut)) / RATE
    cut += hiss(u, .034) * ramp(u, 1.59, .2)
    cut *= 1 - ramp(u, 1.73, .24)
    encode(output / "call.ogg", cut)
    archive(output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    audio = parser.add_mutually_exclusive_group(required=True)
    audio.add_argument("--takes", type=Path, help="folder of previously selected WAV takes")
    audio.add_argument("--model", type=Path, help="local Piper ONNX file for fresh takes")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    if args.model:
        args.takes = args.output / "takes"
        synthesize(args.model, args.takes)
    render(args.takes, args.output)


if __name__ == "__main__":
    main()
