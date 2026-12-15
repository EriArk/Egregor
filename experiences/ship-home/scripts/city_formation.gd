# SPDX-License-Identifier: GPL-3.0-or-later
extends "island_trail.gd"
## A fragment is a compact street graph connected to a known harbour.
## All height changes and broken spans are chosen before any mesh is made.
const Ranch=preload("res://scripts/ranch_plan.gd")
const Atoll=preload("res://scripts/atoll_plan.gd")
const REV:=1
const HALF:=8.
const STOREY:=4.8
const TOWER:=6.8
const RAMP_X:=3.8
const RUN:=4.8
const STYLES:={"glass-atoll":"prism","ember-isle":"kiln","copper-steps":"verdigris"}
const NAMES:={"prism":"The refracted court","kiln":"The fallen meridian","verdigris":"The suspended archive"}
const ECHOES:={"prism":"echo-tide","kiln":"echo-noon","verdigris":"echo-bells"}
var motif:String
var origin:Vector3
var wing:int
var rows:int
var stride:float
var lots:Dictionary[Vector2i,int]={}
var streets:Array[Dictionary]=[]
var upper:Dictionary[int,int]={}
var samples:Dictionary={}
var gates:Dictionary[int,Array]={}
var edges:Array[Dictionary]=[]
var gap_lines:Array[PackedVector3Array]=[]

static func enabled(place:String,form:String,frontier:bool) -> bool:
 return STYLES.has(place) or (frontier and form=="mesa")

func node_at(cell:Vector2i) -> Vector3:return nodes[lots[cell]].p

func way(a:int,b:int,type:String) -> void:
 edges.append({"a":a,"b":b,"kind":type})

func chamber(cell:Vector2i) -> void:
 var side:=cell.x
 var p:=node_at(cell)
 var top:=p+Vector3.UP*STOREY
 var exit_id:=add_node("Bell gallery" if side>0 else "",top,0.,"gallery" if side>0 else "turn")
 upper[side]=exit_id
 var heel:=Vector3(side*RAMP_X,0.,-RUN)
 var foot:=add_node("",p+heel,0.,"turn")
 var head:=add_node("",top+Vector3(side*RAMP_X,0.,RUN),0.,"turn")
 # Keep both turns on the landings, beyond the handrails.
 var outer:=RUN+.89
 var start:=add_node("",p-Vector3.BACK*outer,0.,"turn")
 var toe:=add_node("",p+Vector3(side*RAMP_X,0.,-outer),0.,"turn")
 var lip:=add_node("",top+Vector3(side*RAMP_X,0.,outer),0.,"turn")
 var balcony:=add_node("",top+Vector3(0.,0.,outer),0.,"turn")
 way(lots[cell],start,"hall")
 way(start,toe,"hall")
 way(toe,foot,"hall")
 way(foot,head,"stair")
 way(head,lip,"hall")
 way(lip,balcony,"hall")
 way(balcony,exit_id,"hall")

func roads() -> void:
 # Join compatible street sockets in seeded order. The central breach is
 # reserved even if an extra link would make for a shorter walk.
 var groups:Dictionary={}
 var candidates:Array[Dictionary]=[]
 for cell:Vector2i in lots:
  var a:=lots[cell];groups[a]=a
  for dir in [Vector2i.RIGHT,Vector2i.DOWN]:
   var other:Vector2i=cell+dir
   if not lots.has(other):continue
   # No doors behind the ramps on the two outer walls.
   if dir==Vector2i.RIGHT and cell.y==1 and (cell.x< -1 or cell.x>=1):continue
   var priority:=sample("road/%d/%d/%d"%[cell.x,cell.y,dir.x])
   var breach:bool=cell==Vector2i.ZERO and dir==Vector2i.DOWN
   candidates.append({"a":a,"b":lots[other],"order":priority,"breach":breach})
 candidates.sort_custom(func(a,b):return a.order<b.order)
 for edge in candidates:
  var a:int=edge.a;var b:int=edge.b
  var intact:bool=not edge.breach and (groups[a]!=groups[b] or sample("loop/%d/%d"%[a,b])<.32)
  var axis:Vector3=nodes[b].p-nodes[a].p;axis.y=0.;axis=axis.normalized()
  var begin:Vector3=nodes[a].p+axis*HALF
  var end:Vector3=nodes[b].p-axis*HALF
  streets.append({"start":begin,"end":end,"intact":intact})
  if intact:
   var retired:int=groups[b]
   for id in groups:
    if groups[id]==retired:groups[id]=groups[a]
   gates[a].append(axis);gates[b].append(-axis)
   way(a,b,"street")
  else:
   gap_lines.append(PackedVector3Array([begin,end]))

func trace(a:int,b:int,kind:String) -> void:
 var p:Vector3=nodes[a].p;var q:Vector3=nodes[b].p
 var flat:=q-p;flat.y=0.
 var width:=flat.length()
 var apron:=HALF if kind=="street" else (TOWER if kind=="flyover" else 0.)
 var end:=HALF if kind in ["viaduct","street"] else 0.
 var pts:=PackedVector3Array()
 var n:=ceili(width)
 for i in n+1:
  var t:=float(i)/n
  var v:=p.lerp(q,t)
  v.y=lerpf(p.y,q.y,clampf((t*width-apron)/(width-apron-end),0.,1.))
  pts.append(v)
 link(a,b,pts,kind)

func build(place:String,coast,terrain:Array) -> void:
 key=place;seed_key=key+"/city-shard/v"+str(REV)
 motif=STYLES.get(key,["prism","kiln","verdigris"][floori(sample("kit")*3.)])
 title=NAMES[motif]
 wing=2 if motif=="verdigris" else 1
 rows=4 if motif=="kiln" else 3
 stride=26.+floorf(sample("spacing")*4.)
 # Stay beyond the last shoreline on each street axis, away from the
 # settlement on the east side and clear of the ship's descent cylinder.
 var start:=Vector3(-39.,.04,59.)
 var shore:=start.z
 for x in range(-wing,wing+1):
  for z in range(int(terrain[0]*1.4),int(shore),-1):
   if is_finite(coast.shore_height(Vector2(start.x+x*stride,z),terrain[0],terrain[1],terrain[2])):
    shore=z;break
 origin=Vector3(start.x,13.+floorf(sample("rise")*6.),maxf(116.,shore+32.))
 places={"archive":"Look inside the lower hall for the illuminated tablets.",
  "skywalk":"Use either indoor ramp to cross above the broken street.",
  "gallery":"Scan the suspended bell on the upper landing.",
  "echo":"Scan the moving imprint beneath the broken ring.",
  "court":"The old avenue ends here. Both side streets lead inland.",
  "pad":"Return to the harbour and boarding lift."}
 var pad:=add_node("Landing pad",PAD,0.,"pad")
 var entry:=add_node("",start,0.,"entry")
 for z in rows:
  for x in range(-wing,wing+1):
   # A missing outer block changes the street network and silhouette.
   # Protect both halls and the central dial from erosion.
   if z==rows-1 and motif!="prism" and x==(-wing if sample("erosion")<.5 else wing):continue
   var cell:=Vector2i(x,z)
   var story:=z==1 and absi(x)==1
   var height:=floorf(4.*sample("level/%s"%cell))*.65 if cell!=Vector2i.ZERO else 0.
   if story:height=1.4
   if x==0 and z==1:height=0.
   if z>=2:height+=(z-1)*2.15
   var p:=origin+Vector3(x*stride,height,z*stride)
   var name_id:="turn";var label:=""
   if cell==Vector2i.ZERO:name_id="court";label="Old avenue"
   if cell==Vector2i(-1,1):name_id="archive";label="Archive"
   if cell==Vector2i(0,rows-1):name_id="echo";label="Last echo"
   var id:=add_node(label,p,HALF,name_id)
   lots[cell]=id;gates[id]=[]
 gates[lots[Vector2i.ZERO]].append(Vector3.FORWARD)
 way(pad,entry,"path");way(entry,lots[Vector2i.ZERO],"viaduct")
 roads()
 for side in [-1,1]:chamber(Vector2i(side,1))
 var peak:=node_at(Vector2i(0,1))+Vector3.UP*(STOREY+4.2)
 var apex:=add_node("Skywalk",peak,0.,"skywalk")
 for side in [-1,1]:way(upper[side],apex,"flyover")
 if key==Ranch.KEY:Ranch.stops(self)
 elif key==Atoll.KEY:Atoll.stops(self)
 for edge in edges:trace(edge.a,edge.b,edge.kind)
 if key==Ranch.KEY:Ranch.routes(self)
 elif key==Atoll.KEY:Atoll.routes(self)
 samples={"echo-script":nodes[stops.archive].p+Vector3(2.,1.36,3.),
  "echo-chime":nodes[stops.gallery].p+Vector3(1.8,1.7,-3.8),
  ECHOES[motif]:nodes[stops.echo].p+Vector3(0.,1.65,3.5)}

func valid() -> bool:
 if gap_lines.is_empty() or samples.size()!=3:return false
 for i in nodes.size():
  if guide.get_id_path(stops.pad,i).is_empty():return false
 for street in streets:
  var d:Vector3=street.end-street.start
  if absf(d.y)>Vector2(d.x,d.z).length()*.5:return false
 return true

func update_guide(p:Vector3) -> void:
 super.update_guide(p)
 if destination<0:return
 # Keep the waypoint on the near landing until the pilot clears the rail.
 var path:=route(p,destination)
 for i in range(1,path.size()-1):
  if path[i].distance_to(p)>7.:break
  if path[i].distance_to(p)<.48:continue
  if path[i-1].direction_to(path[i]).dot(path[i].direction_to(path[i+1]))<.72:
   next_step=path[i];return

func project(p:Vector3) -> Vector2:
 if key==Atoll.KEY and (p.z<=PAD.z or Atoll.AREA.has_point(Vector2(p.x,p.z))):
  return Vector2((origin.x-PAD.x)*.45+(PAD.x-p.x)*1.83,stride*.91+(PAD.z-p.z)*2.07)
 if key==Ranch.KEY and p.z<=PAD.z:
  return Vector2((origin.x-PAD.x)*.45+(PAD.x-p.x)*1.66,stride*.91+(PAD.z-p.z)*2.36)
 var rel:=p-origin
 if rel.z<0.:return Vector2(-rel.x*.45,-rel.z/(origin.z-PAD.z)*stride*.91)
 var lift:=smoothstep(2.2,STOREY+1.,rel.y)*(1.-smoothstep(6.,11.,absf(rel.z-stride)))
 return Vector2(-rel.x,-rel.z-lift*stride*.46)
