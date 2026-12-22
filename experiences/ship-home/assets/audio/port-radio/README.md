# Port radio

The captain hears the dispatcher for the selected port. Each sector's shipyard
and secondary station use different voices. Seven events cover pad 01 clearance, an
occupied pad, a call to try again, a traffic warning, cancellation, docking
contact and takeoff. Audio follows the interface language in Russian and English.
All six interface languages have captions in the landing catalogue. A missing
recording or a muted Effects bus leaves the caption and flight controls active.
The receiver plays local mono Vorbis files at 22,050 Hz. It sends no audio over
the network and runs no speech synthesis during play.

## Credits and licences

Egregore's original dialogue was rendered locally with
[Piper 1.9.2](https://pypi.org/project/piper-tts/1.9.2/).
The [voice collection](https://huggingface.co/rhasspy/piper-voices/blob/c6f97394e50f7b497d4c739188a49a0f1b532767/README.md)
lists MIT. The links in the table identify each exact model card.
The game contains only the resulting recordings and these notices.
The synthesis engine, weights and training recordings stay outside the game.

| Folder | Voice model | Training data |
| --- | --- | --- |
| This folder | [ru_RU-natasha-medium](https://huggingface.co/rhasspy/piper-voices/blob/c6f97394e50f7b497d4c739188a49a0f1b532767/ru/ru_RU/natasha/medium/MODEL_CARD) | [SOVA Dataset, TTS Natasha](http://dataset.sova.ai/SOVA-TTS/natasha), [Virtual Assistant, LLC](https://habr.com/ru/companies/ashmanov_net/articles/528296/), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| ru-2 | [ru_RU-dmitri-medium](https://huggingface.co/rhasspy/piper-voices/blob/c6f97394e50f7b497d4c739188a49a0f1b532767/ru/ru_RU/dmitri/medium/MODEL_CARD) | [OHF-Voice](https://github.com/OHF-Voice/voice-datasets), [CC0](https://creativecommons.org/publicdomain/zero/1.0/) |
| en-1 | [en_US-kathleen-medium](https://huggingface.co/rhasspy/piper-voices/blob/c6f97394e50f7b497d4c739188a49a0f1b532767/en/en_US/kathleen/medium/MODEL_CARD) | [OHF-Voice](https://github.com/OHF-Voice/voice-datasets), [CC0](https://creativecommons.org/publicdomain/zero/1.0/) |
| en-2 | [en_US-joe-medium](https://huggingface.co/rhasspy/piper-voices/blob/c6f97394e50f7b497d4c739188a49a0f1b532767/en/en_US/joe/medium/MODEL_CARD) | [OHF-Voice](https://github.com/OHF-Voice/voice-datasets), [CC0](https://creativecommons.org/publicdomain/zero/1.0/) |

Natasha, Dmitri and Kathleen were fine-tuned from
[en_US-hifi_tts_92-medium](https://huggingface.co/rhasspy/piper-voices/blob/c6f97394e50f7b497d4c739188a49a0f1b532767/en/en_US/hifi_tts_92/medium/MODEL_CARD).
The base used Cori Samuel's readings (speaker 92) in
[Hi-Fi Multi-Speaker English TTS Dataset](https://www.openslr.org/109/),
NVIDIA Corporation, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
Dataset authors are E. Bakhturina, V. Lavrukhin, B. Ginsburg and Y. Zhang
([Interspeech 2021](https://arxiv.org/abs/2104.01497)).
Joe's model card identifies its base as nl_BE rdh with [CC0](https://creativecommons.org/publicdomain/zero/1.0/) data.

The voices synthesize new lines. Processing includes trimming long pauses,
receiver filtering, soft saturation, gain adjustment and Vorbis encoding.
The project licence covers the original writing and mix. Please retain the
source credits above with the audio. No endorsement is implied.

## Rebuilding

The release takes used Python 3.14, NumPy, piper-tts 1.9.2, ONNX Runtime 1.32.0
and FFmpeg with libvorbis. In a separate working directory, place each model's
`.onnx` and matching `.onnx.json` from the revisions above. The offline rendering
tool verifies all eight SHA-256 digests before using the corresponding voice.
Run from Ship Home and choose a new output folder outside the game.

```sh
python3 tools/bake_port_radio.py --models "$MODELS" "$OUTPUT"
```

Piper may vary between performances. Review each line, including both digits of
the pad number. To remix selected mono 22,050 Hz PCM16 WAV takes, keep the
seven matching file names in each of `ru-1`, `ru-2`, `en-1` and `en-2`
and use `--takes "$TAKES"` in place of `--models "$MODELS"`.
