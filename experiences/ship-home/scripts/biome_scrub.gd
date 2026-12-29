# SPDX-License-Identifier: GPL-3.0-or-later
extends "biome_groves.gd"
## Second growth between the foot layer and the canopy. The same leader,
## skirt and horizontal span survive on the low polygon view from orbit.
## Pads, routes, roots and the real caps of rocks belong to the survey.
const PALETTE := {
 "orchard":["244634","83ba47","f5e686"],
 "autumn":["6f3021","d57827","eb4142"],
 "reed":["3b563b","92bb4e","ead288"],
 "fen":["153733","369965","7bdcb7"],
 "steppe":["85532b","ccaa4e","eddd84"],
 "prism":["224259","4d89a8","aeefe9"],
 "ember":["462535","8d3e35","fc7743"]}
static var library:Dictionary={}
var root_color:Color
var leaf:Color
var accent:Color

static func model(id:String,far:bool)->Mesh:
 var key:=id+("+" if far else "")
 if not library.has(key):
  library[key]=new(true)._grow(id,far)
 return library[key]

func _dot(p:Vector3,normal:Vector3,tint:Color,w:float,shine:=.0)->void:
 pen.set_color(tint.srgb_to_linear())
 pen.set_normal(normal.normalized())
 pen.set_uv2(Vector2.ZERO)
 pen.set_uv(Vector2(w,shine))
 pen.add_vertex(p)
 count+=1

func _facet(a:int,b:int,c:int)->void:
 pen.add_index(a);pen.add_index(b);pen.add_index(c)

# A hollow folded leaf, a mineral blade or a splayed grass tussock.
# Every lobe emerges from the buried stem. No per-instance billboarding.
func _lobe(d:Vector3,h:float,run:float,width:float,drop:float,tip:Color,stone:bool,far:bool)->void:
 var t:=d.cross(U)
 var stem:=d*.066-U*.108
 var head:=d*run+U*h
 var neck:=d*run*.57+U*(h*.64+drop)
 var ridge:=neck+U*width*.34-d*width*.25
 var lit:=tip.lerp(root_color,.36)
 var first:=count
 var sway:=.0 if stone else .41
 _dot(stem,d+U*.43,root_color,.0)
 _dot(neck-t*width,d-t*.87+U*.57,lit,sway*.41)
 _dot(head+width*.18*t,d+U,tip,sway,.067 if stone else .0)
 _dot(neck+t*width,d+t*.76+U*.64,lit.lightened(.06),sway*.41)
 if far:
  _facet(first,first+1,first+2)
  _facet(first,first+2,first+3)
 else:
  _dot(ridge,U+d*.22,tip,sway*.52)
  _facet(first,first+1,first+4)
  _facet(first+1,first+2,first+4)
  _facet(first+2,first+3,first+4)
  _facet(first+3,first,first+4)
  if stone:
   _dot(neck-U*width*.56+d*width*.42,d+U*.46,root_color.lightened(.09),.0)
   _facet(first+3,first+2,first+5)
   _facet(first+5,first+2,first+1)
   _facet(first,first+3,first+5)
   _facet(first+1,first,first+5)

# A distant branch is a bent silhouette in the same plane as its near
# spray. The real stem connects lobes even through the holes in the mask.
func _plume(origin:Vector3,tip:Vector3,across:Vector3,lift:Vector3,normal:Vector3,
 shade:Color,tint:Color,far:bool)->void:
 if not far:
  spray(origin,tip,across,lift,normal,shade,tint,.63)
  return
 for i in 4:
  var side:float=-1. if i%2==0 else 1.
  var up:float=.0 if i<2 else 1.
  pen.set_color(shade.lerp(tint,up).srgb_to_linear())
  pen.set_normal((normal+.29*side*across.normalized()).normalized())
  pen.set_uv(Vector2(up*.63,0.))
  pen.set_uv2(Vector2(1.+i%2,1.-up))
  pen.add_vertex(origin+across*side*(.68+.32*up)+up*(tip+.76*lift))
 _facet(count,count+1,count+3)
 _facet(count,count+3,count+2)
 count+=4

func _grow(id:String,far:bool)->Mesh:
 var dye:Array=PALETTE[id]
 root_color=Color(dye[0]);leaf=Color(dye[1]);accent=Color(dye[2])
 var stone:=id in ["prism","ember"]
 var tuft:=id in ["steppe","reed"]
 var broad:=id in ["orchard","autumn","fen"]
 pen=SurfaceTool.new()
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 # Keep five shoulders and three raised leaders at either range.
 for i in (8 if far or stone else 12):
  var a:=2.4*i+.21*sin(i*1.74)
  var d:=fan(a)
  var k:=(i*.37+.28) if i<2 else fposmod(.31*i+.27,1.)
  var bud:=i in [2,5,7]
  var up:=.23+.24*k+(.41 if bud else .0)
  var reach:=.63+.22*cos(a+.4)-.21*float(bud)
  var width:=.34 if broad else (.139 if tuft else .162)
  var droop:=.181 if broad else .063
  if id=="fen":
   reach*=1.08;droop=.26
  elif id=="reed":
   up*=1.24;reach*=.72
  elif id=="steppe":
   d=(d+Vector3(.44,0.,.18)).normalized()
   reach*=.79
  elif id=="prism":
   up*=1.24;reach*=.59;droop=.016
  elif id=="ember":
   reach*=.94;up*=.76;droop=.015;width=.228
  var tint:=leaf.lerp(accent,.14+.46*k if bud else .09*k).darkened(.24*(1.-k))
  if stone:
   _lobe(d,up,reach,width*(.84+.28*k),droop,tint,true,far)
   continue
  var stem:=d*.024-U*.053
  var tip:=d*reach+U*up
  var side:=d.cross(U)
  var cross_axis:=(side+U*sin(i*2.54)*.24).normalized()
  var plume:=cross_axis*width*(1.26+.28*k if broad else 1.68+.53*k)
  var bend:=U*droop+d*(.04+.087*float(bud))
  _plume(stem,tip,plume,bend,U+d*.38,root_color,tint,far)
  if far:continue
  var branch:=stem+tip*.5+bend
  if i%2==0:
   var fork:=tip*.46+side*width-U*(droop*.62)
   _plume(branch,fork,plume*.65,U*.06-side*.03,U+d*.52,leaf.darkened(.31),tint.lightened(.09),false)
  if i<6:
   # A taper from the crown's buried centre to the first bend.
   var base:=count
   var thick:=.023 if broad else .009
   _dot(stem-side*thick,d+U*.36,root_color,.0)
   _dot(stem+side*thick,d+U*.36,root_color,.0)
   _dot(branch,d+U*.43,leaf,.29)
   _facet(base,base+1,base+2)
  if i%4==3:
   var nod:=stem+tip*.85+bend*.51
   var start:=count
   _dot(branch,d+U*.29,leaf,.28)
   _dot(nod-side*.021,U+side,accent,.44)
   _dot(stem+tip*1.06,U+d,accent,.65)
   _dot(nod+side*.023,U-side,accent,.44)
   _facet(start,start+1,start+2)
   _facet(start,start+2,start+3)
 return pen.commit()
