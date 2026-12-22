# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/comms/voice_queue.gd"
## Local recordings and optional opt-in synthesis share the SDK queue.
## A private profile only remembers a voice ID, never a path or a clip.
const KIT:="fox:onboard"
const ROOT:="res://assets/audio/fox-voice/"
var deck
var indexed:=false
var clips:={}
var pan:=0.

func prepare(source):
 deck=source
 if indexed:return
 indexed=true
 if not FileAccess.file_exists(ROOT+"index.json"):return
 var rows=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"index.json"))
 if not rows is Dictionary:return
 for code in ["en","ru"]:
  var lines:Variant=rows.get(code)
  if not lines is Dictionary:continue
  var local:={}
  for key in lines:
   var clip=lines[key]
   if not clip is String or clip.get_base_dir()!=code or clip.get_extension()!="ogg":continue
   if not ResourceLoader.exists(ROOT+clip):continue
   local[key]=ROOT+clip
  if local.values().has(ROOT+code+"/preview.ogg"):clips[code]=local

func resume(id:String):
 if not id.is_empty() and id!=KIT:probe()

func languages()->Array[String]:
 var result:=super.languages()
 for code in clips:
  if code not in result:result.append(code)
 for i in result.size():
  if result[i]=="zh":result[i]="zh_Hans"
  elif result[i]=="pt":result[i]="pt_BR"
 return result

static func _speech_code(code:String)->String:
 if code=="zh_Hans":return "zh"
 if code=="pt_BR":return "pt"
 return code

func choices(code:String)->Array[Dictionary]:
 var available:=super.choices(_speech_code(code))
 if clips.has(code):available.push_front({"id":KIT,"name":"Little fox"})
 return available

func preview(code:String,id:String,text:String)->bool:
 if id==KIT:return recording(code,text,Priority.REQUESTED,true)
 return super.preview(_speech_code(code),id,text)

func say(code:String,id:String,text:String,priority:int=0)->bool:
 if id==KIT:return recording(code,text,priority,false)
 return super.say(_speech_code(code),id,text,priority)

func recording(code:String,text:String,priority:int,sample:bool)->bool:
 # Exact catalogue matches only. A new placeholder, a changed fact or a
 # missing recording leaves the current subtitle on screen.
 var path:String=clips.get(code,{}).get(text,"")
 if path.is_empty() or not ResourceLoader.exists(path):return false
 var clip:=load(path) as AudioStreamOggVorbis
 return play_recording(code,KIT,text,clip,priority,sample)

func busy()->bool:
 return not _playing.is_empty() and is_instance_valid(_player) and _player.playing

func _new_player()->Node:
 if not is_instance_valid(deck):return super._new_player()
 var sound=deck.ship.sound
 var player:AudioStreamPlayer3D=sound.spatial.emitter(sound,null)
 player.bus=&"Effects";player.volume_db=-3.
 return player

func _place(initial:bool):
 if not _player is AudioStreamPlayer3D or not is_instance_valid(deck):return
 var home=deck.ship
 var listener:Vector3=home.sound.spatial.ears.global_position
 var at:=listener+Vector3.UP*.1
 var spatial:=.0
 if not _playing.get("preview",false) and deck.memory.visible() and is_instance_valid(deck.fox) and deck.fox.visible:
  at=deck.fox.global_position+Vector3.UP*.24
  if home.outside or (at.y<0.)==(listener.y<0.):
   spatial=1.-smoothstep(1.8,4.2,listener.distance_to(at))
 # Pan one existing source back to the centre when the pilot gets far
 # away or changes decks. Playback position and volume stay continuous.
 pan=spatial if initial else move_toward(pan,spatial,deck.get_process_delta_time()*3.8)
 _player.global_position=at;_player.panning_strength=.65*pan

func _output(stream:AudioStream,job:Dictionary)->void:
 super._output(stream,job)
 _place(true)

func _tick()->void:
 super._tick()
 if _playing:_place(false)

func _worker_path()->String:
 if OS.get_name()!="Linux" or not ProjectSettings.get_setting("application/egregore/desktop",false):return ""
 var parent:=OS.get_environment("EGREGORE_SPEECH_V1")
 if not parent.is_valid_int() or str(parent.to_int())!=parent or parent.to_int()<=1:return ""
 var stat:=FileAccess.open("/proc/self/stat",FileAccess.READ)
 if not stat:return ""
 var fields:=stat.get_line().rsplit(") ",true,1)
 if fields.size()!=2 or fields[1].get_slice(" ",1)!=parent:return ""
 var proc:=DirAccess.open("/proc/"+parent)
 if not proc:return ""
 var host:=proc.read_link("exe")
 var root:=host.get_base_dir()
 if not host.is_absolute_path() or host!=root.path_join("egregore"):return ""
 if ProjectSettings.globalize_path("res://project.godot").simplify_path()!=root.path_join("game/project.godot"):return ""
 var bundle:=DirAccess.open(root)
 if not bundle:return ""
 var engine:=root.path_join("godot")
 if bundle.is_link("godot"):
  # Armada shares its existing runtime across revisions of the game.
  engine=bundle.read_link("godot")
  var versions:=OS.get_environment("HOME").path_join(".local/share/octofox/runtimes")
  var runtime:=engine.get_base_dir()
  if not engine.is_absolute_path() or runtime.get_base_dir()!=versions or not runtime.get_file().begins_with("godot-") or engine.get_file()!="godot":return ""
 if OS.get_executable_path()!=engine:return ""
 return "/proc/"+parent+"/exe"
