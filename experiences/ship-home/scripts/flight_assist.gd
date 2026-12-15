# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same intent drives the glass, touch and the east face button.
var simple:=true

func action(f) -> String:
 var a=f.avionics
 var pilot=f.autopilot
 if f.remote_helm:return "Take helm"
 match f.mode:
  f.Mode.BERTH:return "Launch" if f.launch_blocker()=="" else ""
  f.Mode.DEPARTING:return ""
  f.Mode.LANDING:return "Cancel landing"
 if a.transit>0:return ""
 if pilot.active():return "Manual helm"
 if a.charge>0:return "Cancel jump" if simple else ""
 if a.route>=0:
  if not simple:return ""
  match a.blocker("jump"):
   "":return "Jump"
   "Align with the course diamond","Clear the local mass shadow":return "Autopilot"
  return ""
 if pilot.mark_sector==a.sector:
  if a.world.survey.guiding_cell(f)>=0 or a.course_vector().length()<2:return ""
  return "Autopilot" if simple else ""
 if a.CATALOG[a.target].has("drift"):
  return "Autopilot" if simple and not a.deployed and a.range_to(a.target)>4. else ""
 if not a.CATALOG[a.target].has("site"):return ""
 if f.guiding_to_pad():
  match f.clearance():
   "Request docking clearance":return "Request pad" if a.blocker("hail")=="" else ""
   "":return "Auto-land" if f.assisted else "Touch down"
  if f.in_approach(f.destination):return ""
 return "Autopilot" if simple and not a.deployed else ""

func operate(f) -> void:
 match action(f):
  "Jump","Cancel jump":f.avionics.jump()
  "Autopilot":f.autopilot.resume(f)
  _:f.interact()

# Remove bank around the forward vector without pulling the nose away from a target.
func level_roll(f,dt:float) -> void:
 f.attitude=level_basis(f.attitude,dt)

static func level_basis(frame:Basis,dt:float) -> Basis:
 var nose:Vector3=-frame.z
 if absf(nose.y)>.999:return frame
 var level:=Basis.looking_at(nose,Vector3.UP)
 return frame.slerp(level,1.0-exp(-3.5*dt)).orthonormalized()

# Scale along the requested direction. Subtracting a line-of-sight vector
# introduced vertical drift during horizontal approaches above a pad.
func approach(f,command:Vector3,dt:float) -> Vector3:
 var a=f.avionics
 if a.route>=0 or a.deployed or a.boost>0:return command
 var mark:bool=f.autopilot.mark_sector==a.sector
 if mark and a.world.survey.guiding_cell(f)>=0:return command
 mark=mark or a.CATALOG[a.target].has("drift")
 if not mark and a.target!=a.Regions.BERTH_CONTACT[f.destination]:return command
 var ray:Vector3=a.course_vector() if mark else f.landing_point(f.destination)-f.location
 var distance:=ray.length()
 if distance>900 or distance<.01:return command
 var axis:=ray/distance
 var closing:float=f.velocity.dot(axis)
 var stop:=1.0 if mark else (42.0 if f.assisted else 6.0)
 var limit:=sqrt(2.0*14*maxf(0,distance-stop))
 limit=maxf(1.8 if not mark and not f.assisted else 4.0,limit)
 if a.cruise and closing>0 and distance<stop+65 and closing<24:
  a.cruise=false
  a.say("Normal flight · approach")
 if closing>limit:
  f.velocity=f.velocity.move_toward(Vector3.ZERO,minf(closing-limit,dt*19))
 var toward:=command.dot(axis)
 return command*(limit/toward) if toward>limit else command
