# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Device preferences survive pilot changes and the transition into Ship Home.
signal changed
signal save_failed
const FILE:="user://display.cfg"
const OPTIONS:={
 "Display mode":["Fullscreen","Windowed"],
 "Render scale":[60,75,85,100,125],
 "Anti-aliasing":["Off","2× MSAA","4× MSAA","8× MSAA"],
 "Vertical sync":[false,true]}
const DEFAULTS:={"Display mode":"Fullscreen","Render scale":100,"Anti-aliasing":"4× MSAA","Vertical sync":true}
var values:=DEFAULTS.duplicate()

func _ready() -> void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 var config:=ConfigFile.new()
 if config.load(FILE)==OK:
  for key in OPTIONS:
   var value=config.get_value("video",key)
   if value in OPTIONS[key]:values[key]=value
 apply()

func apply() -> void:
 var window:=get_window()
 var mode:=Window.MODE_FULLSCREEN if values["Display mode"]=="Fullscreen" else Window.MODE_WINDOWED
 if DisplayServer.get_name()!="headless":
  if window.mode!=mode:
   window.mode=mode
   if mode==Window.MODE_WINDOWED:
    var rect:=DisplayServer.screen_get_usable_rect(window.current_screen)
    window.size=Vector2i(Vector2(1280,720)*minf(1.0,minf(rect.size.x/1400.,rect.size.y/815.)))
    window.position=rect.position+(rect.size-window.size)/2
  DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values["Vertical sync"] else DisplayServer.VSYNC_DISABLED)
 window.msaa_3d=OPTIONS["Anti-aliasing"].find(values["Anti-aliasing"]) as Viewport.MSAA
 window.scaling_3d_scale=values["Render scale"]*.01
 changed.emit()

func save(next:Dictionary) -> bool:
 var config:=ConfigFile.new()
 for key in OPTIONS:
  if not next.get(key) in OPTIONS[key]:return false
  config.set_value("video",key,next[key])
 if config.save(FILE+".tmp")!=OK or DirAccess.rename_absolute(FILE+".tmp",FILE)!=OK:
  save_failed.emit()
  return false
 values=next
 apply()
 return true

func _input(event:InputEvent) -> void:
 if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F11:
  var next:=values.duplicate()
  next["Display mode"]="Windowed" if values["Display mode"]=="Fullscreen" else "Fullscreen"
  save(next)
  get_viewport().set_input_as_handled()
