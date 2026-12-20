# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Share one instance across listeners on this machine. Text, profiles and
## audio never enter the party microphone, a room, the network or a file.
## Higher numbers interrupt lower ones. Always display the subtitle first.
signal voices_changed
enum Priority {BACKGROUND=-1, DIALOGUE=0, REQUESTED=1, RADIO=2, CREW=3, ALERT=4}
const CODES:=["ru","en","zh","es","pt","ja"]
const LIMIT:=6
const MAX_PCM:=2*1024*1024
const PROBE_MSEC:=8000
const SPEAK_MSEC:=6000
var _voices:={}
var _jobs:Array[Dictionary]=[]
var _current:={}
var _worker:={}
var _body:=PackedByteArray()
var _deadline:=0
var _player:Node
var _playing:={}
var _tree:SceneTree

# The application supplies a verified local endpoint. Never look for an
# executable in PATH, trust a command from a save, or start one on import.
func _worker_path()->String:return ""

func _attach()->bool:
 if not is_instance_valid(_tree):_tree=Engine.get_main_loop() as SceneTree
 if not _tree or not _tree.root.is_inside_tree():return false
 if not _tree.process_frame.is_connected(_tick):_tree.process_frame.connect(_tick)
 if not _tree.root.tree_exiting.is_connected(close):_tree.root.tree_exiting.connect(close,CONNECT_ONE_SHOT)
 return true

func probe()->void:
 if _worker:return
 var program:=_worker_path()
 if program.is_empty() or not _attach():return
 _worker=OS.execute_with_pipe(program,["--local-speech-v1"],false)
 if _worker:_deadline=Time.get_ticks_msec()+PROBE_MSEC

func languages()->Array[String]:
 var result:Array[String]=[]
 for code in CODES:
  if _voices.has(code):result.append(code)
 return result

func choices(code:String)->Array[Dictionary]:
 var result:Array[Dictionary]=[]
 if _voices.has(code):result.assign(_voices[code].duplicate(true))
 return result

func preview(code:String,id:String,text:String)->bool:
 return _queue(code,id,text,Priority.REQUESTED,true)

func say(code:String,id:String,text:String,priority:int=0)->bool:
 return _queue(code,id,text,priority,false)

# Clips supplied by the game follow the same ordering and cancellation
# as dynamic speech. No helper or file path is needed for these jobs.
func play_recording(code:String,id:String,text:String,clip:AudioStream,priority:=Priority.DIALOGUE,previewing:=false)->bool:
 if not clip or clip.get_length()<=0. or not _attach():return false
 return _queue(code,id,text,priority,previewing,clip)

func _queue(code:String,id:String,text:String,priority:int,previewing:bool,clip:AudioStream=null)->bool:
 if not clip and (not _voices.has(code) or not _voices[code].any(func(row):return row.id==id)):return false
 if text.length()>350 or priority<Priority.BACKGROUND or priority>Priority.ALERT:return false
 var line:=" ".join(text.split(" ",false)).strip_edges()
 if line.is_empty():return false
 var now:=Time.get_ticks_msec()
 var job:={"code":code,"id":id,"text":line,"priority":priority,"preview":previewing,"expires":now+SPEAK_MSEC}
 if clip:job.clip=clip
 # Keep FIFO order within a priority. Optional chatter must never trail
 # an urgent radio call, even if both arrived in the same frame.
 for queued in _jobs:
  if queued.expires>=now and queued.priority>priority:return false
 for prior in [_playing,_current]:
  if prior.is_empty() or prior.get("discard",false):continue
  if prior.priority>priority:return false
  if priority==prior.priority and not previewing and prior.id==id and prior.text==line:return false
  if priority>prior.priority or (previewing and prior.preview):prior.discard=true
 if _playing.get("discard",false):_stop_audio()
 for i in range(_jobs.size()-1,-1,-1):
  var queued:=_jobs[i]
  if queued.expires<now or queued.priority<priority or (previewing and queued.preview):
   _jobs.remove_at(i)
  elif queued.id==id and queued.text==line:return false
 if _jobs.size()>=LIMIT:return false
 _jobs.append(job)
 return true

func _stop_audio()->void:
 if is_instance_valid(_player):
  _player.stop();_player.stream=null
 _playing={}

func hush()->void:
 _jobs.clear()
 if _current:_current={"discard":true}
 _stop_audio()

func close()->void:
 hush()
 if is_instance_valid(_player):_player.queue_free();_player=null
 if is_instance_valid(_tree):
  if _tree.process_frame.is_connected(_tick):_tree.process_frame.disconnect(_tick)
  if _tree.root and _tree.root.tree_exiting.is_connected(close):_tree.root.tree_exiting.disconnect(close)
 _tree=null
 _dispose(_worker)
 _voices.clear();_current={};_body.clear();_deadline=0

static func _dispose(worker:Dictionary)->void:
 if not worker:return
 worker.stdio.close();worker.stderr.close()
 if OS.is_process_running(worker.pid):OS.kill(worker.pid)
 worker.clear()

func _notification(what:int)->void:
 if what==NOTIFICATION_PREDELETE:
  _dispose(_worker)
  if is_instance_valid(_player):_player.queue_free()

func _failed()->void:
 # Losing the synthesizer cannot cut off a local recording or make an
 # older synthesized reply play after an alert.
 _dispose(_worker);_voices.clear();_current={};_body.clear();_deadline=0
 for i in range(_jobs.size()-1,-1,-1):
  if not _jobs[i].has("clip"):_jobs.remove_at(i)
 if not _playing.has("clip"):_stop_audio()
 voices_changed.emit()

func _catalog(data:PackedByteArray)->void:
 var parser:=JSON.new()
 if parser.parse(data.get_string_from_utf8())!=OK:_failed();return
 var report=parser.data
 if not report is Dictionary or report.get("abi")!=1 or not report.get("voices") is Array:
  _failed();return
 for row in report.voices:
  if not row is Dictionary or row.get("code") not in CODES:continue
  if not row.get("id") is String or not row.get("name") is String:continue
  if row.id.is_empty() or row.id.length()>64 or row.name.is_empty() or row.name.length()>96:continue
  if not _voices.has(row.code):_voices[row.code]=[]
  _voices[row.code].append({"id":row.id,"name":row.name})
 if _voices.is_empty():_failed();return
 voices_changed.emit()

func _play(rate:int,data:PackedByteArray,job:Dictionary)->void:
 if job.get("discard",false) or job.expires<Time.get_ticks_msec():return
 if rate<8000 or rate>48000 or data.size()%2 or data.is_empty():return
 var wave:=AudioStreamWAV.new()
 wave.format=AudioStreamWAV.FORMAT_16_BITS;wave.mix_rate=rate;wave.data=data
 _output(wave,job)

func _new_player()->Node:
 var player:=AudioStreamPlayer.new()
 if AudioServer.get_bus_index("Effects")>=0:player.bus=&"Effects"
 _tree.root.add_child(player)
 return player

func _output(stream:AudioStream,job:Dictionary)->void:
 if not is_instance_valid(_player):_player=_new_player()
 _playing=job;_player.stream=stream;_player.play()

func _poll_worker(now:int)->void:
 if not OS.is_process_running(_worker.pid):
  _worker.stdio.close();_worker.stderr.close();_worker={}
  _failed();return
 if _deadline>0 and now>_deadline:
  _failed();return
 var errors:FileAccess=_worker.stderr
 if errors.get_length()>0:errors.get_buffer(mini(errors.get_length(),16384))
 var pipe:FileAccess=_worker.stdio
 # Single outstanding request. One bounded chunk per frame, even when a
 # backend dies, produces no sound or has not finished a frame yet.
 var available:=mini(65536,pipe.get_length())
 if available>0:_body.append_array(pipe.get_buffer(available))
 if _body.size()>=8:
  var size:=_body.decode_u32(0)
  var rate:=_body.decode_u32(4)
  if size>(16384 if _voices.is_empty() else MAX_PCM) or _body.size()>size+8:
   _failed();return
  if _body.size()<size+8:return
  var data:=_body.slice(8)
  _body.clear();_deadline=0
  if _voices.is_empty():
   if rate==0:_catalog(data)
   else:_failed()
   return
  if _current.is_empty():_failed();return
  _play(rate,data,_current);_current={}

func _tick()->void:
 if not is_instance_valid(_tree):return
 if _tree.paused or (DisplayServer.get_name()!="headless" and not _tree.root.has_focus()):hush()
 var now:=Time.get_ticks_msec()
 if _worker:_poll_worker(now)
 if _current or not is_instance_valid(_tree):return
 if _playing:
  if is_instance_valid(_player) and _player.playing:return
  _stop_audio()
 while _jobs:
  var job:Dictionary=_jobs.pop_front()
  if job.expires<now:continue
  if job.has("clip"):
   _output(job.clip,job);return
  if not _worker or _voices.is_empty():continue
  var pipe:FileAccess=_worker.stdio
  var request:={"code":job.code,"id":job.id,"text":job.text}
  if not pipe.store_buffer((JSON.stringify(request)+"\n").to_utf8_buffer()):
   _failed();return
  _current=job;_deadline=now+SPEAK_MSEC
  return
 if not _worker and _tree.process_frame.is_connected(_tick):_tree.process_frame.disconnect(_tick)
