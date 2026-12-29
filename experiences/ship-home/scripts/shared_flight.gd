# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Restore the ship on entry. A displaced helm follows the new pilot until explicitly reclaimed.
var control := ""
var sequence := 0
var following := false
var next_sample := 0
var waypoints:=false
var private_samples:=false

func clear(flight) -> void:
 waypoints=false
 private_samples=false
 control = ""
 sequence = 0
 following = false
 next_sample = 0
 flight.remote_helm = false
 flight.traffic.clear()

static func coords(v:Vector3) -> Array:
 return [v.x, v.y, v.z]

static func vector(v:Array) -> Vector3:
 return Vector3(v[0], v[1], v[2])

func sample(f, paused:bool) -> Dictionary:
 var avionics = f.avionics
 var origin:Vector3 = avionics.ORIGINS[avionics.sector]
 var rotation:Quaternion = f.attitude.get_rotation_quaternion()
 var pilot = f.autopilot
 var frame := {
  "sector": avionics.SECTORS[avionics.sector],
  "position": coords(f.location - origin),
  "velocity": coords(f.velocity),
  "rotation": [rotation.x, rotation.y, rotation.z, rotation.w],
  "throttle": f.throttle,
  "cruise": avionics.cruise,
  "pilot": pilot.destination >= 0,
  "cruise_to": null,
 }
 if f.expedition.away():
  frame.velocity=[0.,0.,0.];frame.throttle=0.;frame.cruise=false;frame.pilot=false
  frame.session_only=true
  return frame
 if private_samples:frame.session_only=true
 # Keep pilot=false for a free fix. Older clients must never fly to an unrelated berth.
 var relic:int=f.relic_course()
 if pilot.destination==f.Regions.BEACON:
  # A free optical rendezvous has no commercial berth or new wire ID.
  frame.pilot=false
  if not waypoints:return frame
  frame.waypoint={"sector":frame.sector,"position":coords(f.Regions.Optical.MOOR),"engaged":true,"kind":"mark"}
 elif relic>=0:
  # The dispatch registry owns commercial ports only. Checkpoint a relic
  # using the same approach fix that the local pilot flies to.
  frame.pilot=false
  if not waypoints:return frame
  var entry:Dictionary=avionics.CATALOG[relic]
  frame.waypoint={"sector":avionics.SECTORS[entry.sector],"position":coords(entry.p+Vector3.UP*70.),
   "engaged":pilot.destination==relic,"kind":"mark"}
 elif pilot.mark_sector>=0:
  if not waypoints:return frame
  frame.waypoint={"sector":avionics.SECTORS[pilot.mark_sector],"position":coords(pilot.mark),
   "engaged":pilot.guiding,"kind":"survey" if pilot.survey_entry else "mark"}
 if pilot.phase == "Cruising" and avionics.cruise and not paused:
  var pad:Vector3 = pilot.endpoint(f)
  frame.cruise_to = coords(Vector3(pad.x, pilot.cruise_height, pad.z) - origin)
 return frame

func apply_manifest(ship, berth:Dictionary, data:Dictionary, restore:bool) -> void:
 var flight = ship.flight
 private_samples=data.get("session_only",false)==true and flight.traffic.session_managed
 waypoints=data.get("waypoints",false)==true
 var was_mine := control == "mine"
 control = str(data.control)
 sequence = int(data.sequence)
 flight.traffic.accept_manifest(data.contacts, data.get("traffic", {}))
 if berth.departed == null:
  following = false
  flight.remote_helm = false
  return
 if control == "remote" and was_mine:
  following = true
  ship.notify("Helm transferred to another device")
 if following and not flight.remote_helm and flight.get("deeds"):flight.deeds.clear()
 flight.remote_helm = following
 var acquired := control == "mine" and not was_mine
 if flight.expedition.away():
  # The wire knows the anchor only. An ordinary refresh must not overwrite
  # the local flight. A real handover does supersede this pilot.
  if control!="remote" and not following:return
  flight.expedition.clear(flight);flight.sync_view()
 if data.frame is Dictionary and (restore or following or acquired or control == "remote"):
  restore_frame(flight, berth, data.frame)
  if flight.mode==flight.Mode.BERTH:ship.store.berth=flight.berth

# A device taking the helm may have less fuel or a disabled module. Keep the
# plotted destination without inheriting thrust from an unattended pilot.
func resume_contact(flight,id:int) -> void:
 if flight.autopilot.engage(flight,id):return
 var a=flight.avionics
 var reason:String=a.reply
 if id>=0 and id<a.CATALOG.size():a.navigate_to(id)
 hold_position(flight,reason)

func hold_position(flight,reason:String) -> void:
 flight.velocity=Vector3.ZERO;flight.throttle=0;flight.turn_rate=Vector3.ZERO
 flight.avionics.cruise=false
 flight.avionics.say(reason)

func restore_frame(flight, berth:Dictionary, frame:Dictionary) -> void:
 var avionics = flight.avionics
 var sector:int = avionics.SECTORS.find(frame.sector)
 if sector < 0:return
 if avionics.sector != sector:
  avionics.charge = 0
  avionics.transit = 0
  avionics.permit = -1
  avionics.lock_id = -1
 avionics.sector = sector
 flight.mode = flight.Mode.FLYING
 flight.autopilot.forget(flight)
 avionics.route=-1;avionics.arrival_target=-1
 flight.location = avionics.ORIGINS[sector] + vector(frame.position)
 flight.velocity = vector(frame.velocity)
 flight.throttle = float(frame.get("throttle", 0))
 avionics.cruise = frame.get("cruise", false)
 var r:Array = frame.rotation
 flight.attitude = Basis(Quaternion(r[0], r[1], r[2], r[3]).normalized())
 var ap=flight.autopilot
 var fix=frame.get("waypoint")
 if fix is Dictionary:
  var dest:int=avionics.SECTORS.find(fix.sector)
  var pos:=vector(fix.position)
  var relic:=-1
  if fix.kind=="mark":
   for id in range(flight.Regions.relic_start,flight.Regions.CONTACTS.size()):
    var item:Dictionary=avionics.CATALOG[id]
    if item.kind=="relic" and item.sector==dest and pos.distance_to(item.p+Vector3.UP*70.)<.01:
     relic=id;break
  if fix.kind=="mark" and dest==sector and sector==flight.Regions.Optical.REGION and pos.distance_to(flight.Regions.Optical.MOOR)<.01:
   if not flight.remote_helm and fix.engaged and not following:resume_contact(flight,flight.Regions.BEACON)
   else:avionics.select(flight.Regions.BEACON)
  elif relic>=0:
   var pad:int=avionics.CATALOG[relic].site
   if not fix.engaged and flight.velocity.is_zero_approx() and flight.location.distance_to(flight.BERTHS[pad])<.01:
    flight.reset(pad);return
   if fix.engaged and not following:resume_contact(flight,relic)
   else:avionics.navigate_to(relic)
  elif not flight.remote_helm:
   var engage:bool=fix.engaged and not following
   if not ap.set_mark(flight,dest,pos,fix.kind=="survey",engage) and engage:
    var reason:String=avionics.reply
    ap.set_mark(flight,dest,pos,fix.kind=="survey")
    hold_position(flight,reason)
 elif berth.target != null:
  var target := int(berth.target)
  if frame.pilot and not following:resume_contact(flight,target)
  else:avionics.navigate_to(target)
 if ap.active() and frame.cruise_to is Array:
  ap.phase="Cruising";ap.last_sector=sector
  ap.cruise_height=float(frame.cruise_to[1])+avionics.ORIGINS[sector].y
 avionics.update_traffic(0)
 flight.sync_view()
