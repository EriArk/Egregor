# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A physical control belongs to a socket on one hull, not to a page number.
## Test identity at command time too. A panel can outlive its last rendered frame.
const Parts=preload("yard_catalog.gd")
var device:=""
var hull:=""
var captain:=""
var station_owner:=false
var seat:=0
var slots
var board:=""
var installed:=false
var fixture:Node3D

func local_only()->bool:
 return device!="" and device!="computer"

func clear():
 device="";slots=null;fixture=null

static func point(ship,id:String)->Node3D:
 if id in Parts.KITS:return ship.studio.service.payloads.get(id)
 if id in ship.studio.machines.panels:return ship.studio.machines.panels[id]
 if id=="splitter":return ship.studio.machines.panels["fuel-loop"]
 if id=="cargo":return ship.studio.service.cargo
 if id=="sorter":return ship.sorter
 if id in ship.studio.readers:return ship.studio.readers[id].slot
 if id=="guest-seats":
  for booth in ship.studio.mission_deck.saloons:
   if not booth.visible:continue
   var p:Vector3=booth.to_local(ship.walker.position)
   if p.x>=-1.60 and p.x<=-.48 and absf(p.z)<.43:return booth
 return null

func bind(ship,id:String)->bool:
 device=id
 captain=ship.profile;hull=ship.store.model
 seat=ship.crew.seat;station_owner=ship.crew.captain
 slots=ship.flight.avionics.world.devices
 board=slots.fitted.get(id,"")
 installed=id in ship.flight.avionics.installed
 fixture=point(ship,id)
 if valid(ship):return true
 clear()
 return false

func valid(ship)->bool:
 if device=="" or ship.outside or ship.walker.seated or ship.crew.bridge.guest:return false
 if ship.crew.seat!=seat or ship.crew.captain!=station_owner:return false
 if ship.profile!=captain or ship.store.owner!=captain or ship.store.model!=hull:return false
 var a=ship.flight.avionics
 if slots!=a.world.devices or slots.fitted.get(device,"")!=board:return false
 if device in slots.FACTORY and not slots.online(device):return false
 if device in Parts.KITS and installed!=(device in a.installed):return false
 if device=="sorter" and hull!=ship.store.Fleet.INDUSTRIAL:return false
 var current:String=ship._station()
 if current!=device and not (device=="cargo" and current=="cargo-slot"):return false
 return is_instance_valid(fixture) and fixture.is_inside_tree() and fixture==point(ship,device)
