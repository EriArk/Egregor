# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Read native device IDs in the same namespace used by the voice process.
## The list stays local. Enumeration never joins a room or starts a stream.
signal updated
var choices:={"input":{},"output":{}}
var _proc:={}
var _data:=PackedByteArray()
var _until:=0
var _kind:=""
var _next:={}

func scan(media):
 if _proc or not media.native():return
 _next={"input":{},"output":{}}
 if media._desktop():
  _start(media._executable(),["-I","-B",media._script(),"--devices"],"desktop")
 elif OS.get_name()=="Linux" and FileAccess.file_exists("/usr/bin/pactl"):
  _start("/usr/bin/pactl",["-f","json","list","sources"],"input")

func _start(program:String,args:Array,kind:String):
 _kind=kind;_until=Time.get_ticks_msec()+6000
 _proc=OS.execute_with_pipe(program,args,false)
 set_process(not _proc.is_empty())

func stop():
 if _proc:
  if OS.is_process_running(_proc.pid):OS.kill(_proc.pid)
  _proc.stdio.close();_proc.stderr.close();_proc={}
 _data.clear();set_process(false)

func _exit_tree():
 stop()

func _pulse(items:Array,kind:String)->Dictionary:
 var result:={}
 for device in items:
  if not device is Dictionary:continue
  var id=str(device.get("name",""))
  var name=str(device.get("description",id))
  if not id or id.begins_with("@"):continue
  if kind=="input" and (id.ends_with(".monitor") or name.to_lower().begins_with("monitor of ")):continue
  result[id]=name
 return result

func _process(_dt):
 if not _proc:set_process(false);return
 if Time.get_ticks_msec()>_until or _data.size()>1048576:stop();return
 var err:FileAccess=_proc.stderr
 if err.get_length():err.get_buffer(mini(err.get_length(),16384))
 var pipe:FileAccess=_proc.stdio
 var running=OS.is_process_running(_proc.pid)
 var available=pipe.get_length()
 if available:
  _data.append_array(pipe.get_buffer(mini(available,65536)))
  return
 if running:return
 var response=JSON.parse_string(_data.get_string_from_utf8()) if _data.size() else null
 stop()
 if _kind=="desktop":
  if not response is Dictionary or response.get("event")!="devices":return
  for key in _next:
   if not response.get(key) is Dictionary:return
   _next[key]=response[key]
 else:
  if response is Array:_next[_kind]=_pulse(response,_kind)
  if _kind=="input":
   _start("/usr/bin/pactl",["-f","json","list","sinks"],"output")
   return
 choices=_next
 updated.emit()
