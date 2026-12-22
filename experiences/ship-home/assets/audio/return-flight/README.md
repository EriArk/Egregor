# Return flight · A new home

Egregore's original chapter-one dialogue is in `signal.ogg`. The two-second `call.ogg` is an extract with a radio fade. Both play once on the effects bus. The ticket punch, ratchet, speaker response and carrier noise were synthesized for this recording. The distant fragment «…объявляется посадка…» uses the same voice as the dialogue.

The timetable reader uses `archive.ogg`, a 1.83-second excerpt of the same
recording. It repeats the two opening radio clicks and the ticket punch with
the distant announcement. The audio sources and licensing are unchanged.
The bake script regenerates this excerpt from the encoded signal.

## Voice and licence

Speech was rendered locally using Piper 1.9.2 with the [ru_RU-denis-medium voice](https://huggingface.co/rhasspy/piper-voices/tree/c6f97394e50f7b497d4c739188a49a0f1b532767/ru/ru_RU/denis/medium).
The [model card at the selected revision](https://huggingface.co/rhasspy/piper-voices/blob/c6f97394e50f7b497d4c739188a49a0f1b532767/ru/ru_RU/denis/medium/MODEL_CARD)
identifies both the Russian dataset and the base voice dataset as [CC0](https://creativecommons.org/publicdomain/zero/1.0/).
The [voice repository](https://huggingface.co/rhasspy/piper-voices/blob/c6f97394e50f7b497d4c739188a49a0f1b532767/README.md) lists MIT.
The engine, voice model and training material are not included in the game.
The project licence covers the original text, synthesized effects and mix.

The configuration reports Piper 1.5.0. The voice file has SHA-256
`879bc365cb14d1380e3f5ed6044162ccf54c99f6161871569b7f830aec3ce841`.
The JSON configuration has SHA-256
`5891b94580ae739a8cdc5d17591db6800333f85164d13599aca893883d99b9eb`.

## Offline rendering

From the Ship Home directory, use Python 3 with NumPy and FFmpeg with libvorbis.
Choose an empty output directory outside the project.

```sh
python3 tools/bake_return_flight.py --takes "$TAKES" "$OUTPUT"
```

The seven selected mono 22,050 Hz PCM16 WAV takes are named in the script.
To generate new takes, install `piper-tts==1.9.2` locally and supply the pinned
ONNX file with its matching `.onnx.json` next to it.

```sh
python3 tools/bake_return_flight.py --model "$MODEL" "$OUTPUT"
```

New performances vary slightly. Check the words, playback timing and waveform
in `scripts/return_flight_page.gd` before replacing the selected mix.
The full recording lasts 20.25 seconds. The waveform shows peak amplitudes over
150 ms intervals. The ticket punch starts at 7.72 s and the last question begins
at approximately 17.9 s.
