# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The cabin is the source of every idle pose. No inventory writes,
## new markers, timers in the scene or random calls in the simulation.
var idle:=0.
var current:Node3D
var activity:=""
var probe:=0.
var next_fish:=0
var tired:=false

func clear():
 current=null;activity="";probe=0.;idle=0.;tired=false

func watch(dt:float,ship,link)->Vector3:
 var pilot:Vector3=ship.walker.position+Vector3.UP*1.248
 var fly=link.travel
 if link.guide!="" or link.intro_phase>=0. or link.approach or ship.riding or fly.wants_lift or fly.blocked or link.cue>.0 or fly.speed.length_squared()>.026 or ship.walker.is_moving:
  clear()
  return pilot
 idle+=dt;probe-=dt
 var studio=ship.studio
 # Use the real lifted/lowered head, including the contact ramp.
 var eye:Vector3=link.fox.position+Vector3.UP*(.21-fly.drop)
 var daydream:=fposmod(idle,23.1)
 tired=idle>16. and daydream>11. and fly.drop>.8
 if daydream<1.7 or daydream>8.26 or eye.y<.0 or tired:
  current=null;activity=""
  return pilot
 if activity=="tank" and (not is_instance_valid(current) or not studio.fish.has(current)):
  current=null;activity="";probe=.51
 if activity=="printer" and not studio.machines.printing and studio.scan<=0.:
  current=null;activity="";probe=.36
 if probe<=0.:
  probe=.56
  var tool:Node3D=studio.toolhead
  var pane:Vector3=studio.aquarium.to_global(Vector3(.0,1.17,.58))
  if (studio.machines.printing or studio.scan>0.) and eye.distance_squared_to(tool.global_position)<7.84:
   activity="printer";current=tool
  elif not studio.fish.is_empty() and eye.distance_squared_to(pane)<6.25 and fly.free_space(eye-Vector3.UP*.218,pane-Vector3.UP*.218):
   if activity!="tank":
    current=studio.fish[next_fish%studio.fish.size()]
    next_fish+=1
   activity="tank"
  else:activity="";current=null
 if activity!="" and is_instance_valid(current) and current.is_inside_tree():
  return current.global_position
 return pilot

func bridge(dt:float,f,fox):
 # Lean against the turn, keep the tips planted, then look back at the
 # instruments as the pilot straightens out. Never take any flight input.
 var turn:Vector3=f.turn_rate
 var bank:=clampf(turn.z*.286+turn.y*.147,-.251,.251)
 var eye:=Vector2(clampf(f.throttle,-1.,1.)*.38+clampf(turn.y*.72,-.56,.56),clampf(-turn.x*.38,-.31,.31)+.03)
 var strain:=clampf(turn.length()*.85,.0,1.)
 fox.rig.brace=strain
 fox.focus=eye
 fox.tilt=-.11*f.throttle+bank
 fox.awake=move_toward(fox.awake,.12+strain*.85,dt*3.)
 fox.rest=move_toward(fox.rest,.37-strain*.28,dt*2.1)
