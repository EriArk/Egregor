# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same intent drives the glass, touch and the east face button.
var simple:=true

# Direct gestures are reversible observations. Decisions that spend fuel,
# change cargo or accept people open the existing Contact choices instead.
const LABELS:={"hail":"Hail","approach_lamp":"Approach beacon","blink":"Flash lights back","fragment":"View chart fragment",
 "scan_contact":"Scan lifeform","inspect_case":"Scan freight case",
 "answer_caller":"Answer caller","pod":"Hail escape pod","visitor":"Hail Lumi",
 "crew":"Rescue options","cat":"Cargo options","return":"Return options",
 "rescue":"Aid options","listen":"Listen to call","signal":"Read beacon"}

func contact_intent(f)->String:
 var a=f.avionics
 if f.mode!=f.Mode.FLYING or f.remote_helm or a.transit>0 or a.charge>0 or a.route>=0:return ""
 if a.raid.pulling or a.incoming>0 or a.deployed or f.autopilot.active() or f.autopilot.mark_sector>=0:return ""
 if a.assisting>=0 or not a.enabled[2] or not a.contact_present(a.target):return ""
 var id:int=a.target
 if id==a.Regions.BEACON:
  if a.optical.time>=0.:return ""
  if simple and not a.world.lumi and not a.optical.nearby(a):return "approach_lamp"
  return "fragment" if a.world.lumi else "blink"
 if id==a.Rescue.POD:return "crew" if a.world.lark_phase()=="answered" else "pod"
 if id==a.Cat.CACHE:return "cat" if a.world.cat_phase()=="found" else "inspect_case"
 if id==a.Cat.CALLER:return "return" if a.world.cat_phase()=="called" else "answer_caller"
 if id==a.Regions.SISKIN and not a.world.siskin.released():
  if not a.world.siskin.met() or (a.world.siskin.stranded() and not a.world.siskin.known()):return "hail"
  return ""
 if a.local_distress(id):return "rescue"
 var item:Dictionary=a.CATALOG[id]
 if item.has("visitor"):return "visitor"
 if item.kind=="fauna":return "listen" if a.observed==id else "scan_contact"
 # A nearby unanswered lamp may offer a reply without first cycling through
 # Contacts. Never replace a pad, plotted destination or combat action.
 if a.optical.nearby(a) and not f.guiding_to_pad() and not item.has("drift") and item.kind!="hostile" and a.range_to(a.Regions.BEACON)<190.:
  return "blink"
 if item.kind=="signal":return "signal"
 return ""

func reason(f,intent:String)->String:
 match intent:
  "hail","pod","signal","visitor","listen":return f.avionics.blocker("hail")
  "crew","cat","return","rescue","fragment","":return ""
 return f.avionics.blocker(intent)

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
 var intent:=contact_intent(f)
 if intent!="":return LABELS[intent] if reason(f,intent)=="" else ""
 if a.eva_stop(a.target):
  return "Autopilot" if simple and not a.deployed and a.range_to(a.target)>4. else ""
 if not a.CATALOG[a.target].has("site"):return ""
 if f.guiding_to_pad():
  match f.clearance():
   "Request docking clearance":return "Request pad" if a.blocker("hail")=="" else ""
   "":return "Auto-land" if f.assisted else "Touch down"
  if f.in_approach(f.destination):return "Landing options" if f.landing.offer(f) else ""
 return "Autopilot" if simple and not a.deployed else ""

func operate(f) -> void:
 var intent:=contact_intent(f)
 if intent!="":
  var a=f.avionics
  var block:=reason(f,intent)
  if block!="":a.say(block);return
  match intent:
   "approach_lamp":f.autopilot.engage(f,a.target)
   "blink":a.optical.answer(a)
   "fragment":a.show_fragment.emit()
   "crew","cat","return","rescue":a.contact_options.emit()
   "inspect_case","answer_caller":a.cat_action(intent)
   "scan_contact":a.scan_contact()
   _:a.hail()
  return
 if f.avionics.optical.time>=0. and f.avionics.target==f.Regions.BEACON:return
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
 mark=mark or a.eva_stop(a.target)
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
