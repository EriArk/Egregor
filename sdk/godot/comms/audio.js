// SPDX-License-Identifier: GPL-3.0-or-later
// The user session and contacts stay in the game. This tab only receives a
// per-room grant after the player enables audio. Never persist or log grants.
'use strict';
const proof = location.hash.substring(1);
history.replaceState(null, '', '/');
const go = document.querySelector('#go'), note = document.querySelector('#note');
const statusLine = document.querySelector('#status'), LK = window.LivekitClient;
let socket, room, audio, worker, busy = false;
function emit(event, fields = {}) {
  if (socket?.readyState === WebSocket.OPEN) socket.send(JSON.stringify({event, ...fields}));
}
function closeRoom() {
  const old = room;
  room = null;
  old?.disconnect();
  document.querySelectorAll('audio').forEach(el => el.remove());
  worker?.terminate();
  worker = null;
}
function end() {
  closeRoom();
  socket?.close();
  audio?.close().catch(() => {});
  go.hidden = true;
  statusLine.textContent = 'Voice line closed';
  note.textContent = 'Close this tab. To reconnect, start a new call in Egregore.';
}
async function join(grant) {
  closeRoom();
  const options = {webAudioMix: {audioContext: audio}};
  if (grant.e2ee_key) {
    const keyProvider = new LK.ExternalE2EEKeyProvider();
    await keyProvider.setKey(grant.e2ee_key);
    worker = new Worker('/worker.js');
    options.encryption = {keyProvider, worker};
  }
  if (socket.readyState !== WebSocket.OPEN) return end();
  const current = room = new LK.Room(options);
  const events = LK.RoomEvent;
  if (worker) await current.setE2EEEnabled(true);
  const count = () => emit('participants', {count: 1 + current.remoteParticipants.size});
  current.on(events.TrackSubscribed, track => {
    if (track.kind === LK.Track.Kind.Audio) document.body.appendChild(track.attach());
  });
  current.on(events.TrackUnsubscribed, track => track.detach().forEach(el => el.remove()));
  current.on(events.ParticipantConnected, count);
  current.on(events.ParticipantDisconnected, count);
  current.on(events.Reconnecting, () => emit('reconnecting'));
  current.on(events.Reconnected, () => emit('reconnected'));
  current.on(events.Disconnected, () => { if (current === room) end(); });
  await current.connect(grant.endpoint, grant.token, {autoSubscribe: false});
  if (current !== room) return current.disconnect();
  function subscribe(pub) {
    if (pub.kind === LK.Track.Kind.Audio && pub.source === LK.Track.Source.Microphone) pub.setSubscribed(true);
  }
  current.on(events.TrackPublished, subscribe);
  current.remoteParticipants.forEach(p => p.trackPublications.forEach(subscribe));
  await current.startAudio();
  statusLine.textContent = 'Connected • microphone off';
  emit('connected');
  count();
}
async function dispatch({data}) {
  const msg = JSON.parse(data);
  if (msg.op === 'grant') return join(msg);
  if (msg.op !== 'mute' || !room || busy) return;
  busy = true;
  const current = room;
  try {
    await current.localParticipant.setMicrophoneEnabled(!msg.value);
    if (room !== current) return current.disconnect();
    const value = !current.localParticipant.isMicrophoneEnabled;
    statusLine.textContent = value ? 'Connected • microphone off' : 'Connected • microphone on';
    emit('muted', {value});
  } catch {
    if (current.localParticipant.isMicrophoneEnabled) return end();
    emit('input-error');
  } finally { busy = false; }
}
go.onclick = async () => {
  if (socket || proof.length !== 64 || !LK) return end();
  go.hidden = true;
  LK.setLogLevel(LK.LogLevel.silent);
  audio = new AudioContext();
  await audio.resume();
  statusLine.textContent = 'Connecting • microphone off';
  socket = new WebSocket('ws://127.0.0.1:' + document.querySelector('main').dataset.port);
  socket.onopen = () => socket.send(proof);
  socket.onmessage = e => dispatch(e).catch(end);
  socket.onclose = end;
  go.textContent = 'End call';
  go.hidden = false;
  go.onclick = end;
};
addEventListener('pagehide', end);
