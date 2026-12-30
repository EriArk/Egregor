# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same passenger can change vessels. Keep the manifest ID for the
## voice and the visit counter, and leave the journey with its owner.
const Neighbours:=preload("neighbours.gd")
const L:=preload("../game_language.gd")
const DOMAIN:="aboard-talk"

# Reuse the ordinary seat anchor. Page.animate drives the existing face
# with Murmur's syllables, including immediate silence on reveal or Back.
class Rider extends Node3D:
 const Resident:=preload("../port_resident.gd")

 func syllable(_strength:float,seconds:float)->void:
  Resident.speak(self,seconds+.13)

 func rest(_seconds:=.0)->void:
  var citizen:=get_node_or_null("Chubrik") as Resident.Citizen
  if citizen:citizen.talking=.0

static func t(line:String)->String:
 return L.t(line,DOMAIN)

# Service.member appends the member number to a party title. Keep it
# separate from the language-independent job key supplied to Neighbours.
static func member(label:String)->String:
 var parts:=label.split(" · ",true,1)
 var title:=parts[0]
 var name_tag:String
 match title:
  "Sella":return L.t(title,"orchard")
  "Lark engineer","Lark crewmate","Station crew","Survey team","Relief crew","Orchard field team":
   name_tag=t(title)
  _:
   if title.ends_with(" crew"):
    name_tag=t("%s crew")%t(title.trim_suffix(" crew"))
   else:name_tag=t(title)
 return name_tag if parts.size()==1 else name_tag+" · "+parts[1]

# Every model used by Service, the rescue parties and the window seat is
# a Citizen. Keep the two halves of each anecdote together. A first-hand
# route detail can replace the optional greeting on the first encounter.
static func begin(ship,identity:String,title:String,kind:String,actor:Node3D,context:Dictionary,
  options:Dictionary,opening:="")->bool:
 if ship.speech.visible:return false
 var visit:int=ship.speech.visits(identity)
 var pages:=Neighbours.pages(identity,kind,visit,context)
 if visit==0 and not opening.is_empty():
  pages=[opening]+pages.slice(-2)
 elif context.get("journey",false) and not opening.is_empty():
  # A returning worker may have changed lines or finished a shift since
  # the first encounter. Keep the current leg after the new anecdote.
  pages=pages.slice(-2)+[opening]
 elif context.get("autopilot",false) and visit%3==1:
  pages=[t("Captain, that spot on the chart… is that where we get off?")]+pages.slice(-2)
 options.species="Citizen"
 options.mood=Neighbours.mood(identity,kind,visit)
 return ship.speech.begin(identity,title,pages,actor,options)
