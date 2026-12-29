# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A local interlude, open on an empty shore as well as a busy town.
## The field owns meshes and sound. This controller keeps no Node refs.
const Book=preload("ledger.gd")
const Call=preload("call.gd")
const Cards=preload("phrases.gd")
const SPOT:="tide_pool"
const HOME:="tide_home"
const RANGE:=1.72
var song:=Call.new()
var focus:=-1
var chosen:=""
var warning:=""
var _id:=-1
var _introduced:=false
var _point:=Vector3.INF

static func t(line:String)->String:return Book.t(line)
static func phase(v)->int:return v.ship.store.frontier.tides.phase(v.id)
static func site(v)->bool:
 return v.active and v.visiting and v.shore and v.shore.coast_life and not v.shore.coast_life.map.sites.is_empty() \
  and not (v.film or v.ride or v.descent.aiming or v.descent.rising or v.recording.watching or v.shop or v.room \
   or v.garden.room or v.under.room or v.waterfront.on_deck() or v.waterfront.busy() or ("supper" in v and v.supper.inside()) or ("guild" in v and v.guild.inside()) or v.hydro.inside() or v.commission.busy())

static func path(v)->bool:
 return site(v) and not v.shore.away and v.shore.coast_life.way.ready()

static func stop_at(v)->int:
 if not site(v):return -1
 return v.shore.coast_life.map.nearest(v.local(),RANGE)

func at_contact(v)->bool:
 return focus>=0 and v.contact==SPOT and _id==v.id and stop_at(v)==focus

func answered(v)->bool:return at_contact(v) and song.solved()

func attach(v)->void:
 leave()
 _id=v.id
 _introduced=false

func leave()->void:
 focus=-1;chosen="";warning=""
 song=Call.new()
 _point=Vector3.INF

func drop()->void:
 leave();_id=-1;_introduced=false

func goal(v)->String:
 if v.guide not in [SPOT,HOME] or not path(v):return ""
 if v.guide==HOME and v.local().distance_to(v.shore.gate)<2.06:return "ship"
 return v.guide

func location(v,key:String)->Vector3:
 var way=v.shore.coast_life.way
 var at:Vector3=v.local()
 var i:int=way.index_at(at,key==HOME)
 if i<0:return at
 if i==0 and key==HOME and at.distance_to(way.points[0])<.95:return v.shore.gate
 return way.points[i]

func metres(v,key:String)->float:
 var way=v.shore.coast_life.way
 return way.remaining(v.local(),key==HOME)+(way.points[0].distance_to(v.shore.gate) if key==HOME else 0.)

static func label(key:String)->String:
 return t("Tide pool") if key==SPOT else t("Back along the shore")

func options(v,rows:Array)->void:
 if not path(v):return
 var name:=t("Find a tide pool")
 var op:="tide_walk"
 if v.guide==SPOT:
  name=t("Back along the shore")
  op="tide_return"
 var choice:=[op,name,v.id]
 if rows.size()<8:rows.insert(mini(2,rows.size()),choice)
 else:
  # Keep the last choice reachable on a nine-row handheld menu.
  var final:Array=rows.pop_back()
  rows.append(["tide_more",t("More paths"),v.id,final,choice])

func _frame(v,bay:Dictionary)->void:
 if v.portrait_far>0.:return
 var eye:Camera3D=v.shore.lens
 v.shot=eye.transform;v.angle=eye.fov;v.portrait_far=eye.far
 eye.fov=44.;eye.far=160.
 var frame:Transform3D=bay.frame
 # Look back over the wet edge. Keep the observer, even if standing
 # closer than the approach mark, out of the instrument's silhouette.
 var p:Vector3=frame.affine_inverse()*v.local()
 var side:=1. if p.x<0. else -1.
 var lift:float=v.shore.coast_life.tide*.084
 var aim:=_point+Vector3.UP*(.202+lift)
 var offset:=frame.basis*Vector3(.32*side,.563,1.215)
 var pos:=aim+offset
 var camera:=Transform3D(Basis.IDENTITY,pos).looking_at(aim,Vector3.UP)
 # Leave the newborns above the tablet, with room for their bob and
 # for the tide to fall while the player reads.
 camera=camera.translated_local(Vector3(.436,-.118,0.))
 eye.transform=camera
 eye.reset_physics_interpolation()
 eye.make_current()

func _gesture(v,kind:String)->void:
 var shore=v.shore.coast_life
 if shore.sound:shore.sound.touch(kind,_point,.83)
 shore.pulse(focus,kind)

func observe(v)->void:
 if _id!=v.id or v.ship.paused or v.nearby()!=SPOT:return
 leave()
 focus=stop_at(v)
 if focus<0:return
 var bay:Dictionary=v.shore.coast_life.map.sites[focus]
 _point=bay.centre
 song.open(v.entry.habitat.seed)
 _gesture(v,"observe")
 _frame(v,bay)
 display(v)
 if phase(v)!=Book.UNSEEN:song.replay()

func _find(v)->String:
 var book=v.ship.store.frontier
 return book.t(book.Hold.GOODS[Book.FIND[v.entry.habitat.biome]][0])

func display(v)->void:
 var rows:=[]
 var stage:=phase(v)
 if stage==Book.UNSEEN:
  rows.append(["tide_hear",t("Listen to the shell"),v.id])
 elif stage==Book.HEARD:
  if not song.solved():
   for j in Call.N:rows.append(["tide_note",t(Call.MARKS[j]),v.id,j])
  elif chosen.is_empty():
   rows.append(["tide_decide",t("Shelter the young"),v.id,"release"])
   rows.append(["tide_decide",t("Keep the shed shell"),v.id,"gather"])
  else:
   rows.append(["tide_rethink",t("Choose again"),v.id])
   rows.append(["tide_confirm",t("Protect this pool") if chosen=="release" else t("Stow %s")%_find(v),v.id,chosen])
 if chosen.is_empty():
  if stage!=Book.UNSEEN:rows.append(["tide_replay",t("Listen again"),v.id])
  if path(v) and v.shore.coast_life.way.cove==focus:rows.append(["tide_return",label(HOME),v.id])
  rows.append(["close",v.t("Back")])
 v.open_menu(rows,SPOT,false)
 v.confirm=not chosen.is_empty()

func cancel(v)->bool:
 if v.contact==SPOT and not chosen.is_empty():
  chosen="";warning="";display(v);return true
 return false

func choice(v,row:Array)->void:
 if row.size()<3 or v.id!=_id or row[2]!=_id or v.ship.paused:return
 var action:String=row[0]
 if action=="tide_more" and row.size()==5:
  v.open_menu([row[3],row[4],["close",v.t("Back")]],"",false);return
 if action in ["tide_walk","tide_return"]:
  if not path(v):v.close_menu();return
  v.close_menu();_introduced=true
  v.guide=SPOT if action=="tide_walk" else HOME
  v.notify(label(v.guide));return
 if not at_contact(v) or v.nearby()!=SPOT:v.close_menu();return
 var stage:=phase(v)
 warning=""
 match action:
  "tide_hear":
   if stage!=Book.UNSEEN:return
   warning=v.ship.store.frontier.tides.change(v.ship,v.id,"hear")
   if not warning.is_empty():return
   display(v);song.replay()
  "tide_replay":
   song.replay()
  "tide_note":
   if stage!=Book.HEARD or row.size()!=4 or song.solved():return
   var note:int=row[3]
   if note<0 or note>=Call.N:return
   var yes:=song.reply(note)
   _sing(v,note,false)
   if yes and song.solved():display(v)
  "tide_decide":
   if not answered(v) or stage!=Book.HEARD or row.size()!=4 or row[3] not in ["gather","release"]:return
   chosen=row[3];display(v)
  "tide_rethink":cancel(v)
  "tide_confirm":
   if not v.confirm or not answered(v) or row.size()!=4 or row[3]!=chosen or chosen.is_empty():return
   warning=v.ship.store.frontier.tides.change(v.ship,v.id,chosen)
   if not warning.is_empty():return
   var saved:=chosen
   chosen=""
   # Play the response only after the write. Ordinary UI navigation
   # must not generate a physical gathering sound.
   _gesture(v,saved)
   display(v)
   if path(v) and v.shore.coast_life.way.cove==focus:v.guide=HOME
   elif v.guide==SPOT:v.guide=""

func hint(v,row:Array)->String:
 match row[0]:
  "tide_more":return t("Show the walking routes")
  "tide_walk","tide_return":
   if not path(v):return ""
   var home:bool=row[0]=="tide_return"
   return label(HOME if home else SPOT)+"   ·   %d m"%ceili(metres(v,HOME if home else SPOT))
  "tide_decide","tide_confirm":return t("The young stay here") if row[3]=="release" else _find(v)+"   ×1"
  "tide_note":return t("Follow the three marks from left to right")
  "tide_hear":return t("A call from the shallows")
  "tide_replay":return t("Hear the same three notes")
 return ""

func _sing(v,note:int,first:bool)->void:
 var life=v.shore.coast_life
 if life.sound:life.sound.whistle(note,_point,first)
 life.pulse(focus,"resonate")

func tick(v,dt:float)->void:
 if not site(v):return
 var life=v.shore.coast_life
 if not _introduced and path(v):
  _introduced=true
  if v.guide=="" and v.ship.store.tracked_job==Book.key(v.id) and phase(v)==Book.HEARD:v.guide=SPOT
 if focus>=0 and not at_contact(v):v.close_menu()
 if focus>=0:
  var note:=song.step(dt)
  if note>=0:_sing(v,note,song.cursor==0)
 life.apply(focus,phase(v),song.glow)

func paint(v,p)->void:
 Cards.draw(v,p,self)

