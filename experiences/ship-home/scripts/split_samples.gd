# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A physical sample of each feedstock on the tray. These objects have no
## inventory, collision, pickup action or copy of the captain's hold.
const Yard=preload("yard_catalog.gd")
const Garden=preload("botanical_garden.gd")
const Fish=preload("shore_catch.gd")
const Catch=preload("reef_fish.gd")
const FOOD:={"fillet":Color("ed946b"),"game":Color("b66048"),"milk":Color("fff4ce"),"greens":Color("86ce68")}
const ORE:={"ice":Color("9adfff"),"magnetite":Color("596e97"),"bauxite":Color("c7794c")}
const WARM:=Color("fae7bd")
var art:ShipInterior
var seed_mesh:SphereMesh

func oval(parent:Node3D,at:Vector3,r:Vector3,col:Color)->MeshInstance3D:
 if not seed_mesh:
  seed_mesh=SphereMesh.new();seed_mesh.radial_segments=12;seed_mesh.rings=6
 var part:=MeshInstance3D.new()
 parent.add_child(part)
 part.mesh=seed_mesh;part.material_override=art.material(col)
 part.position=at;part.scale=r*2.
 return part

func crystal(body:Node3D,colour:Color,ice:bool)->void:
 for i in 3:
  var height:float=[.14,.208,.118][i]
  var outside:=i!=1
  var tint:=colour.darkened(.23 if outside else 0.)
  var axis:=Node3D.new()
  body.add_child(axis)
  axis.position=Vector3((i-1)*.053,0.,.021 if outside else -.025)
  axis.rotation.z=(1-i)*.36
  axis.rotation.y=.61*i
  var core:=MeshInstance3D.new();axis.add_child(core)
  core.mesh=art.section(.064,.048,height,5)
  core.position.y=height*.5
  core.material_override=art.material(tint)
  var tip:=MeshInstance3D.new();axis.add_child(tip)
  tip.mesh=art.section(.048,0.,.063,5)
  tip.position.y=height+.0315
  tip.material_override=art.material(colour.lightened(.52 if ice else .25))
  art.beam(axis,Vector3(-.017,.028,.054),Vector3(.0,height,.04),.004,colour.lightened(.5),ice)

func chip(body:Node3D,col:Color,spare:bool)->void:
 if spare:
  for i in 3:
   var y:=.03+.057*i
   art.cylinder(body,Vector3(0,y,0),.115,.046,art.TRIM)
   art.cylinder(body,Vector3(0,y+.025,0),.091,.012,col)
   for j in 9:
    var pos:=Vector3(.12,y,0.).rotated(Vector3.UP,TAU*j/9.)
    art.box(body,pos,Vector3(.039,.042,.045),art.BRASS).rotation.y=TAU*j/9.
  art.cylinder(body,Vector3(0,.174,0),.057,.024,art.NIGHT)
 else:
  art.box(body,Vector3(0,.105,0),Vector3(.176,.201,.045),Color("22635b"))
  art.box(body,Vector3(0,.105,.03),Vector3(.098,.115,.03),art.NIGHT)
  for side in [-1.,1.]:
   for i in 4:
    art.box(body,Vector3(side*.09,.05+i*.039,.018),Vector3(.078,.014,.022),col)
  art.box(body,Vector3(0,.11,.049),Vector3(.068,.046,.012),col)

func cell(body:Node3D,col:Color)->void:
 art.cylinder(body,Vector3(0,.119,0),.08,.208,col)
 art.cylinder(body,Vector3(0,.229,0),.044,.035,art.TRIM)
 for y in [.03,.208]:art.cylinder(body,Vector3(0,y,0),.093,.039,art.BRASS)
 for side in [-1.,1.]:
  art.box(body,Vector3(side*.062,.113,.049),Vector3(.018,.142,.019),art.NIGHT)
 art.box(body,Vector3(0,.114,.081),Vector3(.028,.124,.009),col.lightened(.46))

func flower(body:Node3D,col:Color)->void:
 art.beam(body,Vector3.ZERO,Vector3(.015,.138,0),.013,Color("519566"))
 for side in [-1.,1.]:
  oval(body,Vector3(side*.053,.064,.0),Vector3(.075,.024,.04),Color("87b75e")).rotation.z=.46*side
 var head:=Node3D.new();body.add_child(head);head.position=Vector3(.015,.163,0.)
 head.rotation.x=.70
 for i in 7:
  var angle:=TAU*i/7.
  var pos:=Vector3.RIGHT.rotated(Vector3.UP,angle)*.075
  oval(head,pos,Vector3(.058,.023,.035),col.lightened(.1*(i%3))).rotation.y=angle
 oval(head,Vector3.UP*.018,Vector3(.043,.028,.043),Color("ffc761"))

func food(body:Node3D,key:String,col:Color,dish:bool)->void:
 if key=="milk" and not dish:
  art.cylinder(body,Vector3.UP*.085,.083,.17,col)
  art.cylinder(body,Vector3.UP*.186,.083,.046,col,.042)
  art.cylinder(body,Vector3.UP*.221,.044,.028,Color("598cad"))
  return
 if dish:art.cylinder(body,Vector3.UP*.038,.102,.062,WARM,.15)
 for i in 4:
  var tall:=key=="greens"
  var p:=Vector3((i%2-.5)*.09,(.082 if dish else .035)+.021*i,(floori(i/2.)-.5)*.095)
  var bite:=oval(body,p,Vector3(.082,.055 if tall else .026,.069),col.lightened(.08*i))
  bite.rotation.z=(i-2)*(.31 if tall else .06)

func sample(body:Node3D,row:Dictionary)->Color:
 var sku:String=row.sku
 var kind:String=row.kind
 var col:Color=ORE.get(sku,Yard.COLORS.get(sku,Color("8cd6c9")))
 if kind=="fish" and Fish.SPECIES.has(sku):
  col=Fish.tint({"id":row.token,"species":sku})
  var fish:=Node3D.new();body.add_child(fish)
  fish.position.y=.09;fish.scale=Vector3.ONE*.78
  Catch.mount(fish,sku,col)
  return col
 if kind in ["herb","bloom"]:
  var index:=Garden.PLANTS.find(sku) if kind=="herb" else sku.to_int()
  col=Garden.SWATCHES[clampi(index,0,2)]
  flower(body,col)
 elif kind in ["pantry","meal"]:
  col=FOOD.get(sku,WARM)
  food(body,sku,col,kind=="meal")
 elif sku in ["hull_scrap","weave"]:
  for i in 4:
   var layer:=art.box(body,Vector3(0,.027+i*.041,0),Vector3(.239,.038,.149),col.darkened(.13*i))
   layer.rotation.y=(i-1.5)*.14
   for side in [-1.,1.]:
    art.box(layer,Vector3(side*.071,0,.074),Vector3(.009,.039,.009),WARM)
 elif sku=="coolant":cell(body,col)
 elif sku in ["relay","spares"]:chip(body,col,sku=="spares")
 elif sku in ["ice","quartz"]:crystal(body,col,sku=="ice")
 elif sku in Yard.COLORS or kind=="ore":
  for i in 5:
   var point:=Vector3(.055,.063,0).rotated(Vector3.UP,TAU*i/5.)
   if i==4:point=Vector3(0,.151,0)
   var stone:=art.box(body,point,Vector3(.13,.113,.119),col.darkened(.076*i))
   stone.rotation=Vector3(i*.21,i*.74,i*.35)
 else:cell(body,col)
 art.batch_static(body)
 return col
