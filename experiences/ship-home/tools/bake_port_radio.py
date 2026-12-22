#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render the two station dispatchers in Russian and English, offline."""
import argparse
import hashlib
import tempfile
import wave
from pathlib import Path

import numpy as np

from bake_return_flight import RATE, encode, radio

# Model and config at the revision documented in assets/audio/port-radio.
# Preserve the original path for the first Russian station.
VOICES = {
    "ru-1": ("ru_RU-natasha-medium", 1.119,
             "e8b6fda373e043e0e45d806c92eb782aec3b92e7c04633f44eecde6cd9538b7e",
             "f3d579337ceba34873c7ef473c522eb83d00587e09863b7991afdc886846e64c"),
    "ru-2": ("ru_RU-dmitri-medium", 1.05,
             "9ed9941bac7373f2ec1be36627e0e71a349a59ca5522d4363fd50701db05193a",
             "c3741c9c1558fc38e902fd80d39155c32a7d019d7d17e3a43eac66b7bd3fbe09"),
    "en-1": ("en_US-kathleen-medium", 1.064,
             "173115e17ff8efb7aa895a4957fb0bccf7c6d9048d82f8c5821902a68f959cc3",
             "9cb87b28715abfe6d73a70df52283fe29849950ecce74d2c36556db91d93c124"),
    "en-2": ("en_US-joe-medium", 1.056,
             "abf4b998e34045cbd00eaf050de2de620f81ded6eb8b85a24b022a1c2b3f08d2",
             "9b91a652090ffa8a49e36569afa9acc8ead2b3a22a950e8e6ca11914f3e85d56"),
}

# The pad number is spoken digit by digit. The display uses the text catalogue.
LINES = {
    "clear": ("Прича́л ноль оди́н, посадка разрешена.", "Pad zero one, cleared to land."),
    "moor": ("Есть контакт, добро пожаловать!", "Contact confirmed, welcome aboard!"),
    "busy": ("Причал за́нят, ожида́й.", "Pad occupied, please wait."),
    "free": ("Причал свободен, выходи́ на связь.", "Pad clear, call us back."),
    "launch": ("Взлёт разрешён.", "Cleared for takeoff."),
    "obstacle": ("Внимание, помеха на курсе.", "Caution, traffic ahead."),
    "cancel": ("Посадка отменена.", "Landing cancelled."),
}

# The second Russian dispatcher reads the number and the instruction in
# separate breath groups. Preserve the short continuous traffic warning.
SECOND_RU = {
    "clear": "Прича́л ноль оди́н. Посадка разрешена.",
    "moor": "Есть конта́кт. Добро пожаловать.",
    "busy": "Причал за́нят. Ожида́й.",
    "free": "Причал свободен. Выходи́ на связь.",
}


def speak(models, bank, folder):
    from piper_tts import PiperVoice, SynthesisConfig

    title, length, voice_hash, config_hash = VOICES[bank]
    model = models / (title + ".onnx")
    for path, expected in [(model, voice_hash), (Path(str(model) + ".json"), config_hash)]:
        if hashlib.sha256(path.read_bytes()).hexdigest() != expected:
            raise ValueError(f"Unexpected voice or config in {path}")
    voice = PiperVoice.load(model)
    folder.mkdir(parents=True, exist_ok=True)
    for name, translations in LINES.items():
        words = translations[0 if bank.startswith("ru") else 1]
        if bank == "ru-2" and name in SECOND_RU:
            words = SECOND_RU[name]
            config = SynthesisConfig(length_scale=1.117, noise_scale=.48, noise_w_scale=.408,
                                     sentence_silence=.072)
        else:
            config = SynthesisConfig(length_scale=length, noise_scale=.51, noise_w_scale=.39,
                                     sentence_silence=.072)
        with wave.open(str(folder / f"{name}.wav"), "wb") as out:
            voice.synthesize_wav(words, out, config)


def mix(path):
    with wave.open(str(path), "rb") as audio:
        if (audio.getframerate(), audio.getnchannels(), audio.getsampwidth()) != (RATE, 1, 2):
            raise ValueError(f"Expected mono PCM16 at {RATE} Hz in {path}")
        samples = np.frombuffer(audio.readframes(audio.getnframes()), dtype="<i2") / 32768.
    # Keep enough of the lead and tail for quiet consonants. Tighten only
    # the long pause between sentences, without stretching any spoken word.
    active = np.flatnonzero(abs(samples) > .004)
    start, end = max(0, active[0] - int(.115 * RATE)), active[-1] + int(.15 * RATE)
    gap = np.argmax(np.diff(active))
    if active[gap + 1] - active[gap] > .38 * RATE:
        pad = int(.13 * RATE)
        samples = np.r_[samples[start:active[gap] + pad], samples[active[gap + 1] - pad:end]]
    else:
        samples = samples[start:end]
    speech = radio(samples)
    return speech * min(.86 / abs(speech).max(), .115 / np.sqrt(np.mean(speech**2)))


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    source = cli.add_mutually_exclusive_group(required=True)
    source.add_argument("--models", type=Path)
    source.add_argument("--takes", type=Path)
    cli.add_argument("output", type=Path)
    args = cli.parse_args()
    with tempfile.TemporaryDirectory() as temporary:
        for bank in VOICES:
            folder = (args.takes or Path(temporary)) / bank
            if args.models:
                speak(args.models, bank, folder)
            destination = args.output if bank == "ru-1" else args.output / bank
            destination.mkdir(parents=True, exist_ok=True)
            for name in LINES:
                encode(destination / f"{name}.ogg", mix(folder / f"{name}.wav"))


if __name__ == "__main__":
    main()
