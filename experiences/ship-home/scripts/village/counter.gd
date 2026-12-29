# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One local observer for a whole street. No change to the clock, the
## director's ledger, existing quay staff, or the player's service prompt.
const Shift = preload("res://scripts/shift_worker.gd")
const Rhythm = preload("res://addons/avatar/fauna/rhythm.gd")
var ink: ShaderMaterial
var rack: MultiMesh
var gauge: MeshInstance3D
var clerk: Shift
var climate
var avionics
var contact: int
var berth: int
var lighting_tick := -1
var stock_tick := -1
var ledger := 0
var on_hand := -1
var order_count := -1
var port: String

func setup(sky, instruments, site:int) -> void:
 climate=sky
 avionics=instruments
 contact=site
 if not avionics or contact<0:
  set_process(false)
  return
 berth=avionics.Regions.CONTACTS[contact].site
 port=str(contact)

func staff(frame:Transform3D, parcel:String) -> void:
 if not avionics or contact<0:return
 var district:Dictionary=avionics.Director.districts[contact]
 clerk=Shift.new()
 clerk.name="DispatchClerk"
 clerk.place(self,frame.origin,.155,"Casual_Female",Color(district.color),float(contact),
  "dispatch/"+parcel,"attendant")
 # Shift faces -Z. The serving hatch opens onto the +Z side of the lot.
 clerk.basis=frame.basis.rotated(Vector3.UP,PI)

# Read the last minute of the same deterministic front used on the island.
# A direct arrival or a time skip gives the same reading as staying here.
func rain_level(clock:float) -> float:
 var front=climate.weather
 var total:=0.
 for i in 12:total+=front.shower_at(front.cloud_at(clock-i*5.))
 return total/12.

func refresh_stock(world) -> void:
 # A warehouse transfer can happen between simulation ticks. Only ask
 # the director to total all reservations on a change or a new second.
 var product:int=world.districts[contact].output
 var count:int=world.Board.quantity(world.ports[port],product)
 if ledger==world.get_instance_id() and stock_tick==world.now and on_hand==count and order_count==world.jobs.size():return
 ledger=world.get_instance_id()
 stock_tick=world.now
 on_hand=count
 order_count=world.jobs.size()
 var free:=maxi(0,world.exportable(contact,product))
 rack.visible_instance_count=mini(rack.instance_count,ceili(float(free)/world.LOT))

func _process(_delta:float) -> void:
 if not is_visible_in_tree() or not avionics or not avionics.f:
  if clerk and clerk.visible:clerk.duty(false)
  return
 var tick:=floori(avionics.orbit_time*2.)
 if climate and lighting_tick!=tick:
  lighting_tick=tick
  ink.set_shader_parameter("daylight",Rhythm.light_at(climate.hour(avionics.orbit_time)))
  if gauge:
   var level:=rain_level(tick*.5)
   gauge.scale.y=maxf(.004,.286*level)
   gauge.visible=level>.015
 var world=avionics.world
 var visiting:bool=avionics.f.residency.shore==berth
 if rack and (visiting or stock_tick!=world.now):refresh_stock(world)
 if not clerk:return
 if not visiting:
  if clerk.visible:clerk.duty(false)
  return
 var camera:=get_viewport().get_camera_3d()
 var close:bool=camera!=null and \
  clerk.global_position.distance_squared_to(camera.global_position)<(1600. if clerk.visible else 1225.)
 if close!=clerk.visible:clerk.duty(close)
 if close:clerk.step(world.now+world.fraction)
