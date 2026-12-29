# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Camera-local presentation only. The SDK hand still owns activation, animation,
## cooldowns and networking. No second inventory, physics body or render target.
const Inlays=preload("tool_inlays.gd")
var trim:Inlays
var level:=0.
const GRIP=preload("tool_grip.gd")
var enabled:=false
var active:=false
var socket:=Vector3.INF
var shoulder:=Vector2.ZERO
var height:=1.15
var item:Resource
var model:Node3D
var hand:MeshInstance3D
var step:=0.
var raise:=0.
var kick:=0.
var sway:=Vector2.ZERO
var last_look:=Vector2.ZERO
var offset:=Vector3.ZERO

func configure(w):
 w.camera.add_child(self)
 hide()

func offset_camera(w):
 w.camera.h_offset=0. if active else shoulder.x
 w.camera.v_offset=0. if active else shoulder.y

func sync(w,dt:float):
 var work:=socket.is_finite()
 var live:bool=enabled and w.camera.current and (work or (w.can_explore() and not w.transfer.active))
 if live!=active:
  active=live
  w.arm.margin=0. if active else .2
  w.arm.spring_length=.001 if active else (.18 if w.decor_look else w.chase_distance)
  w.arm.position=Vector3.ZERO
  offset_camera(w)
  if active:
   w.camera.position=Vector3.ZERO
   height=w.AVATAR_EYE_HEIGHT
   last_look=Vector2(w.yaw,w.pitch);sway=Vector2.ZERO;raise=0.
  else:
   w.pitch=w.look_pitch(w.pitch)
   hide();kick=0.
  w.camera.reset_physics_interpolation()
 if not active:return
 # No head bone roll, camera shake or running bob. The hand absorbs motion.
 var goal:float=w.AVATAR_EYE_HEIGHT-(w.motor.standing_height-w.motor.crouch_height if w.motor.crouched else 0.)
 height=lerpf(height,goal,1.-exp(-dt*22.))
 var eye:Vector3=w.global_position+w.up_direction*height
 if w.school_suit:eye+=w.school_suit.eye_delta()
 if work:w.pivot.global_basis=Basis.looking_at(socket-eye,Vector3.UP)
 w.arm.global_position=eye
 update_hand(w,dt)

func change_item(w,next:Resource):
 if is_instance_valid(model):
  model.hide();model.queue_free()
 item=next;model=null;trim=null;raise=0.;kick=0.
 if not item or not item.model:return
 if not hand:
  hand=MeshInstance3D.new();hand.mesh=GRIP.glove();add_child(hand)
  hand.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 model=item.model.instantiate();add_child(model)
 trim=Inlays.new()
 trim.build(model,model.name)
 # All pieces are render-only. Keep the current scene's light mask.
 var layer:int=1 << 17 if w.camera.get_cull_mask_value(18) else 1
 hand.layers=layer
 for mesh:GeometryInstance3D in model.find_children("*","GeometryInstance3D",true,false):
  mesh.layers=layer
  mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 match item.action:
  &"cast":offset=Vector3(.27,-.232,-.435)
  &"scan":offset=Vector3(.242,-.193,-.429)
  &"attack":offset=Vector3(.253,-.202,-.447)
  &"repair":offset=Vector3(.299,-.221,-.486)
  _:offset=Vector3(.272,-.218,-.455)

func update_hand(w,dt:float):
 var gear=w.equipment
 var next:Resource=gear.presented_item
 if item!=next:change_item(w,next)
 if not model or w.parkour.mode!="" or w.gear_open or w.pad_overlay or (w.school_suit and w.school_suit.guided()):
  hide();raise=0.;return
 show()
 trim.level(level)
 var source:Node3D=gear.equipped_model()
 # The stone of the live wand owns colour, focus and discharge.
 if item.action==&"channel" and source and source.has_method("focus"):
  model.crystal.material_override=source.crystal.material_override
  model.crystal.transform=source.crystal.transform
 var look:=Vector2(w.yaw,w.pitch)
 var tilt:=(look-last_look).limit_length(.09)
 last_look=look
 sway=sway.lerp(tilt,1.-exp(-dt*14.))
 kick=move_toward(kick,0.,dt*5.5)
 var lowered:bool=w.motor.gait in ["slide","roll","bullet_jump"] or w.melee_time>0.
 raise=move_toward(raise,0. if lowered else 1.,dt*5.5)
 var travel:float=clampf(w.motor.actual_speed/5.,0.,1.) if w.is_on_floor() else 0.
 step=fposmod(step+dt*(7.+travel*5.),TAU)
 var swing:=Vector3(sin(step)*.009,cos(2.*step)*.007,0.)*travel
 swing+=Vector3(sway.x,-sway.y,0.)*.16
 var grip:=offset+swing+Vector3(0.,-.32*(1.-smoothstep(0.,1.,raise)),kick*.04)
 # Bring the socket into the same screen quadrant as FOV narrows. A short
 # camera-space rig stays inside the standing capsule, even at a wall.
 var zoom:=tan(deg_to_rad(float(w.camera.fov)*.5))/tan(deg_to_rad(34.))
 grip.x*=zoom;grip.y*=zoom
 hand.scale=Vector3.ONE*zoom
 hand.position=grip
 model.position=grip
 var tilt_x:float=-.67 if item.action==&"cast" else (-.47 if item.action==&"channel" else .15)
 model.rotation=Vector3(tilt_x+kick*.12,.21,-.11 if item.action==&"channel" else -.04)
 model.scale=hand.scale
 if item.action==&"cast":model.scale*=.74
 elif item.action==&"attack" and model.name=="Prism":model.scale*=.8
 scale=Vector3.ONE*(.183 if item.action==&"cast" else .285)

func emitter(fallback:Vector3)->Vector3:
 if not active or not visible or not is_instance_valid(model):return fallback
 match item.action:
  &"channel":return model.to_global(model.CORE)
  &"attack":return model.to_global(Vector3(0,.135,0) if model.name=="Prism" else Vector3(0,.074,-.187))
  &"repair":return model.to_global(Vector3(0,.098,-.242))
 return fallback
