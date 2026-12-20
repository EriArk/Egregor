# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The game is paused. Pose the current instance in its own visibility
## layer and restore its exact transform on exit. Never change her order.
const T=preload("companion_memory.gd")
enum { AS_IS, PORTRAIT, HIDDEN }
var mode:=AS_IS
var subject:Node3D
var previous:Transform3D
var owner:=""
var rail:=false
var button:Button

func enter(ship):
 var link=ship.companion
 if not link.started or not link.memory.visible() or not link.memory.option_for("met"):return
 if not link.fox or not link.fox.visible or link.panel.visible:return
 if ship.outside:
  if not link.shore.assigned or not link.shore.available(ship):return
 elif not link.facts.private_deck():return
 subject=link.fox;owner=ship.profile
 previous=subject.global_transform;rail=link.rail.visible
 mode=AS_IS

func valid(ship)->bool:
 return is_instance_valid(subject) and owner==ship.profile and subject==ship.companion.fox and ship.companion.memory.visible()

func restore(ship):
 if not valid(ship):return
 subject.global_transform=previous
 subject.visible=true;subject.reset_physics_interpolation()
 var fox=ship.companion.fox
 fox.face.pose(fox.clock,fox.rest,fox.cursor,fox.awake,fox.pulse,fox.happy)
 if not fox.lit:fox.face.glow.emission_energy_multiplier=0.
 ship.companion.rail.visible=rail
 mode=AS_IS

func leave(ship):
 if mode!=AS_IS:restore(ship)
 mode=AS_IS;button=null;subject=null;owner=""

func action(ship)->String:
 if mode==HIDDEN:return T.t("Return fox to original spot")
 if mode==PORTRAIT or ship.walker.seated or ship.riding:return T.t("Hide fox")
 return T.t("Call fox into frame")

func cycle(menu):
 var ship=menu.ship
 if not valid(ship) or not is_instance_valid(button) or menu.photo.rendering or menu.page!="photo":return
 var lens:Camera3D=menu.photo.camera
 if not is_instance_valid(lens):return
 if mode==HIDDEN:restore(ship)
 elif mode==PORTRAIT or ship.walker.seated or ship.riding:
  subject.hide();ship.companion.rail.hide()
  mode=HIDDEN
 else:
  var place:=frame_position(ship,lens)
  if place.is_finite():
   subject.global_position=place
   subject.rotation=Vector3(.0,atan2(lens.global_position.x-place.x,lens.global_position.z-place.z),.0)
   subject.reset_physics_interpolation()
   # A portrait may be called from a sleeping pose. Open her eyes for the
   # shutter, leaving gait, contacts, clocks and real sleep state untouched.
   var fox=ship.companion.fox
   fox.face.pose(.0,.0,Vector2(.02,.18),.8,false,.0)
   if not fox.lit:fox.face.glow.emission_energy_multiplier=0.
   mode=PORTRAIT
  else:
   # Hiding still works against a wall or when the pilot is out of frame.
   subject.hide();mode=HIDDEN
   menu.footer(T.t("No room next to the pilot. Fox hidden."))
 button.text=action(ship)
 menu.layout_card.call_deferred()

func frame_position(ship,lens:Camera3D)->Vector3:
 var foot:Vector3=ship.walker.global_position
 var high:=foot+Vector3.UP*1.04
 var right:=lens.global_basis.x
 right.y=0.;right=right.normalized()
 var link=ship.companion
 for turn in [.0,.61,-.61,PI,PI+.61,PI-.61]:
  var p:=high+right.rotated(Vector3.UP,turn)*.82
  var head:=p+Vector3.UP*.2
  if lens.global_position.distance_squared_to(head)<.54 or not lens.is_position_in_frustum(head):continue
  if ship.outside:
   if not link.shore.can_fly(high,p) or not link.shore.clear_between(lens.global_position,head):continue
  else:
   if not link.travel.free_space(high,p) or not link.travel.free_space(lens.global_position-Vector3.UP*.218,p):continue
  return p
 return Vector3.INF
