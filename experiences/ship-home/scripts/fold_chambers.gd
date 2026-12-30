# SPDX-License-Identifier: GPL-3.0-or-later
extends "fold_paths.gd"
## The permanent rim is part of the safety graph. Moving decks add shortcuts
## between two existing pads only. No portal or checkpoint rides a moving part.
const SERIES:=["Orrery","Escapement","Tidewheel"]
const JOIN_TIME:=1.85
const LIP:=3.6
var chambers:Array[Dictionary]=[]
var inner:Dictionary[int,int]={}
var hatches:Dictionary[int,int]={}
var drives:Dictionary[int,int]={}
var active:=-1
var mechanism
var travel:=0.
var assembling:=false
const Ledger=preload("meridian_watch/inscription.gd")
var regulator:=-1
var watch

func branch(n:int) -> void:
 super.branch(n)
 var wing:=wings[n]
 var stream:="nest/"+str(n)+"/"
 var depth:=1+int(sample(stream+"depth")<.5)
 var gate:=add_node(SIGN[n]+" aperture",nodes[wing.hall].p+Vector3.FORWARD*4.,1.6,"aperture"+str(n))
 rooms[gate]=n;hatches[gate]=n
 wing.hatch=gate;wing.cells=[]
 for j in depth:
  var idx:=chambers.size()
  var radius:=13.+floori(sample(stream+"radius")*5.)+j
  var side:=(-1. if sample(stream+"side")<.5 else 1.)*(1. if j==0 else -1.)
  var style:=(floori(sample(stream+"style")*3.)+n+j)%3
  var c:=Vector3((210.+j*108.)*wing.sign,0.,-165.)
  var axis:=Vector3.BACK*radius
  var label:String=SIGN[n]+" "+SERIES[style]
  var entry:=add_node(label,c+axis+Vector3.BACK*6.,1.85,"ring"+str(idx))
  var near:=add_node("Bridge control",c+axis,1.92,"near"+str(idx))
  var far:=add_node("Bridge control",c-axis,1.92,"far"+str(idx))
  var goal:=add_node(SIGN[n]+" heart" if j==depth-1 else "Inner aperture",c-axis+Vector3.FORWARD*6.,1.8,"heart"+str(idx))
  for id:int in [entry,near,far,goal]:
   rooms[id]=n;inner[id]=idx
  drives[near]=idx;drives[far]=idx
  pair(gate,entry);gate=goal
  var rim:=PackedVector3Array()
  var height:=1.6+sample(stream+"rise/"+str(j))*1.8
  for k in 33:
   var angle:=PI*k/32.
   rim.append(c+Vector3(side*radius*sin(angle),height*pow(sin(angle),2.),radius*cos(angle)))
  rim[0]=nodes[near].p;rim[32]=nodes[far].p
  chambers.append({"wing":n,"center":c,"radius":radius,"side":side,"style":style,
   "entry":entry,"near":near,"far":far,"goal":goal,"last":j==depth-1,"level":j+1,
   "rim":rim,"deck":PackedInt64Array(),"joined":false,"shown":false})
  wing.cells.append(idx)
  # This instrument lives on the fixed apron between the far wheel and
  # the heart. Never put it on the movable span or in a portal's radius.
  if idx==0 and key==Ledger.Recorder.Sight.Catalog.SITES[0].key:
   regulator=add_node(Ledger.t("badge"),nodes[far].p+Vector3(-side*2.43,0.,-2.15),1.29,"regulator")
   rooms[regulator]=n;inner[regulator]=idx
   chambers[idx].regulator=regulator

func wire() -> void:
 super.wire()
 for wing in wings:
  link(wing.hall,wing.hatch,PackedVector3Array([nodes[wing.hall].p,nodes[wing.hatch].p]),"dial")
 for cell in chambers:
  for ends:Array in [[cell.entry,cell.near],[cell.far,cell.goal]]:
   var a:Vector3=nodes[ends[0]].p;var b:Vector3=nodes[ends[1]].p
   link(ends[0],ends[1],PackedVector3Array([a,a.lerp(b,.5),b]),"approach")
  link(cell.near,cell.far,cell.rim,"rim")
  if cell.has("regulator"):
   link(cell.far,regulator,PackedVector3Array([nodes[cell.far].p,nodes[regulator].p]),"approach")
  # Keep the bridge out of spans. Prove that walking out works even
  # when all bridges are absent, then add its optional navigation points.
  var prev:int=cell.near
  for j in range(1,16):
   var id:=guide.get_available_point_id()
   guide.add_point(id,nodes[cell.near].p.lerp(nodes[cell.far].p,j/16.))
   guide.connect_points(prev,id);guide.set_point_disabled(id,true)
   cell.deck.append(id);prev=id
  guide.connect_points(prev,cell.far)

func locked(i:int,flags:int) -> bool:
 if inner.has(i) or hatches.has(i):return (flags & (1<<rooms[i]))==0
 return super.locked(i,flags)

func all_routes_safe() -> bool:
 for cell in chambers:
  var incoming:int=gates.get(cell.entry,-1)
  if incoming<0 or gates.get(incoming,-1)!=cell.entry:return false
  if not cell.last and not gates.has(cell.goal):return false
  if cell.rim[0]!=nodes[cell.near].p or cell.rim[-1]!=nodes[cell.far].p:return false
  for j in range(1,cell.rim.size()):
   var step:Vector3=cell.rim[j]-cell.rim[j-1]
   if not step.is_finite() or step.length()>2. or absf(step.y)>step.length()*.35:return false
 return super.all_routes_safe()

func clear_chambers() -> void:
 chambers.clear();inner.clear();hatches.clear();drives.clear()
 regulator=-1;watch=null

func reveal(n:int) -> void:
 super.reveal(n)
 _describe_dial(n)

func _describe_dial(n:int) -> void:
 places[nodes[wings[n].hall].kind]=L.t("You can scan the dial here or take the passage beneath it into the moving halls.","relic")

func heart_id(n:int) -> String:
 return "heart-"+key+"-"+str(n)

func chart_cell(idx:int) -> void:
 var cell:=chambers[idx]
 cell.shown=true
 _describe_cell(cell)

func _describe_cell(cell:Dictionary) -> void:
 if cell.has("regulator"):
  nodes[regulator].name=Ledger.t("badge")
  places.regulator=Ledger.t("reason")
 places[nodes[cell.entry].kind]=L.t("The path around the rim is always open. You can work the central bridge from either end.","relic")
 if cell.last:
  places[nodes[cell.goal].kind]=L.t("Scan the floating heart. To get back, cross the hall to the turquoise ring at the entrance.","relic")

func set_deck(cell:Dictionary,value:bool) -> void:
 cell.joined=value
 for id in cell.deck:guide.set_point_disabled(id,not value)
 mechanism.floor_body.collision_layer=mechanism.layer if value else 0

func enter_cell(h,id:int) -> void:
 watch=null
 if active>=0:
  mechanism.root.hide();mechanism.root.queue_free()
  mechanism=null
 active=inner.get(id,-1)
 travel=0.
 if active<0:return
 chart_cell(active)
 var cell:=chambers[active]
 mechanism=load("res://scripts/fold_engine.gd").new()
 mechanism.build(self,cell,h.flight.WALK_LAYER)
 set_deck(cell,cell.joined)
 assembling=cell.joined
 mechanism.pose(1. if cell.joined else 0.,0.)
 if cell.has("regulator"):
  watch=preload("meridian_watch/station.gd").new()
  watch.mount(mechanism.root,mechanism.flank,cell.radius)
  watch.follow(h,1. if cell.joined else 0.)

func drive(h,id:int) -> void:
 if active!=drives[id] or travel>0. or not h.walker.is_on_floor():return
 var cell:=chambers[active]
 assembling=not cell.joined
 travel=JOIN_TIME
 if not assembling:set_deck(cell,false)
 update_guide(frame.to_local(h.walker.global_position))
 if assembling:h.notify(L.t("The bridge plates are swinging into place.","relic"))
 else:h.notify(L.t("The bridge is folding up. Follow the lights around the rim.","relic"))

func tick_cell(h,dt:float) -> void:
 if active<0 or h.computer.visible:return
 var cell:=chambers[active]
 var fraction:=1. if cell.joined else 0.
 if travel>0.:
  travel=maxf(0.,travel-dt)
  fraction=1.-travel/JOIN_TIME if assembling else travel/JOIN_TIME
  if travel<=0.:
   set_deck(cell,assembling)
   update_guide(frame.to_local(h.walker.global_position))
   if assembling:h.notify(L.t("The plates have locked together. You can cross now.","relic"))
 mechanism.pose(fraction,dt)
 if watch:watch.follow(h,fraction)

func chamber_caption(id:int) -> String:
 if drives.has(id):
  if travel>0.:return "Joining bridge" if assembling else "Folding bridge"
  return "Fold bridge" if chambers[drives[id]].joined else "Join bridge"
 if hatches.has(id) or chambers[inner[id]].goal==id:return "Enter "+nodes[gates[id]].name
 var parent:int=gates[id]
 return "Return to "+(HALL[hatches[parent]] if hatches.has(parent) else nodes[chambers[inner[parent]].entry].name)
