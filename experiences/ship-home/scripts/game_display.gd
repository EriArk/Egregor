# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Device preferences survive pilot changes and the transition into Ship Home.
var request_training:=false
signal changed
signal save_failed
const FILE:="user://display.cfg"
const AUTO_SCALE:=0
var OPTIONS:={
 "Controller layout":["Auto","PlayStation","Xbox","Switch"],
 "Display mode":["Fullscreen","Windowed"],
 "Render scale":[60,75,85,100,125],
 "Anti-aliasing":["Off","2× MSAA","4× MSAA","8× MSAA"],
 "Vertical sync":["Off","On","Mailbox"],
 "Shadows":["Off","Cabin","Full"],
 "Lighting":["Basic","Standard","Full"],
 "Scenery distance":["Near","Normal","Far"],
 "Adaptive resolution":["Off","30 fps","45 fps","60 fps"],
 "Performance meter":["Off","On"],
 "Advanced":[false,true],
 "Texture filtering":["Off","2×","4×","8×","16×"],
 "Ground cover":["Sparse","Normal","Dense"],
 "Particles":["Reduced","Normal","Full"],
 "Glow":[false,true],
 "Ambient occlusion":[false,true],
 "Reflections":[false,true]}
const QUALITY:=["Render scale","Anti-aliasing","Shadows","Lighting","Scenery distance","Texture filtering","Ground cover","Particles","Glow","Ambient occlusion","Reflections"]
const PREVIOUS_HIGH:=[100,"4× MSAA","Cabin","Full","Far","8×","Dense","Full",true,false,false]
const DESKTOP:={
 "Low":[75,"Off","Off","Basic","Near","2×","Sparse","Reduced",false,false,false],
 "Medium":[85,"2× MSAA","Cabin","Standard","Normal","4×","Normal","Normal",false,false,false],
 "High":[100,"4× MSAA","Full","Full","Far","8×","Dense","Full",true,true,false],
 "Ultra":[125,"8× MSAA","Full","Full","Far","16×","Dense","Full",true,true,true]}
const PORTABLE:={
 "Low":[AUTO_SCALE,"Off","Cabin","Standard","Normal","2×","Sparse","Reduced",false,false,false],
 "Medium":[100,"2× MSAA","Full","Full","Far","4×","Normal","Normal",false,false,false],
 "High":[100,"4× MSAA","Full","Full","Far","8×","Dense","Full",true,false,false]}
const DETAILS:="egregore_detail"
const SCENERY_SCALE:={"Near":.5,"Normal":.75,"Far":1.0}
var bindings
var handheld:=false
var recommended:="High"
var profiles:Dictionary
var values:Dictionary
var exterior:=false
var forward_plus:=false
var standalone:=bool(ProjectSettings.get_setting("application/egregore/desktop",false))
var compatibility:="--compatibility" in OS.get_cmdline_user_args()

static func hardware(model:String,armada:bool) -> String:
 var key:=model.to_lower().replace(" ","").replace("-","")
 if "flip2" in key:return "Low"
 if "odin3" in key:return "High"
 if "odin2" in key or armada:return "Medium"
 return ""

func detect() -> String:
 if OS.get_name()!="Linux":return ""
 var model:=""
 for path in ["/sys/firmware/devicetree/base/model","/proc/device-tree/model"]:
  var file:=FileAccess.open(path,FileAccess.READ)
  if file:
   model=file.get_buffer(256).get_string_from_utf8()
   if not model.is_empty():break
 var release:=FileAccess.open("/etc/os-release",FileAccess.READ)
 return hardware(model,release!=null and "armada" in release.get_as_text().to_lower())

func defaults() -> Dictionary:
 var result:={"Controller layout":values.get("Controller layout","Auto"),"Display mode":"Fullscreen","Vertical sync":"Mailbox" if handheld and recommended=="Low" else "On","Performance meter":"Off","Advanced":false,
  "Adaptive resolution":("30 fps" if recommended=="Low" else "60 fps") if handheld else "Off"}
 for i in QUALITY.size():result[QUALITY[i]]=profiles[recommended][i]
 return result

var ship:Node
var overlay:=CanvasLayer.new()
var meter:=Label.new()
var sample_camera:Camera3D
var sampled_at:=0
var frames:=0
var streak:=0
var percent:=100

func _ready() -> void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 if standalone:bindings=load("res://title/bindings.gd").new()
 var tier:=detect()
 handheld=tier!=""
 if handheld:OPTIONS["Render scale"].push_front(AUTO_SCALE)
 if compatibility:OPTIONS["Vertical sync"].erase("Mailbox")
 forward_plus=RenderingServer.get_current_rendering_method()=="forward_plus" and not compatibility
 recommended=tier if handheld else ("Low" if compatibility else "High")
 profiles=(PORTABLE if handheld else DESKTOP).duplicate(true)
 if not forward_plus:
  for profile in profiles.values():
   for feature in ["Ambient occlusion","Reflections"]:profile[QUALITY.find(feature)]=false
 values=defaults()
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
 elif config.load(FILE)==OK:
  for key in OPTIONS:
   var value=config.get_value("video",key,values[key])
   if key=="Vertical sync" and value is bool:value="On" if value else "Off"
   if value in OPTIONS[key]:values[key]=value
  # A saved stock High should still be High. Respect Advanced and custom mixes.
  if not handheld and not values.Advanced and _matches(PREVIOUS_HIGH):
   for i in QUALITY.size():values[QUALITY[i]]=profiles.High[i]
 apply()

func apply() -> void:
 var window:=get_window()
 var mode:=Window.MODE_FULLSCREEN if values["Display mode"]=="Fullscreen" else Window.MODE_WINDOWED
 if standalone and DisplayServer.get_name()!="headless":
  if window.mode!=mode:
   window.mode=mode
   if mode==Window.MODE_WINDOWED:
    var rect:=DisplayServer.screen_get_usable_rect(window.current_screen)
    window.size=Vector2i(Vector2(1280,720)*minf(1.0,minf(rect.size.x/1400.,rect.size.y/815.)))
    window.position=rect.position+(rect.size-window.size)/2
 if DisplayServer.get_name()!="headless":
  var sync:=DisplayServer.VSYNC_ENABLED
  if values["Vertical sync"]=="Off":sync=DisplayServer.VSYNC_DISABLED
  elif values["Vertical sync"]=="Mailbox":sync=DisplayServer.VSYNC_MAILBOX
  if DisplayServer.window_get_vsync_mode()!=sync:DisplayServer.window_set_vsync_mode(sync)
 window.msaa_3d=OPTIONS["Anti-aliasing"].find(values["Anti-aliasing"]) as Viewport.MSAA
 window.anisotropic_filtering_level=OPTIONS["Texture filtering"].find(values["Texture filtering"]) as Viewport.AnisotropicFiltering
 percent=75 if values["Render scale"]==AUTO_SCALE else int(values["Render scale"])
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

func pad_family(device:=-1)->String:
 var layout:String=values.get("Controller layout","Auto")
 if layout!="Auto":return {"PlayStation":"playstation","Xbox":"xbox","Switch":"nintendo"}[layout]
 if not standalone and shell_family!="":return shell_family
 var pads:=Input.get_connected_joypads()
 if not pads.has(device):
  if pads.is_empty():return "nintendo"
  device=pads[0]
 var key:=Input.get_joy_name(device).to_lower()
 for word in ["playstation","dualsense","dualshock","ps4","ps5"]:
  if word in key:return "playstation"
 if "switch" in key or "nintendo" in key or "joy-con" in key:return "nintendo"
 return "nintendo" if handheld and not "xbox" in key else "xbox"

var shell_family:=""
func south_accept(id:=-1)->bool:
 return pad_family(id) in ["playstation","xbox","steam"]

func _input(event:InputEvent) -> void:
 if standalone and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F11:
  var next:=values.duplicate()
  next["Display mode"]="Windowed" if values["Display mode"]=="Fullscreen" else "Fullscreen"
  save(next)
  get_viewport().set_input_as_handled()

func _matches(profile:Array) -> bool:
 for i in QUALITY.size():
  if values[QUALITY[i]]!=profile[i]:return false
 return true

func preset() -> String:
 for name in profiles:
  if _matches(profiles[name]):return name
 return "Custom"

func choose(name:String,reset:=false) -> bool:
 if not profiles.has(name):return false
 var next:=defaults() if reset else values.duplicate()
 if compatibility:next["Display mode"]="Windowed"
 for i in QUALITY.size():next[QUALITY[i]]=profiles[name][i]
 return save(next)

# Keep the exterior light off when the cabin encloses the camera. Its shadow
# map otherwise contains multiple copies of both decks, even from the helm.
func view_changed(outside:bool) -> void:
 if exterior!=outside:_reset_measurement()
 exterior=outside
 for node in get_tree().get_nodes_in_group("egregore_sun"):
  if node.has_meta(DETAILS):_detail(node)

const Presenter=preload("res://addons/avatar/avatar_presenter.gd")
const Story=preload("story_finish.gd")

func _track(node:Node) -> void:
 # The loader finishes glTF assembly on a worker. Apply only on the main
 # thread when the presenter enters play, the editor or a crew member's seat.
 if node is Presenter:
  if not node.has_meta(&"story_pilot"):
   Story.new().pilot(node)
   node.set_meta(&"story_pilot",true)
  return
 if node is Node3D and node.scene_file_path=="res://main.tscn":
  ship=node;exterior=false
 if node is Light3D or node is WorldEnvironment or node is MultiMeshInstance3D or (node is MeshInstance3D and (node.visibility_range_end>=60 or node.is_in_group("scenery_lod") or node.is_in_group("field_streams"))):
  _remember.call_deferred(weakref(node))

func _remember(ref:WeakRef) -> void:
 var node=ref.get_ref()
 if not is_instance_valid(node) or not node.is_inside_tree() or node.has_meta(DETAILS):return
 if node is MultiMeshInstance3D and is_instance_valid(ship) and (node.visibility_range_end>=60 or node.is_in_group("scenery_lod") or node.is_in_group("ground_cover")):
  ship.art.story.props(node)
 if node is Light3D:
  node.set_meta(DETAILS,[node.shadow_enabled,node.light_specular])
 elif node is WorldEnvironment:
  if not node.environment:return
  node.set_meta(DETAILS,[])
 elif node.is_in_group("field_streams"):
  node.set_meta(DETAILS,[])
 elif node.visibility_range_end>=60 or node.is_in_group("scenery_lod") or node.is_in_group("sky_particles") or node.is_in_group("ground_cover"):
  node.set_meta(DETAILS,[node.visibility_range_end,node.visibility_range_end_margin,node.visibility_range_begin,node.visibility_range_begin_margin])
 else:return
 node.add_to_group(DETAILS)
 _detail(node)

func scenery_scale() -> float:
 return SCENERY_SCALE[values["Scenery distance"]]

func _detail(node:Node) -> void:
 var original:Array=node.get_meta(DETAILS)
 if node is WorldEnvironment:
  var env:Environment=node.environment
  env.glow_enabled=values.Glow
  if node.is_in_group("egregore_vault"):
   env.sky.sky_material.set_shader_parameter("simple_field",values.Lighting=="Basic")
   if forward_plus and values["Ambient occlusion"]:
    env.ssao_radius=.48;env.ssao_intensity=2.3;env.ssao_power=1.53
    env.ssao_light_affect=.41;env.ssao_detail=.73;env.ssao_sharpness=.74
  if forward_plus:
   env.ssao_enabled=values["Ambient occlusion"]
   env.ssr_enabled=values.Reflections
 elif node.is_in_group("field_streams"):
  node.material_override.set_shader_parameter("simple_field",values.Lighting=="Basic")
 elif node is Light3D:
  var sun:=node.is_in_group("egregore_sun")
  node.shadow_enabled=(original[0] and values.Shadows!="Off") or (sun and exterior and values.Shadows=="Full")
  if sun and handheld:node.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
  node.light_specular=original[1]*{"Basic":0.0,"Standard":0.55,"Full":1.0}[values.Lighting]
 else:
  var factor:=scenery_scale()
  node.visibility_range_end=original[0]*factor
  node.visibility_range_end_margin=original[1]*factor
  node.visibility_range_begin=original[2]*factor
  node.visibility_range_begin_margin=original[3]*factor
  if node is MultiMeshInstance3D and node.multimesh:
   var density:=1.0
   if node.is_in_group("ground_cover"):density={"Sparse":.4,"Normal":.75,"Dense":1.0}[values["Ground cover"]]
   elif node.is_in_group("sky_particles"):density={"Reduced":.4,"Normal":.75,"Full":1.0}[values.Particles]
   else:return
   node.multimesh.visible_instance_count=-1 if density==1.0 else ceili(node.multimesh.instance_count*density)

# A time window spanning two cameras mixes the old cost with the first draw
# of the new view. Never resize the render targets from such a partial sample.
func _reset_measurement() -> void:
 sampled_at=0;frames=0;streak=0
 meter.hide()

# Only scale the 3D buffer. Never write the runtime adjustment to the user's ceiling.
func _process(_dt:float) -> void:
 if not is_instance_valid(ship) or not ship.cabin_ready or get_tree().paused or ship.transit_locked or not get_window().has_focus():
  _reset_measurement()
  return
 var camera:=get_window().get_camera_3d()
 if camera!=sample_camera:
  sample_camera=camera
  _reset_measurement()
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
 else:streak=0
 if values["Performance meter"]=="On":
  meter.text="%d fps    ·    %.1f ms    ·    3D %d%%"%[roundi(rate),1000./rate,percent]
  meter.show()

func _sample(rate:float) -> void:
 if values["Adaptive resolution"]=="Off":return
 var target:=int(values["Adaptive resolution"].get_slice(" ",0))
 if Engine.max_fps>0:target=mini(target,Engine.max_fps)
 # Flip starts at the measured cabin scale. Spend sustained headroom on
 # a sharper view on the bridge, without exceeding a manual scale setting.
 var auto_scale:bool=values["Render scale"]==AUTO_SCALE
 if auto_scale and rate>target*1.25:streak=maxi(0,streak)+3
 elif auto_scale and percent>=75 and rate<target*.95:streak=mini(0,streak)-2
 elif auto_scale and percent>=75:streak=0
 elif rate<target*.89:streak=mini(0,streak)-1
 elif rate>=target*.985:streak=maxi(0,streak)+1
 else:streak=0
 # Lower after two slow seconds. Recover gradually after six steady seconds.
 if streak>-2 and streak<6:return
 var step:=10 if auto_scale and (percent>=85 or streak>0 and rate>target*1.25) else 5
 var next:=clampi(percent+(-step if streak<0 else step),60,100 if auto_scale else int(values["Render scale"]))
 streak=0
 if next!=percent:
  percent=next
  get_window().scaling_3d_scale=percent*.01
