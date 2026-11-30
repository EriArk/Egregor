# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Restore the ship on entry. A displaced helm follows the new pilot until explicitly reclaimed.
var control := ""
var sequence := 0
var following := false
var next_sample := 0

func clear(flight) -> void:
 control = ""
 sequence = 0
 following = false
 next_sample = 0
 flight.remote_helm = false
 flight.scope_contacts.clear()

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
 if pilot.phase == "Cruising" and avionics.cruise and not paused:
  var pad:Vector3 = f.landing_point(avionics.CATALOG[pilot.destination].site)
  frame.cruise_to = coords(Vector3(pad.x, pilot.cruise_height, pad.z) - origin)
 return frame

func apply_manifest(ship, berth:Dictionary, data:Dictionary, restore:bool) -> void:
 var flight = ship.flight
 var was_mine := control == "mine"
 control = str(data.control)
 sequence = int(data.sequence)
 flight.scope_contacts = data.contacts
 flight.scope_received = Time.get_ticks_msec()
 if berth.departed == null:
  following = false
  flight.remote_helm = false
  return
 if control == "remote" and was_mine:
  following = true
  ship.notify("Helm transferred to another device")
 flight.remote_helm = following
 var acquired := control == "mine" and not was_mine
 if data.frame is Dictionary and (restore or following or acquired or control == "remote"):
  restore_frame(flight, berth, data.frame)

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
 flight.autopilot.stop(flight, "")
 flight.location = avionics.ORIGINS[sector] + vector(frame.position)
 flight.velocity = vector(frame.velocity)
 flight.throttle = float(frame.get("throttle", 0))
 avionics.cruise = frame.get("cruise", false)
 var r:Array = frame.rotation
 flight.attitude = Basis(Quaternion(r[0], r[1], r[2], r[3]).normalized())
 if berth.target != null:
  var target := int(berth.target)
  if frame.pilot and not following:
   if flight.autopilot.engage(flight, target) and frame.cruise_to is Array:
    flight.autopilot.phase = "Cruising"
    flight.autopilot.last_sector = sector
    flight.autopilot.cruise_height = float(frame.cruise_to[1]) + avionics.ORIGINS[sector].y
  else:avionics.navigate_to(target)
 avionics.update_traffic(0)
 flight.sync_view()
