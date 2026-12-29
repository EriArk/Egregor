# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const OPTIONS={
 "Flight mode":["Assisted","Simulation"],
 "Landing assist":[false,true],
 "Look sensitivity":[0.65,1.0,1.35,1.7],
 "Invert look Y":[false,true],
 "Camera distance":[1.7,2.1,2.6,3.0],
 "Frame limit":[30,45,60],
 "Game volume":[0,10,25,40,50,60,75,90,100],
 "Full flight hints":[false,true],
 "Field brightness":[65,100,130],
 "Nearby field fibres":[false,true],
 "Effect intensity":[35,65,100],
 "World":preload("res://addons/avatar/world_session.gd").MODES,
 "Music":[0,10,25,40,50,60,75,90,100],
 "Ambience":[0,10,25,40,50,60,75,90,100],
 "Effects":[0,10,25,40,50,60,75,90,100],
 "On-foot view":["Third person","First person"],
 "Character voices":[0,10,25,40,50,60,75,90,100],
 "Dialogue speed":["Slow","Normal","Fast","Instant"],
 "Menu pointer":["Auto","Focus","Pointer"],
 "Pointer speed":[0.5,0.75,1.0,1.25,1.5,2.0],
 "Pointer deadzone":[0.10,0.15,0.20,0.25,0.30,0.35]}
const DEFAULTS=["Assisted",true,1.0,false,2.1,60,100,false,100,true,100,"Public",75,90,90,"Third person",90,"Normal","Auto",1.0,0.20]
var values:Dictionary={}
var path:=""

func load_for(ship) -> void:
 read(ship.store.owner.sha256_text())
 apply(ship)

# Only a hash of the SDK profile id is needed on the launch screen.
func read(owner_hash:String) -> void:
 path="user://preferences-"+owner_hash+".cfg"
 values.clear()
 var config:=ConfigFile.new()
 if FileAccess.file_exists(path):config.load(path)
 for key in OPTIONS:
  var fallback=DEFAULTS[OPTIONS.keys().find(key)]
  var value=config.get_value("ship",key,fallback)
  values[key]=value if value in choices(key) else fallback

func change(ship,key:String,step:int) -> Error:
 var options:Array=choices(key)
 var current=ship.flight.assisted if key=="Landing assist" else values[key]
 var next:=values.duplicate()
 next[key]=options[posmod(options.find(current)+step,options.size())]
 # The cockpit also offers landing assist; preserve that choice on other edits.
 if key!="Landing assist":next["Landing assist"]=ship.flight.assisted
 var error:=save(next)
 if error==OK:apply(ship)
 return error

static func choices(key:String) -> Array:
 if key=="Frame limit" and (OS.has_feature("x86_64") or ProjectSettings.get_setting("application/egregore/desktop",false)):
  return [30,45,60,90,120,144,165,240]
 return OPTIONS[key]

func save(next:Dictionary) -> Error:
 if path.is_empty():return ERR_UNCONFIGURED
 for field in OPTIONS:
  if not next.get(field) in choices(field):return ERR_INVALID_PARAMETER
 var config:=ConfigFile.new()
 for field in next:config.set_value("ship",field,next[field])
 var error:=config.save(path+".tmp")
 if error==OK:error=DirAccess.rename_absolute(path+".tmp",path)
 if error==OK:values=next
 return error

func apply(ship) -> void:
 ship.instruments.full_guide=values["Full flight hints"]
 ship.instruments.effect_gain=values["Effect intensity"]/100.0
 ship.flight.field_drift.visible=values["Nearby field fibres"]
 ship.art.field_streams.visible=values["Nearby field fibres"]
 var sky:ShaderMaterial=ship.art.sky_environment.sky.sky_material
 ship.flight.shafts.field_gain=values["Field brightness"]/100.0
 ship.flight.shafts.flight_gain=ship.instruments.effect_gain
 sky.set_shader_parameter("field_intensity",ship.flight.shafts.field_gain)
 ship.art.field_streams.ink.set_shader_parameter("field_intensity",ship.flight.shafts.field_gain)
 ship.flight.passage.ink.set_shader_parameter("transit_intensity",ship.instruments.effect_gain)
 var simple:bool=values["Flight mode"]=="Assisted"
 if simple!=ship.flight.guidance.simple:
  ship.flight.guidance.simple=simple
  ship.flight.avionics.reset_allocation()
  ship._reset_helm_input()
 ship.flight.assisted=values["Landing assist"]
 ship.walker.look_sensitivity=values["Look sensitivity"]
 ship.walker.look_y_sign=-1.0 if values["Invert look Y"] else 1.0
 ship.walker.sight.enabled=values["On-foot view"]=="First person"
 ship.walker.update_camera_distance(values["Camera distance"])
 if not ship.suspended_for_focus:Engine.max_fps=values["Frame limit"]
 ship.sound.configure(values)

func display(ship,key:String) -> String:
 return describe(key,ship.flight.assisted if key=="Landing assist" else values[key])

static func describe(key:String,v:Variant) -> String:
 match key:
  "World","Flight mode","On-foot view","Dialogue speed","Menu pointer":return str(v)
  "Landing assist","Invert look Y","Nearby field fibres","Full flight hints":return "On" if v else "Off"
  "Look sensitivity","Pointer speed","Pointer deadzone":return "%d%%"%roundi(v*100)
  "Camera distance":return "%.1f m"%v
  "Frame limit":return "%d fps"%v
  _:return "%d%%"%v
