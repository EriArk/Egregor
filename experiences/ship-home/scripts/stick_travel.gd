# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Physical travel is local to this installation, including when the captain changes account.
var file:String
const INNER:=0.18
const MIN_PERCENT:=30
var left:=100
var right:=100
var last_left:=Vector2.ZERO
var last_left_at:=-1000000
var last_device:=-1

func clear_history() -> void:
 last_left=Vector2.ZERO
 last_left_at=-1000000
 last_device=-1

func stable_left(raw:Vector2,device:int,previous_present:bool,now:int) -> Vector2:
 # An isolated neutral report on a held stick can last one physics tick.
 # Deceleration through intermediate values, turns and unplugging remain immediate.
 if previous_present and raw.length_squared()<=INNER*INNER and now-last_left_at<=24000:
  return last_left
 last_left=raw
 if raw.length()>=maxf(.25,left*.007):
  last_left_at=now;last_device=device
 else:
  last_left_at=-1000000;last_device=-1
 return raw

func _init(path:="user://stick-travel.cfg") -> void:
 file=path
 var config:=ConfigFile.new()
 if config.load(file)==OK:
  left=percent(config.get_value("range","left",100))
  right=percent(config.get_value("range","right",100))

func percent(value:Variant) -> int:
 return clampi(value,MIN_PERCENT,100) if value is int else 100

func set_travel(is_right:bool,value:int) -> Error:
 value=percent(value)
 var config:=ConfigFile.new()
 config.set_value("range","left",left if is_right else value)
 config.set_value("range","right",value if is_right else right)
 var error:=config.save(file+".tmp")
 if error==OK:error=DirAccess.rename_absolute(file+".tmp",file)
 if error==OK:
  if is_right:right=value
  else:left=value
 return error

func read(x_minus:StringName,x_plus:StringName,y_minus:StringName,y_plus:StringName,is_right:bool,inner:=INNER) -> Vector2:
 # Keep X and Y from the same physical pad. An idle virtual controller
 # must never release an axis held on the handheld's built-in controller.
 var devices:=Input.get_connected_joypads()
 var raw:=Vector2.ZERO
 if devices.is_empty():
  raw=Input.get_vector(x_minus,x_plus,y_minus,y_plus,0.0)
 else:
  var source:=-1
  for device in devices:
   var v:=axes(device,is_right)
   if v.length_squared()>raw.length_squared():raw=v;source=device
  if not is_right:raw=stable_left(raw,source,last_device in devices,Time.get_ticks_usec())
  if y_minus in [&"pilot_down",&"look_down"]:raw.y=-raw.y
  if x_minus==&"walk_left":
   var keys:=Input.get_vector("walk_key_left","walk_key_right","walk_key_forward","walk_key_back",0.0)
   if not keys.is_zero_approx():return keys
 return calibrate(raw,is_right,inner)

func calibrate(raw:Vector2,is_right:bool,inner:float) -> Vector2:
 var full:=float(right if is_right else left)/100.0
 return raw.normalized()*clampf((raw.length()-inner)/(full-inner),0.0,1.0)

func move_stick() -> Vector2:
 return read("walk_left","walk_right","walk_forward","walk_back",false)

func look_stick() -> Vector2:
 return read("look_left","look_right","look_up","look_down",true,.20)

static func axes(device:int,is_right:bool) -> Vector2:
 var x:=JOY_AXIS_RIGHT_X if is_right else JOY_AXIS_LEFT_X
 var y:=JOY_AXIS_RIGHT_Y if is_right else JOY_AXIS_LEFT_Y
 return Vector2(Input.get_joy_axis(device,x),Input.get_joy_axis(device,y))

static func physical(device:int,is_right:bool) -> float:
 return minf(1,axes(device,is_right).length())
