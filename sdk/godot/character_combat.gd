# SPDX-License-Identifier: GPL-3.0-or-later
class_name OctoFoxCharacterCombat
extends RefCounted
## One simulation clock per actor. Games supply targets, teams and line of sight.
## Resolve a cast only after validation, then apply its effect to each target once.
const Pools=preload("character_vitals.gd")
const MOVES={
 &"channel":  {"power":0., "delay":.34, "mana":8., "recast":3.5},
 &"pulse":    {"power":18., "delay":.34},
 &"surge":    {"power":46., "delay":.65},
 &"prism":    {"power":14., "delay":.28, "energy":5.},
 &"crescent": {"power":22., "delay":.29},
 &"breaker":  {"power":42., "delay":.59, "energy":9.},
 &"fall":     {"power":38., "delay":.52, "energy":8.},
 &"arc":      {"power":35., "delay":.38, "mana":12., "recast":2.5},
 &"frost":    {"power":12., "delay":.42, "mana":18., "recast":6.},
}
var vitals: Pools
var recovery:=0.0
var chain:=0
var chain_left:=0.0
var marked:=0.0
var frozen:=0.0
var evade:=0.0
var cooldowns:Dictionary={}

func _init(pools:Pools) -> void:
 vitals=pools

func reset() -> void:
 recovery=0;chain=0;chain_left=0;marked=0;frozen=0;evade=0
 cooldowns.clear()

func step(dt:float) -> void:
 if not is_finite(dt) or dt<=0:return
 recovery=maxf(0,recovery-dt)
 chain_left=maxf(0,chain_left-dt)
 if chain_left==0:chain=0
 marked=maxf(0,marked-dt)
 frozen=maxf(0,frozen-dt)
 evade=maxf(0,evade-dt)
 for move in cooldowns:cooldowns[move]=maxf(0,cooldowns[move]-dt)

func blocked(move:StringName) -> String:
 if not MOVES.has(move) or vitals.health<=0 or frozen>0:return "Unavailable"
 if cooldowns.get(move,0.0)>0:return "Ready in %.1f s"%cooldowns[move]
 if recovery>0:return "Recovering"
 var spec:Dictionary=MOVES[move]
 if vitals.energy<spec.get("energy",0.):return "Need %d energy"%spec.energy
 if vitals.mana<spec.get("mana",0.):return "Need %d mana"%spec.mana
 return ""

## An empty result is a rejected input. A miss still pays the action cost.
func begin(move:StringName) -> Dictionary:
 if not blocked(move).is_empty():return {}
 var spec:Dictionary=MOVES[move]
 if spec.has("energy") and not vitals.try_spend(&"energy",spec.energy):return {}
 if spec.has("mana") and not vitals.try_spend(&"mana",spec.mana):return {}
 recovery=spec.delay
 if spec.has("recast"):cooldowns[move]=spec.recast
 var power:float=spec.power
 if move==&"crescent":
  chain=chain%3+1;chain_left=1.05
  if chain==3:power*=1.75;recovery=.46
 else:chain=0;chain_left=0
 return {"move":move,"power":power,"step":chain}

## The local simulation owns this record. Never accept client damage as a network result.
func receive(effect:Dictionary) -> float:
 if vitals.health<=0 or evade>0:return 0
 var move:StringName=effect.get("move",&"")
 var damage:float=effect.get("power",0.)
 if damage<=0 or not is_finite(damage):return 0
 if move==&"prism":marked=4.0
 elif move==&"frost":frozen=maxf(frozen,effect.get("freeze",3.2))
 elif marked>0 and move in [&"arc",&"breaker",&"surge",&"fall"]:
  marked=0;damage*=2
 var before:=vitals.health+vitals.shield
 vitals.take_damage(damage)
 return before-vitals.health-vitals.shield
