# SPDX-License-Identifier: GPL-3.0-or-later
extends "world_region.gd"
## A guest clears the threshold while the host is in flight. Only the host cracks
## the resulting bud. Both clients must get one bag and the same field sample.
var first_id:=0
var settled:=0.

func _process(dt:float) -> bool:
 if stage=="":return false
 var sync=ship.region_session
 var g=sync.garden
 var r=ship.echoes
 if stage=="flight" and sync.link.linked and not sync.link.poses.is_empty():
  print("READY_CROWN")
  stage="waiting"
 if stage=="waiting" and FileAccess.file_exists(OS.get_environment("WORLD_LAND")):
  if not sync.link.is_host():land_on_crown()
  stage="battle"
 if stage=="battle":
  if g.buds>0 and first_id==0:
   for id in g.entities:
    if g.entities[id].kind==2:first_id=id
   print("BUD ",first_id," ",g.kills)
  if sync.link.is_host() and first_id>0:
   if not ship.outside:land_on_crown()
   settled+=dt
  var engage:bool=not sync.link.is_host() and first_id==0
  var open:bool=sync.link.is_host() and settled>.65 and g.buds>0
  if (engage or open) and r.moves.recovery<=0:
   for foe in r.foes:
    if foe.bud!=open:continue
    var p:Vector3=foe.visual.position
    var point:Vector3=g.floor_point(g.xz(p)+Vector2(0,1.29))
    ship.walker.global_position=r.to_global(point+Vector3.UP*.03)
    ship.walker.velocity=Vector3.ZERO
    r.melee(true)
    break
  if g.harvested>0 and ship.store.bloom_pack.max()>0:
   var pack:Array=ship.store.bloom_pack
   if first_id==0 or not g.claimed.has(first_id) or pack[0]+pack[1]+pack[2]!=3:quit(3);return true
   print("OPENED ",first_id," ",pack," ",ship.store.botany.keys()+ship.store.ore.keys())
   stage="done"
 if stage=="done" and FileAccess.file_exists(OS.get_environment("WORLD_STOP")):
  stage="";finish.call_deferred()
 return false

func land_on_crown() -> void:
 ship.flight.reset(ship.echoes.Bloom.SITE);ship._outside(true)
 ship.walker.global_position=ship.echoes.to_global(Vector3(-35.+seat,0.06,8.))
