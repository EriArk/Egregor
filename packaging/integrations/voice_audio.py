# SPDX-License-Identifier: GPL-3.0-or-later
"""Per-call audio controls shared by Armada and the desktop voice worker."""
from array import array

from livekit import rtc


class VoiceMix:
    def __init__(self):
        self.gains = {}
        self.apm = None

    def configure(self, settings):
        gains = settings.get('gains', {})
        if isinstance(gains, dict):
            self.gains = {k: max(0, min(200, v)) for k, v in gains.items()
                          if k.isascii() and k.isdecimal() and type(v) is int}
        if settings.get('suppress') is True:
            if self.apm is None:
                self.apm = rtc.AudioProcessingModule(noise_suppression=True, high_pass_filter=True)
        else:
            self.apm = None

    def capture(self, pcm):
        # Native WebRTC processes exactly 10 ms of mono 48 kHz signed PCM.
        # The consumer awaits capture_frame between halves. Finish both with
        # the same processor if the user toggles suppression during that await.
        processor = self.apm
        if processor is None:
            yield rtc.AudioFrame(pcm, 48000, 1, len(pcm)//2)
            return
        for start in range(0, len(pcm), 960):
            frame = rtc.AudioFrame(bytearray(pcm[start:start+960]), 48000, 1, 480)
            processor.process_stream(frame)
            yield frame

    def playback(self, pcm, peer, master):
        gain = self.gains.get(peer, 100) * master
        if gain == 10000:
            return pcm
        if not gain:
            return bytes(len(pcm))
        return array('h', (max(-32768, min(32767, v * gain // 10000))
                           for v in array('h', pcm))).tobytes()
