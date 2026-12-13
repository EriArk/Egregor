# SPDX-License-Identifier: GPL-3.0-or-later
extends "world_region.gd"
## Two real processes. Guest grows vines, host blows pollen, guest sends a blend.
const Spell=preload("res://addons/avatar/items/spell_motion.gd")
const E=Spell.Element
var sent:=false
var landed:=0.

func _process(dt:float) -> bool:
 if stage=="":return false
 var sync=ship.region_session
 var garden=sync.garden
 if stage=="flight" and sync.link.linked and not sync.link.poses.is_empty():
  print("READY_CROWN")
  stage="waiting"
 if stage=="waiting" and FileAccess.file_exists(OS.get_environment("WORLD_LAND")):
  ship.flight.reset(garden.SITE);ship._outside(true)
  var foot:Vector3=garden.floor_point(Vector2(-30,46))
  ship.walker.global_position=ship.echoes.to_global(foot+Vector3.UP*.06)
  stage="growth"
 if stage in ["growth","pollen","cinders"]:
  landed+=dt
  if landed<.4 or sync.visitors.is_empty() or not ship.kit.available():return false
  var field=garden.fields.beds.back() if not garden.fields.beds.is_empty() else null
  var active:bool=sync.link.is_host()==(stage=="pollen")
  var want:int={"growth":E.GROWTH,"pollen":E.POLLEN,"cinders":E.CINDERS}[stage]
  if field and field.kind==want and not ship.echoes.traces.visible.is_empty():
   var width:float=field.shape.x
   if (stage=="growth" and width>=0.) or (stage=="pollen" and not is_equal_approx(width,.92)) or (stage=="cinders" and not is_equal_approx(width,3.)):
    quit(4);return true
   print("TRACE ",stage," width ",width)
   stage={"growth":"pollen","pollen":"cinders","cinders":"done"}[stage]
   sent=false
  elif active and not sent and garden.pending.is_empty() and garden.tick>=garden.wand_ready.get(sync.actor,0):
   var kind:int={"growth":E.GROWTH,"pollen":E.WIND,"cinders":Spell.Fields.blend(E.FIRE,E.WIND)}[stage]
   var shape:int={"growth":Spell.Form.FLOW,"pollen":Spell.Form.LINK,"cinders":Spell.Form.RING}[stage]
   garden.request_spell(Spell.new(shape,kind,50,Vector3.ZERO,Vector3.DOWN*.82))
   sent=true
 if stage=="done" and FileAccess.file_exists(OS.get_environment("WORLD_STOP")):
  stage="";finish.call_deferred()
 return false
