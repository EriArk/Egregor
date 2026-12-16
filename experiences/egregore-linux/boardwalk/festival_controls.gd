# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://market/plaza/scripts/festival_panel.gd"
## Egregore uses a travelling island. Project the pointer onto its own ring
## board, keeping the Crates round, ticket and prize handling unchanged.
const Activity=preload("res://scripts/activity_controls.gd")

func update_guidance() -> void:
 super()
 if not world.cue.touch and not world.cue.gamepad:
  info.text=info.text.replace("Arrow keys · Space to throw","Mouse / WASD · Click or Space to throw").replace("Aim with mouse · Click to play","Mouse / WASD · Click or Space to play")

func _round_active() -> bool:
 return visible and mode in ["gallery","rings"] and (training or wallet.playable())

func _process(delta:float) -> void:
 super(delta)
 if not _round_active():return
 var axis:=Activity.wasd()
 if axis.is_zero_approx():return
 if mode=="rings":ground.move_aim(axis,delta)
 else:ground.gallery.point(ground.gallery.aim+Vector2(axis.x,-axis.y)*delta*1.85)

func _aim_ring(at:Vector2) -> bool:
 var camera:Camera3D=world.service_camera
 var start:=camera.project_ray_origin(at)
 var ray:=camera.project_ray_normal(at)
 var board:Vector3=ground.board_point(Vector2.ZERO)+Vector3.UP*(ground.PEG_HEIGHT+.016)
 var origin:Vector3=ground.to_local(start)
 var direction:Vector3=ground.global_basis.inverse()*ray
 var impact=Plane(Vector3.UP,board.y).intersects_ray(origin,direction)
 if impact==null:return false
 var offset:Vector3=(impact-board)/ground.SCALE
 if absf(offset.x)>1.5 or absf(offset.z)>.95:return false
 if not ground.flying:
  ground.aim=Vector2(offset.x,offset.z).clamp(Vector2(-1.17,-.66),Vector2(1.17,.65))
  ground._update_cursor()
 return true

func _input(event:InputEvent) -> void:
 if _round_active():
  if event is InputEventKey and Activity.key(event) in [KEY_A,KEY_D,KEY_S,KEY_W]:
   get_viewport().set_input_as_handled();return
  if event is InputEventKey and Activity.key(event)==KEY_SPACE:
   if event.pressed and not event.echo:_play()
   get_viewport().set_input_as_handled();return
  if mode=="rings" and event is InputEventMouse and event.device!=InputEvent.DEVICE_ID_EMULATION and event.position.y<global_position.y:
   if (event is InputEventMouseMotion or Activity.mouse(event,MOUSE_BUTTON_LEFT)) and _aim_ring(event.position):
    if event is InputEventMouseButton:_play()
    get_viewport().set_input_as_handled();return
 super(event)
