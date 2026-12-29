# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One local gathering room. Only ever built for the home being entered.
## Four independent makers share the same addresses and the same clock.
const Book=preload("ledger.gd")
const Recipe=Book.Recipe
const Guest=preload("../riders/guest.gd")
const Manifest=Recipe.Neighbour
const Kettle=preload("kettle.gd")
const FORMS:=["hearth/room","gathering/party","kettle/service","cantina/room"]
const WAKE:=Vector3(0.,.08,3.14)
const SPOTS:={"meet_door":Vector3(0.,0.,3.60),"meet_table":Vector3(0.,0.,.09),
 "meet_shelf":Vector3(2.57,0.,.80),"meet_stove":Vector3(-2.57,0.,.80)}
const OFFSET:=Vector3(0.,580.,0.)
var pot:=Kettle.new()
var voice:=-1
var resident:=false
var cups:=-1.
var toast:=0.
var day:=1.
var people:=[]
var _occupants:=0
var _lighting:=preload("../districts/inside/lighting.gd").new()
var _parts:Array[Node3D]=[]
var _age:=0.
var _next_light:=0.

static func person(who:String,job:int)->Dictionary:
 var dyes:Array=Guest.COATS[job]
 var swatch:=(who+"/rider/cloth").sha256_text().left(7).hex_to_int()
 return {"key":who,"model":Guest.MODELS[job],"role":Guest.ROLES[job],"uniform":Color(dyes[swatch%dyes.size()])}

static func company(book,entry:Dictionary,id:int)->Array:
 var who:String=entry.key+"/table"
 var regular:=int((who+"/left").hash()%Guest.KITS.size())
 var cook:=int((who+"/host").hash()%3)
 var host:=person(who+"/host",[3,0,2][cook])
 var left:=person(who+"/left",regular)
 if book.passengers.records.has(id):left=person(Manifest.identity(id),Manifest.role(book,id))
 var right:=person(who+"/right",int((regular+1+(who+"/right").hash()%5)%Guest.KITS.size()))
 return [host,left,right]

func prepare()->bool:
 for kind in FORMS:
  var path:="res://scripts/"+str(kind)+".gd"
  if not ResourceLoader.exists(path):return false
  var source=load(path)
  if not source or not source.can_instantiate():return false
  var kit=source.new()
  add_child(kit)
  _parts.append(kit)
 return true

func build(v)->void:
 name="NeighbourhoodKitchen";position=OFFSET
 var s=v.shore
 var book=v.ship.store.frontier
 _lighting.enter(v,self)
 people=company(book,v.entry,v.id)
 resident=book.passengers.records.has(v.id)
 var block=s.town.plan
 illuminate(v)
 var spec:={"key":v.entry.key,"entry":v.entry,"biome":v.entry.habitat.biome,
  "craft":Recipe.occupation(v.entry),"layout":block.layout,"style":block.style,
  "day":day,"seed":int((v.entry.key+"/table").hash()&0x7fffffff),"people":people,
  "stage":book.suppers.stage(v.id),"layer":v.Shore.FLOOR,"light":v.Shore.SKY_LAYER}
 for i in 3:_parts[i].build(spec)
 _parts[3].build(v.ship,spec)
 v.Shore.layer(self)
 v.Exchange.place(v,OFFSET+WAKE,0.)
 tick(v,0.)
 sound("door")

func illuminate(v)->void:
 day=_lighting.daylight(v)

func lens(v,key:String,index:=-1)->void:
 var camera:Camera3D=v.shore.lens
 if v.portrait_far<=0.:
  v.shot=camera.transform;v.angle=camera.fov;v.portrait_far=camera.far
 var frame:Transform3D=_parts[1].lens(index) if index>=0 else _parts[0].lens(key)
 camera.global_transform=global_transform*frame
 camera.fov=42. if index>=0 else 50.
 camera.far=58.
 camera.reset_physics_interpolation();camera.make_current()

func sound(key:String)->void:_parts[3].touch(key)

func tick(v,dt:float)->bool:
 var at:Vector3=v.local()-OFFSET
 if at.y< -1. or at.y>4.5 or absf(at.x)>5.5 or absf(at.z)>5.:return false
 if not v.contact.is_empty() and v.contact!=nearby(at):v.close_menu()
 _age+=dt
 if _age>=_next_light:illuminate(v);_next_light=_age+.5
 if pot.update(dt):
  sound("simmer")
  if v.contact=="meet_stove":v.supper.Speech.stove(v,v.supper)
 var log:Book=v.ship.store.frontier.suppers
 var phase:=log.phase(v.id)
 var served:=phase>=Book.SERVED
 if cups>=0.:
  cups+=dt
  toast=smoothstep(.0,.68,cups)*(1.-smoothstep(1.74,2.62,cups))
  if cups>=2.62:cups=-1.;sound("settle")
 var count:=0 if phase==Book.OPEN else 1 if phase<Book.SERVED else 2
 var eye:Vector3=v.shore.lens.global_position if v.portrait_far>0. else v.ship.walker.camera.global_position
 var state:={"day":day,"stage":log.stage(v.id),"flavour":log.flavour(v.id),
  "stirring":pot.turn,"ready":served,"heat":pot.hot() if not served else .72,
  "tending":pot.setting>=0 and not pot.at_rest(),"guests":count,"toast":toast,
  "talking":voice if v.conversation.active() and not v.conversation.full() else -1}
 for part in _parts:part.tick(dt,eye,state)
 if count>_occupants and dt>0.:sound("settle")
 _occupants=count
 return true

static func nearby(at:Vector3)->String:
 for key:String in SPOTS:
  var radius:=1.1 if key=="meet_door" else 1.28
  if at.distance_squared_to(SPOTS[key])<radius*radius:return key
 return ""

func drop(v)->void:
 v.Shops.release_portrait(v)
 for part in _parts:part.drop()
 _parts.clear()
 _lighting.restore(v)
 hide();queue_free()
