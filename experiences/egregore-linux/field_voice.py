# SPDX-License-Identifier: GPL-3.0-or-later
"""Voice-only LiveKit endpoint for standalone Egregore. No HTTP or browser."""
import asyncio
from collections import deque
import gc
import hashlib
import json
import os
import sys
import threading

# Reserve the pipe for protocol events. Native codecs may print diagnostics.
events = sys.stdout
if __name__ == '__main__':
    events = os.fdopen(os.dup(sys.stdout.fileno()), 'w', encoding='utf-8')
    os.dup2(sys.stderr.fileno(), sys.stdout.fileno())

import miniaudio as ma
from livekit import rtc
import numpy as np
from voice_presence import presence, account
from voice_audio import VoiceMix

RATE = 48000
FRAMES = 960
DEVICE = dict(nchannels=1, sample_rate=RATE, buffersize_msec=40,
              app_name='Egregore voice', backends=[ma.Backend.WASAPI] if sys.platform=='win32'
              else [ma.Backend.PULSEAUDIO, ma.Backend.ALSA])


def emit(event, **fields):
    print(json.dumps(dict(event=event, **fields)), file=events, flush=True)


def devices(capture):
    # Basic miniaudio enumeration only. No format probing or open recording streams.
    ctx = ma.Devices(backends=DEVICE['backends'])
    info = ma.ffi.new('ma_device_info**')
    count = ma.ffi.new('ma_uint32*')
    empty = (ma.ffi.NULL, ma.ffi.NULL)
    args = (*empty, info, count) if capture else (info, count, *empty)
    if ma.lib.ma_context_get_devices(ctx._context, *args) != ma.lib.MA_SUCCESS:
        raise RuntimeError('No audio device list')
    result = {}
    for i in range(count[0]):
        entry = info[0][i]
        name = ma.ffi.string(entry.name).decode(errors='replace')
        device = ma.ffi.new("ma_device_id *", entry.id)
        raw = bytes(ma.ffi.buffer(device))
        if ctx.backend == 'WASAPI':
            identity = raw.decode('utf-16-le', 'replace').split(chr(0), 1)[0].encode()
        else:
            identity = raw.split(bytes(1), 1)[0]
        monitor = identity.endswith(b'.monitor') or 'monitor of ' in name.casefold()
        if capture and monitor:
            continue
        key = hashlib.sha256(ctx.backend.encode() + b'/' + identity).hexdigest()
        result[key] = (name, device)
    return result


def device_options(key, capture):
    if not key:
        return DEVICE
    # A disappeared headset must never silently select a different microphone.
    found = devices(capture).get(key)
    if not found:
        raise RuntimeError('Device unavailable')
    return dict(DEVICE, device_id=found[1])


class Audio:
    """One output mixer per call. Only Unmute can open a recording device."""
    def __init__(self):
        self.output = self.input = None
        self.input_key = self.output_key = ""
        self.streams = {}
        self.controls = VoiceMix()
        self.owners = {}
        self.source = rtc.AudioSource(RATE, 1, queue_size_ms=100)
        self.track = rtc.LocalAudioTrack.create_audio_track('microphone', self.source)
        self.pump = None

    def mix(self):
        n = yield b''
        while True:
            mix = np.zeros(n, dtype=np.float32)
            for remote, buf in tuple(self.streams.items()):
                gain = self.controls.gains.get(self.owners.get(remote), 100) / 100
                pos = 0
                while buf and pos < n:
                    chunk = buf.popleft()
                    take = min(n-pos, len(chunk)//2)
                    mix[pos:pos+take] += np.frombuffer(chunk, dtype='<i2', count=take) * np.float32(gain)
                    if take*2 < len(chunk):
                        buf.appendleft(chunk[take*2:])
                    pos += take
            n = yield np.clip(mix, -32768, 32767).astype('<i2').tobytes()

    def open_output(self):
        if self.output:
            self.output.close()
            self.output = None
        for packets in self.streams.values():
            packets.clear()
        if not self.streams:
            return
        try:
            self.output = ma.PlaybackDevice(**device_options(self.output_key, False))
            gen = self.mix()
            next(gen)
            self.output.start(gen)
        except Exception:
            if self.output:
                self.output.close()
                self.output = None
            emit('output-error')

    async def route(self, settings):
        source, sink = settings.get('input', ''), settings.get('output', '')
        if source != self.input_key:
            await self.mute()
            self.input_key = source
            emit('muted', value=True)
        if sink != self.output_key or self.output is None:
            self.output_key = sink
            self.open_output()

    async def check_routes(self):
        if self.input and self.input_key:
            try:
                device_options(self.input_key, True)
            except Exception:
                await self.mute()
                emit('input-error')
        if self.output and self.output_key:
            try:
                device_options(self.output_key, False)
            except Exception:
                self.output.close()
                self.output = None
                emit('output-error')

    async def listen(self, remote, peer):
        stream = rtc.AudioStream(remote, sample_rate=RATE, num_channels=1, capacity=8)
        self.owners[remote] = peer
        packets = self.streams[remote] = deque(maxlen=12)
        try:
            if self.output is None:
                self.open_output()
            async for packet in stream:
                packets.append(bytes(packet.frame.data))
        finally:
            self.streams.pop(remote, None)
            self.owners.pop(remote, None)
            await stream.aclose()

    async def mute(self):
        self.track.mute()
        if self.input:
            self.input.close()
            self.input = None
        if self.pump:
            self.pump.cancel()
            await asyncio.gather(self.pump, return_exceptions=True)
            self.pump = None
        self.source.clear_queue()

    async def unmute(self):
        if self.input:
            return
        packets = deque(maxlen=6)

        def capture():
            while True:
                samples = yield
                packets.append(samples.tobytes())

        async def publish():
            buf = bytearray()
            try:
                while True:
                    if not packets:
                        await asyncio.sleep(.005)
                        continue
                    buf.extend(packets.popleft())
                    while len(buf) >= FRAMES*2:
                        pcm = buf[:FRAMES*2]
                        del buf[:FRAMES*2]
                        for frame in self.controls.capture(pcm):
                            await self.source.capture_frame(frame)
            except Exception:
                self.pump = None
                await self.mute()
                emit('input-error')

        self.input = ma.CaptureDevice(**device_options(self.input_key, True))
        gen = capture()
        next(gen)
        self.input.start(gen)
        self.track.unmute()
        self.pump = asyncio.create_task(publish())

    async def close(self):
        await self.mute()
        if self.output:
            self.output.close()
        await self.source.aclose()


async def call(grant, commands):
    room = rtc.Room()
    audio = Audio()
    audio.controls.configure(grant.pop("mix", {}))
    routing = grant.pop("audio", {})
    audio.input_key = routing.get("input", "")
    audio.output_key = routing.get("output", "")
    playing = {}
    mic = rtc.TrackSource.SOURCE_MICROPHONE

    active = set()

    def participants(*_):
        local = room.local_participant
        state = presence([local, *room.remote_participants.values()], active, mic,
                         local.identity, audio.input is None)
        emit('participants', count=max(1, len(state['people'])), **state)

    @room.on('active_speakers_changed')
    def speaking(peers):
        active.clear()
        active.update(peer.identity for peer in peers)
        participants()

    @room.on('reconnecting')
    def reconnecting(*_):
        active.clear()
        emit('reconnecting')

    @room.on('reconnected')
    def reconnected(*_):
        emit('reconnected')
        participants()

    def subscribe(pub, *_):
        if pub.source == mic and pub.kind == rtc.TrackKind.KIND_AUDIO:
            pub.set_subscribed(True)

    @room.on('track_subscribed')
    def start(remote, pub, _peer):
        if pub.source == mic and pub.sid not in playing:
            playing[pub.sid] = asyncio.create_task(audio.listen(remote, account(_peer.identity)))

    @room.on('track_unsubscribed')
    def stop(_track, pub, _peer):
        task = playing.pop(pub.sid, None)
        if task:
            task.cancel()

    room.on('track_published', subscribe)
    room.on('participant_connected', participants)
    room.on('participant_disconnected', participants)
    room.on('disconnected', lambda *_: commands.put_nowait({'op':'leave'}))
    room.on('track_muted', participants)
    room.on('track_unmuted', participants)
    options = rtc.RoomOptions(auto_subscribe=False, connect_timeout=15)
    if grant.get('e2ee_key'):
        options.encryption = rtc.E2EEOptions(key_provider_options=rtc.KeyProviderOptions(
            shared_key=grant['e2ee_key'].encode()))
    try:
        await room.connect(grant['endpoint'], grant['token'], options=options)
        grant.clear()
        for peer in room.remote_participants.values():
            for pub in peer.track_publications.values():
                subscribe(pub)
        await room.local_participant.publish_track(audio.track, rtc.TrackPublishOptions(source=mic))
        audio.track.mute()
        emit('connected')
        participants()
        while True:
            cmd = await asyncio.wait_for(commands.get(), 15)
            if cmd.get('op') == 'leave':
                break
            if cmd.get('op') == 'audio-settings':
                await audio.route(cmd)
                participants()
            if cmd.get('op') == 'ping':
                await audio.check_routes()
            if cmd.get('op') == 'voice-mix':
                audio.controls.configure(cmd)
            if cmd.get('op') == 'mute':
                try:
                    if cmd.get('value') is False:
                        await audio.unmute()
                    else:
                        await audio.mute()
                    emit('muted', value=audio.input is None)
                    participants()
                except Exception:
                    await audio.mute()
                    emit('input-error')
    finally:
        tasks = list(playing.values())
        for task in tasks:
            task.cancel()
        await asyncio.gather(*tasks, return_exceptions=True)
        await audio.close()
        await room.disconnect()


async def main():
    # Windows stdin pipes are not asyncio transports. A dedicated reader also
    # lets us shut down if the game exits without a final leave command.
    loop = asyncio.get_running_loop()
    commands = asyncio.Queue()

    def read():
        try:
            pending = bytearray()
            while chunk := os.read(0, 4096):
                pending.extend(chunk)
                if len(pending) > 65536:
                    return
                while b'\n' in pending:
                    line, _, pending = pending.partition(b'\n')
                    cmd = json.loads(line)
                    loop.call_soon_threadsafe(commands.put_nowait, cmd)
                    if cmd.get('op') == 'leave':
                        return
        finally:
            if not loop.is_closed():
                loop.call_soon_threadsafe(commands.put_nowait, {'op':'leave'})

    threading.Thread(target=read, daemon=True).start()
    grant = await asyncio.wait_for(commands.get(), 10)
    await call(grant, commands)
    gc.collect()
    emit('ended')


if __name__ == '__main__':
    try:
        if sys.argv[1:] == ['--devices']:
            emit('devices', **{key: {k: v[0] for k, v in devices(key == 'input').items()}
                               for key in ('input', 'output')})
        else:
            asyncio.run(main())
    except Exception:
        emit('failed')
        sys.exit(1)
