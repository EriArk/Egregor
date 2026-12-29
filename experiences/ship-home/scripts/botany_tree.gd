# SPDX-License-Identifier: GPL-3.0-or-later
extends "biome_groves.gd"
## Atlas trees in local trunk heights. The named groves keep their own
## metre-scale models, fruit sites and materials.
const Collar=preload("botany_collar.gd")

# One row per bough, in order around the trunk. These are the outer tips
# in XZ, measured on the v77 crowns (the union of their four LODs).
# They drive the live shoots as well as the swept landing outline in
# ground/airspace.gd. Changing the spread also moves the next tree.
const ROUND:=[
 [-.595590413,.316651642, -.576202571,-.195099533],
 [-.370839,-.420341372, -.209931314,-.534026623, .045604244,-.664652646],
 [.28886044,-.695118189, .618822157,-.321861595],
 [.665400028,-.20607999, .701629043,.096567601, .665400028,.318079978],
 [.443216383,.535883784, .182605103,.605356514],
 [-.118235007,.579399526, -.282773942,.555267274]]
const SPIRE:=[
 [-.533836961,-.010146566, -.533044696,-.071933053, -.522012532,-.131707206, -.502929807,-.157355309],
 [-.305027932,-.316446662, -.20665203,-.37255463, -.133307219,-.396073878],
 [.10814739,-.354900539, .237457603,-.331928194, .307433248,-.311398387, .366185725,-.26576221],
 [.391475648,-.120491251, .393407315,-.067514822, .403000772,.216359511, .394990981,.325683802, .383926094,.408616453],
 [.175875142,.493637413, .115231372,.506897271, -.082256928,.487924874, -.205792874,.427134812],
 [-.259106517,.389270425, -.297854185,.352995336, -.492905527,.159836233, -.513520777,.136991546]]
const WATER:=[
 [-.648876429,-.241574839, -.617215514,-.387518227, -.556071639,-.4680866, -.546132326,-.476866394],
 [-.206753299,-.655251622, -.194085255,-.659175217, -.044769086,-.661738694, .28853941,-.610177159],
 [.425736517,-.551195383, .493127435,-.475774586, .499844819,-.464339912],
 [.685000062,.005000004, .715473294,.101442806, .716902196,.114627361, .690868616,.261678845, .685000062,.273571432, .623268604,.353690565],
 [.45172891,.498890549, .321536899,.572047412, .308620602,.575054765],
 [-.079808258,.649503112, -.228558585,.662740946, -.241570473,.660178661, -.335021526,.621490955],
 [-.436020404,.511485875, -.569751501,.358145058, -.616665304,.216367126, -.647954702,-.228345126]]
const FLAT:=[
 [-.665533066,-.000416174531, -.66463542,-.070420556, -.652135909,-.13814497, -.484442443,-.459806621],
 [-.010203436,-.597802997, .287381411,-.575893402],
 [.552028477,-.470483661, .618595302,-.418777645],
 [.722447336,.019515261, .716567576,.353014827, .707492411,.476879746],
 [.694955826,.570842862, .459233105,.667172015, .390523434,.682195544, -.002200588584,.69190532],
 [-.142167404,.623029828, -.202572018,.580129385, -.617525339,.192032278, -.642514765,.166292042]]
const FORK:=[
 [-.355500817,-.001038131537, -.354812175,-.00316571584],
 [-.035984665,-.355822027, .085487098,-.366478086],
 [.379905194,-.041826077],
 [.322266281,.367595822, .20952934,.413666308, .176668167,.420851409],
 [-.08270207,.418350101, -.149642736,.385409623, -.1785319,.364892036],
 [-.199528188,.345235527, -.237464964,.288832039, -.304411083,.188461915]]

# Edge, heights of the branch tips, crown apex, reach of the supporting
# wood, horizontal and vertical sizes of the leafy fans. No draw-time RNG.
const TREES:={
 "orchard":[ROUND,[.72,.92,.81,.69,.97,.78],1.38691318,.54,.248,.235],
 "autumn":[SPIRE,[.67,.94,.79,.63,1.01,.86],1.37516534,.54,.191,.25],
 "reed":[WATER,[.67,.84,.74,.64,.79,.72,.85],1.15957451,.58,.237,.215],
 "fen":[WATER,[.72,.85,.68,.79,.65,.81,.70],1.15957451,.635,.214,.20],
 "prism":[SPIRE,[.75,.95,.67,.82,1.02,.62],1.37516534,.58,.149,.28],
 "steppe":[FLAT,[.73,.81,.755,.834,.78,.696],1.01455963,.594,.27,.118],
 "ember":[FORK,[.96,.74,1.09,.81,.69,.94],1.37821496,.566,.095,.143]}
# A fruit tree forks early, wind bends a thorn away from the plain,
# while a reed grows up through the flood. These are the low trunk
# offsets and fork height. The leader and outer survey tips stay put.
const BOLES:={
 "orchard":Vector3(.023,.39,-.009),"autumn":Vector3(-.013,.462,.019),
 "reed":Vector3(.011,.456,.005),"fen":Vector3(.037,.419,-.018),
 "prism":Vector3(-.019,.48,-.02),"steppe":Vector3(.044,.36,.018),
 "ember":Vector3(-.033,.447,.018)}
var species:String
var lod:int
var detailed:bool
var solid_pen:SurfaceTool
var solid_count:=0
var hand:float
var wet:bool
var wood:Color
var shade:Color
var sun:Color
var apex:float
var radius:float
var depth:float
var toes:=PackedVector3Array()
var sockets:=PackedVector3Array()
var trunk:Collar

# Only opt individual nearby trees into the finer fruit mesh. All ordinary
# batches, root contacts and the landing survey keep the original LODs.
func grow(id:String,level:int,form:int,dyes:Array,close_fruit:=false,solid:ShaderMaterial=null)->Mesh:
 species=id
 lod=level
 detailed=close_fruit and level==0
 solid_count=0
 solid_pen=null
 if detailed and solid:
  solid_pen=SurfaceTool.new()
  solid_pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 hand=1. if form==0 else -1.
 wet=id in ["reed","fen"]
 wood=Color(dyes[0]);shade=Color(dyes[1]);sun=Color(dyes[2])
 # biome_leaves applies the orchard's own green tint to all crown vertices.
 if id=="orchard":
  shade=Color("36606b");sun=Color("f2ffbd")
 var recipe:Array=TREES[id]
 var outline:Array=recipe[0]
 apex=recipe[2];radius=recipe[4];depth=recipe[5]
 pen=SurfaceTool.new()
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 count=0
 toes.clear()
 sockets.clear()
 var flat:=id=="steppe"
 var crook:=Vector3(.024*hand,0.,-.016)
 var lean:=Vector3(.113,0.,.04*hand) if flat else crook*(-2.3 if wet else -1.46)
 var top:=U*(apex-depth*1.12)+lean
 var bole:Vector3=BOLES[id]
 var bow:=Vector3(bole.x*hand,0.,bole.z)
 var fork:=U*bole.y+bow
 var upper:=fork.lerp(top,.53)+crook
 var foot:=-U*(.22 if id=="orchard" else .16)
 if wet and lod==0:foot=-U*(1.8/14.)
 if lod==0:
  trunk=Collar.new()
  var waist:=U*(.128+.014*hand)-bow*(.42-.12*hand)
  _timber([foot,U*.023,waist,U*.268+bow*.065+U.cross(bow)*.47,fork,upper,top],
   [.092,.078,.059,.05,.046,.032,.009],8,false,trunk)
  _buttresses()
  if id=="fen":_brackets()
 elif lod==1:
  _timber([foot,U*.17,fork,upper,top],[.089,.061,.048,.032,.009],3)
 elif lod==2 and not wet:
  _timber([foot,U*.21-crook*.63,fork,top],[.088,.056,.047,.009],3)
 else:
  _timber([foot,fork,top],[.082,.048,.01],3)
 for i in outline.size():
  var edge:Array=outline[i]
  var centre:=Vector3.ZERO
  for j in range(0,edge.size(),2):centre+=Vector3(edge[j],0.,edge[j+1])
  centre*=2.*float(recipe[3])/edge.size()
  centre.y=recipe[1][i]
  if hand<0.:centre.y+=(.019 if flat else .047)*sin(1.47*i+.38)
  var t:=clampf((centre.y-fork.y-(.31 if id=="ember" else .258))/(top.y-fork.y),0.,.75)
  var base:=fork.lerp(top,t)
  if lod<2:base+=crook*minf(t/.53,(1.-t)/.47)
  _limb(i,base,centre,edge)
 trunk=null
 if lod>=2:_distant(top,Vector3.RIGHT,8,1.,sun,[])
 else:_tuft_at(top,Vector3.RIGHT,8,1.,sun,true)
 var mesh:=pen.commit()
 if solid_pen and solid_count:
  solid_pen.set_material(solid)
  solid_pen.commit(mesh)
 # Each near model is shared by whole districts. Keep the contact rings
 # here so a yard never reads vertices back from the graphics driver.
 if lod==0:
  mesh.set_meta(&"root_tips",toes)
  if not detailed and not sockets.is_empty():
   mesh.set_meta(&"fruit_sites",[sockets,id,form&1])
 return mesh

# Wood unwraps around the centreline. The seam has two texture coordinates
# for one position and normal. This costs no extra triangles. Thin fruit
# stems keep their three original rings. UV2.x=-5 marks the root fans.
func _timber(path:Array,radii:Array,n:int,buttress:=false,skin:Collar=null)->void:
 var wrap:=n>=4 or buttress or (lod<2 and float(radii[0])>.01)
 var previous:=n
 var pitch:=maxf(.126,float(radii[0])*6.2)
 var length:=.0
 var side:=Vector3.RIGHT
 var tangent:Vector3=(path[1]-path[0]).normalized()
 if absf(tangent.x)>.8:side=Vector3.FORWARD
 if buttress:side=(path[2]-path[0]).cross(U).normalized()
 for row in path.size():
  var p:Vector3=path[row]
  var before:=maxi(0,row-1)
  var after:=mini(row+1,path.size()-1)
  tangent=(path[after]-path[before]).normalized()
  var taper:float=(radii[before]-radii[after])/path[before].distance_to(path[after])
  var front:=side.cross(tangent).normalized()
  side=tangent.cross(front)
  if row>0:length+=p.distance_to(path[before])
  var rise:=smoothstep(-.064,.47,p.y)
  var pigment:=wood.lerp(ROOT,.314*(1.-rise)).lightened(.061+.102*rise)
  if skin:skin.section(p,front,side,radii[row],length/pitch)
  # Round the exposed shoulder only. Transport the original frame all
  # the way to the buried ring, which is also the terrain probe.
  var heel:=buttress and n==4 and row==1
  var sides:=5 if heel else n
  var columns:=sides+int(wrap)
  var start:=count
  if heel and not wet:
   var anchor:Vector3=path[0]
   p-=(p-anchor).slide(U)*.14
  for j in columns:
   var u:=float(j)/sides
   var a:=0. if j==sides else TAU*u
   var radial:=front*cos(a)+side*sin(a)
   var r:float=radii[row]*(1.+.066*sin(3.*a+row*.54))
   var tint:=pigment.darkened(.11+.086*sin(a+.6)+.058*cos(3.*a))
   tint.a=.5+.41*cos(a+.37)+.06*sin(2.*a)
   var tex:=Vector2((-5. if buttress else -1.)-u,length/pitch) if wrap else Vector2.ZERO
   var point:=p+radial*r
   if heel:
    # A low oval flows into the toe. Keep daylight under the wet arches.
    var height:=1. if wet else .74
    var width:=1.13
    point=p+front*(r*height*cos(a))+side*(r*width*sin(a))
    radial=front*(cos(a)/height)+side*(sin(a)/width)
    if wet:point+=U*(r*.224*cos(a))
   elif buttress and n==4 and row==2:
    var spread:=1.11 if wet else 1.29
    point+=side*(r*(spread-1.)*sin(a))
    if j==2:point.y-=r*(.145 if wet else .62)
   if skin and j<n:skin.store(point,(radial+tangent*taper).normalized(),tint)
   if buttress and row==path.size()-1 and j<n:toes.append(point)
   _vertex(point,radial+tangent*taper,tint,0.,tex)
   if row and not buttress and j<n:
    var k:=count-1
    var next:=k+1 if j+1<columns else k+1-n
    _tri(k-columns,k,next);_tri(next,next-columns,k-columns)
  if buttress and row:_join_wood(start-previous-1,previous,sides)
  previous=sides

# Spread roots along the local side of the trunk. Their ridges follow the
# outgoing wood instead of the same world axis on every side of the tree.
# Profile is reach, shoulder height, flare, and twist along the ground.
const FAN:={
 "orchard":Vector4(.155,.042,.040,.037),"autumn":Vector4(.167,.036,.038,.18),
 "steppe":Vector4(.174,.025,.034,-.13),"prism":Vector4(.133,.047,.035,.079),
 "ember":Vector4(.145,.031,.033,-.19),"fen":Vector4(.243,.095,.031,.094),
 "reed":Vector4(.166,.077,.027,-.11)}

func _buttresses()->void:
 var n:=7 if species=="fen" else 5
 var profile:Vector4=FAN[species]
 var guide:Vector3=BOLES[species]*Vector3(hand,0.,1.)
 for i in n:
  var d:=fan(TAU*i/n+.35*hand+.2*sin(i*3.7))
  var side:=d.cross(U)
  var tide:=sin(i*4.37+profile.z*57.+hand*.37)
  var reach:=profile.x+(.021 if species=="steppe" else .030)*tide
  var root_height:=.176+.026*cos(i+hand)+(.081 if wet else .0)
  var start:Vector3=d*.009-guide*.23+U*root_height
  var heel:=d*clampf(reach*.51,.074,.123)+side*(.012*tide)+U*(profile.y+.009*tide)
  var sweep:=profile.w*hand+.097*sin(i*3.6)
  var toe:=d*reach+side*(sweep*reach)+U*((.014 if wet else -.009)+.008*cos(i*5.2))
  var end:=toe+d*.035+side*(.042*sweep)-U*(toe.y+.112)
  var thickness:=profile.z*(1.+.088*cos(i*2.63))
  _timber([start,heel,toe,end],[.031,thickness,.020,.004],4,true)
  if i%2==0:
   # The fork leaves the flank at the soil, then sinks beside the parent.
   var joint:=toe.lerp(heel,.48)
   var split:=side*(.041+.01*tide)*(-1. if sweep>0. else 1.)
   var ridge:=joint+d*.024+split-U*(.022 if wet else .016)
   var tip:=toe*.88+split*1.71
   tip.y=-.107
   _timber([joint,ridge,tip],[.017,.011,.002],3,true)

# Join two bark rings in angular order. For equal counts this keeps the
# same diagonal as _timber, used when sampling the next shoot's footing.
func _join_wood(start:int,m:int,n:int)->void:
 var next:=start+m+1
 var a:=0
 var b:=0
 while a<m or b<n:
  if b<n and (a==m or (2*b+1)*m<=(2*a+1)*n):
   _tri(start+a,next+b,next+b+1)
   b+=1
  else:
   _tri(next+b,start+a+1,start+a)
   a+=1

func _branch(skin:Collar)->void:
 var previous:=0
 for ring:Collar.Ring in skin.rings:
  var start:=count
  var n:=ring.points.size()
  for j in n+1:
   var k:=j%n
   _vertex(ring.points[k],ring.normals[k],ring.dyes[k],0.,Vector2(-1.-float(j)/n,ring.grain[k]))
  if previous:_join_wood(start-previous-1,previous,n)
  previous=n

# Each flower stem, spray or hanging shoot starts on this scaffold. Resolve
# the two forks once so the close and intermediate views share their sockets.
func _limb(i:int,base:Vector3,p:Vector3,edge:Array)->void:
 var d:=Vector3(p.x,0.,p.z).normalized()
 var side:=d.cross(U)*hand*(1. if i%2 else -1.)
 var tint:=shade.lerp(sun,clampf(.56+.21*sin(3.84*i)+.42*(p.y-.71),.32,.94))
 var size:=.94+.092*cos(i*2.13)
 var dry:=species=="ember"
 var flat:=species=="steppe"
 # A shallow bow through the fruit socket, rising into willow fans and
 # levelling out under the steppe canopy. Both views sample the same arc.
 var bow:=side*(.031+.016*cos(i*1.93+hand))
 bow.y=.019*sin(i*2.71+hand)-(.046 if wet or species=="prism" else .023)
 if flat:bow.y+=.078
 var knee:=base.lerp(p,.5)+bow
 var snag:=dry and i%2==1
 var bearing_fruit:=i%2==0 or (species=="orchard" and i==3)
 if lod>=2:
  if lod==3:_twig(base,p,d)
  elif dry and not snag:_timber([base,knee,p],[.036,.024,.008],3)
  else:_timber([base,p],[.031,.008],3)
  _distant(p,d,i,size,tint,edge)
  return
 if lod==0:
  var lower:=base.lerp(p,.25)+bow*.75
  var upper:=base.lerp(p,.75)+bow*.75
  var sides:=6 if wet else (4 if species=="orchard" else 5)
  # A broad wet fan, long horizontal reach and fruit pull down the heel.
  # Snags have little sail area and grow a tighter fork.
  var weight:=clampf(.36*size+p.slide(U).length()-.27+(.23 if bearing_fruit else 0.)
   +(.19 if wet else 0.)-(.24 if snag else 0.),.08,1.)
  # Ease the shoulder and the tip in opposite directions around the
  # fixed fruit seat. One form rises, the other spreads under load.
  var wave:=sin(2.47*i+.73*hand)
  var flex:=minf(.034,knee.distance_to(p)*.20)
  lower+=(U*(.21*weight-.35*hand)-side*(.23+.12*wave))*flex
  upper+=(side*(.64+.31*wave)+U*(.52*hand-.35*weight)-d*.24*hand)*flex
  var bough:=Collar.new()
  bough.grow(trunk.rings,4,[base,lower,knee,upper,p],sides,weight,wood)
  _branch(bough)
  var spur:=knee-side*.083+d*.075+U*(.164 if dry else .117)
  spur+=U*(.019*hand+.019*wave)-side*(.012*wave-.012*hand)
  var shoot:=Collar.new()
  shoot.grow(bough.rings,2,[knee,knee.lerp(spur,.51)+d*.012,spur],3,weight*.65,wood)
  _branch(shoot)
  if snag:
   sweep([spur-U*.011,spur,spur+side*.019+U*.046],[.006,.009,.001],wood,Color("ffab58"),3,.24)
  else:
   _sprays(spur,-side,i+11,size*.6,tint,2 if dry else (6 if wet or species=="orchard" else 4))
  if species=="orchard" and i%3==1:_blossom(spur)
  if species=="prism":
   for j in 3:
    var ray:=fan(i+j*2.4)
    _fold(p,ray*.083+U*(.18+.06*cos(i+j)),ray.cross(U)*.04,sun)
 elif snag:_timber([base,p],[.031,.006],3)
 else:
  _timber([base,knee,p],[.032,.020,.005],3)
  if not dry:
   # Keep the inner shoot on the same fork as its near counterpart.
   # Compress stem and leaf into two faces, anchored at the socket.
   var growth:=knee-side*.083+d*.075+U*.117
   var lift:=U*depth*(.34 if wet else .48)
   var reach:=growth+lift-side*radius*.32
   var width:=(d*.78+side*.25)*radius*size+U*depth*.16
   _shoot(knee,reach-width,reach+width,Vector3.ZERO,-side*.78+U*.56,tint,.76)
 if not snag:_tuft_at(p,d,i,size,tint)
 _fringe(p,d,i,edge,tint)
 if bearing_fruit:
  var bearing:=knee+(d*.066+side*.026+U*.068 if dry else d*.096+side*.066-U*(.047+.012*cos(i)))
  # Keep the original sockets, attachment, colour and topology. Only
  # separate the solid triangles for a close tree with an opaque material.
  var crown:=pen
  var before:=count
  if solid_pen:
   pen=solid_pen
   count=solid_count
  var joint:=_fruit(knee,bearing,side,d,i)
  if solid_pen:
   solid_count=count
   pen=crown
   count=before
  if lod==0:_fruit_shoot(knee,joint,side,d,i,tint)
 if wet:_weeping(p,d,side,i,tint)

# Grow on the crown surface even when the fruit has its own material.
# The folded blade shares the stalk's actual leaf joint at either detail.
func _fruit_shoot(knee:Vector3,joint:Vector3,side:Vector3,d:Vector3,i:int,tint:Color)->void:
 var roll:=sin(i*2.13+hand)
 var ray:=d*.55-side*.84
 var lift:=-.021 if species=="ember" else .024+.01*roll
 _fold(joint,ray*(.047+.009*roll)+U*lift,ray.cross(U)*.014+U*.006*hand,tint)
 if species!="orchard":return
 # Branch off inside the long first internode, clear of the hanging fruit.
 var seat:=knee.lerp(joint,.47)+U*.001
 var bud:=seat+d*.017+side*.024+U*(.035+.011*roll)
 _timber([seat,bud],[.0039,.0012],3)
 var tip:=bud+d*(.044+.012*hand)+side*.036+U*(.019+.024*roll)
 var span:=(d-side)*.024+U*.014*hand
 _shoot(bud,tip-span,tip+span,Vector3.ZERO,d*.55+side*.39+U*.71,tint,.19)

# UV2 selects the cutout stencil. Opaque leaves use UV.y=1, wood uses
# zero, seed coats have their own low warmth and keep the authored colour.
func _vertex(p:Vector3,n:Vector3,tint:Color,warmth:float,grain:=Vector2.ZERO)->void:
 pen.set_uv2(grain)
 pen.set_uv(Vector2(0.,warmth))
 pen.set_normal(n.normalized())
 pen.set_color(tint.srgb_to_linear())
 pen.add_vertex(p)
 count+=1

func _tri(a:int,b:int,c:int)->void:
 pen.add_index(a);pen.add_index(b);pen.add_index(c)

# The horizon still needs wood between the separate fans. Two faces of
# a tapered fork keep a profile even when we look straight along one face.
func _twig(base:Vector3,p:Vector3,d:Vector3)->void:
 var side:=d.cross(U)
 var up:=side.cross((p-base).normalized())
 var start:=count
 _vertex(base-side*.033,-side,wood.darkened(.29),0.)
 _vertex(base+up*.038,up,wood.darkened(.15),0.)
 _vertex(base+side*.033,side,wood.darkened(.32),0.)
 _vertex(p,up,wood,0.)
 _tri(start,start+3,start+1);_tri(start+1,start+3,start+2)

# Two coordinates along each outer fan share the existing vertex layout.
# The root has zero reach. The horizon needs no cutout texture or extra
# attribute, and can use the same bud for each of its three lobes.
func _lobe(p:Vector3,n:Vector3,tint:Color,across:float,along:float)->void:
 _vertex(p,n,Color(tint,.5+.5*across),2.+along)

# A spray has two staggered lobes with a cleft between them. Fold the
# shoulders back to give the edge-on view depth. At the horizon retain
# the main lobe, reducing slender streamers to a single triangle.
func _plume(root:int,p:Vector3,reach:Vector3,span:Vector3,fold:Vector3,tint:Color,slim:=false)->void:
 var start:=count
 var n:=span.cross(reach).normalized()
 var reverse:=n.y<0.
 if reverse:n=-n
 var across:=span.normalized()*.61
 var lit:=tint.lerp(sun,.28)
 var mid:=shade.lerp(tint,.71)
 if slim and lod==3:
  _lobe(p+reach*.68-span-fold*.55,n-across,mid,-1.,0.68)
  _lobe(p+reach+span*.36,n+across*.52,tint,0.36,1.)
 else:
  _lobe(p+reach*.56-span-fold,n-across,mid,-1.,0.56)
  _lobe(p+reach-span*.38,n-across*.52,lit,-0.38,1.)
  if lod==2:
   _lobe(p+reach*.72+span*.08+fold*.27,n,mid,0.08,0.72)
   _lobe(p+reach*.88+span*.66-fold*.23,n+across*.46,tint,0.66,0.88)
  if not slim:_lobe(p+reach*.47+span-fold*.63,n+across,mid,1.,0.47)
 for j in range(start+1,count):
  if reverse:_tri(root,j,j-1)
  else:_tri(root,j-1,j)

# Each tier starts on the same shaded bud. The upper and return sprays
# follow the two axes in _sprays, leaving windows under the outer fringe.
func _distant(p:Vector3,d:Vector3,i:int,size:float,tint:Color,edge:Array)->void:
 var w:=radius*size
 var h:=depth*size
 var leader:=edge.is_empty()
 var side:=d.cross(U)*(1. if i%2 else -1.)
 var roll:=sin(i*2.4+.6)
 var lean:=cos(i*1.76+.83)
 var spike:=species=="prism"
 var dry:=species=="ember"
 var slender:=.67 if spike or dry else (1.13 if species=="orchard" else 1.)
 var root:=count
 _lobe(p,d+U*.22,shade.lerp(tint,.18),0.,0.)
 # Group the tips of the fringe, keeping the same spread and direction.
 var reach:=d*w*.87
 if not leader:
  var j:=0 if i%2 else edge.size()-2
  var near_end:=Vector3(edge[j],p.y,edge[j+1])
  var centre:=p/float(TREES[species][3])
  centre.y=p.y
  reach=(centre.lerp(near_end,.14)-p)*.835
 reach.y=h*(.11+.26*roll)
 var span:=side*w*.69+U*h*(.29+.16*lean)
 if species=="orchard":span.y+=h*.32
 if dry:span*=.55
 if spike:reach.y=h*(.61+.1*roll)
 if wet and not leader:reach.y-=h*.46
 _plume(root,p,reach,span,U*h*.32+d*w*.1,tint)
 if dry and not leader and i%2==1:return
 var axis:=fan(2.39996+i*1.74+.29)
 reach=(axis*.69-d*.23)*w+U*h*(.72+.19*roll)
 if species=="orchard":reach.y+=h*.22
 span=axis.cross(U)*w*.72*slender+U*h*.15*lean
 if leader:
  reach.y=apex-p.y
  # Preserve the two wet flight-clearance heights, including the horizon.
  if wet:reach.y=(1.2902689 if lod==3 else 1.202)-p.y
  span.y=0.
 _plume(root,p,reach,span,U*h*.24-axis*w*.23,tint.lerp(sun,.23))
 if wet and not leader:
  var length:=(.33 if species=="fen" else .25)+.074*cos(i*3.45)
  _plume(root,p,d*.056-side*.038-U*length,side*w*.55+d*.026,-d*.05,tint,true)
 else:
  axis=fan(i*1.74+.29)
  reach=(axis*.81-d*.25)*w+U*h*(-.015+.26*lean)
  span=axis.cross(U)*w*.63*slender+U*h*.19
  if spike:reach.y=h*.54
  _plume(root,p,reach,span,U*h*.28-axis*w*.19,shade.lerp(tint,.84),wet)

# Close up, the lower sprays wrap around the tip of the wood. No opaque
# cone is left poking through them when looking up from under the tree.
func _tuft_at(p:Vector3,d:Vector3,i:int,size:float,tint:Color,leader:=false)->void:
 var w:=radius*size
 var h:=depth*size
 var lit:=tint.lerp(sun,.48)
 if leader:
  var across:=d.cross(U)*w*.45
  var crest:=Vector3(p.x-w*.11,apex,p.z)
  _shoot(p,crest-across,crest+across-U*h*.15,d*h*.16,U+d*.47,lit,.87)
 if lod==0:
  var layers:=17 if wet or leader else 11
  if species=="prism":layers=8
  if species=="ember":layers=6
  _sprays(p,d,i,size,tint,layers)
  return
 if lod==1:
  var layers:=3 if leader else 1
  if species=="ember":layers=1 if leader else 0
  _sprays(p,d,i,size,tint,layers)
 # A set of coarse leafy sprays takes the place of the gaps left by
 # thinning the near canopy. They share the same bud, dye and stencil.
 # Half a turn apart at the top, looser on weeping and flat crowns.
 var n:=3 if species in ["orchard","ember"] else 4
 var loose:=species in ["reed","fen"]
 var flat:=species=="steppe"
 var spike:=species=="prism"
 for k in n:
  var a:=i*1.74+.29*hand+(k+.52)*TAU/n
  var ray:=fan(a)
  var across:=ray.cross(U)
  var rank:=(k+.5)/n
  var roll:=sin(2.43*k+.84*i+hand)
  var spread:=w*(.815 if flat or species=="autumn" else 1.)
  var arm:=(ray*(.94-.28*rank)-d*.19)*spread
  arm.y=h*(.71+.26*roll)
  var shoulder:=across*spread*.91
  shoulder.y=.29*h*roll
  if loose:
   arm.y-=h*(.89 if k%2==0 else .34)
  elif flat:
   arm.y=h*(.16+.37*roll)
   shoulder.y*=.37
  elif spike:
   arm.y=h*(.64+.24*rank)
   shoulder*=.61
  elif species=="orchard":
   # Fill the notch between fruit and leader with a pair of small
   # upright and descending fans, distinct in profile from the fringe.
   arm.y=h*(1.36*rank-.51)
   shoulder.y+=h*.43
  # Leave the survey crest on the leader and the outmost tips on the fringe.
  arm.y=minf(arm.y,apex-p.y-.006-absf(shoulder.y))
  var light:=tint.lerp(sun,.18+.46*rank)
  _shoot(p,p+arm-shoulder,p+arm+shoulder,Vector3.ZERO,ray*.68+U*(.34+rank),light,.8)

func _sprays(p:Vector3,d:Vector3,i:int,size:float,tint:Color,layers:int)->void:
 var w:=radius*size
 var h:=depth*size
 for j in layers:
  var axis:=fan(j*2.39996+i*1.74+.29*hand)
  var t:=(j+.42)/layers
  var side:=axis.cross(U)
  var span:=side*w*(.66 if lod==0 else .76)+U*h*.18*sin(j*1.37+i)
  var reach:=(axis*(.97-.36*t)-d*.254)*w+U*h*(1.49*t-.55)
  var roll:=U*h*lerpf(-.09,.22,smoothstep(.04,.52,t))
  if species=="prism":
   reach=axis*w*.72+U*h*(.25+.58*t)
   span*=.57
   roll=U*h*.038
  # Spend the middle rows of overlapping fans on roots and fruit shoots.
  # Preserve every tip, the drooping underleaf and the uppermost folds.
  var inner:=absf(t-.48)<(.27 if species=="orchard" else .14)
  if size<.7 or (j%3==1 and t>.12) or (lod==0 and not wet and inner):roll=Vector3.ZERO
  _shoot(p,p+reach-span,p+reach+span,roll,axis*.78+U*(.3+t),tint.lerp(sun,.57*t),.88)

# The outer sprays start at the end of the wood. Their free corners frame
# the gaps between branches. Roll each pair independently in the light.
func _fringe(p:Vector3,d:Vector3,i:int,edge:Array,tint:Color)->void:
 for j in range(0,edge.size(),2):
  var phase:=2.34*i+1.96*j
  var lift:=.48*sin(phase)-.21
  if species=="prism":lift=.52+.33*cos(phase)
  if wet:lift-=.36
  if lod==0:lift+=.14*hand+.115*sin(1.83*i+hand)
  var end:=Vector3(edge[j],p.y+lift*depth,edge[j+1])
  var across:=d.cross(U)*radius*(.68 if j%4==0 else -.68)
  var mate:=p.lerp(end,.48)+across+U*depth*(.32+.21*sin(phase))
  var arch:=U*depth*(.12 if species=="prism" else .31)
  _shoot(p,mate,end,arch,d*.7+U*.63,tint,.97)

func _weeping(p:Vector3,d:Vector3,side:Vector3,i:int,tint:Color)->void:
 var fen:=species=="fen"
 for j in (5 if lod==0 else 2):
  var along:=side*(.073*sin(i+2.4*j))
  var hook:=p+d*(.063+.036*cos(i*2.3+j))+along
  var length:=(.326 if fen else .246)+.112*cos(3.45*i+2.8*j)
  if lod==0:
   sweep([p,hook],[.006,.003],wood,shade,3)
  else:hook=p
  var span:=side*(.076 if fen else .058)+d*.033*cos(i+j)
  var end:=hook-U*length+d*.046
  _shoot(hook,end-span,end+span,d*.031,d+U*.18,tint,1.14)

# Same bottom-centred stencil as Groves.spray. Preserve the two end
# positions exactly and drop only the curved middle row at middle range.
func _shoot(p:Vector3,left:Vector3,right:Vector3,bend:Vector3,normal:Vector3,tint:Color,sway:float)->void:
 var span:=(right-left)*.5
 var reach:=(left+right)*.5-p
 if reach.cross(span).dot(normal)<0.:
  var swap:=left;left=right;right=swap
  span=-span
 var across:=span.normalized()*.32
 var along:=reach.normalized()
 var rows:=2 if lod==0 and bend!=Vector3.ZERO else 1
 for row in rows+1:
  var t:=float(row)/rows
  var middle:=p+reach*t+(bend if rows==2 and row==1 else Vector3.ZERO)
  pen.set_color(shade.lerp(tint,t).srgb_to_linear())
  pen.set_uv(Vector2(t*sway,.5 if lod==1 else 0.))
  for col in 2:
   var sign_x:=col*2.-1.
   pen.set_normal((normal+across*sign_x+along*(t-.42)).normalized())
   pen.set_uv2(Vector2(1.+col,1.-t))
   var point:=middle+span*sign_x*(.64+.36*t)
   if row==rows:point=right if col else left
   pen.add_vertex(point)
   count+=1
  if row>0:
   _tri(count-4,count-3,count-1);_tri(count-1,count-2,count-4)

# Stem length, radius, length, basal blush, tip, and the meridian of the
# seed coat (axial fraction, radial fraction). Apple rings also specify
# the normal angle from the equator in degrees and the local side count.
const COAT:=.112
const LUMINOUS_COAT:=.36
const FRUIT:={
 # Stagger the broad cheeks. The top and lower rim curl back into the
 # stalk cup and calyx. Six samples go to the two bends of the stem.
 "orchard":[.026,.018,.034,"ffc568","a81b38",
  [[-.149,.4,93,5],[-.09,.742,52,7],[.053,.961,22,10],[.23,1.,0,10],
   [.428,.966,-15,10],[.626,.792,-32,7],[.782,.432,-77,5]]],
 # Pods add the middle-distance profile, sides per LOD and lateral
 # displacement in radii (tip offset, bow). Both views share the spine.
 "autumn":[.039,.016,.031,"ffce56","98212b",
  [[.19,.81],[.49,1.],[.81,.78]],[[.46,1.]],[7,4],Vector2(.32,-.86)],
 "steppe":[.034,.015,.104,"ffcf50","c44526",
  [[.12,.73],[.254,1.],[.455,.59],[.67,.99],[.86,.72]],
  [[.23,1.],[.45,.59],[.71,.98]],[6,3],Vector2(3.1,-.84)],
 "reed":[.048,.015,.092,"ffda77","913522",
  [[.05,.51],[.13,.82],[.23,.93],[.33,.97],[.43,.99],[.53,1.],[.63,.97],[.73,.91],[.82,.81],[.9,.64],[.965,.35]],
  [[.45,1.21]],[8,3],Vector2(1.08,-1.38)],
 "fen":[.085,.021,.068,"a659db","8effea",
  [[.09,.29],[.25,.42],[.44,.85],[.62,1.],[.79,.88],[.93,.52]],
  [[.62,1.12]],[10,3],Vector2(.51,-.83)],
 "prism":[.046,.027,.099,"7242ca","ffbaff",
  [[.127,.68],[.31,1.],[.564,.88],[.79,.495]],[[.27,1.],[.65,.8]],[6,4],Vector2(.59,-1.15)],
 "ember":[.018,.025,.084,"a62425","fff188",
  [[.29,1.],[.64,.67]],[[.33,1.]],[8,4],Vector2(.64,-1.83)]}

# Finer profiles for a hand's-length view. Spend the samples at
# changes of curvature, including both returns inside the apple. The pods
# keep a constant number of sides along their ridges and seams.
const RIND:={
 "orchard":[0,[
  [-.077,.168,131,6],[-.149,.404,93,9],[-.121,.645,64,11],[-.061,.811,41,13],
  [.031,.923,25,16],[.136,.981,10,18],[.254,1.,-1,18],[.385,.966,-12,18],
  [.507,.897,-21,16],[.618,.79,-31,15],[.705,.674,-44,13],[.763,.54,-59,11],
  [.79,.403,-87,9],[.757,.19,-121,6]]],
 "autumn":[16,[[.057,.46],[.19,.81],[.34,.96],[.49,1.],[.66,.94],[.81,.78],[.94,.46]]],
 "steppe":[12,[[.041,.4],[.12,.73],[.209,.97],[.254,1.],[.336,.87],[.455,.59],
  [.54,.71],[.63,.94],[.69,.99],[.78,.9],[.86,.72],[.945,.38]]],
 "reed":[12,[[.025,.36],[.076,.67],[.14,.83],[.21,.92],[.28,.96],[.35,.98],
  [.42,.99],[.49,1.],[.56,.99],[.63,.97],[.7,.94],[.77,.87],[.84,.78],[.9,.64],[.965,.35]]],
 "fen":[20,[[.069,.256],[.25,.42],[.345,.63],[.44,.85],
  [.535,.962],[.62,1.],[.766,.915],[.88,.69],[.963,.36]]],
 "prism":[18,[[.052,.38],[.127,.68],[.22,.915],[.31,1.],[.44,.984],
  [.564,.88],[.68,.69],[.79,.495],[.92,.21]]],
 "ember":[16,[[.072,.55],[.164,.872],[.29,1.],[.414,.947],[.53,.829],
  [.64,.67],[.776,.435],[.91,.19]]]}

# Tangent fractions in buffer order, then indices in growth order. Keep
# limb, leaf joint and insertion last, even when refining the bend.
const STALK:=[
 [[0.,.30],[0,1,2]],
 [[.58,1.,0.,.30],[2,3,0,1,4]],
 [[.15,.44,.76,.58,1.,0.,.30],[5,0,6,1,3,2,4,7]]]

func _stalk(knee:Vector3,node:Vector3,insertion:Vector3,neck:Vector3,w:float)->Vector3:
 # Approach the fixed pole between vertical and the local seed axis.
 var growth:=U if neck.y>node.y else -U
 var end:=(insertion-neck).normalized()
 var guide:=neck-(growth+end).normalized()*absf(neck.y-node.y)
 var twig:=guide-knee
 var stem:=neck-guide
 var reach:=twig.length()
 var drop:=stem.length()
 var side:=twig.cross(stem).normalized()
 var foot:=minf(.0066,w*.32)
 var slim:=minf(.0028,w*.105)
 var collar:=wood.lerp(Color("baa04a"),.42)
 var joint:=Vector3.ZERO
 # The long marsh stems also carry the fine curve on the ordinary tree.
 var recipe:Array=STALK[2 if detailed or (wet and lod==0) else int(species=="orchard" and lod==0)]
 var start:=count
 for s:float in recipe[0]:
  if s==0.:
   _stalk_ring(knee,twig.normalized(),side,foot,wood.darkened(.24))
   continue
  # Remap the quadratic so even a short stem gets the full set of turns.
  var t:=s*reach/lerpf(drop,reach,s)
  var p:=knee.lerp(guide,t).lerp(guide.lerp(neck,t),t)
  var tangent:=twig.lerp(stem,t).normalized()
  var r:=lerpf(foot,slim*.78,t*(2.-t))
  r+=slim*(.22*exp(-90.*(s-.3)*(s-.3))+.075*smoothstep(.5,1.,s))
  if s==.30:joint=p
  _stalk_ring(p,tangent,side,r,wood.lerp(collar,t))
 _stalk_ring(insertion,end,side,slim*.85,wood.darkened(.31))
 # Stitch in growth order, following the arc through the neck into the coat.
 var order:Array=recipe[1]
 for j in order.size()-1:
  _join_stalk(start+3*order[j],start+3*order[j+1])
 return joint

func _stalk_ring(p:Vector3,axis:Vector3,side:Vector3,r:float,pigment:Color)->void:
 var front:=side.cross(axis).normalized()
 side=axis.cross(front)
 for j in 3:
  var a:=TAU*j/3.
  var ray:=front*cos(a)+side*sin(a)
  var tint:=pigment.darkened(.12-.11*ray.y+.06*sin(a))
  tint.a=.5+.36*cos(a)
  _vertex(p+ray*r,ray,tint,0.)

func _join_stalk(a:int,b:int)->void:
 for j in 3:
  var k:=(j+1)%3
  _tri(a+j,b+j,b+k)
  _tri(b+k,a+k,a+j)

# On coat vertices only, alpha is a scalar for the material, never opacity.
# Encode ripening height on apples and distance from a crease on the pods.
func _skin_vertex(p:Vector3,n:Vector3,tint:Color,light:float,mark:float)->void:
 tint.a=clampf(mark,0.,1.)
 _vertex(p,n,tint,light)

func _fruit(knee:Vector3,node:Vector3,side:Vector3,d:Vector3,i:int)->Vector3:
 var fruit:Array=FRUIT[species]
 var size:=1.+.112*cos(i*3.7+hand)
 var up:=species=="ember"
 var axis:=U if up else -U
 var neck:=node+axis*float(fruit[0])*size+side*.009
 if species=="orchard":neck+=d*.011*size
 var w:=float(fruit[1])*size
 var h:=float(fruit[2])*size
 if lod==0:sockets.append(neck+axis*h*.43)
 if species!="orchard":
  return _pod(knee,node,neck,side,d,i,w,h)
 var root:=Color(fruit[3])
 var tip:=Color(fruit[4])
 var rings:Array=RIND.orchard[1] if detailed else fruit[5]
 if lod==1:rings=[[.04,.97,.61,4],[.64,.81,-.63,4]]
 var bend:=side*h*.083
 var insertion:=neck+axis*h*.17
 var joint:=_stalk(knee,node,insertion,neck,w)
 var start:=count
 _skin_vertex(neck,-axis,Color("785121"),COAT,.16)
 for j in rings.size():
  var facets:int=rings[j][3]
  var t:float=rings[j][0]
  var radius_scale:float=rings[j][1]
  var tilt:=deg_to_rad(float(rings[j][2]))
  var radial:=cos(tilt)
  var vertical:=sin(tilt)
  var centre:=neck+axis*h*t+(bend*smoothstep(.0,.76,t) if lod==0 else bend*t*t)
  var shoulder:=clampf(.41-2.6*t,0.,1.)
  var eye:=smoothstep(.45,.8,t)
  var inner:=smoothstep(.08,.42,radius_scale)
  var fluting:=(.006*shoulder-.011*eye)*inner
  var fullness:=.006+.008*eye
  var rise:=.022*shoulder*inner
  var hollow:=1.-smoothstep(.1,.51,radius_scale)
  var cup:=Color("782623") if t<0. else Color("481d26")
  for k in facets:
   var angle:=(k-.5*(j%2))*TAU/facets
   var ray:=d*cos(angle)+d.cross(U)*sin(angle)
   var r:=w*radius_scale
   var pair:=cos(2.*angle+.63*i)
   var ribs:=cos(5.*angle+i)
   # A ripe cheek and a cooler reverse. The golden ground shows through
   # in the shoulder and trails down between the five lobes.
   var cheek:=.5+.5*cos(angle-.47*i+.54*t)
   var gold:=.5+.5*cos(angle+.21+.37*i-.31*t)
   var blush:=tip.lerp(Color("fa4531"),.15+.82*cheek)
   var ground:=(.21+.69*gold)*(.81-.19*ribs)
   blush=blush.lerp(root,ground*(1.-smoothstep(-.12,.5+.17*gold,t)))
   blush=blush.lerp(Color("761535"),.46*smoothstep(.3,.81,t))
   if lod==1:
    var low_lift:=(.013*pair+.011*ribs)*shoulder-.019*ribs*eye
    var low_bulge:=1.+.023*pair+.015*ribs*absf(2.*t-.55)
    _skin_vertex(centre+ray*r*low_bulge+U*h*low_lift,ray+U*float(rings[j][2]),blush,COAT,t+.16)
    continue
   # Two high shoulders and five lobes fading into a smooth cheek.
   # Differentiate the relief around the ring, so the highlight follows
   # the dimples without outlining individual triangular faces.
   var bulge:=1.+.024*pair+fullness*ribs
   var lift:=rise*pair+fluting*ribs
   var dp:=-2.*sin(2.*angle+.63*i)
   var dr:=-5.*sin(5.*angle+i)
   var normal:=ray*radial+U*vertical
   var tangent:=ray*r*(.024*dp+fullness*dr)+U*h*(rise*dp+fluting*dr)
   normal-=ray.cross(U)*(normal.dot(tangent)/(r*bulge))
   blush=blush.lerp(cup,hollow*(.82-.15*ribs))
   _skin_vertex(centre+ray*r*bulge+U*h*lift,normal,blush,COAT,t+.16)
 _skin_vertex(neck+axis*h*.665+bend,axis,Color("6d192d"),COAT,.825)
 if lod==0:
  _apple_cheeks(start,rings)
  _apple_leaf(joint,d*.57+side*.82,w)
 else:_coat_faces(start,4,2)
 return joint

# Join neighbours in angular order. There are exactly m+n triangles
# between rings of m and n sides. Each rim closes without a T-junction.
func _apple_cheeks(start:int,rings:Array)->void:
 var at:=start+1
 var upper:=0
 for j in rings.size():
  var lower:int=rings[j][3]
  if upper==0:
   for k in lower:_tri(start,at+k,at+(k+1)%lower)
  else:
   var a:=0
   var b:=0
   # Compare edge midpoints in turns, including the half-step stagger.
   var shift:=j%2
   while a<upper or b<lower:
    var x:=at-upper+a%upper
    var y:=at+b%lower
    if b<lower and (a==upper or (2*b+1-shift)*upper<=(2*a+shift)*lower):
     _tri(x,y,at+(b+1)%lower)
     b+=1
    else:
     _tri(y,at-upper+(a+1)%upper,x)
     a+=1
  upper=lower
  at+=lower
 for j in upper:_tri(at,at-upper+(j+1)%upper,at-upper+j)

# A closed skin between two poles. Keep the first pole immediately
# after the nine stem vertices so the branch socket remains identifiable.
func _coat_faces(start:int,facets:int,rows:int,skin:=PackedVector3Array())->void:
 for j in rows:
  for k in facets:
   var a:=start+1+j*facets+k
   var b:=a+1 if k+1<facets else a+1-facets
   if j==0:_tri(start,a,b)
   # A fixed diagonal cuts across the folds when the rings turn.
   elif not skin.is_empty() and (skin[a-start].distance_squared_to(skin[b-start-facets])
       <skin[b-start].distance_squared_to(skin[a-start-facets])):
    _tri(a-facets,a,b-facets);_tri(a,b,b-facets)
   else:
    _tri(a-facets,a,b);_tri(b,b-facets,a-facets)
   if j==rows-1:_tri(start+1+rows*facets,b,a)

func _pod(knee:Vector3,node:Vector3,neck:Vector3,side:Vector3,d:Vector3,i:int,w:float,h:float)->Vector3:
 var fruit:Array=FRUIT[species]
 var root:=Color(fruit[3])
 var tip:=Color(fruit[4])
 var rings:Array=RIND[species][1] if detailed else fruit[5+lod]
 var n:int=RIND[species][0] if detailed else fruit[7][lod]
 var turn:Vector2=fruit[8]
 var axis:=U if species=="ember" else -U
 var light:=LUMINOUS_COAT if species in ["ember","fen"] else COAT
 var phase:=sin(1.73*i+hand)
 var bend:=side*w*turn.x
 var bow:=(side*turn.y+d*(.66+.39*phase))*w
 var insertion:=neck+axis*h*.17+(bend*.17+bow*.83)*.17
 var joint:=_stalk(knee,node,insertion,neck,w)
 var across_axis:=axis.cross(d)
 var points:=PackedVector3Array([neck])
 root.a=.19
 tip.a=.66
 var dyes:=PackedColorArray([root])
 var widest:=0
 for j in rings.size():
  var t:float=rings[j][0]
  if rings[j][1]>rings[widest][1]:widest=j
  var centre:=neck+axis*h*t+(bend*t+bow*(1.-t))*t
  var swell:=sin(PI*t)
  for k in n:
   var a:=TAU*k/n
   if lod==0 and species=="autumn":a+=PI*(j%2)/n
   if lod==0 and species=="steppe":a+=PI*.5
   var angle:=a+.19*phase
   var r:=w*float(rings[j][1])
   var lift:=0.
   var ridge:=1. if k%2==0 else -1.
   var tint:=root.lerp(tip,t)
   var mark:=.5
   match species:
    "autumn": # Paired seeds with a sunken suture between their wings.
     var seam:=pow(absf(cos(a)),8.)
     r*=1.-(.23 if lod==0 else .32)*seam
     lift=-.09*seam*(swell if lod==0 else 1.)
     tint=tint.darkened(.32*seam)
     mark=.7-.68*seam
    "steppe": # Flattened valves, two beans and a pale, tough outer seam.
     var edge:=absf(sin(a))
     r*=.71+.36*(edge*edge if lod==0 else edge)
     var seam:=pow(edge,5.)
     var bean:=smoothstep(.57,.99,float(rings[j][1]))
     tint=tint.darkened(.21*(1.-bean)+.08*(1.-edge))
     tint=tint.lerp(Color("ffe486"),(.46+.18*sin(a))*seam+.17*bean)
     mark=.17+.18*bean+.65*seam
    "reed":
     if lod==0:
      # Carry each ridge along a column. Sampling a rotating wave on
      # stationary rings breaks a ridge into little disconnected bumps.
      angle+=TAU*1.08*t
      var roll:=cos(4.*a)
      var overlap:=sin(4.*a)
      var band:=smoothstep(.01,.16,t)*(1.-smoothstep(.81,.99,t))
      r*=1.+band*(.142*roll-.033*overlap)
      lift=-.009*band*roll
      mark=.48+band*(.48*roll-.21*overlap)
      tint=tint.lerp(Color("ffe29b"),.48*maxf(mark-.4,0.))
      tint=tint.darkened(.34*maxf(.64-mark,0.))
     else:
      angle+=t*.76
      r*=1.+.12*ridge
      lift=.018*ridge
      tint=tint.lerp(Color("ffe29b"),.42*maxf(ridge,0.)).darkened(.21*maxf(-ridge,0.))
    "fen": # Five purple ribs over a fluted luminous bell.
     var rib:=cos(5.*a) if lod==0 else 0.
     angle+=t*.52
     r*=1.+.147*rib*swell
     lift=.043*rib*smoothstep(.46,.83,t)*swell
     mark=.5+.5*rib*swell
     tint=root.lerp(tip,clampf(smoothstep(.24,.88,t)-.29*rib*swell,0.,1.))
     tint=tint.darkened(.24*(1.-mark)*swell)
    "prism": # Oblique cut across the shoulders of the glass reef fruit.
     angle+=.34*t
     lift=.074*cos(a+.78)*swell
     if lod==0:
      # Three broad cool faces and three violet returns. The narrower
      # bevels catch the sky, even with the sun behind the tree.
      r*=.943+.057*cos(6.*a)
      var facet:=cos(3.*a)
      var cut:=sin(3.*a)
      var glass:=.5+.5*facet
      tint=tint.lerp(Color("72f8ff"),.68*glass)
      tint=tint.lerp(Color("48218d"),.34*maxf(0.,cut))
      mark=.37+.54*facet-.12*cut
     elif ridge>0.:tint=tint.lerp(Color("8efffc"),.53)
    "ember": # A twisted coal skin split by hot yellow seams.
     angle+=.91*t
     if lod==0:
      ridge=cos(4.*a)
      r*=1.+.127*ridge*swell
      lift=.05*ridge*swell
      mark=.5-.5*ridge
      tint=tint.lerp(Color("632039"),.73*(1.-mark)*(1.-t))
      tint=tint.lerp(Color("ffcb42"),.78*mark*swell)
     else:
      r*=1.+.16*ridge
      lift=.066*ridge
      tint=tint.lerp(Color("562033") if ridge>0. else Color("ffb334"),.69*(1.-t))
   var ray:=d*cos(angle)+across_axis*sin(angle)
   points.append(centre+ray*r+axis*h*lift)
   tint=tint.lightened(.09*maxf(0.,cos(angle+.6)))
   tint.a=clampf(mark,0.,1.)
   dyes.append(tint)
 points.append(neck+axis*h+bend)
 # Take both derivatives on the actual skin, including the taper, twist
 # and relief. Ring winding follows the growth direction even on ember.
 var start:=count
 _vertex(neck,-axis*h-bow if lod==0 else -axis,root,light)
 for j in rings.size():
  var first:=1+j*n
  for k in n:
   var p:=first+k
   var across:=points[first+(k+1)%n]-points[first+(k+n-1)%n]
   var along:=points[mini(points.size()-1,p+n)]-points[maxi(0,p-n)]
   _vertex(points[p],across.cross(along),dyes[p],light)
 _vertex(points[-1],axis*h+2.*bend-bow if lod==0 else axis,tip,light)
 _coat_faces(start,n,rings.size(),points if lod==0 else PackedVector3Array())
 # The paired wings carry the autumn silhouette even at middle range.
 if species=="autumn":
  for s:float in [-1.,1.]:
   var out:Vector3=side*s
   var reach:=out*3.22-U*(3.58+.45*s*phase)+d*.46
   _bract(neck,reach*w,(d*.61+out*.77+U*.63)*w,(out*.76+U*.47-d*.32)*w,
    Color("ac3821"),Color("ffda62"),light)
  return joint
 if lod>0:return joint
 match species:
  "steppe":
   _bract(neck,(-side*2.38+d*.65-U*1.72)*w,(d*.56+U*.29)*w,-U*w*.66,
    Color("783728"),Color("ffce68"),light)
  "reed":
   for s:float in [-1.,1.]:
    var reach:Vector3=axis*h*(.57+.17*s)+side*w*(.42+1.61*s)
    _bract(neck,reach,(d*.47+side*.19)*w,side*w*s+d*w*.59,shade,Color("ffe8a1"),light)
  "fen":
   # Each curling lappet starts at a real rib vertex on the broad rim.
   for j in 5:
    var k:int=j*n/5
    var anchor:=points[1+widest*n+k]
    var opposite:=points[1+widest*n+(k+n/2)%n]
    var ray:=(anchor-opposite).slide(axis).normalized()
    var reach:=axis*h*(.35+.048*sin(2*j+phase))+ray*w*.35
    _bract(anchor,reach,ray.cross(axis)*w*.27,ray*w*.41,root,tip,light)
  "prism":
   for j in 3:
    var ray:=fan(i+TAU*j/3.)
    var reach:=ray*w*(1.44+.31*cos(i+j))+axis*h*(.39+.091*j)
    var spike:=reach.normalized()
    var edge:=spike.cross(ray).normalized()
    var base:=count
    _skin_vertex(neck,-spike,root,light,.15)
    # Retain the three crystal edges with a narrow bevel on each.
    var sides:=6 if detailed else 3
    for k in sides:
     var normal:=edge.rotated(spike,TAU*k/sides)
     var scale:=.39 if not detailed or k%2==0 else .27
     var tint:=Color("79e6ff") if k==0 else tip
     var bevel:=detailed and k%2==1
     if bevel:tint=tint.lerp(Color("7443c7"),.61)
     _skin_vertex(neck+reach*.59+normal*w*scale,normal,tint,light,.12 if bevel else .96)
    _skin_vertex(neck+reach,spike,Color("fff6ff"),light,.85)
    _coat_faces(base,sides,1)
  "ember":
   for j in 3:
    var ray:=fan(i+TAU*j/3.)
    var reach:=ray*w*1.46+U*h*(.54+.14*cos(i+j))
    _bract(neck,reach,ray.cross(U)*w*.61,(ray*.63+ray.cross(U)*.34)*w,
     Color("41182e"),Color("ff6924"),light)
 return joint

# Roll both edges around a raised midrib. Only the autumn samaras keep
# their wings at middle range, with a single cross-section as before.
func _bract(p:Vector3,reach:Vector3,span:Vector3,bow:Vector3,base:Color,rim:Color,light:float)->void:
 var start:=count
 var across:=span.normalized()
 var rows:=5 if detailed else (2 if lod==0 else 1)
 _skin_vertex(p,span.cross(reach),base,light,.22)
 for j in rows:
  var t:=.55 if rows==1 else (.38+.38*j if rows==2 else .14+.19*j)
  var centre:=p+reach*t+bow*(4.*t*(1.-t))
  var normal:=span.cross(reach+bow*(4.-8.*t)).normalized()
  var tint:=base.lerp(rim,t)
  var roll:=sqrt(sin(PI*t)) if lod==0 else 1.
  var left:=roll*(1.2-.43*t) if lod==0 else 1.
  var right:=roll*(.47+.67*t) if lod==0 else .7
  _skin_vertex(centre-span*left,normal-across*.51,tint.darkened(.26),light,.11)
  _skin_vertex(centre+normal*span.length()*.36*roll,normal,tint.lightened(.26),light,1.)
  _skin_vertex(centre+span*right,normal+across*.51,tint,light,.31)
 _skin_vertex(p+reach,span.cross(reach-bow*4.),rim,light,.89)
 _blade_faces(start,rows)

func _blade_faces(start:int,rows:int)->void:
 for j in 2:
  var a:=start+1+j
  _tri(start,a,a+1)
  for row in rows-1:
   _tri(a,a+3,a+4);_tri(a,a+4,a+1)
   a+=3
  _tri(a,count-1,a+1)

# A narrow petiole opens into an oval blade. The two margins roll below
# the midrib and the tip turns down as the blade twists away from the twig.
func _apple_leaf(p:Vector3,d:Vector3,w:float)->void:
 var across:=d.cross(U)
 var start:=count
 var green:=Color("88c646")
 var rows:=[.018,.135,.21,.29,.38,.47,.58,.69,.805,.91] if detailed else [.018,.38,.47,.69]
 _vertex(p,U-d*.32,Color("9caa3b"),.09,Vector2(-3.5,0.))
 for t:float in rows:
  var blade:=maxf(0.,(t-.07)/.93)
  var spread:=pow(sin(PI*blade),1.25)
  var vein:=p+w*(d*(1.88*t)+U*(.22*sin(PI*t)-.14*t-.16*t*t*t)+across*(.21*t*t))
  var tangent:=d*1.88+U*(.22*PI*cos(PI*t)-.14-.48*t*t)+across*(.42*t)
  var tilt:=(across+U*(.19+.36*sin(PI*t)-.32*t)).normalized()
  var normal:=tilt.cross(tangent).normalized()
  var half_width:=.027*(1.-blade)+.49*spread*(1.17-.32*blade)
  var width:=.1 if t<=.135 else 4.*t*(1.-t)*(.99-.27*t)
  for side:float in [-1.,0.,1.]:
   if not detailed and (side==0.)!=(t==.47):continue
   var fold:=(.008+.108*spread)*(1.+.26*side)*absf(side)
   var point:=vein+w*(tilt*side*half_width-normal*fold)
   var tint:=Color("bad95d") if side==0. else green.darkened(.24 if side<0. else .04)
   if t<=.135:tint=Color("73912c")
   _vertex(point,normal+tilt*.46*side,tint,.09,Vector2(-3.5+.5*width*side,t))
 _vertex(p+w*(d*1.88-U*.30+across*.21),U+d*.7,green,.09,Vector2(-3.5,1.))
 if not detailed:
  var rim:=[0,1,3,6,8,7,4,2]
  for j in rim.size():_tri(start+5,start+rim[j],start+rim[(j+1)%rim.size()])
  return
 _blade_faces(start,rows.size())

# Oyster shelves grow from within the trunk, stacked above the waterline.
func _brackets()->void:
 for i in 4:
  var d:=fan(.52+i*2.89)
  var cap:=d*.066+U*(.104+.039*i)
  var start:=count
  _vertex(cap+U*.017,U,Color("55877a"),.13)
  _vertex(cap-d*.014-U*.019,-U,Color("9582a9"),.19)
  for k in 8:
   var a:=TAU*k/8.
   var ray:=d*cos(a)+d.cross(U)*sin(a)
   var edge:=cap+ray*(.045+.004*cos(3.*a+i))-U*.009*cos(a)
   _vertex(edge,ray+U*.08,Color("87edbf"),.37)
   var j:=start+2+k
   var next:=start+2+(k+1)%8
   _tri(start,j,next);_tri(start+1,next,j)

func _blossom(p:Vector3)->void:
 for j in 5:
  var d:=fan(j*TAU/5.)
  _fold(p,d*.033+U*.014,d.cross(U)*.013,Color("ffd6d6"),.118)
 sweep([p-U*.012,p,p+U*.017],[.004,.01,.003],wood,Color("ffbf41"),4,.22)

func _fold(p:Vector3,reach:Vector3,span:Vector3,tint:Color,warmth:=1.)->void:
 var normal:=span.cross(reach).normalized()
 if normal.y<0.:
  normal=-normal;span=-span
 var ridged:=p+reach*.46+normal*span.length()*.48
 var first:=count
 _vertex(p,normal,tint.darkened(.46),warmth)
 _vertex(p+reach*.48-span,normal-span.normalized()*.49,tint,warmth)
 _vertex(p+reach*.48+span,normal+span.normalized()*.49,tint,warmth)
 _vertex(ridged,normal,tint.lightened(.26),warmth)
 _vertex(p+reach,normal,tint,warmth)
 _tri(first,first+1,first+3);_tri(first,first+3,first+2)
 _tri(first+1,first+4,first+3);_tri(first+3,first+4,first+2)
