# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Port geometry is grouped by primitive and lighting. Colour travels with each instance.
const Plan:=preload("res://scripts/island_plan.gd")
const FILE:="res://data/island-settlements-v1.json"
var batches:Dictionary={}
var body:=StaticBody3D.new()
var depot:=Vector3.INF

static func catalog() -> Dictionary:
 var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(FILE))
 if data is Dictionary:return data
 push_error("Cannot load island settlements from "+FILE)
 return {}

func part(frame:Transform3D,offset:Vector3,size_m:Vector3,tint:String,roof:=false) -> void:
 var key:=(tint if tint in ["ffda94","99e4dc"] else "solid")+("/roof" if roof else "/box")
 if not batches.has(key):batches[key]=[]
 batches[key].append([frame*Transform3D(Basis.IDENTITY.scaled(size_m),offset),Color(tint)])

func collision(frame:Transform3D,size_m:Vector3) -> void:
 var collider:=CollisionShape3D.new()
 var shape:=BoxShape3D.new()
 shape.size=size_m
 collider.shape=shape
 collider.transform=frame
 body.add_child(collider)

func footbridge(lane:Vector3,door:Vector3) -> void:
 var direction:=door-lane
 var frame:=Transform3D(Basis.looking_at(direction,Vector3.UP,true),(lane+door)*.5)
 var size_m:=Vector3(.85,.10,direction.length())
 bridge_model(frame,size_m)
 collision(frame,size_m)

func bridge_model(frame:Transform3D,size_m:Vector3) -> void:
 part(frame,Vector3.ZERO,size_m,"83624c")
 var count:=clampi(ceili(size_m.z/.21),1,48)
 var pitch:=size_m.z/count
 for i in count:
  part(frame,Vector3(0,.054,(i-(count-1)*.5)*pitch),Vector3(.854,.017,pitch*.94),"ad865d" if i%3 else "bf966d")
 for side:float in [-1,1]:
  part(frame,Vector3(side*.394,.05,0),Vector3(.045,.042,size_m.z),"4d5148")

# Decorative timbers follow each parcel's dimensions and yaw. The depot's
# terminal, threshold and the path between houses remain free.
func joinery(frame:Transform3D,w:float,d:float,h:float,kind:String,display:bool) -> void:
 var rim:=d*.5
 var natural:=kind in ["quarters","growhouse","depot"]
 var post:="695e51" if natural else "364950"
 var band:="d6b67e" if natural else "e0d7b5"
 var eave:=w*.5+.17
 var pitch:=atan2(.64,eave)
 var length:=Vector2(eave,.64).length()
 for face:float in [-1,1]:
  var gable:=frame.translated_local(Vector3(0,h+.064,(rim+.19)*face))
  part(gable,Vector3.ZERO,Vector3(w,.088,.075),post)
  part(gable,Vector3.UP*.224,Vector3(.082,.43,.057),post)
  for side:float in [-1,1]:
   var brace:=gable.translated_local(Vector3(side*.23,.183,0)).rotated_local(Vector3.BACK,-side*.69)
   part(brace,Vector3.ZERO,Vector3(.59,.05,.052),band)
 part(frame,Vector3(0,h+.63,0),Vector3(.16,.12,d+.54),post)
 for sign_x:float in [-1,1]:
  var slope:=frame.translated_local(Vector3(sign_x*eave*.5,h+.30,0)).rotated_local(Vector3.BACK,-sign_x*pitch)
  for face:float in [-1,1]:
   part(slope,Vector3(0,0,face*(rim+.19)),Vector3(length+.06,.10,.09),post)
   part(slope,Vector3(0,.02,face*(rim+.242)),Vector3(length+.06,.025,.016),band)
  if kind!="growhouse":
   for strip in 4:
    part(slope,Vector3(length*(strip*.25-.375),.032,0),Vector3(.03,.022,d+.38),post)
  part(frame,Vector3(sign_x*eave,h-.02,0),Vector3(.11,.10,d+.5),post)
  part(frame,Vector3(sign_x*w*.5,.19,0),Vector3(.085,.22,d+.09),post)
  for z:float in [-rim+.09,rim-.09]:
   part(frame,Vector3(sign_x*w*.5,h*.5,z),Vector3(.12,h,.12),post)
   part(frame,Vector3(sign_x*w*.5,h-.13,z),Vector3(.16,.11,.17),band)
  if kind!="growhouse":
   for z in [-.26,.26]:
    part(frame,Vector3(sign_x*(w*.5+.045),h*.61,d*z),Vector3(.10,.67,.075),post)
   for level in [-.323,.323]:
    part(frame,Vector3(sign_x*(w*.5+.045),h*.61+level,0),Vector3(.10,.064,d*.58),post)
  part(frame,Vector3(-w*.22+.365*sign_x,.69,rim+.068),Vector3(.065,1.38,.075),band)
  part(frame,Vector3(0,.20,sign_x*rim),Vector3(w,.14,.05),post)
 # Tie the facade to the footings even when the plot stands on a slope.
 part(frame,Vector3(0,-.075,rim+.082),Vector3(w+.15,.19,.112),post)
 part(frame,Vector3(0,-.18,rim+.137),Vector3(w+.12,.034,.044),band)
 for side:float in [-1,1]:
  part(frame,Vector3(side*(w*.5-.14),-.388,rim+.079),Vector3(.18,.73,.14),post)
  part(frame,Vector3(side*(w*.5-.14),-.232,rim+.079),Vector3(.212,.074,.171),band)
  if kind in ["workshop","field_lab"]:
   for level in [.46,1.62]:
    part(frame,Vector3(side*w*.25,level,rim),Vector3(w*.5,.041,.024),band if level>1 else post)
   part(frame,Vector3(side*(w*.5-.13),h-.04,rim+.088),Vector3(.21,.16,.182),band)
 # A stepped door sill hides the cut where the sloping path meets the lot.
 part(frame,Vector3(-w*.22,.052,rim+.168),Vector3(1.04,.148,.339),post)
 part(frame,Vector3(-w*.22,.136,rim+.168),Vector3(1.06,.025,.34),band)
 for strip in 5:
  part(frame,Vector3(-w*.22,.301+.065*strip,rim+.065),Vector3(.49,.018,.025),post)
 if natural:
  for i in 8:
   var level:=.376+i*.161
   for face:float in [-1,1]:
    part(frame,Vector3(0,level,rim*face),Vector3(w,.009,.023),post)
    part(frame,Vector3(w*.5*face,level,0),Vector3(.023,.009,d),post)
 part(frame,Vector3(-w*.22,1.355,rim+.07),Vector3(.88,.082,.12),post)
 part(frame,Vector3(-w*.22,.966,rim+.065),Vector3(.49,.38,.021),"6faca8")
 part(frame,Vector3(-w*.22,.966,rim+.082),Vector3(.034,.4,.021),band)
 var lantern:=Vector3(-w*.22+.54,1.14,rim+.132)
 part(frame,lantern,Vector3(.115,.18,.113),"ffda94")
 for cap in [-.11,.11]:part(frame,lantern+Vector3.UP*cap,Vector3(.167,.05,.16),post)
 if kind!="depot":
  var window:=Vector3(w*.21,h*.61,rim+.085)
  part(frame,window,Vector3(.82,.55,.044),"395c64")
  for pane in 3:
   part(frame,window+Vector3((pane-1)*.263,.027,.024),Vector3(.226,.42,.017),"ffda94" if kind=="quarters" else "6faca8")
  part(frame,window+Vector3(0,-.31,.006),Vector3(.98,.067,.21),post)
  if not display and kind in ["quarters","growhouse"]:
   var trough:=window+Vector3(0,-.40,.09)
   part(frame,trough,Vector3(.916,.171,.251),"986f4c")
   for i in 8:
    var sprout:=frame.translated_local(trough+Vector3((i-3.5)*.105,.133,.071))
    part(sprout.rotated_local(Vector3.BACK,.45*sin(i*4.)),Vector3.ZERO,Vector3(.084,.15,.119),"719962" if i%2 else "4c7e5a")
    if i%3!=0:part(sprout,Vector3.UP*.081,Vector3(.065,.075,.061),"d99265" if i%2 else "efc478")
  var canopy:=frame.translated_local(Vector3(-w*.22,1.45,rim+.205)).rotated_local(Vector3.RIGHT,.22)
  for i in 7:
   part(canopy,Vector3((i-3)*.15,0,0),Vector3(.15,.056,.48),band if i%2==0 else post)

func cottage(lot:Dictionary,lane:Vector3,display:bool) -> void:
 var frame:=Transform3D(Basis(Vector3.UP,lot.yaw),Plan.point(lot.center))
 var w:=float(lot.width);var d:=float(lot.depth)
 var footing:=float(lot.footing)+0.35
 var height:=1.68 if lot.kind=="quarters" else 1.88
 # The model can vary independently of the saved door, the approach
 # and the two collision volumes (including on a replacement parcel).
 var front:=d*.5
 collision(frame.translated_local(Vector3.UP*(height-footing)*.5),Vector3(w,height+footing,d))
 collision(frame.translated_local(Vector3.UP*(height+.15)),Vector3(w,.30,d))
 house_model(frame,lot,footing,height,display)
 var entry:=frame*Vector3(-w*.22,.11,front+.04)
 footbridge(lane+Vector3.UP*.15,entry)
 if lot.kind=="depot":depot=frame*Vector3(w*.21,.76,front+.30)
 facade_model(frame,lot,height)

func house_model(frame:Transform3D,lot:Dictionary,footing:float,height:float,display:bool) -> void:
 var w:=float(lot.width);var d:=float(lot.depth)
 var wall:String={"growhouse":"85bcb4","workshop":"a96847","field_lab":"d2cec0","quarters":"d4b98e","depot":"708e87"}[lot.kind]
 var roof:String={"growhouse":"a5d7c7","workshop":"555c66","field_lab":"627d93","quarters":"a15e48","depot":"486c72"}[lot.kind]
 part(frame,Vector3(0,-footing*0.5,0),Vector3(w+.12,footing,d+.12),"72675e")
 part(frame,Vector3.UP*height*.5,Vector3(w,height,d),wall)
 part(frame,Vector3.UP*(height+.29),Vector3(w+.34,.64,d+.35),roof,true)
 joinery(frame,w,d,height,lot.kind,display)

func facade_model(frame:Transform3D,lot:Dictionary,height:float) -> void:
 var w:=float(lot.width);var d:=float(lot.depth)
 var front:=d*.5
 var door:=Vector3(-w*.22,.65,front+.025)
 part(frame,door,Vector3(.69,1.30,.07),"374f51")
 part(frame,door+Vector3(.19,.02,.05),Vector3(.05,.11,.05),"fac887")
 for side:float in [-1,1]:
  part(frame,Vector3(side*(w*.5-.07),height*.5,front+.04),Vector3(.10,height,.10),"695e51")
  part(frame,Vector3(side*(w*.5+.015),height*.61,0),Vector3(.06,.58,d*.52),"395c64")
  part(frame,Vector3(side*(w*.5+.05),height*.61,0),Vector3(.06,.64,.07),"d6b67e")
 match lot.kind:
  "depot":
   part(frame,Vector3(w*.21,.75,front+.10),Vector3(.64,.82,.24),"364950")
   var screen:=Vector3(w*.21,.81,front+.23)
   part(frame,screen,Vector3(.46,.31,.035),"203941")
   for i in 4:
    part(frame,screen+Vector3(-.144+i*.048,-.038+i*.018,.022),Vector3(.028,.067+i*.035,.011),"99e4dc")
   for i in 3:
    part(frame,screen+Vector3(.092,.06-i*.047,.022),Vector3(.139-i*.018,.018,.011),"99e4dc")
   part(frame,screen+Vector3(0,-.235,.034),Vector3(.54,.069,.145),"695e51")
   for i in 5:
    part(frame,screen+Vector3((i-2)*.085,-.192,.056),Vector3(.06,.018,.045),"ffda94" if i==4 else "e0d7b5")
   part(frame,Vector3(0,1.55,front+.39),Vector3(w*.85,.10,.88),"ddaa65")
   for i in 2:
    var crate:=Vector3(w*.41,.23,front+.32+i*.44)
    part(frame,crate,Vector3(.46,.46,.41),"986f4c")
    for edge in [-.16,.16]:
     part(frame,crate+Vector3.RIGHT*edge,Vector3(.044,.512,.448),"695e51")
    part(frame,crate+Vector3.BACK*.212,Vector3(.20,.12,.018),"e0d7b5")
    part(frame,crate+Vector3.UP*.22,Vector3(.48,.04,.43),"c79e70")
  "growhouse":
   for side:float in [-1,1]:
    part(frame,Vector3(side*(w*.5+.04),1.12,0),Vector3(.09,.97,d*.91),"6faca8")
    for pane in 4:
     part(frame,Vector3(side*(w*.5+.10),1.12,(pane-1.5)*d*.23),Vector3(.07,1.04,.055),"e0d7b5")
    part(frame,Vector3(side*(w*.5+.08),.63,0),Vector3(.15,.12,d*.97),"6b7959")
   for rib in 5:
    part(frame,Vector3(0,height+.31,(rib-2)*d*.22),Vector3(w+.37,.65,.065),"628b76",true)
  "workshop":
   part(frame,Vector3(w*.26,height+.47,-d*.24),Vector3(.32,1.17,.39),"505761")
   part(frame,Vector3(w*.26,height+1.07,-d*.24),Vector3(.50,.10,.54),"bf9565")
  "field_lab":
   # Louvered sun hood and a row of sealed specimens below the lab window.
   var bay:=Vector3(w*.21,height*.61,front+.17)
   var hood:=frame.translated_local(bay+Vector3(0,.405,.058)).rotated_local(Vector3.RIGHT,.22)
   for j in 5:
    part(hood,Vector3(0,.014,j*.088-.19),Vector3(1.22,.036,.067),"315868")
   for x in [-.49,.49]:
    part(hood,Vector3(x,-.018,-.02),Vector3(.038,.056,.49),"bf8351")
    part(frame,bay+Vector3(x,0,-.063),Vector3(.049,.74,.071),"315868")
   part(frame,bay+Vector3(0,-.37,.015),Vector3(1.12,.09,.334),"34545e")
   for j in 4:
    var sample:=frame.translated_local(bay+Vector3((j-1.5)*.218,-.213,.057))
    var jar:=Basis.IDENTITY.scaled(Vector3(.066,.216,.066))
    round_part(sample*Transform3D(jar,Vector3.ZERO),["468b86","ca8c53","65598c","6fa361"][j])
    round_part(sample*Transform3D(Basis.IDENTITY.scaled(Vector3(.073,.048,.073)),Vector3.UP*.10),"394b55")
    part(sample,Vector3(0,-.014,.064),Vector3(.071,.061,.008),"ffe2b4")
   part(frame,Vector3(-w*.27,height+.73,-d*.18),Vector3(.07,1.25,.07),"566977")
   for j in 3:
    part(frame,Vector3(-w*.27,height+1+j*.12,-d*.18),Vector3(.83-j*.17,.05,.05),"d1b780")
  "quarters":
   for side:float in [-1,1]:
    part(frame,Vector3(side*(w*.5+.16),1.35,0),Vector3(.36,.07,d*.66),"b27a59")
    part(frame,Vector3(side*(w*.5+.09),.69,0),Vector3(.20,.12,d*.62),"90734e")

func boardwalk(vertices:Array) -> void:
 for i in range(1,vertices.size()):
  var start:=Plan.point(vertices[i-1]);var end:=Plan.point(vertices[i])
  var frame:=Transform3D(Basis.looking_at(end-start,Vector3.UP,true),(start+end)*.5+Vector3.UP*.11)
  var length:=start.distance_to(end)
  var size_m:=Vector3(1.60,.18,length+.04)
  lane_model(frame,size_m,length,i)
  collision(frame,size_m)

func lane_model(frame:Transform3D,size_m:Vector3,length:float,i:int) -> void:
 part(frame,Vector3.ZERO,size_m,"af9471")
 for j in 8:
  part(frame,Vector3(0,.092,length*((j+.5)/8-.5)),Vector3(1.59,.012,.026),"7c6b59")
 if i%2==1:
  part(frame,Vector3(.85,.26,0),Vector3(.10,.69,.10),"536867")
  part(frame,Vector3(.85,.61,0),Vector3(.14,.08,.14),"ffda94")

static func lettering(parent:Node3D,frame:Transform3D,title:String,trade:=false) -> void:
 var label:=Label3D.new()
 label.text=title
 label.transform=frame
 label.pixel_size=.003;label.font_size=51 if trade else 54
 label.modulate=Color("f9dcaa" if trade else "fff0ce")
 label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 label.double_sided=false;label.outline_size=0
 label.visibility_range_end=36. if trade else 42.
 parent.add_child(label)

# Identify a district from the approach, without changing any walkable footprint.
func frontage(parent:Node3D,lot:Dictionary,district:Dictionary) -> void:
 var frame:=Transform3D(Basis(Vector3.UP,lot.yaw),Plan.point(lot.center))
 var rim:=Vector3(0,1.65,lot.depth*.5+.82)
 part(frame,rim,Vector3(lot.width*.87,.30,.10),"364950")
 part(frame,rim+Vector3.UP*.17,Vector3(lot.width*.87,.05,.12),district.color)
 lettering(parent,frame.translated_local(rim+Vector3.BACK*.055),district.title.to_upper())
 if not district.main:return
 for side:float in [-1,1]:
  var banner:=Vector3(side*lot.width*.42,1.04,lot.depth*.5+.16)
  part(frame,banner,Vector3(.27,.84,.065),district.color)
  for stripe in 2:
   part(frame,banner+Vector3(0,-.30+.1*stripe,.04),Vector3(.27,.04,.03),"ffda94")

# Add one trade workshop per district. Use a roof installation and a shallow
# display window so no work surface projects into the street or blocks a door.
const WORKS:={"mine":"ORE MILL","council":"REGISTRY","fishery":"SMOKEHOUSE","range":"CREAMERY",
 "research":"LABORATORY","nursery":"SEED BANK","homes":"BAKERY","lodge":"OUTFITTER"}
func tube(frame:Transform3D,a:Vector3,b:Vector3,r:float,tint:String) -> void:
 var v:=b-a
 var axes:=Basis(Quaternion(Vector3.UP,v.normalized())).scaled_local(Vector3(r,v.length(),r))
 round_part(frame*Transform3D(axes,(a+b)*.5),tint)

func industry(parent:Node3D,lot:Dictionary,district:Dictionary) -> void:
 var role:String=district.id
 if not WORKS.has(role):return
 var frame:=Transform3D(Basis(Vector3.UP,lot.yaw),Plan.point(lot.center))
 var ridge:=frame.translated_local(Vector3(0,2.53,0))
 var dye:String=district.color
 const DARK:="35494c"
 const COPPER:="ca8650"
 const PAPER:="f9dcaa"
 # Small outposts combine the workshop and local services under one roof.
 if lot.kind!="depot":
  var sign:=frame.translated_local(Vector3(0,1.71,lot.depth*.5+.21))
  part(sign,Vector3.ZERO,Vector3(2.1,.31,.13),DARK)
  for y in [-.155,.155]:part(sign,Vector3.UP*y,Vector3(2.13,.026,.155),COPPER)
  lettering(parent,sign.translated_local(Vector3.BACK*.069),WORKS[role],true)
  var sill:=frame.translated_local(Vector3(lot.width*.225,.67,lot.depth*.5+.41))
  part(sill,Vector3.ZERO,Vector3(1.04,.08,.31),DARK)
  for x in [-.425,.425]:
   tube(sill,Vector3(x,-.3,-.37),Vector3(x,-.035,.08),.03,COPPER)
  for i in 5:
   var p:=Vector3((i-2)*.194,.045,.018)
   match role:
    "fishery":
     tube(sill,p+Vector3.UP*.72,p+Vector3.UP*.53,.01,PAPER)
     var fish:=sill.translated_local(p+Vector3.UP*.39)
     round_part(fish.scaled_local(Vector3(.074,.158,.055)),"86bfc1" if i%2 else PAPER,true)
     round_part(fish.translated_local(Vector3(0,.08,.045)).scaled_local(Vector3.ONE*.013),DARK,true)
     part(sill,p+Vector3.UP*.228,Vector3(.14,.071,.04),PAPER,true)
    "mine":
     for tier in 3:part(sill,p+Vector3.UP*(.04+tier*.08),Vector3(.169,.08,.18),"99a9b5" if i%2 else COPPER)
    "homes":
     tube(sill,p+Vector3(0,.086,-.116),p+Vector3(0,.086,.116),.085,"e0a04a")
     part(sill,p+Vector3.UP*.17,Vector3(.034,.018,.1),PAPER)
    "lodge":
     part(sill,p+Vector3.UP*.138,Vector3(.168,.27,.158),dye if i%2 else COPPER)
     part(sill,p+Vector3.UP*.138,Vector3(.035,.28,.17),PAPER)
    _:
     var top:=p+Vector3.UP*(.19+.078*(i%2))
     tube(sill,p,top,.078,dye if i%2 else PAPER)
     tube(sill,top,top+Vector3.UP*.054,.058,DARK)
  if role=="fishery":tube(sill,Vector3(-.51,.77,0),Vector3(.51,.77,0),.027,COPPER)
 if role in ["council","research","lodge"]:
  # Aerial with glazed signal drums and a two-arm wind indicator.
  tube(ridge,Vector3.DOWN*.12,Vector3.UP*1.35,.046,DARK)
  for i in 3:
   var p:=Vector3.UP*(.15+i*.19)
   tube(ridge,p,p+Vector3.UP*.148,.29-.045*i,COPPER if i!=1 else dye)
  tube(ridge,Vector3(-.49,1.07,0),Vector3(.46,1.07,0),.026,DARK)
  part(ridge,Vector3(.34,1.13,0),Vector3(.29,.26,.045),dye,true)
  part(ridge,Vector3.UP*1.42,Vector3(.12,.16,.12),"99e4dc")
 elif role in ["nursery","range"]:
  # A pair of jacketed reservoirs, overhead manifold and downpipes.
  for side:float in [-1,1]:
   var p:=Vector3(0,0,side*.47)
   tube(ridge,p,p+Vector3.UP*.64,.319,dye)
   for y in [.02,.46,.62]:tube(ridge,p+Vector3.UP*y,p+Vector3.UP*(y+.043),.334,COPPER)
   tube(ridge,p+Vector3.UP*.66,p+Vector3.UP*.92,.071,DARK)
   tube(ridge,p+Vector3(.23,.31,0),p+Vector3(.59,.31,0),.049,COPPER)
   tube(ridge,p+Vector3(.59,.31,0),p+Vector3(.59,-.38,0),.049,COPPER)
  tube(ridge,Vector3(0,.89,-.47),Vector3(0,.89,.47),.069,DARK)
 else:
  for i in 2:
   var base:=Vector3(-.28,0,(i-.5)*.81)
   var height:=.64+i*.38
   tube(ridge,base-Vector3.UP*.3,base+Vector3.UP*height,.18,DARK)
   for h in [.12,height-.13,height]:tube(ridge,base+Vector3.UP*h,base+Vector3.UP*(h+.05),.206,COPPER)
   tube(ridge,base+Vector3.UP*(height+.05),base+Vector3.UP*(height+.11),.135,dye)
   tube(ridge,base+Vector3.UP*(height+.11),base+Vector3.UP*(height+.17),.259,DARK)

static func porch(parent:Node3D,point:Vector3,reach:=4.8) -> void:
 var light:=OmniLight3D.new()
 light.position=point
 light.omni_range=reach;light.light_color=Color("ffbc7b");light.light_energy=1.14
 light.omni_attenuation=.66
 light.distance_fade_enabled=true;light.distance_fade_begin=reach*3.;light.distance_fade_length=reach*1.75
 light.add_to_group("street_lamp")
 parent.add_child(light)

func build(parent:Node3D,layout:Dictionary,art:ShipInterior,walk_layer:int,district:Dictionary={}) -> Vector3:
 body.collision_layer=walk_layer
 body.collision_mask=0
 parent.add_child(body)
 boardwalk(layout.road)
 var plot:=-1
 if not district.is_empty() and WORKS.has(district.id) and not layout.plots.is_empty():
  plot=layout.plots.find_custom(func(lot):return lot.kind not in ["quarters","depot"])
  industry(parent,layout.plots[maxi(plot,0)],district)
 for i in layout.plots.size():
  var lot:Dictionary=layout.plots[i]
  cottage(lot,Plan.point(layout.road[int(lot.road_node)]),i==plot)
  # Only occupied porches cast light, without a shadow map or script per fixture.
  if lot.kind in ["depot","quarters"]:
   porch(parent,Plan.point(lot.center)+Basis(Vector3.UP,lot.yaw)*Vector3(.54-lot.width*.22,1.17,lot.depth*.5+.48),2.48)
  if lot.kind=="depot" and not district.is_empty():frontage(parent,lot,district)
 flush(parent,art,0.,true)
 return depot

func round_part(frame:Transform3D,tint:String,oval:=false) -> void:
 var key:="solid/oval" if oval else "solid/round"
 if not batches.has(key):batches[key]=[]
 batches[key].append([frame,Color(tint)])

func flush(parent:Node3D,art:ShipInterior,distance:=0.,town:=false) -> void:
 for key:String in batches:
  var instances:=MultiMesh.new()
  var mesh:PrimitiveMesh=PrismMesh.new() if key.ends_with("/roof") else BoxMesh.new()
  if key.ends_with("/round"):
   var tube:=CylinderMesh.new()
   tube.height=1.;tube.top_radius=1.;tube.bottom_radius=1.;tube.radial_segments=12;tube.rings=0
   mesh=tube
  elif key.ends_with("/oval"):
   var bulb:=SphereMesh.new()
   bulb.radius=1.;bulb.height=2.;bulb.radial_segments=8;bulb.rings=5
   mesh=bulb
  else:mesh.set("size",Vector3.ONE)
  instances.mesh=mesh
  instances.transform_format=MultiMesh.TRANSFORM_3D
  instances.use_colors=key.begins_with("solid")
  instances.instance_count=batches[key].size()
  for i in instances.instance_count:
   instances.set_instance_transform(i,batches[key][i][0])
   if instances.use_colors:instances.set_instance_color(i,batches[key][i][1])
  var visible_mesh:=MultiMeshInstance3D.new()
  visible_mesh.multimesh=instances
  var tint:=key.get_slice("/",0)
  if instances.use_colors:
   var finish:=StandardMaterial3D.new()
   finish.vertex_color_use_as_albedo=true;finish.roughness=.68
   finish.albedo_texture=art.grain_texture(true);finish.uv1_triplanar=true
   finish.uv1_world_triplanar=true;finish.uv1_scale=Vector3(.63,6,6)
   visible_mesh.material_override=finish
  else:
   # Each district has a different local time. Never dim the shared art cache.
   visible_mesh.material_override=art.material(Color(tint),true).duplicate()
   visible_mesh.add_to_group("lit_windows")
  visible_mesh.visibility_range_end=distance
  if town:preload("scenery_lod.gd").skyline(parent,visible_mesh,batches[key])
  parent.add_child(visible_mesh)
