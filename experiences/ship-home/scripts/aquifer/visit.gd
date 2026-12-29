# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The entrance belongs to the island. Its underground counterpart lives
## only for the walk, including when the pilot leaves midway through it.
const Cave=preload("../geodes/cavern.gd")
const Echo=preload("../undercurrent/echo.gd")
const Life=preload("../geode_life/life.gd")
const Notes=preload("resonance.gd")
const TARGETS:=["vein","spring","exit"]
var room:Cave
var life:Life
var echo:Echo
var mouth:Echo
const DURATION:=4.8
var lens:Camera3D
var focus:=""
var clock:=0.
var view:=Vector2.ZERO
var pause:=0.
var mark:=0
var chain:=PackedFloat32Array()
var returning:=false
var apron:=preload("../frontier_landpath.gd").new()

static func t(s:String)->String:return Notes.t(s)

static func ready(v)->bool:
 return v.shore!=null and v.shore.portal!=null and v.shore.portal.ready_here

func attach(v)->void:
 if not ready(v) or mouth:return
 var p=v.shore.portal
 var saved:int=v.ship.store.frontier.springs.value(v.id)
 p.activate(saved,false)
 mouth=Echo.new()
 p.add_child(mouth)
 mouth.build_mouth(p,v.ship,v.shore.climate.id,saved)

func release(v)->void:
 drop(v)
 apron.clear()
 if mouth:
  mouth.drop();mouth=null

func enter(v)->void:
 if room or not ready(v) or v.nearby()!="hollow" or not v.ship.store.frontier.available(v.ship):return
 v.close_menu()
 v.abort_contacts()
 returning=false
 room=Cave.new()
 v.shore.add_child(room)
 room.position=Cave.OFFSET
 room.build(v.entry,v.Shore.FLOOR)
 var notes=v.ship.store.frontier.springs
 mark=notes.value(v.id)
 life=Life.new()
 room.add_child(life)
 life.build(room)
 life.activate(mark,false)
 echo=Echo.new()
 room.add_child(echo)
 echo.build(room,v.ship)
 echo.activate(mark,false)
 echo.tick(0.,room.spawn)
 chain.clear();chain.append(0.)
 for i in range(1,room.trail.size()):
  chain.append(chain[-1]+room.trail[i].distance_to(room.trail[i-1]))
 v.Shore.layer(room)
 v.guide=notes.next(v.id)
 if v.guide=="":v.guide="vein"
 var w=v.ship.walker
 view=Vector2(w.arm.position.x,w.camera.far)
 w.arm.position.x=0.
 w.camera.far=128.
 v.Exchange.place(v,room.position+room.spawn,room.yaw)
 v.shore.light_time=-1.
 v.shore.stir(v.ship,0.,w.camera,room)
 pause=0.

func drop(v)->void:
 returning=false
 if not room:return
 resume(v,false)
 v.ship.walker.arm.position.x=view.x
 v.ship.walker.camera.far=view.y
 echo.drop();echo=null
 life=null
 room.hide();room.queue_free();room=null
 v.shore.light_time=-1.
 v.guide="";v.lift_time=0.
 chain.clear();mark=0;pause=0.

func leave(v)->void:
 if not room:return
 v.close_menu();v.abort_contacts()
 drop(v)
 if not ready(v):
  v.reset_position()
  return
 var p=v.shore.portal
 v.Exchange.place(v,p.spawn,p.yaw)
 returning=not v.shore.away
 v.freight_direction(false)
 if v.guide=="" and (v.level()==2 or v.shore.away):v.guide="ship"

# On the south side of the landing deck a direct bearing to the
# office cuts through the quay rail. Follow the exit lane in reverse.
# A player-chosen clearing has its own surveyed trail and fallback.
func on_bank(v,key:String,at:Vector3)->bool:
 if not returning or room or v.shop or v.shore.away or not ready(v) or key=="hollow":return false
 if at.z<=.70 or at.z>11. or at.x<7.10 or at.x>17.4:
  returning=false;return false
 apron.prepare(v.shore)
 return apron.branches.has(key)

func tick(v,dt:float,at:Vector3)->void:
 var feet:=at-room.position
 if room.outside(feet):
  # Getting lost underground never changes the selected landing or spends
  # the return passage. Recover at the entrance of this very chamber.
  resume(v,false)
  v.close_menu();v.abort_contacts()
  v.Exchange.place(v,room.position+room.spawn,room.yaw)
  v.notify(t("Back to the entrance"))
  feet=room.spawn
 pause=maxf(0.,pause-dt)
 room.tick(dt,feet)
 life.tick(dt,feet)
 echo.tick(dt,feet)
 if lens:
  clock+=dt
  if clock>=DURATION:resume(v)
  else:
   lens.transform=room.reveal(focus,clock/DURATION)
   if not lens.current:lens.make_current()

# A short view of the bank starts only after a committed second contact.
# Keep the normal arm, lens, eye height and camera settings untouched.
func show(v,which:String)->void:
 v.abort_contacts()
 var w=v.ship.walker
 w.stop_maneuvers();w.velocity=Vector3.ZERO
 w.walking=false;w.stationary=true
 v.ship.foot.reset();v.ship.prompts.clear_world();v.ship.prompts.actions([])
 focus=which;clock=0.
 room.tick(0.,v.local()-room.position)
 lens=Camera3D.new()
 lens.environment=w.camera.environment
 lens.cull_mask=w.camera.cull_mask
 lens.keep_aspect=Camera3D.KEEP_HEIGHT
 lens.set_perspective(Cave.REVEAL_FOV,.06,w.camera.far)
 room.add_child(lens)
 lens.transform=room.reveal(focus,0.)
 lens.reset_physics_interpolation();lens.make_current()
 v.decay=0.

func resume(v,message:=true)->void:
 if not lens:return
 var w=v.ship.walker
 w.camera.make_current()
 lens.queue_free();lens=null;clock=0.;focus=""
 w.walking=true;w.stationary=false;w.require_neutral=true
 v.abort_contacts();v.ship.foot.reset();v.ship.prompts.clear_world()
 if message:v.notify(t("Water and stone sing together"))

func at_contact(v,which:String)->bool:
 if not room or lens or room.is_queued_for_deletion() or pause>0. or not v.menu.is_empty():return false
 if not v.active or not v.visiting or v.ship.suspended_for_focus:return false
 if v.shop or v.room or v.film or v.ride or v.recording.watching or v.commission.busy():return false
 if v.entry.get("key")!=room.key or not room.is_visible_in_tree():return false
 return room.nearby(v.local()-room.position)==which

func play(v,which:String)->void:
 if not at_contact(v,which):return
 var notes=v.ship.store.frontier.springs
 var bit:=Notes.bit(which)
 if not bit:return
 if mark&bit:
  echo.reply(which)
  v.notify(t("Water and stone sing together") if mark==Notes.BOTH else caption(which))
  pause=.48
  return
 var failure:String=notes.strike(v.ship,v.id,which)
 if not failure.is_empty():v.notify(failure);return
 mark=notes.value(v.id)
 life.activate(mark,true)
 echo.activate(mark,true)
 if mouth:mouth.activate(mark,false)
 if ready(v):v.shore.portal.activate(mark,true)
 v.guide=notes.next(v.id)
 pause=.48
 if mark==Notes.BOTH:
  v.shore.awaken_bank()
  show(v,which)
 elif mark==Notes.VEIN:v.notify(t("The stone hums. Follow the sound of water."))
 else:v.notify(t("The water ripples. Find the glowing vein."))

func caption(which:String)->String:
 match which:
  "hollow":return t("Descend into the cavern")
  "exit":return t("Climb to the surface")
  "vein":return t("Listen again") if mark&Notes.VEIN else t("Sound the mineral vein")
  "spring":return t("Listen again") if mark&Notes.WATER else t("Touch the spring")
 return ""

func goal(v)->String:
 if v.guide in TARGETS:return v.guide
 return "exit" if mark==Notes.BOTH else ("spring" if mark==Notes.VEIN else "vein")

func location(which:String,at:Vector3)->Vector3:
 var point:=room.next_point(at-room.position,which)
 if not point.is_finite():return room.spawn+room.position
 return point+room.position

func remaining(which:String,at:Vector3,turn:Vector3)->float:
 var goal_point:=room.gate if which=="exit" else (room.vein if which=="vein" else room.spring)
 var target:=room.trail.find(goal_point)
 # Undoing the altitude offset loses low bits of y. Match with a tolerance.
 var local:=turn-room.position
 for i in room.trail.size():
  if target>=0 and room.trail[i].distance_squared_to(local)<.0001:
   return at.distance_to(turn)+absf(chain[target]-chain[i])
 return (at-room.position).distance_to(goal_point)

func options(v)->void:
 v.open_menu([["seek_vein",t("Find the vein")],["seek_spring",t("Find the spring")],
  ["seek_exit",t("Find the way out")],["surface",t("Climb to the surface")],
  ["recover",v.Descent.t("Back to ship") if v.shore.away else v.t("Back to pad")],
  ["leave",v.t("Return to helm")],["close",v.t("Back")]])

func select(v,action:String)->void:
 if action=="surface":leave(v);return
 if not room or not action.begins_with("seek_"):return
 var target:=action.trim_prefix("seek_")
 if target in TARGETS:
  v.close_menu();v.guide=target
  v.notify(t("Mineral vein") if target=="vein" else (t("Underground spring") if target=="spring" else t("Find the way out")))

