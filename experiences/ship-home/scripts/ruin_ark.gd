# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_machine.gd"
## Independent arks drift in relic slots. Their lifts and paths run on a
## separate bus from the habitat, so every number/order of repairs is safe.
const Z:=Vector3.BACK
const U:=Vector3.UP
const BASIN:=Vector3(0,0,155)
var reef:=false
var repaired:=0
var tier:Array[Dictionary]=[]
var biology
var beacon:Node3D
var clock:=0.

func generate(spec:Dictionary) -> void:
 key=spec.key;reef=spec.style=="reef";decks=spec.decks
 seed_key="ark/v1/"+key
 station("Dock",Vector3.ZERO,"pad",0)
 station("Return gate",Z*27.,"gate",0)
 var start:=station("Lower court",Z*78.,"court",0)
 var angle:=PI
 var y:=0.
 var turn:=1. if sample("hand")>.5 else -1.
 for i in decks:
  var k:=str(i)
  if i>0:
   y+=22.+floorf(sample("rise/"+k)*9.)
   var lift:=station("Down "+str(i),nodes[start].p+U*(y-nodes[start].p.y),"down"+k,i)
   lifts[lift]=start;lifts[start]=lift
   start=lift
  var spread:=PI+turn*(sample("turn/"+k)-.5)*1.25
  var tip:=BASIN+Z.rotated(U,angle+spread)*(65.+22.*sample("end/"+k))+U*y
  var corners:Array[int]=[]
  var feed:=int(sample("drive/"+k)>.5)
  for side in 2:
   var phi:=angle+spread*.5+side*PI
   var p:=BASIN+Z.rotated(U,phi)*(54.+38.*sample("curve/"+k+"/"+str(side)))+U*y
   var pump:=feed==side
   var label:=("Tide lock" if reef else "Solar vane") if pump else ("Nursery" if reef else "Orchard")
   var id:=station(label+" "+str(i+1),p,("pump" if pump else "nest")+k,i,0 if pump else 1)
   corners.append(id)
   if pump:circuit.append(id)
  var last:=i+1==decks
  var end:=station("Crown" if last else "Up "+str(i+2),tip,"crown" if last else "up"+k,i)
  tier.append({"entry":start,"exit":end,"pump":corners[feed],"nest":corners[1-feed],"y":y})
  floors.append(PackedInt32Array([start,corners[0],corners[1],end]))
  start=end;angle+=spread
 # All named nodes must precede intermediate A* points.
 for i in 2:
  var line:=PackedVector3Array()
  for j in 25:line.append(nodes[i].p.lerp(nodes[i+1].p,j/24.))
  link(i,i+1,line,"pier")
 for i in decks:
  var ids:=floors[i]
  if i>0:
   var down:=ids[0];var prev:int=lifts[down]
   link(prev,down,PackedVector3Array([nodes[prev].p,nodes[down].p]),"lift")
  for middle in [ids[1],ids[2]]:
   gallery(ids[0],middle)
   gallery(middle,ids[3])
 scan_at=nodes[start].p+outward(start)*3.+U*1.68
 sync({})

func outward(id:int) -> Vector3:
 var dir:Vector3=nodes[id].p-BASIN
 dir.y=0.
 return dir.normalized()

func gallery(a:int,b:int) -> void:
 var p:Vector3=nodes[a].p;var q:Vector3=nodes[b].p
 var pivot:=BASIN+U*p.y
 var v:=p-pivot;var w:=q-pivot
 var arc:=v.signed_angle_to(w,U)
 var swell:float=(sample("swell/"+str(a)+"/"+str(b))-.42)*16.
 var path:=PackedVector3Array()
 var count:=ceili(absf(arc)*maxf(v.length(),w.length())/2.)
 for j in count+1:
  var t:=float(j)/count
  var radial:=lerpf(v.length(),w.length(),t)+swell*sin(t*PI)
  path.append(pivot+v.normalized().rotated(U,arc*t)*radial)
 path[0]=p;path[-1]=q
 link(a,b,path,"gallery")

func navigable() -> bool:
 # Ignore the shortcut and reject paths that need a jump, a one-way lift
 # or a passage through the central tower. Each level is a complete loop.
 if nodes.size()!=2+4*decks or spans.size()!=1+5*decks:return false
 var seen:={0:true}
 for edge in spans:
  if edge.points[0]!=nodes[edge.a].p or edge.points[-1]!=nodes[edge.b].p:return false
  if not seen.has(edge.a):return false
  if edge.kind=="lift":
   if lifts.get(edge.a)!=edge.b or lifts.get(edge.b)!=edge.a:return false
   if not (nodes[edge.b].p-nodes[edge.a].p).is_equal_approx(U*(nodes[edge.b].p.y-nodes[edge.a].p.y)):return false
  else:
   var p:Vector3=edge.points[0]
   for q:Vector3 in edge.points:
    if not q.is_finite() or p.distance_to(q)>2.7 or absf(q.y-p.y)>.01:return false
    if edge.kind=="gallery" and Vector2(q.x,q.z-BASIN.z).length()<41.:return false
    p=q
  seen[edge.b]=true
 return seen.size()==nodes.size()

func live(i:int) -> bool:return (repaired & (1<<i))!=0

func connected(i:int) -> bool:return nodes[i].glyph==0 and live(nodes[i].deck)

func unlocked(_i:int) -> bool:return true

func sync(records:Dictionary) -> void:
 repaired=int(records.get(key,{}).get("habitats",0))
 power=0
 for i in decks:
  if live(i):power+=1
 title=("Reef" if reef else "Canopy")+"   ·   %d / %d restored"%[power,decks]
 if beacon:beacon.visible=complete()
 if biology:biology.sync(repaired)
 for k in places:
  var id:int=stops[k];var deck:int=nodes[id].deck
  if k=="pad":places[k]="Take the boarding lift back to your ship."
  elif k in ["crown","gate"]:places[k]="Direct return gate online." if complete() else "Restore the habitats for a shortcut. Lifts always run."
  elif k.begins_with("pump"):
   var target:String=nodes[tier[deck].nest].name
   if live(deck):places[k]="Follow the lights to "+target+"."
   else:places[k]="Open the lock to feed the coral." if reef else "Unfold the vane to bring light to the orchard."
  elif k.begins_with("nest"):places[k]="Call a visitor to the perch and scan it." if live(deck) else "The perch is quiet. Find "+nodes[tier[deck].pump].name+"."
  else:places[k]="Both galleries connect to the next lift."

func nearby(pos:Vector3) -> String:
 var id:=super.nearby(pos)
 return "" if id=="machine/court" else id

func caption(id:int) -> String:
 var n:=nodes[id]
 if lifts.has(id):return ("Ascend" if lifts[id]>id else "Descend")+"  ·  Level "+str(nodes[lifts[id]].deck+1)
 if n.kind in ["gate","crown"]:
  if complete():return "Fold to "+("crown" if n.kind=="gate" else "dock")
  return "Find dormant habitat"
 if n.glyph==1:return "Call "+("a sailfin" if reef else "a lantern moth") if live(n.deck) else "Locate "+nodes[tier[n.deck].pump].name
 if connected(id):return "Locate "+nodes[tier[n.deck].nest].name
 return "Release tide lock" if reef else "Open solar vane"

func activate(h,id:int) -> void:
 var p:=frame.to_local(h.walker.global_position)
 var n:=nodes[id]
 if h.riding or p.distance_squared_to(n.p)>=5.5:return
 if lifts.has(id):
  plate.position=n.p;plate.show()
  h.walker.stop_maneuvers();h._ride(plate,nodes[lifts[id]].p.y)
  return
 if n.kind in ["gate","crown"]:
  if complete():super.activate(h,id);return
  for i in circuit:
   if not connected(i):
    direct(i,p);h.notify(nodes[i].name+"  ·  Level "+str(nodes[i].deck+1));return
 if n.glyph==1:
  if not live(n.deck):direct(tier[n.deck].pump,p);h.notify("Habitat asleep  ·  Follow the marker");return
  biology.call_to_perch(n.deck)
  h.notify("Look above the perch  ·  Scanner");return
 if n.glyph!=0:return
 if not live(n.deck):
  var before:Dictionary=h.store.relics.duplicate()
  h.store.relics[key]={"revision":Catalog.REVISION,"habitats":repaired | (1<<n.deck)}
  if not h.store.save(h.rows):
   h.store.relics=before;h.notify(h.store.error);return
  sync(h.store.relics)
  h.notify("Crown gate online" if complete() else "Habitat awake  ·  "+nodes[tier[n.deck].nest].name)
 direct(tier[n.deck].nest,p)

func habitat_tick(dt:float,visitor:Vector3) -> void:
 if not frame.is_visible_in_tree():return
 var local:=frame.to_local(visitor)
 if local.length_squared()>420.*420.:return
 clock=fmod(clock+dt,TAU*20.)
 biology.advance(dt,clock,local)
