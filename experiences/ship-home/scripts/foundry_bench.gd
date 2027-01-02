# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Tabletop vacuum furnace on the existing aft counter. All fixed hardware
## is batched. Only the hot core, rollers, status and output move/change.
const F=preload("foundry.gd")
const Kit=preload("island_settlement.gd")
const DARK:="1c343b"
const METAL:="536774"
const CREAM:="f2e3c0"
const COPPER:="c87b48"
const MINT:="99e4dc"
var kit:=Kit.new()
var display:Label3D
var heading:Label3D
var locale:=""
var bar:=Node3D.new()
var hot:=Node3D.new()
var billet:=Node3D.new()

func box(at:Vector3,dims:Vector3,tone:String) -> void:
 kit.part(Transform3D.IDENTITY,at,dims,tone)

func pipe(a:Vector3,b:Vector3,r:float,tone:String) -> void:
 kit.tube(Transform3D.IDENTITY,a,b,r,tone)

func finish(parent:Node3D,art:ShipInterior) -> void:
 kit.flush(parent,art)
 kit.batches.clear()
 # The settlement kit defaults to wood. Use the colour of each cast
 # piece for this machine while keeping the shared glow materials intact.
 for mesh in parent.get_children():
  if not mesh is MultiMeshInstance3D or not mesh.multimesh.use_colors:continue
  var metal:=StandardMaterial3D.new()
  metal.vertex_color_use_as_albedo=true
  metal.metallic=.40;metal.roughness=.36
  mesh.material_override=metal

func build(art:ShipInterior,accent:Color) -> void:
 position.y=1.2;rotation.y=PI
 var tone:=accent.to_html(false)
 box(Vector3(0,.08,0),Vector3(3.68,.16,1.06),DARK)
 # Water-cooled induction chamber and layered inspection window.
 var hub:=Vector3(-.8,.89,0)
 box(hub,Vector3(1.85,1.47,.82),tone)
 for side in [-1,1]:
  var x:float=hub.x+side*.84
  box(Vector3(x,.89,.41),Vector3(.08,1.43,.1),CREAM)
  pipe(Vector3(x,.37,-.23),Vector3(x,1.88,-.23),.105,COPPER)
  pipe(Vector3(x,1.88,-.23),Vector3(x-side*.61,1.88,-.23),.105,COPPER)
  for y in [1.68,1.85]:pipe(Vector3(x,y,-.23),Vector3(x,y+.055,-.23),.127,DARK)
 for ring in [[.42,.66,DARK],[.48,.587,COPPER],[.52,.522,METAL],[.55,.462,DARK]]:
  pipe(hub+Vector3.BACK*(ring[0]-.06),hub+Vector3.BACK*ring[0],ring[1],ring[2])
 for i in 12:
  var at:=hub+Vector3(.621*cos(i*TAU/12),.621*sin(i*TAU/12),.44)
  pipe(at,at+Vector3.BACK*.023,.031,CREAM)
 for i in 5:box(hub+Vector3(0,(i-2)*.124,.562),Vector3(.72,.04,.025),METAL)
 box(Vector3(-.8,1.73,0),Vector3(1.05,.19,.69),DARK)
 box(Vector3(1.,1.14,-.15),Vector3(1.62,.86,.58),tone)
 box(Vector3(1.,1.14,.16),Vector3(1.52,.74,.072),DARK)
 art.label(self,"",Vector3(1.,1.33,.205),0.,27,Color(CREAM))
 heading=get_child(-1)
 art.label(self,"",Vector3(1.,1.077,.206),0.,23,Color(MINT))
 display=get_child(-1)
 for i in 10:
  box(Vector3(.4+.133*i,.885,.211),Vector3(.109,.043,.03),METAL)
 for i in 10:
  var x:=.18+i*.164
  pipe(Vector3(x,.26,-.21),Vector3(x,.26,.41),.071,METAL)
  pipe(Vector3(x,.26,.40),Vector3(x,.26,.46),.042,COPPER)
 for z in [-.22,.46]:box(Vector3(.95,.338,z),Vector3(1.72,.06,.058),CREAM)
 finish(self,art)
 add_child(hot);hot.position=hub
 # A glowing strip grows as the alloy cools. Use a separate instance
 # batch so the hull optimizer cannot freeze it into the bench.
 add_child(bar)
 bar.position=Vector3(.36,.885,.226)
 box(Vector3(.65,0,0),Vector3(1.30,.044,.034),MINT)
 finish(bar,art)
 # MultiMesh groups stay movable when static room meshes are merged.
 pipe(Vector3.BACK*.555,Vector3.BACK*.558,.417,"ed7947")
 pipe(Vector3.BACK*.558,Vector3.BACK*.559,.307,"ffda94")
 finish(hot,art)
 add_child(billet)
 box(Vector3.ZERO,Vector3(.49,.16,.44),"98aebf")
 box(Vector3.UP*.07,Vector3(.46,.044,.31),MINT)
 finish(billet,art)
 kit.body.free()
 hot.hide();billet.hide();set_process(false)

func sync(port:Dictionary,now:int) -> void:
 var status:=F.status(port,now).to_upper()
 if locale!=F.Lang.current():
  locale=F.Lang.current()
  F.Lang.fit_sign(heading,F.Lang.t("SALVAGE   /   FOUNDRY","foundry"),1.42,.14,Color(CREAM))
  display.text=""
 if display.text!=status:F.Lang.fit_sign(display,status,1.42,.12,Color(MINT))
 var melting:bool=port.get("melt",{}).get("due",0)>now
 hot.visible=melting
 bar.visible=port.has("melt")
 if bar.visible:bar.scale.x=clampf(1.-float(port.melt.due-now)/F.Yard.MELT_TIME,.01,1.)
 billet.visible=port.has("melt") and not melting
 billet.position=Vector3(1.29,.414,.102)
 set_process(melting and is_visible_in_tree())

func _process(_dt:float) -> void:
 var t:=Time.get_ticks_msec()*.003
 hot.scale=Vector3(1.,.91+.08*sin(t),1.)
