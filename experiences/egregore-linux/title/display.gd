# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Device preferences survive pilot changes and the transition into Ship Home.
var request_training:=false
signal changed
signal save_failed
const FILE:="user://display.cfg"
const OPTIONS:={
 "Display mode":["Fullscreen","Windowed"],
 "Render scale":[60,75,85,100,125],
 "Anti-aliasing":["Off","2× MSAA","4× MSAA","8× MSAA"],
 "Vertical sync":[false,true],
 "Shadows":["Off","Cabin","Full"],
 "Lighting":["Basic","Standard","Full"],
 "Scenery distance":["Near","Normal","Far"],
 "Adaptive resolution":["Off","30 fps","45 fps","60 fps"],
 "Performance meter":["Off","On"]}
const DEFAULTS:={"Display mode":"Fullscreen","Render scale":100,"Anti-aliasing":"4× MSAA","Vertical sync":true,"Shadows":"Cabin","Lighting":"Full","Scenery distance":"Far","Adaptive resolution":"Off","Performance meter":"Off"}
var bindings:=preload("bindings.gd").new()
var values:=DEFAULTS.duplicate()
var compatibility:="--compatibility" in OS.get_cmdline_user_args()

var ship:Node
var overlay:=CanvasLayer.new()
var meter:=Label.new()
var sampled_at:=0
var frames:=0
var streak:=0
var percent:=100

func _ready() -> void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 overlay.layer=65
 add_child(overlay);overlay.add_child(meter)
 meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
 meter.position=Vector2(18,16)
 meter.add_theme_font_size_override("font_size",15)
 meter.add_theme_color_override("font_color",Color("91e5d5"))
 meter.add_theme_stylebox_override("normal",preload("res://addons/avatar/deck_ui.gd").frame(Color("071821d9"),Color("24515a"),10,4,7))
 meter.hide()
 get_tree().node_added.connect(_track)
 var config:=ConfigFile.new()
 if compatibility:
  values["Display mode"]="Windowed"
  for i in QUALITY.size():values[QUALITY[i]]=PROFILES.Low[i]
 elif config.load(FILE)==OK:
  for key in OPTIONS:
   var value=config.get_value("video",key,DEFAULTS[key])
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
 percent=values["Render scale"]
 window.scaling_3d_scale=percent*.01
 sampled_at=0;streak=0;meter.hide()
 set_process(values["Adaptive resolution"]!="Off" or values["Performance meter"]=="On")
 window.mesh_lod_threshold={"Near":3.0,"Normal":1.5,"Far":1.0}[values["Scenery distance"]]
 window.positional_shadow_atlas_size=0 if values.Shadows=="Off" else (4096 if values.Shadows=="Full" else 2048)
 for node in get_tree().get_nodes_in_group(DETAILS):_detail(node)
 changed.emit()

func save(next:Dictionary) -> bool:
 var config:=ConfigFile.new()
 for key in OPTIONS:
  if not next.get(key) in OPTIONS[key]:return false
  config.set_value("video",key,next[key])
 if not compatibility and (config.save(FILE+".tmp")!=OK or DirAccess.rename_absolute(FILE+".tmp",FILE)!=OK):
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

const PROFILES:={
 "Low":[75,"Off","Off","Basic","Near"],
 "Medium":[85,"2× MSAA","Cabin","Standard","Normal"],
 "High":[100,"4× MSAA","Cabin","Full","Far"],
 "Ultra":[125,"8× MSAA","Full","Full","Far"]}
const QUALITY:=["Render scale","Anti-aliasing","Shadows","Lighting","Scenery distance"]
const DETAILS:="egregore_detail"

func preset() -> String:
 for name in PROFILES:
  var match_all:=true
  for i in QUALITY.size():
   if values[QUALITY[i]]!=PROFILES[name][i]:match_all=false
  if match_all:return name
 return "Custom"

func choose(name:String,reset:=false) -> void:
 var next:=values.duplicate()
 if reset:
  next["Adaptive resolution"]="Off"
  next["Performance meter"]="Off"
 for i in QUALITY.size():next[QUALITY[i]]=PROFILES[name][i]
 save(next)

func _track(node:Node) -> void:
 if node is Node3D and node.scene_file_path=="res://main.tscn":ship=node
 # Authors set light and culling properties just after add_child().
 if node is Light3D or node is MultiMeshInstance3D or (node is MeshInstance3D and node.visibility_range_end>=60):
  _remember.call_deferred(weakref(node))

func _remember(ref:WeakRef) -> void:
 var node=ref.get_ref()
 if not is_instance_valid(node) or not node.is_inside_tree() or node.has_meta(DETAILS):return
 if node is Light3D:
  node.set_meta(DETAILS,[node.shadow_enabled,node.light_specular])
 elif node.visibility_range_end>=60:
  node.set_meta(DETAILS,[node.visibility_range_end,node.visibility_range_end_margin])
 else:return
 node.add_to_group(DETAILS)
 _detail(node)

func _detail(node:Node) -> void:
 var original:Array=node.get_meta(DETAILS)
 if node is Light3D:
  node.shadow_enabled=values.Shadows!="Off" and (original[0] or (values.Shadows=="Full" and node is DirectionalLight3D))
  node.light_specular=original[1]*{"Basic":0.0,"Standard":0.55,"Full":1.0}[values.Lighting]
  if node is OmniLight3D:node.omni_shadow_mode=OmniLight3D.SHADOW_DUAL_PARABOLOID if values.Lighting=="Basic" else OmniLight3D.SHADOW_CUBE
 else:
  var factor:float={"Near":.5,"Normal":.75,"Far":1.0}[values["Scenery distance"]]
  node.visibility_range_end=original[0]*factor
  node.visibility_range_end_margin=original[1]*factor

# Only scale the 3D buffer. Never write the runtime adjustment to the user's ceiling.
func _process(_dt:float) -> void:
 if not is_instance_valid(ship) or not ship.cabin_ready or get_tree().paused or ship.transit_locked or not get_window().has_focus():
  meter.hide();sampled_at=0;streak=0
  return
 var now:=Time.get_ticks_msec()
 if not sampled_at:
  sampled_at=now;frames=0
  return
 frames+=1
 var elapsed:=now-sampled_at
 if elapsed<1000:return
 var rate:=1000.0*frames/elapsed
 frames=0;sampled_at=now
 if elapsed<1600:_sample(rate)
 if values["Performance meter"]=="On":
  meter.text="%d fps    ·    %.1f ms    ·    3D %d%%"%[roundi(rate),1000./rate,percent]
  meter.show()

func _sample(rate:float) -> void:
 if values["Adaptive resolution"]=="Off":return
 var target:=int(values["Adaptive resolution"].get_slice(" ",0))
 if Engine.max_fps>0:target=mini(target,Engine.max_fps)
 if rate<target*.89:streak=mini(0,streak)-1
 elif rate>=target*.985:streak=maxi(0,streak)+1
 else:streak=0
 # Lower after two slow seconds. Recover gradually after six steady seconds.
 if streak>-2 and streak<6:return
 var next:=clampi(percent+(-5 if streak<0 else 5),60,values["Render scale"])
 streak=0
 if next!=percent:
  percent=next
  get_window().scaling_3d_scale=percent*.01
