# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Sweep the two hulls in relative space. Include the braking distance and
## a little room for the pilot. A high cargo cradle never closes pad 01.
const SCALE:=Vector3(1./14.,1./6.,1./14.)
const HORIZON:=.82
const BRAKE:=48.
var waiting:=false
var delay:=0.
var aim:=Vector3.ZERO

func clear()->void:
 waiting=false;delay=0.

static func occupied(f,pad:Vector3)->bool:
 for id in f.traffic.tracks:
  var d:Vector3=f.traffic.contact_position(id)-pad
  if d.y>=-5. and d.y<13. and d.x*d.x+d.z*d.z<13.*13.:return true
 return false

static func _overlap(origin:Vector3,travel:Vector3,other:Vector3,end:Vector3)->bool:
 var gap:=(other-origin)*SCALE
 var motion:=(end-other-travel)*SCALE
 if gap.dot(motion)>0.:return false
 var t:=clampf(-gap.dot(motion)/maxf(.000001,motion.length_squared()),0.,1.)
 return (gap+motion*t).length_squared()<1.

func _crossing(f,travel:Vector3)->bool:
 var a=f.avionics
 for id in f.traffic.tracks:
  var p:Vector3=f.traffic.contact_position(id)
  var row:Dictionary=f.traffic.tracks[id]
  var speed:float=row.from.distance_to(row.end)/maxf(.01,row.duration)
  if _overlap(f.location,travel,p,p.move_toward(row.end,speed*HORIZON)):return true
 for id in a.bodies:
  if not (a.Director.FLEET.has(id) or id in a.Director.RESPONDERS) or not a.bodies[id].visible:continue
  var p:Vector3=a.bodies[id].position
  if p.distance_squared_to(f.location)>150.*150.:continue
  if _overlap(f.location,travel,p,a.position_of(id,a.orbit_time+HORIZON)):return true
 return false

func _advance(pad,f)->Vector3:
 if pad.stage==pad.RISE:return Vector3.UP*maxf(0.,pad.height-f.location.y)
 if pad.stage==pad.CROSS:return (pad.goal-f.location).slide(Vector3.UP)
 return pad.goal-f.location

func yield_to_traffic(pad,f,dt:float)->bool:
 var step:Vector3=f.velocity*HORIZON
 # While stopped, continue looking along the original course. Do not
 # oscillate between braking and accelerating against a stationary ship.
 if waiting:step=aim
 elif step.length_squared()<1.:step=_advance(pad,f).limit_length(8.)
 if _crossing(f,step):
  if not waiting:
   aim=step;waiting=true
   pad.call_port(f,pad.site,"obstacle")
  delay=.45
 elif not waiting:return false
 else:delay=maxf(0.,delay-dt)
 f.velocity=f.velocity.move_toward(Vector3.ZERO,dt*BRAKE)
 var next:Vector3=pad.offset+f.velocity*dt
 if f.hits_island(pad.goal+next) or f.hits_structure(f.location,pad.goal+next):
  f.velocity=Vector3.ZERO
  pad.cancel(f,"Obstructed approach · move clear")
  return true
 pad.offset=next;f.location=pad.goal+next
 if delay<=0. and f.velocity.is_zero_approx():
  clear()
  if not pad._route(f):pad.cancel(f,"Obstructed approach · move clear")
  else:f.avionics.say(pad.t("Traffic clear. Resuming."))
 return true
