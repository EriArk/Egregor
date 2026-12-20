#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline recordings of the little fox. See assets/audio/fox-voice/README.md."""
import argparse
import hashlib
import json
import tempfile
import wave
from pathlib import Path

import numpy as np

from bake_port_radio import VOICES
from bake_return_flight import RATE, encode

CATALOGUE = Path(__file__).resolve().parents[1] / "data/i18n/companion.json"
# Reviewed source keys only. No world state, format arguments or player names.
# WALK[1] repeats HELLO[1]. BACK[4] repeats WALK[4].
LINES = {
    "hello-0": "You found my nest! Want a tour?",
    "hello-1": "At your service, Captain.",
    "hello-2": "Good. Someone to share the watch.",
    "hello-3": "Eight sensors, and I still heard you first.",
    "hello-4": "Companion online.",
    "hello-5": "All nine arms ready. Wait. Eight.",
    "pet-0": "Just there, between my ears.",
    "pet-1": "A most agreeable maintenance procedure.",
    "pet-2": "One more. Then back to work.",
    "pet-3": "Curious. That makes both ears twitch.",
    "pet-4": "Contact confirmed.",
    "pet-5": "Purr protocol… still purring.",
    "walk-0": "Let’s explore together.",
    "walk-2": "I’ll watch our backs.",
    "walk-3": "Which path looks more interesting?",
    "walk-4": "Standing by.",
    "walk-5": "One small step. Well, eight.",
    "back-0": "I can show you around. What shall we find?",
    "back-1": "Which station shall I point out, Captain?",
    "back-2": "Need a hand on deck?",
    "back-3": "Shall we follow a signal?",
    "back-5": "Today I remember where everything is.",
    "preview": "Hello, Captain. Can you hear me?",
    "received": "A recording is waiting on the right side of the desk.",
    "lost": "The signal is drifting. Tune the weaker meter.",
    "fallback": "Meet me at the lift. I’ll show you the way downstairs.",
    "upstairs": "Take the lift up. I’ll meet you at the top.",
    "cargo": "Fit the compression module in the slot on the cargo rack.",
    "empty": "The fuel splitter works even with an empty tank.",
    "save": "The receiver needs you to retry saving the signal.",
    "ready": "Your recording is ready to review.",
    "how-radio-scanner": "The right screen picks up signals. Start a circular scan.",
    "how-computer": "The left screen shows ship systems and cargo.",
    "how-cargo": "Use the rack to see what’s in the hold.",
    "how-splitter": "Choose ice or scraps, then review the fuel yield.",
    "how-pilot": "Sit here to pick a destination or take off.",
    "how-tank": "Try the aquarium controls to move a fish here.",
    "slot-empty": "The slot is empty. Check your equipment for its module.",
    "repair": "This device needs repairs. Inspect it on the lower deck.",
    "slot-ready": "The slot is ready.",
    "freight": "Fit the module downstairs for freight. You can survey without it.",
    "sella-invited": "They invited us back to the canal on Glass Atoll.",
    "sella-saplings": "Remember the two saplings at the canal on Glass Atoll?",
    "sella-canal": "Meet Sella at the canal south of the bakery on Glass Atoll.",
    "sella-aboard": "Sella is aboard. She needs a ride to Glass Atoll.",
    "sella-ticket": "Her trip is booked. Check the journal for her next stop.",
    "sella-pier": "Let’s meet Sella at Reed pier 03 on Echo Orchard."
}


def lines():
    table = json.loads(CATALOGUE.read_text(encoding="utf-8"))
    russian = {en: ru for en, ru, *_ in table}
    bank = {"ru": {tag: russian[key] for tag, key in LINES.items()}, "en": LINES}
    for language, rows in bank.items():
        if len(set(rows.values())) != len(rows):
            raise ValueError(f"Duplicate {language} clip key")
        for text in rows.values():
            if not text or "%" in text or "{" in text or "}" in text:
                raise ValueError(f"Refusing a variable line: {text}")
    return bank


def pronunciation(key, label, text):
    # A fixed berth in one of Sella's answers, never the player's actual berth.
    if label == "sella-pier":
        text = text.replace("03", "ноль три" if key == "ru" else "zero three")
    if key == "ru":
        # Reading cues for ambiguous stresses and the English place names.
        for word, cue in (
            ("на связи", "на связи́"), ("Подстрой", "Подстро́й"),
            ("проводить", "проводи́ть"), ("на борту", "на борту́"),
            ("Glass Atoll", "Гла́с Ато́лл"), ("Echo Orchard", "Э́ко О́рчард"),
            ("Reed", "Рид"), ("О́рчард у", "О́рчард, у"),
            ("модуль", "[[mˈodulʲ]]"), ("корабль?", "[[kʌrˈɑbɭʲ,?]]"),
            ("ноль три", "[[nˈolʲ trʲˈi,]]"),
        ):
            text = text.replace(word, cue)
    if key == "en" and label == "hello-5":
        text = text.replace("Wait. Eight.", "Wait. [[ˈeɪt!]]")
    if key == "en" and label == "pet-5":
        text = text.replace("… still", ". Still")
    return text.replace("…", ".")


def reading(voice, language, tag, text):
    spoken = pronunciation(language, tag, text)
    if language == "ru" and tag in {"sella-pier", "back-5", "back-3", "walk-3", "how-radio-scanner",
                                   "walk-5", "repair", "lost", "slot-empty", "pet-2"}:
        # Hold the release of final consonants such as the t in remont.
        sentences = voice.phonemize(spoken)
        parts = []
        for sentence in sentences:
            line = "".join(sentence)
            if len(line) < 2 or line[-1] not in ".!?":
                raise ValueError(f"Review phonemes in {tag}: {line}")
            ending = " ," if line[-2] in "tk" else ""
            if tag in {"back-3", "walk-3", "how-radio-scanner"}:
                ending = " -"
            parts.append("[[" + line[:-1] + ending + line[-1] + "]]")
        return "".join(parts)
    return spoken


def speak(models, key, rows, folder):
    from piper_tts import PiperVoice, SynthesisConfig

    title, _, model_hash, config_hash = VOICES[key + "-1"]
    model = models / (title + ".onnx")
    for path, expected in [(model, model_hash), (Path(str(model) + ".json"), config_hash)]:
        if hashlib.sha256(path.read_bytes()).hexdigest() != expected:
            raise ValueError(f"Unexpected voice or config in {path}")
    voice = PiperVoice.load(model)
    folder.mkdir(parents=True)
    for tag, text in rows.items():
        # Give the short jokes a beat. Leave more space for directions.
        greeting = tag.startswith(("hello-", "pet-", "walk-", "back-")) or tag == "preview"
        pace = 1.208 if key == "ru" else 1.319
        pause = .15 if key == "en" else .02
        if tag in {"pet-5", "hello-5", "walk-5"}:
            pause += .125
        if key == "ru" and tag in {"pet-1", "walk-3", "sella-pier", "how-tank", "how-computer"}:
            pace += .074
        config = SynthesisConfig(length_scale=pace if greeting else pace + .024,
                                 noise_scale=.59, noise_w_scale=.49, sentence_silence=pause)
        with wave.open(str(folder / (tag + ".wav")), "wb") as out:
            voice.synthesize_wav(reading(voice, key, tag, text), out, config)


def mix(path, language, question):
    with wave.open(str(path), "rb") as audio:
        if (audio.getframerate(), audio.getnchannels(), audio.getsampwidth()) != (RATE, 1, 2):
            raise ValueError(f"Expected mono PCM16 at {RATE} Hz in {path}")
        samples = np.frombuffer(audio.readframes(audio.getnframes()), dtype="<i2") / 32768.
    # Keep quiet consonants and the little pauses in the jokes.
    active = np.flatnonzero(abs(samples) > .004)
    if len(active) < .04 * RATE:
        raise ValueError(f"Quiet or missing speech in {path}")
    first = max(0, active[0] - int(.095 * RATE))
    last = min(len(samples), active[-1] + int(.135 * RATE))
    samples = samples[first:last]
    samples -= samples.mean()
    # One small voice, close by. A light upward inflection when curious.
    # Leave room above the highest harmonics before raising pitch.
    hz = np.fft.rfftfreq(len(samples), 1 / RATE)
    smooth = np.interp(hz, [0, 75, 170, 4100, 6300, 7900], [0, .04, 1, 1, .67, 0])
    samples = np.fft.irfft(np.fft.rfft(samples) * smooth, n=len(samples))
    t = np.linspace(0., 1., len(samples))
    factor = 1.125 if language == "ru" else 1.249
    end = 1.093 if question else .984
    speed = factor * np.interp(t, [0, .2, .56, .78, .95, 1], [.995, 1.041, .985, 1., end, end])
    time = np.cumsum(1 / speed)
    voice = np.interp(np.arange(1, time[-1]), time, samples)
    edge = np.sin(np.linspace(0., np.pi / 2, round(.009 * RATE))) ** 2
    voice[:len(edge)] *= edge
    voice[-len(edge):] *= edge[::-1]
    voice *= min(.76 / abs(voice).max(), .084 / np.sqrt(np.mean(voice**2)))
    return np.pad(voice, (512, 1080))


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    source = cli.add_mutually_exclusive_group(required=True)
    source.add_argument("--models", type=Path)
    source.add_argument("--takes", type=Path)
    cli.add_argument("output", type=Path)
    args = cli.parse_args()
    bank = lines()
    args.output.mkdir(parents=True, exist_ok=False)
    index = {}
    with tempfile.TemporaryDirectory() as temporary:
        for key, rows in bank.items():
            folder = (args.takes or Path(temporary)) / key
            if args.models:
                speak(args.models, key, rows, folder)
            (args.output / key).mkdir()
            index[key] = {}
            for tag, text in rows.items():
                name = f"{key}/{tag}.ogg"
                encode(args.output / name, mix(folder / (tag + ".wav"), key, text.endswith("?")))
                index[key][text] = name
    manifest = json.dumps(index, indent=2, ensure_ascii=False) + "\n"
    (args.output / "index.json").write_text(manifest, encoding="utf-8")


if __name__ == "__main__":
    main()
