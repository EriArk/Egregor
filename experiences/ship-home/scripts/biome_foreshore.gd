# SPDX-License-Identifier: GPL-3.0-or-later
extends "biome_scrub.gd"
## Shore detail shared between the visible island and a return on foot.
## Stems are a few centimetres high, with the longest edge under the sand.
## The survey does not choose or create a harvestable object.
const Shelf=preload("biome_shelf.gd")
const SEA:=Shelf.SEA
const PAD:=Shelf.Coast.PAD_FROM_CENTER
const LIMIT:=648
const REACH:=.238
const SECTORS:=16
const SIZE:=.205
static var clumps:Dictionary={}

static func fringe(id:String,wet:bool)->Mesh:
 var key:=id+("_wash" if wet else "_dune")
 if not clumps.has(key):
  clumps[key]=new(true)._strand(id,wet)
 return clumps[key]

# A cockle in a fan of flutes. Both sides of the scalloped rim
# meet below grade. The hinge and longitudinal ribs carry different dye.
func _valve(at:Vector3,yaw:float,r:float,body:Color,rim:Color,crystal:bool)->void:
 var aim:=Vector3(cos(yaw),0.,sin(yaw))
 var side:=aim.cross(U)
 var hinge:=at-aim*.31*r-U*.011
 var dark:=body.darkened(.51)
 # Map the dome along the hinge rather than across a Cartesian tile.
 # The folded lip returns under the ground for the full scalloped arc.
 for i in 11:
  var x:=float(i-5)*.2
  var curve:=1.-x*x
  var along:=aim*cos(x*1.08)+side*sin(x*1.08)
  var notch:=float(i%2)
  var reach:=.70+.30*curve-.068*notch
  var peak:=(.102+.185*curve-.053*notch)*r
  var dye:=body.lerp(rim,.33-.27*notch).darkened(.17*notch)
  var n:=U+side*(x*.91)+aim*.17
  var point:=hinge+along*r*reach
  var u:=-.5-.5*x
  # Coincident hinges carry a direction for each rib.
  var k:=count
  _mark(hinge,n-aim*.81,dark,u,-3.)
  _mark(hinge.lerp(point,.51)+U*peak,n,dye,u,-3.51,.0,.08*float(crystal))
  _mark(point+U*(.016+.009*curve-.004*notch),n+aim*.93,rim,u,-4.)
  _mark(point+along*.009-U*.014,n+aim*1.7,dark,u,-4.23)
  if i:
   _facet(k,k-3,k+1)
   _facet(k-3,k-2,k+2);_facet(k-3,k+2,k+1)
   _facet(k-2,k-1,k+3);_facet(k-2,k+3,k+2)

func _mark(p:Vector3,n:Vector3,color:Color,u:float,v:float,sway:=.0,shine:=.0)->void:
 pen.set_uv2(Vector2(u,v))
 pen.set_normal(n.normalized())
 pen.set_color(color.srgb_to_linear())
 pen.set_uv(Vector2(sway,shine))
 pen.add_vertex(p)
 count+=1

func _knot(hard:bool)->void:
 # Each petiole starts inside the common root cone. Its skirt penetrates
 # every accepted plane. Short curled leaves open around the youngest bud.
 var k:=count
 _dot(U*.032,U,accent,.0,.08*float(hard))
 for i in 7:
  var dir:=Vector3(cos(TAU*i/7.),0.,sin(TAU*i/7.))
  _dot(dir*.039-U*.016,dir+U*.36,root_color,.0)
  _facet(k,k+i+1,k+1+(i+1)%7)

# Paired blades have a dark basal clasp, a lighter turn along the
# midrib and a recurved tip. Vary the proportions and phyllotaxis.
func _strand(id:String,wet:bool)->Mesh:
 var palette:Array=PALETTE[id]
 root_color=Color(palette[0]);leaf=Color(palette[1]);accent=Color(palette[2])
 var hard:=id in ["ember","prism"]
 pen=SurfaceTool.new()
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 if wet:
  var shell:=accent.lerp(Color("ffe8be"),.56 if hard else .79)
  var lip:=shell.lerp(Color("fff1ce"),.48)
  _valve(Vector3.ZERO,-.2,.164,root_color.lerp(shell,.51),lip,hard)
 else:
  var broad:=id in ["orchard","fen","autumn"]
  var blades:=7 if broad else (6 if hard else 8)
  _knot(hard)
  for i in blades:
   var t:=float(i)/blades
   var angle:=i*(2.39996 if not hard else 2.07)+.31*sin(i*1.7)
   var d:=Vector3(cos(angle),0.,sin(angle))
   var w:=d.cross(U)
   var width:=(.039 if broad else (.024 if hard else .014))*(1.-.41*t)
   var length:=(.187-.126*t)*(.87+.123*cos(3.7*i))
   var reach:=(.013 if hard else .018)+.023*t
   var base:=U*.011
   var tip:=d*length+U*(reach-.008 if broad else reach+.006)+w*(.019*sin(i*2.83))
   var dye:=leaf.lerp(accent,(.17 if broad else .37)+.26*t)
   var sway:=.0 if hard else .048
   var k:=count
   _mark(base,U-d*.42,root_color,-.5,-1.)
   # Two changes of section, central ridge and properly tapered tip.
   # Draw each blade as eight triangles. The shader's veins share the
   # same longitudinal coordinate on both faces.
   for j in 2:
    var u:=(.37 if j==0 else .79) if broad else (.26 if j==0 else .63)
    var p:=base.lerp(tip,u)+U*(.014 if not hard else .005)-w*.004
    var r:=width*(.79 if j==0 else 1.) if broad else width*(1. if not j else .68)
    var mid:=p+U*(.006 if j==0 else .003)
    var ink:=root_color.lerp(dye,.59 if not j else .93)
    var n:=U+d*(-.32 if not j else .45)
    _mark(p-w*r,n-w*.74,ink.darkened(.25),.0,-1.-u,sway*u)
    _mark(mid,n,ink.lightened(.085),-.5,-1.-u,sway*u)
    _mark(p+w*r,n+w*.69,ink,-1.,-1.-u,sway*u)
   _mark(tip,U+d*.78,dye,-.5,-2.,sway,.063*float(hard))
   _facet(k,k+1,k+2);_facet(k,k+2,k+3)
   for j in [1,2]:
    _facet(k+j,k+j+3,k+j+4);_facet(k+j,k+j+4,k+j+1)
   _facet(k+4,k+7,k+5);_facet(k+5,k+7,k+6)
 return pen.commit()

# Local dry-side direction follows the traced wave, including the flanks
# of spits. Don't bridge a stream mouth or a fold in the collision lattice.
static func _level(shelf:Shelf,p:Vector2,hit:Vector4,size:float,wet:bool)->bool:
 if not hit.is_finite() or hit.y<.835 or hit.w<SEA+.045:return false
 if wet and hit.w>SEA+.64:return false
 if not wet and (hit.w<SEA+.196 or hit.w>SEA+2.39):return false
 var r:=SIZE*size
 for delta:Vector2 in [Vector2(-r,-r),Vector2(-r,r),Vector2(r,r),Vector2(r,-r)]:
  var height:=hit.w-(delta.x*hit.x+delta.y*hit.z)/hit.y
  if height<SEA+.023:return false
  var face:=shelf.planting_plane(p+delta,true)
  if not face.is_finite() or absf(height-face.w)>.009*size:return false
 return true

static func _free(site,p:Vector2,margin:float)->bool:
 var q:=p-PAD
 if q.y<18. or absf(q.x)<3.+margin:
  if site.reserved(p,margin):return false
 if site.extra.is_valid() and site.extra.call(p,margin):return false
 return not site.Lookout.reserved(q,margin) and not site.Hollow.reserved(q,margin)

static func measure(site)->Dictionary:
 var shelf:Shelf=site.shelf
 var patches:Dictionary={}
 var dice:=RandomNumberGenerator.new()
 dice.seed=site.climate.tile_seed+1609
 var used:=0
 # 37 is coprime to 112. First sample all reaches with a large parent.
 # Spare density belongs to the tails, never to a
 # single side of the island when the display thins a MultiMesh prefix.
 var fans:=[]
 for hop in Shelf.N:
  var k:=hop*37%Shelf.N
  var a:=shelf.swell[k]
  var b:=shelf.swell[(k+1)%Shelf.N]
  if a.w<.5 or b.w<.5:continue
  var start:=Vector2(a.x,a.y)
  var end:=Vector2(b.x,b.y)
  var along:=start.direction_to(end)
  if along==Vector2.ZERO:continue
  var inland:=-along.orthogonal()
  if inland.dot(start)>.0:inland=-inland
  var wind:=clampf((a.z+b.z)*.5,.0,1.)
  for band in 2:
   var wet:=band==1
   var lip:=start.lerp(end,dice.randf_range(.12,.91))
   var shore:=lip+inland*(dice.randf_range(.58,2.31) if wet else dice.randf_range(2.18,6.9))
   var cover:=shelf.cover_at(shore,SEA+.49,1.)
   var amount:=.59+.52*wind-.29*cover if wet else .13+.93*cover-.22*wind
   if dice.randf()>amount:continue
   var size:=dice.randf_range(.68,1.0)
   var count:=dice.randi_range(3,6) if wet else dice.randi_range(5,9)
   var cell:=Vector2i(k*SECTORS/Shelf.N,band)
   var parent:=false
   for j in count:
    var u:=float(j)/count
    var at:=shore
    if j:
     var side:=1. if j%2 else -1.
     at+=along*side*u*dice.randf_range(1.39,2.91)
     at+=inland*(.37*u*u+dice.randf_range(-.48,.48))
    var scale:=size*(1.-.57*u)
    if not _free(site,at,scale*REACH+.067):continue
    var hit:=shelf.planting_plane(at,true)
    if not _level(shelf,at,hit,scale,wet):continue
    var normal:=Vector3(hit.x,hit.y,hit.z)
    var yaw:=-along.angle()+dice.randf_range(-.82,.82)+float(j%2)*PI
    var basis:=Basis(Quaternion(U,normal))*Basis(U,yaw)
    var pose:=Transform3D(basis.scaled_local(Vector3.ONE*scale),Vector3(at.x,hit.w,at.y))
    if not patches.has(cell):patches[cell]=[]
    if parent:fans.append([cell,pose])
    else:
     patches[cell].append(pose)
     parent=true
     used+=1
 for item:Array in fans:
  if used>=LIMIT:break
  patches[item[0]].append(item[1])
  used+=1
 return patches
