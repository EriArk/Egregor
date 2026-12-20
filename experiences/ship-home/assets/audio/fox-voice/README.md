# Little fox voice

The Russian and English folders each contain 47 short recordings. They cover
all six personalities, the voice preview, directions on the ship, receiver
and fuel hints, and fixed answers about freight and Sella. Two lines occur
in more than one interaction. Each has one recording per language.

The keys in `index.json` are exact strings from columns 1 and 0, respectively,
of [companion.json](../../../data/i18n/companion.json). Values are paths relative
to this folder. The index excludes replies requiring a name, reading, port or
other runtime value. The pier in Sella's invitation is always 03. Its two
digits are spoken separately in both languages.

## Credits and licences

Egregore's original dialogue was rendered locally with
[Piper 1.9.2](https://pypi.org/project/piper-tts/1.9.2/).
The [voice collection](https://huggingface.co/rhasspy/piper-voices/blob/c6f97394e50f7b497d4c739188a49a0f1b532767/README.md)
lists MIT. These links point to the model cards for the exact revision used.

* Russian uses [ru_RU-natasha-medium](https://huggingface.co/rhasspy/piper-voices/blob/c6f97394e50f7b497d4c739188a49a0f1b532767/ru/ru_RU/natasha/medium/MODEL_CARD).
  Training data comes from [SOVA Dataset, TTS Natasha](http://dataset.sova.ai/SOVA-TTS/natasha),
  [Virtual Assistant, LLC](https://habr.com/ru/companies/ashmanov_net/articles/528296/),
  [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
* English uses [en_US-kathleen-medium](https://huggingface.co/rhasspy/piper-voices/blob/c6f97394e50f7b497d4c739188a49a0f1b532767/en/en_US/kathleen/medium/MODEL_CARD).
  Training data comes from [OHF-Voice](https://github.com/OHF-Voice/voice-datasets),
  [CC0](https://creativecommons.org/publicdomain/zero/1.0/).
* Both voices were fine-tuned from [en_US-hifi_tts_92-medium](https://huggingface.co/rhasspy/piper-voices/blob/c6f97394e50f7b497d4c739188a49a0f1b532767/en/en_US/hifi_tts_92/medium/MODEL_CARD).
  The base used Cori Samuel's readings as speaker 92 in the
  [Hi-Fi Multi-Speaker English TTS Dataset](https://www.openslr.org/109/),
  NVIDIA Corporation, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
  Dataset authors are E. Bakhturina, V. Lavrukhin, B. Ginsburg and Y. Zhang
  ([Interspeech 2021](https://arxiv.org/abs/2104.01497)).

Pronunciation cues, pauses and pitch contours give the little fox her own
delivery. The mix includes gentle filtering, edge fades and level adjustment.
The recordings are 22,050 Hz mono Vorbis. The project licence covers the
original writing and mix. Keep the attribution in [credits.json](credits.json)
with the audio, including in exported builds. No endorsement is implied.
The game ships these recordings without the training data, weights or engine.

## Rebuilding

The takes used Python 3.14, NumPy 2.5.5, piper-tts 1.9.2, ONNX Runtime 1.32.0
and FFmpeg with libvorbis. Place each model's `.onnx` and `.onnx.json` files
from the revision above in a separate working directory. The offline recipe
checks the four SHA-256 values pinned in `tools/bake_port_radio.py`.
From Ship Home, render to a fresh folder outside the game.

```sh
python3 tools/bake_fox_voice.py --models "$MODELS" "$OUTPUT"
```

Piper varies between takes. Review the recordings, especially names, endings,
and the two digits in Sella's invitation. To remix approved mono 22,050 Hz
PCM16 WAV files, run with `--takes "$TAKES"` in place of `--models "$MODELS"`.
Use the relative names from the index with a `.wav` extension in each folder.
Copy the resulting audio and index together, keep the credits and use Godot
to import any new clips.
