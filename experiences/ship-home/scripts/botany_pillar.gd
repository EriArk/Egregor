# SPDX-License-Identifier: GPL-3.0-or-later
extends "botany_tree.gd"
## The lodge grows round fixed decks. Keep their survey in metres and work
## in the same local units as the fen collars, bark and hanging sprays.
const Plants=preload("biome_botany.gd")
const Z:=Vector3.BACK
const X:=Vector3.RIGHT
const UNIT:=14.
const ARMS:=11
const TURN:=2.399
const FLUTES:=8
const HIGH_BARK:=Color("985856")
const FORK_ROW:=8
var scale_m:float
var height_m:float
var phase:float
var tips:=PackedVector3Array()
var hooks:=PackedVector3Array()
var ends:=PackedVector3Array()

static func finish()->ShaderMaterial:
 var ink:=ShaderMaterial.new()
 ink.shader=preload("res://shaders/biome_leaves.gdshader")
 ink.set_shader_parameter("sprays",preload("leaf_spray.gd").texture())
 ink.set_shader_parameter("ripples",preload("res://assets/pier03/coast/ripples.res"))
 Plants.timber(ink,"fen")
 return ink

# Only the original three drops per bough belong to the bridge builder's
# sequence. A tree's lean, ridges and forks are independent of draw order.
func layout(at:Vector3,h:float,s:float,drops:RandomNumberGenerator)->void:
 var growth:=RandomNumberGenerator.new()
 growth.seed=hash(Vector3i((at*1000.).round()))
 phase=growth.randf_range(0.,TAU)
 hand=1. if growth.randf()>.5 else -1.
 height_m=h
 scale_m=UNIT*s
 wood=Color(Plants.DYES["fen"][0])
 shade=Color(Plants.DYES["fen"][1])
 sun=Color(Plants.DYES["fen"][2])
 tips.clear();hooks.clear();ends.clear()
 for j in ARMS:
  var b:=Basis(U,j*TURN)
  var d:=b*Z
  var bow:=U*(h-1.8+j*.242)+d*2.72*s-U*1.168*s
  var tip:=bow+(d*1.657+U*1.647)*s
  tips.append(tip)
  for k in 3:
   var hook:=tip+b*Vector3(k-1,0,1.011)*s
   hooks.append(hook)
   ends.append(hook+Vector3(.218,-drops.randf_range(1.65,4.83),.183)*s)

func model(level:int,chimes:bool)->ArrayMesh:
 lod=level
 pen=SurfaceTool.new()
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 count=0
 trunk=Collar.new()
 _pillar()
 for j in ARMS:_arm(j)
 _colonies(chimes)
 return pen.commit()

# A single fluted skin continues below the boards. The exposed root fins
# on the outside of a terrace grow back into the weight-bearing foot.
func _pillar()->void:
 var h:=height_m
 var lean:=X*.296
 var bow:=Z.rotated(U,phase)*.155
 var y:=[-9.,-5.7,-1.86,-.66,-.225,.36,1.29,3.22,h*.535,h-1.25,h+.47,h+1.36]
 var shifts:=[Vector3.ZERO,-bow*.46,-bow*.36,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,
  bow*.32,bow,lean,lean*.5-bow,Vector3.ZERO,bow]
 var widths:=[1.15,1.16,1.18,1.21,1.23,1.21,1.16,1.09,1.035,.82,.48,.14]
 var fins:=[.12,.18,.23,.37,1.15,.68,.235,.155,.124,.091,.04,.006]
 var n:=FLUTES*(4 if lod==0 else 2)
 for row in y.size():
  var rise:float=y[row]
  var centre:Vector3=(U*rise+shifts[row])/scale_m
  var r:float=widths[row]/UNIT
  trunk.section(centre,Z,X,r,(rise+9.)/6.8)
  for j in n:
   var a:=TAU*j/n
   var d:=Z.rotated(U,a)
   var wave:=sin(3.*a+phase+.31*rise)
   var twist:=.52*wave+hand*clampf(rise*.44,-1.7,2.2)
   var crest:=.5+.5*cos(FLUTES*a+twist)
   var reach:=.83+.17*cos(a*5.+phase)
   var relief:float=fins[row]*reach*crest*crest+.056*wave+.034*cos(2.*a-.23*rise)
   var dye:=wood.lerp(HIGH_BARK,.21+.64*crest+.13*wave)
   dye=dye.lerp(ROOT,.32*(1.-smoothstep(-2.,1.5,rise)))
   dye.a=.5+.4*wave
   trunk.store(centre+d*(r+relief/UNIT),d,dye)
 # Differentiate across the actual fins, including both sides of the seam.
 for i in trunk.rings.size():
  var ring:Collar.Ring=trunk.rings[i]
  var lo:=trunk.rings[maxi(0,i-1)]
  var hi:=trunk.rings[mini(i+1,trunk.rings.size()-1)]
  for j in n:
   var across:=ring.points[(j+1)%n]-ring.points[j-1]
   var along:=hi.points[j]-lo.points[j]
   ring.normals[j]=across.cross(along).normalized().lerp(ring.normals[j],.22).normalized()
 _branch(trunk)
 var cap:=count
 for i in [0,trunk.rings.size()-1]:
  var ring:Collar.Ring=trunk.rings[i]
  var axis:=-U if i==0 else U
  _vertex(ring.centre,axis,wood,0.)
  for pt in ring.points:_vertex(pt,axis,wood,0.)
  for j in n:
   var next:=cap+1+(j+1)%n
   if i==0:_tri(cap,cap+1+j,next)
   else:_tri(cap,next,cap+1+j)
  cap=count

func _arm(j:int)->void:
 var d:=Z.rotated(U,j*TURN)
 var side:=U.cross(d)
 var wave:=sin(j*3.71+phase)
 var a:=trunk.rings[FORK_ROW].centre
 var b:=trunk.rings[FORK_ROW+1].centre
 var base:=a.lerp(b,((height_m-4.029+j*.242)/scale_m-a.y)/(b.y-a.y))
 var tip:=tips[j]/scale_m
 var knee:=tip-(d*1.657+U*1.647)/UNIT+(side*.46+U*.29)*wave/UNIT
 if lod==0:
  var lower:=base.lerp(knee,.45)+(side*.21*hand-U*.13)/UNIT
  var upper:=knee.lerp(tip,.54)+(U*.26-side*.22*hand)/UNIT
  var weight:=.76+.21*wave
  var bough:=Collar.new()
  bough.grow(trunk.rings,FORK_ROW,[base,lower,knee,upper,tip],6,weight,wood)
  _branch(bough)
  # The inner fork carries the second, higher tier of the crown.
  var spur:=knee+(side*(.94*hand-.35*wave)+U*2.31-d*.26)/UNIT
  var shoot:=Collar.new()
  shoot.grow(bough.rings,2,[knee,knee.lerp(spur,.46)-d*.024,spur],4,weight,wood)
  _branch(shoot)
 else:
  _timber([base,knee,tip],[.032,.02,.004],4)
 for k in 3:_trail(3*j+k,tip,d,side)

# The lantern drop is bare. On its neighbours a single soft spray holds
# the silhouette at distance, with folded blades along its near edge.
func _trail(i:int,tip:Vector3,d:Vector3,side:Vector3)->void:
 var hook:=hooks[i]/scale_m
 var end:=ends[i]/scale_m
 var lamp:=i%6==1
 var curl:=sin(phase+i*2.32)
 var bend:=(d*.19+side*.25*curl)/UNIT
 var mid:=(hook+end)*.5+bend
 if lod==0:
  sweep([tip,hook,mid,end],[.006,.003,.0024,.0014],wood,MOSS,3)
 elif lamp:
  sweep([tip,hook,end],[.006,.003,.002],wood,MOSS,3)
 if lamp:return
 var span:=(side*(.43+.09*curl)+d*.24*curl)/UNIT
 var tint:=MOSS.lerp(sun,.17+.16*curl)
 _shoot(hook,end-span,end+span,bend,d+U*.17,tint,.84)
 if lod:return
 for k in 3:
  var t:=.24+.255*k+.046*curl
  var at:=hook.lerp(mid,t*2.) if t<.5 else mid.lerp(end,2.*t-1.)
  var sign_x:=-1. if (k+i)%2 else 1.
  var reach:=(end-hook)*.265+(side*sign_x*.38+d*.21)/UNIT
  _fold(at,reach,(side+d*sign_x*.66)*.011,tint.darkened(.16+.08*k),.095)

func _colonies(chimes:bool)->void:
 # The chime tree has a taller run of large fans below the brass ring.
 for i in (14 if chimes else 6):
  var drift:=sin(phase+i*3.27)
  var angle:=i*TURN+.16+.22*drift
  var rise:=1.8+i*(.355 if chimes else .652)
  var size_m:=(1.24 if chimes and i%2 else .845)*(.95+.09*drift)
  for k in (3 if lod==0 and i%2==0 else 2):
   var yaw:=angle+hand*(.31*k if k<2 else -.25)
   var y:=(rise+size_m*(.31*k if k<2 else .46))/scale_m
   _oyster(y,yaw,size_m*(1.-.24*k)/scale_m,k)

# Sample the same two bark triangles as a branch collar. Each radial rib
# starts under the skin, so even the wide ears wrap around a leaning bole.
func _oyster(y:float,yaw:float,w:float,tier:int)->void:
 var row:=0
 while trunk.rings[row+1].centre.y<y:row+=1
 var a:=trunk.rings[row].centre
 var b:=trunk.rings[row+1].centre
 var rise:=(y-a.y)*a.distance_to(b)/(b.y-a.y)
 var bed:=Collar.new()
 bed.section(a,Z,X,w,0.)
 var n:=8 if lod==0 else 4
 for j in n+1:
  var arc:=PI*(.5-float(j)/n)
  var ray:=Z.rotated(U,yaw+sin(arc)*w*7.8)
  bed._sit(trunk.rings,row,rise,ray,w*.085)
 var feet:=bed.rings[0].points
 var base:=feet[n>>1]
 var d:=Z.rotated(U,yaw)
 var side:=U.cross(d)
 var cap:=shade.lerp(MOSS,.38+.18*tier)
 var rim:=Color("8edbb7").lerp(Color("edbf7c"),.25+.23*sin(phase+yaw))
 var gills:=Color("a76c64")
 var start:=count
 _vertex(base+U*.16*w,U,cap,.10)
 _vertex(base-U*.165*w,-U,gills.darkened(.39),.13)
 for j in n+1:
  var t:=PI*(.5-float(j)/n)
  var ray:=Z.rotated(U,yaw+sin(t)*w*7.8)
  var run:=cos(t)*(.89+.07*cos(7.*t+phase+yaw))
  var lift:=.055*sin(3.*t+yaw)+.058*sin(t)*hand-.066*run
  var edge:=feet[j]+(ray*run+U*lift)*w
  if lod:
   _vertex(edge,ray+U*.12,MOSS.lerp(rim,.44),.17)
   if j:
    _tri(start,count-2,count-1)
    _tri(start+1,count-1,count-2)
   continue
  # A rounded jade back, a continuous pale lip and a warm fluted underside.
  _vertex(edge+(-ray*.19*run+U*.096)*w,U+ray*.52,MOSS.lerp(cap,.24),.13)
  _vertex(edge,ray+U*.19,rim,.25)
  _vertex(edge-(ray*.067*run+U*.062)*w,ray*.53-U,gills.lightened(.20+.10*cos(j*PI)),.16)
  if j:
   var k:=count-3
   _tri(start,k-3,k)
   _tri(start+1,k+2,k-1)
   for m in [k,k+1]:
    _tri(m-3,m-2,m)
    _tri(m,m-2,m+1)
 if tier==0 and lod==0:
  for j in 3:
   var dir:=d+side*(j-1)*1.24
   var reach:=(dir*.48+U*(.52+.21*cos(j+yaw)))*w
   _bract(base+U*.12*w,reach,dir.cross(U)*.094*w,U*.19*w,shade,sun,.09)
