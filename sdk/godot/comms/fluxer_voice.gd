# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Audio stays between this device and Fluxer's LiveKit endpoint. Standalone
## desktop builds ship the worker alongside their private interpreter.
signal event(value:Dictionary)
const BASE="res://addons/avatar/comms/"
const WORKER="/var/opt/traineros/integrations/fluxer-voice.py"
var proc:Dictionary={}
var _leaving:Dictionary={}
var _leave_until:=0
var buffer:=""
var heartbeat:=0.0
var server:=TCPServer.new()
var control:=TCPServer.new()
var socket:WebSocketPeer
var pending:StreamPeerTCP
var request:=""
var secret:=""
var confirmed:=false
var deadline:=0
var tab_url:=""
var control_port:=0
var expires:=0
var reply:=PackedByteArray()
var written:=0
var _launch:=Callable(OS,"shell_open")

func _python()->String:
 var base=OS.get_environment("XDG_DATA_HOME")
 if not base:base=OS.get_environment("HOME").path_join(".local/share")
 return base.path_join("traineros-voice/bin/python")

func _desktop()->bool:
 return OS.get_name() in ["Linux","Windows"] and Engine.get_architecture_name()=="x86_64" and OS.has_environment("EGREGORE_TITLE")

func _records()->String:
 return OS.get_executable_path().get_base_dir().path_join("records")

func _executable()->String:
 if _desktop():return _records().path_join("python.exe" if OS.get_name()=="Windows" else "python3")
 return _python()

func _script()->String:
 if _desktop():return _records().path_join("field_voice.py")
 if OS.get_name()=="Linux" and OS.has_environment("EGREGORE_TITLE"):
  var path=ProjectSettings.globalize_path("res://").path_join("../voice/fluxer-voice.py").simplify_path()
  if FileAccess.file_exists(path):return path
 return WORKER

func native()->bool:
 return (_desktop() or OS.get_name()=="Linux") and FileAccess.file_exists(_script()) and FileAccess.file_exists(_executable())

func has_mixer()->bool:
 # Older system installations have local-mute but no per-account gain.
 return native() and (_script()!=WORKER or FileAccess.file_exists(WORKER.get_base_dir()+"/voice_audio.py"))

func apply_mix(settings:Dictionary):
 if not native():return
 if has_mixer():write(settings)
 else:
  var silent=[]
  for id in settings.gains:
   if settings.gains[id]==0:silent.append(id)
  write({"op":"local-mute","accounts":silent})

func prepare():
 stop()
 if native():event.emit({"event":"ready"});return
 if _desktop():event.emit({"event":"missing-worker"});return
 if server.listen(0,"127.0.0.1")!=OK or control.listen(0,"127.0.0.1")!=OK:fail();return
 control_port=control.get_local_port()
 secret=Crypto.new().generate_random_bytes(32).hex_encode()
 tab_url="http://127.0.0.1:%d/"%server.get_local_port()
 if _launch.call(tab_url+"#"+secret)!=OK:fail()

func grant(d:Dictionary):
 var endpoint=str(d.get("endpoint",""))
 if not (endpoint.begins_with("wss://") or endpoint.begins_with("https://")) or "@" in endpoint or not d.get("token"):
  fail();return
 var data={"endpoint":endpoint,"token":d.token}
 if d.get("e2ee_key"):data.e2ee_key=d.e2ee_key
 if confirmed:
  data.op="grant";write(data);return
 if not native():fail();return
 if d.get("mix") is Dictionary:data.mix=d.mix
 if d.get("audio") is Dictionary:data.audio=d.audio
 _start_native(data)
 if data.has("mix") and not has_mixer():apply_mix(data.mix)

func _start_native(data:Dictionary):
 _close_pipe()
 proc=OS.execute_with_pipe(_executable(),["-I","-B",_script()] if _desktop() else [_script()],false)
 if not proc:fail();return
 write(data);heartbeat=3

func write(d:Dictionary):
 var text:=JSON.stringify(d)
 if proc:
  if not proc.stdio.store_buffer((text+"\n").to_utf8_buffer()):fail()
 elif socket and confirmed and socket.send_text(text)!=OK:fail()

func mic(value:bool):
 write({"op":"mute","value":value})

func fail():
 stop();event.emit({"event":"failed"})

static func _dispose(worker:Dictionary):
 worker.stdio.close()
 worker.stderr.close()
 worker.clear()

# Send the leave request so LiveKit removes the pilot immediately.
# Final events from the old worker must never reach the next call.
func _reap(force:=false):
 if not _leaving:return
 if OS.is_process_running(_leaving.pid):
  if not force and Time.get_ticks_msec()<_leave_until:return
  OS.kill(_leaving.pid)
 _dispose(_leaving)

func _close_pipe():
 buffer=""
 if not proc:return
 _reap(true)
 _leaving=proc;proc={}
 _leave_until=Time.get_ticks_msec()+1500
 if not OS.is_process_running(_leaving.pid):_dispose(_leaving)
 elif not _leaving.stdio.store_buffer('{"op":"leave"}\n'.to_utf8_buffer()):
  _reap(true)

func stop():
 _close_pipe()
 if socket:socket.close()
 if pending:pending.disconnect_from_host()
 server.stop();control.stop();pending=null;socket=null
 request="";reply=PackedByteArray();written=0;secret="";confirmed=false;tab_url=""

func _exit_tree():
 stop()
 _reap(true)

func _process(delta):
 _reap()
 if proc:
  if not OS.is_process_running(proc.pid):
   _dispose(proc);fail();return
  # Drain native diagnostics without forwarding them to chat, logs or peers.
  var errors:FileAccess=proc.stderr
  if errors.get_length()>0:errors.get_buffer(mini(16384,errors.get_length()))
  heartbeat-=delta
  if heartbeat<=0:heartbeat=3;write({"op":"ping"})
  if not proc:return
  var pipe:FileAccess=proc.stdio
  var available:=mini(16384,pipe.get_length())
  if available<=0:return
  buffer+=pipe.get_buffer(available).get_string_from_utf8()
  if buffer.length()>65536:fail();return
  while "\n" in buffer:
   var pos:=buffer.find("\n")
   var message=JSON.parse_string(buffer.left(pos));buffer=buffer.substr(pos+1)
   if message is Dictionary:event.emit(message)
  return
 if server.is_listening():serve()
 if control.is_listening() and not socket and control.is_connection_available():
  socket=WebSocketPeer.new()
  if socket.accept_stream(control.take_connection())!=OK:socket=null;return
  deadline=Time.get_ticks_msec()+5000
 if not socket:return
 socket.poll()
 if socket.get_ready_state()==WebSocketPeer.STATE_CLOSED or (not confirmed and Time.get_ticks_msec()>deadline):
  if confirmed:fail()
  else:socket=null
  return
 for i in mini(socket.get_available_packet_count(),20):
  var line:=socket.get_packet().get_string_from_utf8()
  if not confirmed:
   if line!=secret:socket.close();socket=null;return
   secret="";confirmed=true;control.stop();event.emit({"event":"ready"})
  else:
   var message=JSON.parse_string(line)
   if message is Dictionary:event.emit(message)
  if not socket:return

func serve():
 if not pending and server.is_connection_available():
  pending=server.take_connection();request="";expires=Time.get_ticks_msec()+4000;written=0;reply=PackedByteArray()
 if not pending:return
 pending.poll()
 if pending.get_status()!=StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec()>expires:
  pending=null;return
 if reply.size()>0:
  var result=pending.put_partial_data(reply.slice(written))
  written+=int(result[1])
  if result[0]!=OK or written>=reply.size():
   pending.disconnect_from_host();pending=null;reply=PackedByteArray()
  return
 var length:=pending.get_available_bytes()
 if length==0:return
 if length+request.length()>8192:pending=null;return
 request+=pending.get_data(length)[1].get_string_from_ascii()
 if not "\r\n\r\n" in request:return
 var path:=request.get_slice(" ",1)
 if not request.begins_with("GET ") or not ("\r\nhost: 127.0.0.1:%d\r\n"%server.get_local_port()) in request.to_lower():
  pending=null;return
 var payload:=PackedByteArray()
 var mime:="application/javascript"
 match path:
  "/":
   mime="text/html; charset=utf-8"
   payload=FileAccess.get_file_as_string(BASE+"voice.html").replace("@PORT@",str(control_port)).to_utf8_buffer()
  "/livekit.js","/worker.js":
   var file="livekit-umd.js.gz" if path=="/livekit.js" else "livekit-e2ee.worker.js.gz"
   payload=FileAccess.get_file_as_bytes(BASE+file).decompress_dynamic(2000000,FileAccess.COMPRESSION_GZIP)
  "/audio.js":payload=FileAccess.get_file_as_bytes(BASE+"audio.js")
 var response="HTTP/1.1 200 OK\r\nContent-Type: "+mime+"\r\nCache-Control: no-store\r\nConnection: close\r\nReferrer-Policy: no-referrer\r\nX-Frame-Options: DENY\r\nContent-Security-Policy: default-src 'self'; connect-src ws://127.0.0.1:%d wss: https:; media-src blob: 'self'; worker-src 'self' blob:; style-src 'unsafe-inline'; frame-ancestors 'none'\r\nContent-Length: %d\r\n\r\n"%[control_port,payload.size()]
 reply=response.to_ascii_buffer();reply.append_array(payload)
