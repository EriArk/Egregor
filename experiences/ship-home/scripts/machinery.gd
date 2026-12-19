# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The pressure deck and cabin share a cable trunk. The shafts, lamps and gauges
## are added AFTER hull batching. No second power simulation runs here.
const Art=preload("res://scripts/interior.gd")
const Surface=Art.Finish.Surface
const Cut=Art.Finish.Cut
const BLACK=Color("14272f")
const STEEL=Color("637580")
const TEAL=Color("86e4cf")
const GOLD=Color("efb868")
const RED=Color("b54d37")
const NAMES={"port-drive":"Port drive","starboard-drive":"Starboard drive","switchboard":"Power distribution","fuel-loop":"Fuel manifold","shield-core":"Shield generator","shift-core":"Shift core"}
var readouts:Dictionary={}
var coils:Dictionary={}
var art:ShipInterior
var panels:Dictionary={}
var monitor:Node3D
var fabrication:Array[Label3D]=[]
var printing:=false
var ready_jobs:=[0,0]
var running_jobs:=[0,0]
var update_in:=0.0
var instruments_in:=0.0
var printer_display:Node3D
var refinery_display:Node3D
var rotors:Array[Node3D]=[]
var lamps:Array[MeshInstance3D]=[]
var feeds:Array[MeshInstance3D]=[]
var fields:Array[MeshInstance3D]=[]
var meter:MeshInstance3D
var rpm:=0.0
var supply:Node3D
var return_air:Node3D
var drive_lamp:StandardMaterial3D
var starters:Array[StandardMaterial3D]=[]
var drive_speed:=[0.,0.]
var spooling:=0.
var vibration:=0.
var shutters:Array[Node3D]=[]
var circuits:Dictionary[String,StandardMaterial3D]={}
var spill:Dictionary[String,OmniLight3D]={}
var emitter_hubs:Array[Node3D]=[]
var switches:Array[Node3D]=[]
var rotor_mesh:ArrayMesh

# Contact points on the built panels, in the local frame of each bay.
# Respect the raised drive cap, coil radius and the depth of the bus cover.
func repair_socket(key:String)->Vector3:
 var panel:Node3D=panels[key]
 if key.ends_with("-drive"):return panel.to_global(Vector3(0,1.17,.744))
 if key=="switchboard":return panel.to_global(Vector3(0,1.30,.37))
 return panel.to_global(Vector3(0,1.15,.77 if key=="shield-core" else .684))

func mount(parent:Node3D,at:Vector3,yaw:=0.0) -> Node3D:
 var node:=Node3D.new();parent.add_child(node);node.position=at;node.rotation.y=yaw
 return node

func wall(room:Node3D,targets:Dictionary,key:String,degrees:float,radius:float,depth:float) -> Node3D:
 var angle:=deg_to_rad(degrees)
 var node:=mount(room,Vector3(sin(angle),0,cos(angle))*radius,PI+angle)
 panels[key]=node
 targets[key]=node.to_global(Vector3(0,1.02,depth))
 return node

func pipe(parent:Node3D,points:Array[Vector3],radius:float,color:Color) -> void:
 art.tube(parent,points,radius,color)
 for i in [0,points.size()-1]:
  var end:Vector3=points[i]
  var normal:Vector3=(points[1 if i==0 else i-1]-end).normalized()
  art.beam(parent,end,end+normal*radius*1.65,radius*1.34,Art.BRASS)

func plate(parent:Node3D,pos:Vector3,width:float,title:String) -> void:
 art.faceplate(parent,pos,Vector2(width,0.165),0.035,BLACK)
 art.label(parent,title,pos+Vector3.BACK*0.009,0,19,Art.PAPER)
 for side in [-1,1]:
  art.box(parent,pos+Vector3(side*(width*0.5-0.045),0,0.012),Vector3(0.014,0.082,0.009),GOLD,false,true)

# Feed/return headers at the cradle shutters. A narrow instrument loom
# branches from the power bus above each drive and runs inside the clamps.
func trunks(room:Node3D,side:int) -> void:
 var lead:float=side*2.81
 var manifold:=mount(room,Vector3(side*2.88,2.156,-4.47))
 art.box(manifold,Vector3.ZERO,Vector3(.75,.426,.295),BLACK)
 art.vent(manifold,Vector3(0,.033,.15),Vector2(.62,.255),4,0,Art.COPPER)
 for j in 2:
  var x:float=lead+side*.145*j
  for z in [-3.3,-1.2,.9,3.,4.7]:
   art.beam(room,Vector3(x,2.32,z-.062),Vector3(x,2.32,z+.062),.062,Art.BRASS)
   art.beam(room,Vector3(x,2.32,z-.039),Vector3(x,2.32,z+.039),.067,BLACK)
  var offset:float=side*.076*j
  var plug:float=side*.205+offset
  var rail:float=side*2.524+offset
  var turn:float=4.66+.095*j
  # Leave the port lift opening and its swept cylinder completely clear.
  pipe(room,[Vector3(plug,2.08,5.94),Vector3(plug,2.23,5.94),Vector3(plug,2.33,5.87),
   Vector3(plug+side*.17,2.37,5.73),Vector3(side*1.52,2.37,5.55),Vector3(side*2.11,2.37,5.25),
   Vector3(rail,2.37,turn),Vector3(rail,2.37,-3.66),Vector3(rail,2.34,-4.03),
   Vector3(side*2.69+offset,2.22,-4.39)],.027,BLACK if j==0 else RED)
 for z in [-3.3,-1.2,.9]:
  art.box(room,Vector3(side*2.56,2.413,z),Vector3(.286,.151,.058),STEEL)
 # Return slots above the central aisle. Both lift openings are outside this run.
 for z in [-2.33,-.22,1.89]:
  art.vent(room,Vector3(.645*side,2.483,z),Vector2(.412,.734),10,PI/2,Art.TRIM)

func lower(studio,room:Node3D,targets:Dictionary) -> void:
 art=studio.art
 drive_lamp=art.material(TEAL,true).duplicate()
 for side in [-1,1]:
  var key:="port-drive" if side<0 else "starboard-drive"
  drive(studio,wall(room,targets,key,side*16.5,5.92,0.71),side)
  trunks(room,side)
  # Feed and return follow the ceiling back to the stern. The lift shaft
  # occupies the port shoulder, so its two runs go outside the aperture.
  for j in 2:
   var x:float=side*(2.81+0.145*j)
   pipe(room,[Vector3(side*(1.82+j*0.16),1.80,5.52),Vector3(side*(1.82+j*0.16),2.18,5.52),Vector3(x,2.32,4.96),Vector3(x,2.32,-3.76),Vector3(x,2.08,-4.48)],0.048,Art.COPPER if j==0 else STEEL)
  for z in [-3.3,-1.2,0.9,3.0,4.7]:
   art.box(room,Vector3(2.88*side,2.38,z),Vector3(0.41,0.18,0.063),Art.NIGHT)
  for j in 2:
   var y:float=0.36+0.14*j
   pipe(room,[Vector3(side*0.51,y,5.70),Vector3(side*0.88,y,5.70),Vector3(side*1.14,y,5.55),Vector3(side*1.29,y,5.68)],0.05,STEEL if j else Art.COPPER)
 for i in 2:
  var id:="shield-core" if i==0 else "shift-core"
  var bay:=wall(room,targets,id,-47.0-18*i,6.02,0.65)
  var tint:=TEAL if i==0 else Color("b7afff")
  # A separate finish for each circuit lets the lower-deck batches keep
  # the eight emitters, housing rings and status tabs in one submission.
  circuits[id]=art.material(tint,true).duplicate()
  var light:=OmniLight3D.new();bay.add_child(light)
  light.position=Vector3(0,1.10,.66);light.light_color=tint
  light.omni_range=1.39;light.light_energy=.78;light.shadow_enabled=false
  spill[id]=light
  art.box(bay,Vector3(0,1.06,-.05),Vector3(1.36,2.12,.29),BLACK,true)
  for side in [-1,1]:
   pipe(bay,[Vector3(side*.34,.26,.30),Vector3(side*.56,.38,.30),Vector3(side*.56,1.74,.30),Vector3(side*.32,1.89,.30)],.047,Art.COPPER)
  for y in [.32,1.84]:
   art.cylinder(bay,Vector3(0,y,.36),.50,.33,STEEL,.44)
   art.cylinder(bay,Vector3(0,y,.36),.51,.044,Art.BRASS)
   for j in 9:
    var a:float=(j-4)*.32
    var stud:=Vector3(sin(a),0,cos(a))
    var pos:=Vector3(0,y,.36)+stud*.498
    art.beam(bay,pos,pos+stud*.027,.017,BLACK)
  art.cylinder(bay,Vector3(0,1.08,.36),.15,1.28,BLACK)
  for j in 8:
   var disc=art.cylinder(bay,Vector3(0,.59+.14*j,.36),.31 if i else .22+.18*sin(PI*j/7),.061,Art.TRIM)
   if i:disc.rotation.z=.20
   var radius:float=.304 if i else .214+.18*sin(PI*j/7)
   var band=art.cylinder(bay,disc.position,radius+.012,.014,tint)
   band.rotation=disc.rotation;band.material_override=circuits[id]
   art.cylinder(bay,Vector3(0,.65+.14*j,.36),.17,.038,tint).material_override=circuits[id]
  art.box(bay,Vector3(0,.14,.35),Vector3(1.25,.28,.94),Art.TRIM,true)
  art.box(bay,Vector3(0,.25,.81),Vector3(1.19,.17,.10),BLACK)
  plate(bay,Vector3(0,.32,.89),1.16,NAMES[id].to_upper())
  for side in [-1,1]:
   var x:float=side*.27
   pipe(bay,[Vector3(x,1.89,.36),Vector3(x,2.19,.36),Vector3(x,2.31,.61),Vector3(x,2.37,1.16)],.048,STEEL if side<0 else Art.COPPER)
   for y in [.50,1.72]:art.cylinder(bay,Vector3(side*.56,y,.30),.067,.09,STEEL)
   for j in 3:art.box(bay,Vector3(side*(.35+.075*j),.12,.824),Vector3(.032,.095,.009),tint).material_override=circuits[id]
  art.box(bay,Vector3(0,1.86,.85),Vector3(.65,.19,.09),BLACK)
  art.box(bay,Vector3(0,2.39,1.20),Vector3(.91,.22,.26),Art.TRIM)
  art.box(bay,Vector3(0,2.268,1.20),Vector3(.64,.024,.067),tint).material_override=circuits[id]
 board(wall(room,targets,"switchboard",0.0,6.09,0.51))
 fuel(wall(room,targets,"fuel-loop",50.0,6.03,0.55))
 targets["splitter"]=panels["fuel-loop"].to_global(Vector3(1.07,1.07,.56))
 return_air=mount(room,Vector3(1.1,2.27,4.62))
 # Mount the service strip overhead rather than crossing either floor opening.
 for x in [-1,1]:
  art.box(room,Vector3(x*1.1,2.39,4.62),Vector3(1.66,0.15,0.27),BLACK)
  art.box(room,Vector3(x*1.1,2.305,4.62),Vector3(1.49,0.02,0.15),Art.LAMP,false,true)
  for j in 4:
   art.box(room,Vector3(x*(0.68+0.36*j),0.012,4.26),Vector3(0.13,0.015,0.32),Art.BRASS).rotation.y=x*0.48
 art.fixture_light(room,Vector3(0,2.25,4.56),Vector3(0,1,5.7),Art.LAMP,1.25,3.8,72)

func drive(studio,bay:Node3D,side:int) -> void:
 art.box(bay,Vector3(0,1.10,0),Vector3(1.86,2.20,0.65),Art.NIGHT,true)
 art.finishes.apply(art.faceplate(bay,Vector3(0,1.16,0.335),Vector2(1.83,1.97),0.22,Art.ENAMEL),Surface.ALLOY,Cut.LACQUER)
 art.bezel(bay,Vector3(0,1.16,0.347),Vector2(1.83,1.97),0.22,0.045,STEEL)
 plate(bay,Vector3(0,1.99,0.373),1.35,"01   /   PORT DRIVE" if side<0 else "02   /   STBD DRIVE")
 var collar:=mount(bay,Vector3(0,1.17,0.35));collar.rotation.x=PI/2
 art.finishes.apply(art.cylinder(collar,Vector3.ZERO,0.68,0.20,STEEL,0.63),Surface.ALLOY,Cut.TURNED,Vector2i(0,2))
 art.cylinder(collar,Vector3.UP*0.12,0.60,0.14,BLACK)
 studio.ring(collar,Vector3.UP*0.194,0.54,0.036,Art.COPPER)
 studio.ring(collar,Vector3.UP*0.231,0.46,0.013,STEEL)
 art.finishes.apply(art.cylinder(collar,Vector3.UP*0.253,0.181,0.16,Art.ENAMEL,0.135),Surface.ALLOY,Cut.TURNED,Vector2i(0,2))
 art.finishes.apply(art.cylinder(collar,Vector3.UP*0.343,0.095,0.025,Art.BRASS),Surface.ALLOY,Cut.TURNED,Vector2i(0,2))
 for j in 12:
  var arc:Array[Vector3]=[]
  for k in 6:
   var angle:=TAU*(j+.09+.82*k/5)/12.
   arc.append(Vector3(cos(angle)*.498,.218,sin(angle)*.498))
  art.tube(collar,arc,.010,TEAL).material_override=drive_lamp
 for s in [-1,1]:
  var x:float=s*0.768
  pipe(bay,[Vector3(x,0.12,0.19),Vector3(x,0.28,0.50),Vector3(x,1.77,0.50),Vector3(x,1.90,0.43),Vector3(x,1.94,0.29)],0.047,Art.COPPER)
  art.box(bay,Vector3(s*0.32,0.19,0.415),Vector3(0.56,0.34,0.28),BLACK,true)
  art.vent(bay,Vector3(s*.32,.199,.557),Vector2(.51,.252),4,0,STEEL)
 # One broad collider covers the shroud and the protective cross.
 art.box(bay,Vector3(0,1.17,0.37),Vector3(0.84,0.84,0.18),BLACK,true)

func board(bay:Node3D) -> void:
 art.box(bay,Vector3(0,2.108,.151),Vector3(.85,.13,.23),BLACK)
 art.box(bay,Vector3(0,1.08,0.05),Vector3(1.11,2.16,0.46),Art.TRIM,true)
 art.finishes.apply(art.faceplate(bay,Vector3(0,1.20,0.287),Vector2(1.05,1.69),0.09,Art.PAPER),Surface.ALLOY,Cut.LACQUER)
 plate(bay,Vector3(0,1.91,0.301),0.91,"MAIN BUS")
 art.faceplate(bay,Vector3(0,1.56,0.31),Vector2(0.86,0.38),0.045,BLACK)
 for i in 3:
  art.label(bay,["SYS","ENG","WEP"][i],Vector3(-0.26,1.665-i*0.104,0.327),0,14,Art.PAPER)
 for i in 6:
  var x:float=(i%3-1)*0.277
  var y:=1.12 if i<3 else 0.74
  art.box(bay,Vector3(x,y,0.316),Vector3(0.235,0.35,0.075),Art.NIGHT)
  switches.append(mount(bay,Vector3(x,y,0.39)))
  art.label(bay,["DRV","SHD","SNS","COM","FSD","EMT"][i],Vector3(x,y-0.117,0.36),0,13,Art.PAPER)

var split_time:=0.
var shutter:MeshInstance3D
var crystal:MeshInstance3D
var charge_dot:MeshInstance3D
var split_motor:AudioStreamPlayer3D

func split_pulse():
 split_time=1.45
 split_motor.play()

func splitting(dt:float):
 if split_time<=0.:return
 split_time=maxf(0.,split_time-dt)
 var t:=1.-split_time/1.45
 shutter.position.y=1.42-.22*sin(PI*smoothstep(0.,.84,t))
 crystal.visible=t<.64
 crystal.scale=Vector3.ONE*maxf(.015,1.-smoothstep(.16,.64,t))
 crystal.rotate_y(dt*7.)
 charge_dot.visible=t>=.48 and t<1.
 charge_dot.position.x=lerpf(1.07,.35,smoothstep(.48,1.,t))

func fuel(bay:Node3D) -> void:
 # Independent receiver, beside the tanks and clear of the board reader.
 var housing:=mount(bay,Vector3(1.07,0,.04))
 art.box(housing,Vector3(0,.85,0),Vector3(.73,1.70,.44),Art.ENAMEL,true)
 plate(housing,Vector3(0,1.59,.24),.67,"SPLITTER")
 art.box(housing,Vector3(0,1.06,.23),Vector3(.57,.68,.04),BLACK)
 for side in [-1.,1.]:
  art.box(housing,Vector3(.31*side,1.02,.264),Vector3(.025,.72,.038),Art.BRASS)
  art.box(housing,Vector3(.245*side,1.08,.268),Vector3(.012,.48,.018),TEAL,false,true)
 for i in 6:art.box(housing,Vector3(-.175+.07*i,.57,.248),Vector3(.046,.085,.022),TEAL if i<4 else GOLD,false,true)
 art.box(housing,Vector3(0,.735,.34),Vector3(.64,.058,.41),STEEL)
 art.cylinder(housing,Vector3(0,.78,.35),.195,.035,Art.BRASS)
 art.cylinder(housing,Vector3(0,.8,.35),.168,.018,TEAL)
 pipe(bay,[Vector3(1.07,1.7,.12),Vector3(1.07,1.78,.56),Vector3(.35,1.78,.56),Vector3(.35,1.78,.26)],.025,Art.COPPER)
 art.finishes.apply(art.box(bay,Vector3(0,1.0,0),Vector3(1.4,2,0.43),Art.ENAMEL,true),Surface.ALLOY,Cut.LACQUER)
 for s in [-1,1]:
  var x:float=s*0.35
  art.finishes.apply(art.cylinder(bay,Vector3(x,1,0.235),0.218,1.02,Art.PAPER),Surface.ALLOY,Cut.SLEEVE)
  # A stamped droplet on each service tag, readable without another label.
  var tag:=Vector3(x,1.213,.457)
  art.faceplate(bay,tag-Vector3.BACK*.003,Vector2(.179,.174),.048,Art.BRASS)
  art.faceplate(bay,tag,Vector2(.165,.16),.041,Art.ENAMEL)
  var drop:Array[Vector3]=[tag+Vector3(0,.059,.003)]
  for j in 11:
   var phi:=lerpf(PI*.82,PI*2.18,j*.1)
   drop.append(tag+Vector3(.041*cos(phi),.041*sin(phi)-.014,.003))
  art.panel(bay,drop,Art.PAPER)
  for edge in [-1,1]:
   art.box(bay,tag+Vector3(.066*edge,0,.003),Vector3(.014,.008,.004),Art.BRASS)
  for t in [-1,1]:
   art.cylinder(bay,Vector3(x,1+0.59*t,0.235),0.218 if t==1 else 0.095,0.16,STEEL,0.095 if t==1 else 0.218)
   art.cylinder(bay,Vector3(x,1+0.39*t,0.235),0.229,0.072,Art.BRASS)
   art.cylinder(bay,Vector3(x,1+0.74*t,0.235),0.063,0.14,Art.COPPER)
  pipe(bay,[Vector3(x,.235,.235),Vector3(x,.156,.235),Vector3(x,.089,.145),Vector3(x,.089,-.09)],.043,STEEL)
  for j in 3:
   art.cylinder(bay,Vector3(x,.935+.056*j,.235),.221,.024,Art.ENAMEL if j!=1 else Art.COPPER)
 art.box(bay,Vector3(0,1,0.28),Vector3(0.185,1.20,0.14),BLACK)
 for i in 11:
  art.box(bay,Vector3(0.057,0.50+i*0.10,0.362),Vector3(0.044 if i%5==0 else 0.022,0.012,0.009),Art.PAPER)
 plate(bay,Vector3(0,1.88,0.34),1.18,"FUEL   /   RETURN")
 pipe(bay,[Vector3(-0.35,1.75,0.23),Vector3(-0.35,2.14,0.23),Vector3(-0.35,2.32,0)],0.046,Art.COPPER)
 pipe(bay,[Vector3(0.35,1.75,0.23),Vector3(0.35,2.14,0.23),Vector3(0.35,2.32,0)],0.046,STEEL)

func cabin(studio,refinery:Node3D) -> void:
 # Shielded paired conduits meet the overhead spar, then split over the berths.
 # They follow the dome curvature rather than cutting through the windows.
 art=studio.art
 for side in [-1,1]:
  for j in 2:
   var run:Array[Vector3]=[]
   for i in 20:
    var z:float=-3.42+0.435*i
    var x:float=side*(1.13+0.126*j+0.22*sin(PI*i/19))
    var y:=2.85-0.68*Vector2(x/5.71,(z-0.6)/5.86).length_squared()
    run.append(Vector3(x,y,z))
    if side==-1 and i==7 and j==0:supply=mount(studio,Vector3(x,y-.08,z))
    if j==0 and i%3==1:
     art.box(studio,Vector3(x+side*0.06,y+0.10,z),Vector3(0.31,0.29,0.07),Art.NIGHT)
     art.box(studio,Vector3(x+side*0.06,y-0.051,z),Vector3(0.20,0.014,0.04),Art.BRASS)
   run.append(run.back()+Vector3(0,0.20,0.08))
   pipe(studio,run,0.044,Art.COPPER if j else Art.TRIM)
   var rail:float=side*(1.05+0.092*j)
   pipe(studio,[Vector3(rail,-0.014,-2.88),Vector3(rail,0.16,-3.06),Vector3(rail,0.25,-3.62),Vector3(rail,0.54,-3.81)],0.034,STEEL if j else Art.COPPER)
  # Low, recessed avionics drawers keep the forward view clear.
  var rack:=mount(studio,Vector3(side*1.23,0,-3.46),-side*0.28)
  art.finishes.apply(art.box(rack,Vector3(0,0.32,0),Vector3(0.69,0.64,0.66),Art.ENAMEL,true),Surface.ALLOY,Cut.LACQUER)
  for j in 3:
   var y:=0.153+j*0.164
   art.faceplate(rack,Vector3(0,y,0.338),Vector2(0.60,0.14),0.022,BLACK)
   for k in 6:
    art.box(rack,Vector3(-0.205+0.039*k,y,0.354),Vector3(0.014,0.08,0.016),STEEL)
   art.box(rack,Vector3(0.173,y,0.36),Vector3(0.14,0.025,0.013),TEAL if j else GOLD,false,true)
 # A common backplane and two flexible supply hoses connect both work surfaces.
 var printer:Node3D=studio.printer
 for unit:Node3D in [printer,refinery]:
  var printer_side:=unit==printer
  var w:=0.85 if printer_side else 0.56
  var z:=0.401 if printer_side else 0.345
  art.box(unit,Vector3(0,0.066,0),Vector3(w+0.07,0.13,z*2.02),BLACK)
  for i in 5:
   art.box(unit,Vector3((i-2)*w/6,0.068,z+0.006),Vector3(w*0.119,0.023,0.015),STEEL)
  for s in [-1,1]:
   pipe(unit,[Vector3(s*w*0.46,0,-z*0.70),Vector3(s*w*0.55,0.13,-z-0.029),Vector3(s*w*0.55,0.57,-z-0.029),Vector3(s*w*0.40,0.63,-z*0.75)],0.028,Art.COPPER if s==1 else BLACK)
 for j in 2:
  var a:=refinery.transform*Vector3(0.37,0.40+j*0.105,-0.16)
  var b:=printer.transform*Vector3(-0.50,0.48+j*0.13,-0.19)
  var outboard:=printer.basis.x*.11-printer.basis.z*.08
  pipe(studio,[a,a+outboard,a.lerp(b,.5)-Vector3.UP*.07-printer.basis.z*.10,b-outboard,b],.036,Art.COPPER if j else BLACK)
 # One wall cassette spans both machines. All fittings follow the feed axis.
 var base:=mount(studio,printer.position.lerp(refinery.position,.5),printer.rotation.y)
 art.box(base,Vector3(0,1,-.53),Vector3(2.56,2,.27),Art.TRIM,true)
 # The rounded walnut lip used to meet the floor behind its front edge.
 # Carry it on a continuous shoe with a square contact line at deck level.
 art.box(base,Vector3(0,.061,0),Vector3(2.55,.058,.96),Art.WALNUT)
 art.box(base,Vector3(0,.012,0),Vector3(2.56,.062,.965),Art.TRIM)
 art.box(base,Vector3(0,.043,.48),Vector3(2.504,.008,.008),Art.BRASS)
 for side in [-1,1]:
  art.box(base,Vector3(side*1.20,.023,.471),Vector3(.105,.082,.047),Art.COPPER)
  art.box(base,Vector3(side*1.20,.025,.496),Vector3(.055,.013,.005),BLACK)
 for side in [-1,1]:
  art.box(base,Vector3(side*1.25,1,-.15),Vector3(.085,2,.85),Art.ENAMEL,true)
  art.cylinder(base,Vector3(side*1.245,1,.31),.031,1.96,Art.BRASS)
  for y in [.17,.79,1.72]:
   art.cylinder(base,Vector3(side*1.245,y,.31),.043,.073,Art.COPPER)
 art.box(base,Vector3(0,1.96,-.06),Vector3(2.63,.16,1.01),Art.WALNUT,true)
 art.box(base,Vector3(0,1.865,.33),Vector3(2.27,.02,.11),Art.LAMP,false,true)
 art.fixture_light(base,Vector3(0,1.84,.4),Vector3(0,.78,.28),Art.LAMP,.77,2.,65)
 printer_display=mount(printer,Vector3(0,1.66,-0.25))
 refinery_display=mount(refinery,Vector3(0,0.58,0.354))
 art.faceplate(printer_display,Vector3.ZERO,Vector2(1.03,0.17),0.031,BLACK)
 art.faceplate(refinery_display,Vector3.ZERO,Vector2(0.65,0.125),0.026,BLACK)
 # Twin filter cartridges and return into the aquarium lid.
 var tank:Node3D=studio.aquarium
 for s in [-1,1]:
  var x:float=s*1.08
  art.cylinder(tank,Vector3(x,1.95,-0.10),0.126,0.22,Art.ENAMEL)
  art.cylinder(tank,Vector3(x,2.058,-0.10),0.13,0.035,Art.BRASS)
  pipe(tank,[Vector3(x,2.06,-0.10),Vector3(x,2.145,-0.10),Vector3(x*0.88,2.20,-0.10),Vector3(s*0.32,2.20,-0.10),Vector3(s*0.22,2.09,-0.10),Vector3(s*0.22,1.834,-0.10)],0.034,STEEL)
 art.box(tank,Vector3(0,1.94,-0.06),Vector3(0.69,0.18,0.34),Art.TRIM)
 for i in 9:
  art.box(tank,Vector3((i-4)*0.06,1.94,0.12),Vector3(0.036,0.073,0.017),TEAL if i<3 else BLACK,false,i<3)

# Cambered blades with a swept leading edge. Their axial travel stays
# between the dark backing at +.54 and the stationary guard at +.59.
func impeller() -> ArrayMesh:
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in 13:
  var rotation:=TAU*j/13
  var last:PackedVector3Array
  for row in 6:
   var u:=float(row)/5.
   var r:=lerpf(.13,.446,u)
   var strip:=PackedVector3Array()
   for col in 5:
    var v:=float(col)/4.
    var angle:=rotation+u*u*.34+u*.14+v*lerpf(.444,.342,u)
    var camber:=sin(v*PI)*.013+v*.024-.004
    strip.append(Vector3(r*cos(angle),r*sin(angle),camber))
   if row>0:
    for i in 4:
     for point in [last[i],strip[i+1],strip[i],last[i],last[i+1],strip[i+1]]:
      surface.add_vertex(point)
   last=strip
 surface.generate_normals()
 surface.index()
 return surface.commit()

func circulating_pump() -> AudioStreamWAV:
 # Integer cycles over one second give a seamless, quiet motor bed. Produce the
 # mono sample once and change rate/gain in the mixer, never in a script loop.
 var clip:=AudioStreamWAV.new()
 clip.mix_rate=12000;clip.format=AudioStreamWAV.FORMAT_16_BITS
 var bytes:=PackedByteArray();bytes.resize(clip.mix_rate*2)
 for j in clip.mix_rate:
  var t:=TAU*j/clip.mix_rate
  var fan_tone:=sin(t*72)+0.48*sin(t*144+0.11*sin(t*3))+0.12*sin(t*288)
  bytes.encode_s16(j*2,roundi(12500*fan_tone*(0.94+0.06*sin(t*5))))
 clip.data=bytes;clip.loop_end=clip.mix_rate;clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
 return clip

func moving() -> void:
 for key in panels:
  var panel:Node3D=panels[key]
  var label:=Label3D.new();panel.add_child(label)
  var core:bool=key.ends_with("-core")
  label.position=Vector3(0,1.86,.905) if core else Vector3(0,2.14,.52)
  label.font_size=24;label.pixel_size=.004
  if not core:
   art.box(panel,label.position-Vector3.BACK*.033,Vector3(.55,.144,.06),BLACK)
  readouts[key]=label
  if key.ends_with("-core"):
   var rotor:=mount(panel,Vector3(0,1.08,.36));coils[key]=rotor
   for side in [-1,1]:
    art.box(rotor,Vector3(.432*side,0,0),Vector3(.045,1.15,.07),Art.BRASS)
    art.box(rotor,Vector3(.432*side,.20,0),Vector3(.052,.18,.081),TEAL).material_override=circuits[key]
 for hub in emitter_hubs:
  var beacon=art.cylinder(hub,Vector3.UP*0.041,0.158,0.007,TEAL)
  beacon.material_override=art.material(TEAL,true)
  fields.append(beacon)
 for mount_point in [printer_display,refinery_display]:
  var job:=Label3D.new();mount_point.add_child(job)
  job.position.z=0.014;job.font_size=26;job.outline_size=0
  job.pixel_size=0.004 if mount_point==printer_display else 0.003
  job.double_sided=false;fabrication.append(job)
 for i in 3:
  feeds.append(art.box(monitor,Vector3(0,0.025-0.078*i,0.094),Vector3(0.47,0.028,0.008),TEAL if i==0 else (GOLD if i==1 else Art.PAPER),false,true))
 rotor_mesh=impeller()
 for key in ["port-drive","starboard-drive"]:
  var base:Node3D=panels[key]
  var rotor:=MeshInstance3D.new();base.add_child(rotor);rotor.position=Vector3(0,1.17,0.556)
  rotor.mesh=rotor_mesh
  if rotors.is_empty():
   rotor.material_override=art.material(STEEL)
   art.finishes.apply(rotor,Surface.ALLOY,Cut.TURNED)
   rotor_mesh=rotor.mesh
  else:
   rotor.material_override=art.finishes.stocks[Surface.ALLOY]
  rotors.append(rotor)
  var lamp=art.box(base,Vector3(0,0.405,0.392),Vector3(0.83,0.05,0.04),TEAL)
  lamp.material_override=drive_lamp.duplicate()
  starters.append(lamp.material_override)
  var vent:=mount(base,Vector3(0,1.86,.40))
  shutters.append(vent)
  for row in 3:
   art.box(vent,Vector3(0,(row-1)*.066,0),Vector3(.66,.022,.091),STEEL)
 var panel:Node3D=panels.switchboard
 for i in 6:
  lamps.append(art.box(panel,Vector3((i%3-1)*0.277,1.24 if i<3 else 0.86,0.368),Vector3(0.12,0.028,0.014),TEAL,false,true))
 for i in 3:
  feeds.append(art.box(panel,Vector3(0,1.665-i*0.104,0.33),Vector3(0.47,0.05,0.014),TEAL if i==0 else (GOLD if i==1 else Art.PAPER),false,true))
 var manifold:Node3D=panels["fuel-loop"]
 shutter=art.box(manifold,Vector3(1.07,1.42,.55),Vector3(.54,.115,.056),Art.BRASS)
 crystal=art.box(manifold,Vector3(1.07,1.02,.4),Vector3.ONE*.17,TEAL,false,true)
 crystal.rotation.z=.785;crystal.hide()
 charge_dot=art.box(manifold,Vector3(1.07,1.78,.56),Vector3(.112,.068,.068),TEAL,false,true)
 charge_dot.hide()
 split_motor=AudioStreamPlayer3D.new();manifold.add_child(split_motor)
 var sound:=circulating_pump();sound.loop_mode=AudioStreamWAV.LOOP_DISABLED
 split_motor.stream=sound;split_motor.position=Vector3(1.07,1,.39);split_motor.pitch_scale=1.42
 split_motor.max_distance=4.;split_motor.volume_db=-14.
 meter=art.box(panels["fuel-loop"],Vector3(-0.018,1,0.36),Vector3(0.08,1,0.024),TEAL,false,true)

func workshop_status(machine) -> void:
 var stock:Dictionary=machine.workshop.inventory
 var running:=[0,0];var ready:=[0,0]
 if stock.has("queue"):
  for key:String in stock.queue.get("ready",{}):ready[int(machine.queue.is_refinery(key))]+=1
  for key:String in stock.queue.get("running",{}):running[int(machine.queue.is_refinery(key))]+=1
 else:
  for key:String in stock.get("prints",{}):
   var i:=int(machine.queue.is_refinery(key))
   if machine.seconds_left(stock.prints[key])==0:ready[i]+=1
   else:running[i]+=1
 ready_jobs=ready;running_jobs=running
 printing=running[0]>0
 for i in 2:
  var readout:Label3D=fabrication[i]
  if not machine.powered(i==1):
   readout.modulate=GOLD;readout.text="OFFLINE"
   continue
  readout.modulate=GOLD if ready[i] else (TEAL if running[i] else Art.PAPER)
  readout.text=("%d READY"%ready[i]) if ready[i] else (("REFINING" if i else "PRINTING") if running[i] else ("REFINERY" if i else "FABRICATOR"))

func animate(delta:float,a,exterior) -> void:
 splitting(delta)
 var power:float=clampf(exterior.drive_power,0,1) if a.enabled[0] else 0.0
 # Separate starters and coast-down. No changes to thrust or flight physics.
 var before:=spooling
 spooling=minf(1.,before+delta) if a.enabled[0] else 0.
 vibration=fmod(vibration+delta*(34.+power*22.),TAU)
 for i in rotors.size():
  var delay:=.43*i
  var on:bool=spooling>delay and a.world.devices.fault(a,a.plant.PARTS[i])==""
  var step:=maxf(0.,delta-maxf(delay-before,0.)) if on else delta
  var demand:float=(28.+245.*power)*a.plant.factor(a.plant.PARTS[i])*a.supply() if on else 0.
  var speed:=move_toward(drive_speed[i],demand,step*120.)
  drive_speed[i]=speed
  rotors[i].rotate_z((1 if i==0 else -1)*speed*TAU*delta/60.)
  var load:=clampf(speed/273.,0.,1.)
  rotors[i].position.z=.556+.0017*load*sin(vibration+i*PI)
  shutters[i].rotation.x=move_toward(shutters[i].rotation.x,1.19-load*1.12,delta*1.6)
  starters[i].emission=TEAL if on else GOLD if a.enabled[0] else RED
  starters[i].albedo_color=starters[i].emission
  starters[i].emission_energy_multiplier=.24+load*2.
 rpm=maxf(drive_speed[0],drive_speed[1])
 for id in coils:
  if a.world.devices.fault(a,id)=="":coils[id].rotate_y(delta*a.supply()*a.plant.factor(id)*(.52+float(a.charge)*.45 if id=="shift-core" else 1.1))
 # Mechanical motion remains continuous. Refresh shared indicators at 10 Hz.
 instruments_in-=delta
 if instruments_in>0:return
 for key in readouts:
  var label:Label3D=readouts[key]
  var ratio:float=a.plant.health.get(key,a.fuel)
  label.modulate=TEAL if ratio>=99.5 else GOLD if ratio>=60 else Color("ff856b")
  var issue:String=a.world.devices.fault(a,key)
  label.text=issue if issue!="" else "%d%%"%roundi(ratio)
  if issue!="":label.modulate=RED if issue=="OFF" else GOLD
 instruments_in=0.1
 drive_lamp.albedo_color=TEAL if a.enabled[0] else RED
 drive_lamp.emission=drive_lamp.albedo_color
 drive_lamp.emission_energy_multiplier=(.55+power*1.9)*a.supply() if a.enabled[0] else .13
 for id in circuits:
  var shield:bool=id=="shield-core"
  var active:bool=a.world.devices.fault(a,id)==""
  var gain:float=a.supply()*a.plant.factor(id) if active else 0.
  var level:float=gain*(1.12 if shield else .84+clampf(a.charge/3.,0.,1.)*1.3)
  var finish:=circuits[id]
  finish.albedo_color=STEEL.lerp(finish.emission,minf(level,1.)) if active else BLACK
  finish.emission_energy_multiplier=level
  spill[id].light_energy=level*.78
 for i in lamps.size():
  lamps[i].material_override=art.material(TEAL if a.enabled[i] else RED,true)
  switches[i].rotation.x=0.42 if a.enabled[i] else -0.42
 for i in feeds.size():
  feeds[i].visible=a.pips[i%3]>0
  feeds[i].scale.x=maxf(0.01,a.pips[i%3]*0.25)
  feeds[i].position.x=(-0.147 if i<3 else -0.10)+0.235*feeds[i].scale.x
 var fraction:float=clampf(a.fuel/a.TANK,0,1)
 meter.visible=fraction>0.0;meter.scale.y=maxf(fraction,0.001);meter.position.y=0.50+fraction*0.5
 meter.material_override=art.material(GOLD if fraction<0.2 else TEAL,true)
 for lamp in fields:lamp.visible=exterior.hover_amount>0.01
