# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Names and voice keys belong to the live cast, never to a tenant's sign.
const Lines=preload("res://market/plaza/scripts/resident_lines.gd")
const Language=preload("res://scripts/game_language.gd")
const DOMAIN:="boardwalk-talk"
const MARIN:=[
 ["People ask how far I walk each morning.","From the first squeaky plank to the last. I know the whole tune by heart."],
 ["The sky wheel and I have a lot in common.","We always end up where we started. I just do it standing up."]
]
const SERVICES:={"office":"Rent a stall","tea":"Buy food","curios":"Browse curios","tailor":"Try on clothes",
 "stall":"Browse goods","arena":"Festival Cup"}

static func t(source:String) -> String:
 return Language.t(source,DOMAIN)

static func name_tag(actor:Dictionary) -> String:
 return t(actor.speaker)

static func service(row:Dictionary) -> String:
 return t(SERVICES[row.get("service",row.get("festival",""))])

static func profile(actor:Dictionary,population) -> Dictionary:
 var species:String=actor.species
 var key:String=population.keeper_key(species,actor.slot) if actor.has("slot") else actor.speaker
 return {"id":"bazaar/"+key,"name":name_tag(actor),
  "species":"Citizen" if species in population.HUMAN_SPECIES else species}

static func pages(speaker:String,visit:int) -> Array:
 var source:Array=MARIN[posmod(visit,MARIN.size())] if speaker=="Marin" else Lines.pages(speaker,visit)
 var result:=[]
 for line:String in source:result.append(t(line))
 return result

static func mood(speaker:String,visit:int) -> String:
 if visit%2==0:
  if speaker in ["Moss","Ada","Ripple","Marin"]:return "quiet"
  if speaker in ["Pip","Aki","Rook"]:return "curious"
  return "warm"
 if speaker in ["Pip","Moru","Oru","Nell","Finn"]:return "curious"
 if speaker in ["Nim","Elm"]:return "quiet"
 return "pleased"

# The original interaction point is shared by both actions. Keep its centre
# for service. Both ends of even the narrowest counter are reachable on foot.
static func at_edge(foot:Vector3,approach:Vector3,seller:Vector3) -> bool:
 var across:=Vector3.UP.cross(approach-seller).normalized()
 return absf((foot-approach).dot(across))>=.75
