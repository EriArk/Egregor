# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A front door in the existing housing row, including the day a new
## colony gets freight service. The street stays, interiors load on entry.
const Book=preload("ledger.gd")
const Recipe=Book.Recipe
const Room=preload("interior.gd")
const Speech=preload("speech.gd")
const PORCH:="meet_porch"
const LABELS:={"meet_door":"Back to the street","meet_table":"Common table","meet_shelf":"Pantry shelves",
 "meet_stove":"Warm the kettle",PORCH:"Neighbourhood kitchen"}
var street
var room:Room
var _id:=-1
var _before:={}
var _outbound:={}
var _inbound:={}
var _back:=false

static func t(line:String)->String:return Book.t(line)
static func label(key:String)->String:return t(LABELS.get(key,"Neighbourhood kitchen"))
func logbook(v)->Book:return v.ship.store.frontier.suppers
func phase(v)->int:return logbook(v).phase(v.id)
func choice(v)->int:return logbook(v).flavour(v.id)
func inside()->bool:return is_instance_valid(room) and not room.is_queued_for_deletion()
func brewed(id:int,flavour:int)->bool:
 return inside() and id==_id and room.pot.brewed(id,flavour)

func attach(v)->void:
 if is_instance_valid(street) or not v.shore.town or v.entry.kind!="island":return
 if not v.ship.store.frontier.serviced(v.ship.flight.expedition.plan,v.id%6):return
 var town=v.shore.town
 var script:=load("res://scripts/promenade/street.gd")
 if not script:return
 street=script.new()
 town.add_child(street);street.mount(town,v.entry)
 if street.route.size()<2:
  street.drop();street.queue_free();street=null;return
 _id=v.id
 town.to_table=street.route.duplicate()
 _outbound={"waypoints":town.to_table}
 var home:PackedVector3Array=town.to_table.duplicate()
 home[0]=v.shore.gate
 _inbound={"waypoints":home}
 street.stage(logbook(v).stage(v.id))
 v.Shore.layer(street)
 if v.ship.store.tracked_job==Book.key(v.id) and phase(v) in [Book.INVITED,Book.CHOSEN,Book.SERVED]:v.guide=PORCH

func ready(v)->bool:
 return is_instance_valid(street) and _id==v.id and v.active and not inside() and not (v.shop or v.room or v.under.room or v.waterfront.on_deck() or v.waterfront.busy())

func porch(v,at:Vector3)->bool:
 if not ready(v) or not v.visiting:return false
 var q:Vector3=street.door.affine_inverse()*at
 return q.z>=.1 and absf(q.y)<.43 and absf(q.x)<.84 and q.length_squared()<=1.69

func location(v,key:String,at:Vector3)->Vector3:
 if inside():return Room.OFFSET+Room.SPOTS.get(key,Room.WAKE)
 if key==PORCH:
  if v.shore.away and v.descent.path.ready():return v.descent.path.turn(v.shore,key,at)
  return v.Lines.turn(_outbound,at,true,street.door.origin)
 return v.Lines.turn(_inbound,at,false,v.shore.gate)

func walking_back(v)->bool:
 return _back and v.guide=="ship" and not v.shore.away and ready(v)

func distance(v,at:Vector3,way:Vector3,to_house:bool)->float:
 if to_house:return v.Lines.remaining(_outbound,at,true,way,street.door.origin)
 return v.Lines.remaining(_inbound,at,false,way,v.shore.gate)

func nearest(v)->String:
 return Room.nearby(v.local()-Room.OFFSET) if inside() else ""

func next(v)->String:
 match phase(v):
  Book.INVITED:return "meet_shelf"
  Book.CHOSEN:return "meet_stove"
  Book.SHARED:return "meet_door"
 return "meet_table"

func goal(v)->String:
 if not inside():return PORCH
 return v.guide if Room.SPOTS.has(v.guide) else next(v)

func guide(v,key:String)->void:
 v.close_menu()
 v.guide=key
 v.notify(label(key))

func enter(v)->void:
 if v.nearby()!=PORCH or not ready(v):return
 var next_room:=Room.new()
 if not next_room.prepare():
  next_room.free()
  v.notify(v.Log.t("Check the current assignment"));return
 v.close_menu();v.abort_contacts()
 _before={"at":v.local(),"yaw":v.ship.walker.yaw,"pitch":v.ship.walker.pitch}
 _back=false
 room=next_room
 v.shore.add_child(room)
 room.build(v)
 v.guide="meet_table" if phase(v)==Book.SHARED else next(v)
 v.notify(label(v.guide))

func drop(v)->void:
 _back=false
 if not inside():return
 room.drop(v);room=null
 _before.clear()
 v.guide=""

func release(v)->void:
 drop(v)
 if is_instance_valid(street):street.drop()
 street=null;_id=-1;_outbound.clear();_inbound.clear()

func leave(v)->void:
 if not inside() or nearest(v)!="meet_door":return
 var at:Vector3=street.route[-1]
 var front:Vector3=street.door.basis.z
 var pitch:float=_before.pitch
 v.close_menu();drop(v)
 v.Exchange.place(v,at,atan2(-front.x,-front.z))
 v.ship.walker.pitch=pitch
 v.guide="ship";_back=true
 v.ship.sound.cue("lift",-11.,1.06)

func use(v,key:String)->void:
 if key==PORCH:enter(v);return
 if not inside() or key!=nearest(v):return
 if key=="meet_door":leave(v);return
 Speech.open(v,self,key)

func tick(v,dt:float)->void:
 if not room.tick(v,dt):
  v.reset_position();v.notify(v.Log.t("Back on the landing pad"))

func daylight(v,dt:float,camera:Camera3D)->void:
 if is_instance_valid(street) and street.is_visible_in_tree():
  street.tick(dt,camera.global_position,v.shore.town._day)

func routes(v,rows:Array)->void:
 if not ready(v):return
 var route:=["meal_show",t("Find the kitchen"),v.id]
 if rows.size()<8:
  rows.insert(mini(3,rows.size()),route)
  return
 # The last row is reserved for Back on a nine-row handheld menu.
 var end:Array=rows.pop_back()
 var extra:=[end] if end[0]!="tide_more" else [end[3],end[4]]
 extra.append(route)
 rows.append(["meal_paths",v.tidal.t("More paths"),v.id,extra])

func options(v)->void:
 var rows:=[]
 for key:String in ["meet_table","meet_shelf","meet_stove","meet_door"]:
  rows.append(["meal_find",label(key),v.id,key])
 rows.append_array([["recover",v.t("Back to pad") if not v.shore.away else v.Descent.t("Back to ship")],
  ["leave",v.t("Return to helm")],["close",v.t("Back")]])
 v.open_menu(rows,"",false)
