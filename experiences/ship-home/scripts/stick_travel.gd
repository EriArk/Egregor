# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Physical travel is local to this installation, including when the captain changes account.
var file:String
const INNER:=0.18
const MIN_PERCENT:=30
var left:=100
var right:=100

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
 # get_vector already removes and rescales the circular inner dead zone.
 var v:=Input.get_vector(x_minus,x_plus,y_minus,y_plus,inner)
 return (v*((1.0-inner)/((right if is_right else left)*.01-inner))).limit_length()

func move_stick() -> Vector2:
 return read("walk_left","walk_right","walk_forward","walk_back",false)

func look_stick() -> Vector2:
 return read("look_left","look_right","look_up","look_down",true,.20)

static func physical(device:int,is_right:bool) -> float:
 var x:=JOY_AXIS_RIGHT_X if is_right else JOY_AXIS_LEFT_X
 var y:=JOY_AXIS_RIGHT_Y if is_right else JOY_AXIS_LEFT_Y
 return minf(1,Vector2(Input.get_joy_axis(device,x),Input.get_joy_axis(device,y)).length())
