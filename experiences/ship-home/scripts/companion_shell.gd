# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The little navigator. +Z is the tip of her nose. Each half of the
## headset hinges independently, in front of the eight nape sockets.
const Cast=preload("res://scripts/companion_cast.gd")
const PEEL:=Color("f06c2b")
const LIGHT:=Color("ffac58")
const HOT:=Color("c94927")
const INK:=Color("152332")
const GASKET:=Color("352333")
const VELVET:=Color("162439")
const CREAM:=Color("fff1cf")
const APRICOT:=Color("f2b678")
const BRASS:=Color("df9c56")
const SHELL:=Color("416379")
const MINT:=Color("50efde")
const ICE:=Color("d2fff0")

var metal:=Cast.lacquer(.198,.366)
var glass:=Cast.lacquer(.185,.245)
var glow:=Cast.lacquer(.05,.29,.52)
var dial:=Cast.lacquer(.01,.45,.85)
var ears:Array[Node3D]=[]
var pupils:Array[Node3D]=[]
var brows:Array[Node3D]=[]
var roots:=PackedVector3Array()
var normals:=PackedVector3Array()

func build(head:Node3D):
 var hull:=Cast.new();var screen:=Cast.new();var lamps:=Cast.new()
 hull.loft([[0,.05,-.764,0,0],[0,.05,-.747,.27,.21,SHELL],[0,.05,-.712,.46,.345],
 [0,.045,-.615,.66,.51],[0,.04,-.47,.818,.624],[0,.04,-.24,.922,.705],
 [0,.04,-.182,.936,.718,HOT],[0,.04,-.169,.923,.703,GASKET],
 [0,.04,-.158,.923,.702,INK],[0,.04,-.126,.945,.725,BRASS],
 [0,.04,-.101,.945,.725,PEEL],[0,.04,.135,.954,.718],
 [0,.045,.285,.927,.675],[0,.052,.4,.86,.607],
 [0,.04,.541,.73,.51],[0,0,.633,.47,.4],[0,0,.668,0,0]],PEEL,32)
 # A wraparound visor with a copper lip and rubber seal.
 screen.loft([[0,.02,.268,.83,.46],[0,.025,.334,.915,.535,BRASS],
 [0,.02,.351,.92,.544,BRASS],[0,.016,.381,.913,.536,GASKET],
 [0,.012,.429,.889,.519,INK],[0,.012,.51,.836,.497],
 [0,.01,.61,.738,.459],[0,.0,.696,.586,.402],
 [0,0,.77,.36,.29],[0,0,.807,0,0]],VELVET,32)
 # A tapered ivory lower jaw and the bridge of the snout.
 hull.loft([[0,-.215,.00,.67,.33,APRICOT],[0,-.244,.32,.775,.38],
 [0,-.30,.566,.585,.304],[0,-.333,.74,.407,.229],
 [0,-.337,.89,.27,.158],[0,-.338,.968,.138,.084],[0,-.338,.983,.0,.0]],CREAM,24)
 hull.loft([[0,-.046,.577,.25,.266],[0,-.078,.728,.211,.253],
 [0,-.121,.807,.169,.204],[0,-.164,.928,.138,.118],
 [0,-.199,1.004,.095,.07],[0,-.199,1.03,.0,.0]],PEEL,16)
 screen.loft([[0,-.22,.944,.05,.05],[0,-.231,.998,.145,.097],
 [0,-.23,1.064,.124,.081],[0,-.234,1.092,.063,.043],[0,-.236,1.1,.0,.0]],INK)
 screen.dome(Vector3(-.029,-.189,1.079),Vector3(.049,.011,.008),Color("80929f"),4,10)
 for side in [-1.,1.]:
  var s:float=side
  # Fox cheek flares, with a separate lower blade and a brass hinge.
  for i in 2:
   var y:=-.384-.093*i
   var x:=.856-i*.18
   hull.loft([[.43*s,y-.153,.362,.073,.0,APRICOT],[.441*s,y-.12,.365,.166,.13],
   [.5*s,y-.029,.378,.265,.227],[.574*s,y+.051,.393,.298,.252],
   [(.68-i*.085)*s,y+.154-i*.069,.37,.256-i*.038,.212],
   [(.813-i*.166)*s,y+.245-i*.115,.322,.198-i*.03,.134],
   [(x+.145)*s,y+.362-i*.14,.268,.111,.082],
   [(x+.24)*s,y+.462-i*.14,.212,.013,.012,LIGHT]],CREAM,14,Vector3.UP)
  hull.dome(Vector3(.142*s,-.306,.916),Vector3(.175,.12,.087),CREAM)
  screen.pipe(Vector3(0,-.339,1.),Vector3(.088*s,-.377,.993),.011,GASKET)
  screen.pipe(Vector3(.081*s,-.377,.995),Vector3(.16*s,-.355,.994),.012,GASKET,.009)
  for j in 3:
   var c:=Vector3((.272+.061*j)*s,-.281-.022*(j%2),.9-.038*j)
   hull.dome(c,Vector3(.016,.016,.015),HOT,4,8)
  _ear(head,s)
  _eye(head,s)
  _horn(hull,lamps,s)
  _joint(hull,s)
 # The crest sits on the upper lip of the visor.
 hull.loft([[0,.257,.672,.013,.02,APRICOT],[0,.416,.557,.098,.069],
 [0,.549,.386,.116,.076],[0,.656,.21,.08,.11],[0,.735,.07,.006,.019]],CREAM,12,Vector3.UP)
 _sockets(hull,lamps)
 hull.draw_on(head,"Ceramic",metal)
 screen.draw_on(head,"Visor",glass)
 lamps.draw_on(head,"Lightguides",glow)

func _ear(head:Node3D,s:float):
 var pivot:=Node3D.new();ears.append(pivot)
 pivot.name="PortEar" if s<0 else "StarboardEar"
 head.add_child(pivot);pivot.position=Vector3(.588*s,.437,-.269)
 var part:=Cast.new()
 part.loft([[0,-.085,0,.22,.1],[0,.01,0,.35,.151],
 [.057*s,.274,-.01,.364,.173],[.15*s,.543,-.008,.297,.144],
 [.253*s,.795,.034,.204,.115],[.305*s,.893,.073,.153,.097,GASKET],
 [.392*s,1.038,.128,.088,.069,INK],[.445*s,1.112,.159,.032,.03,INK],
 [.453*s,1.126,.168,.0,.0,INK]],PEEL,16,Vector3.UP)
 part.loft([[0,.036,.128,.149,.03],[.043*s,.21,.142,.269,.064],
 [.154*s,.504,.126,.212,.06],[.276*s,.763,.124,.126,.041],
 [.387*s,.971,.16,.0,.003]],GASKET,14,Vector3.UP)
 part.loft([[.065*s,.17,.197,.146,.017,BRASS],[.103*s,.362,.185,.148,.038],
 [.25*s,.688,.167,.093,.043],[.356*s,.902,.171,.0,.005]],Color("ff8866"),12,Vector3.UP)
 for k in 3:
  var a:=Vector3((.047*k+.048)*s,.261+k*.114,.219-k*.003)
  part.pipe(a-Vector3(.067*s,-.02,0),a+Vector3(.075*s,.036,0),.018,CREAM,.014,8)
 part.draw_on(pivot,"Receiver",metal)

func _eye(head:Node3D,s:float):
 var pivot:=Node3D.new()
 head.add_child(pivot);pupils.append(pivot)
 pivot.name="LeftAperture" if s<0 else "RightAperture"
 pivot.position=Vector3(s*.373,.016,.778);pivot.rotation.y=s*.335
 var part:=Cast.new()
 part.dome(Vector3.ZERO,Vector3(.144,.207,.05),MINT,10,20)
 part.dome(Vector3(0,.016,.025),Vector3(.097,.155,.038),INK,8,18)
 part.dome(Vector3(-.034,.077,.066),Vector3(.039,.044,.011),ICE,6,12)
 part.dome(Vector3(.032,-.051,.064),Vector3(.021,.024,.009),Color("8bd5ed"),4,10)
 part.draw_on(pivot,"Iris",dial)
 var brow:=Node3D.new();head.add_child(brow);brows.append(brow)
 brow.position=Vector3(.386*s,.282,.678);brow.rotation.y=.4*s
 part=Cast.new()
 part.dome(Vector3.ZERO,Vector3(.132,.047,.038),CREAM)
 part.draw_on(brow,"Brow",metal)

func _horn(hull,lamps,s:float):
 hull.loft([[.255*s,.522,.294,.177,.176],[.268*s,.638,.276,.16,.154,INK],
 [.28*s,.693,.254,.154,.142,GASKET],[.28*s,.722,.246,.158,.142,BRASS],
 [.288*s,.762,.244,.133,.129,LIGHT],[.29*s,.776,.241,.11,.106,INK]],INK,16,Vector3.UP)
 lamps.loft([[.29*s,.762,.238,.119,.118,Color("07849a")],
 [.302*s,.829,.236,.123,.112,Color("17cec3")],[.32*s,.952,.214,.102,.093],
 [.345*s,1.107,.157,.08,.071,Color("72ffe7")],
 [.361*s,1.212,.062,.052,.054,ICE],[.363*s,1.283,-.026,.028,.033,ICE],
 [.364*s,1.317,-.073,.004,.009,ICE]],MINT,16,Vector3.UP)

func _joint(hull,s):
 var p:=Vector3(.906*s,.09,-.022);var d:=Vector3(s,0,0)
 hull.pipe(p-d*.04,p+d*.063,.186,INK,.182,20)
 hull.pipe(p+d*.047,p+d*.081,.149,BRASS,.154,20)
 hull.pipe(p+d*.071,p+d*.093,.107,GASKET,.11,16)
 hull.pipe(p+d*.09,p+d*.104,.065,MINT,.068,14)

func _sockets(hull,lamps):
 # The two rear pairs fan out from the occiput, the others from under
 # the cheek plates. Never merge these collars with a body or a tail.
 var pairs:=[
  [Vector3(.508,-.423,-.293),Vector3(.6,-.79,.04)],
  [Vector3(.691,-.17,-.441),Vector3(.754,-.393,-.497)],
  [Vector3(.425,-.031,-.658),Vector3(.49,-.181,-.85)],
  [Vector3(.161,.156,-.727),Vector3(.153,-.052,-.98)]]
 for pair in pairs:
  for s in [-1.,1.]:
   var mirror:=Vector3(s,1,1)
   var u:Vector3=(pair[1]*mirror).normalized()
   var anchor:Vector3=pair[0]*mirror
   hull.pipe(anchor-u*.062,anchor+u*.127,.152,GASKET,.136,16)
   hull.pipe(anchor+u*.083,anchor+u*.16,.144,BRASS,.142,16)
   hull.pipe(anchor+u*.136,anchor+u*.189,.118,INK,.112,12)
   lamps.pipe(anchor+u*.165,anchor+u*.199,.104,MINT,.098,12)
   roots.append(anchor+u*.188);normals.append(u)
 # Back seam, two pin heads and a recessed brass charging oval.
 var at:=Vector3(0,-.228,-.691)
 hull.pipe(at+Vector3.BACK*.083,at+Vector3.FORWARD*.038,.177,INK,.176,20)
 hull.pipe(at+Vector3.FORWARD*.029,at+Vector3.FORWARD*.053,.129,BRASS,.125,18)
 for s in [-1.,1.]:
  hull.dome(at+Vector3(s*.04,s*.034,-.051),Vector3(.026,.026,.018),GASKET,5,8)
  for j in 3:
   var p:=Vector3(s*(.327+j*.073),.37-j*.014,-.64+.038*j)
   hull.pipe(p-Vector3(0,.066,.035),p+Vector3(0,.117,.076),.021,INK,.017,8)

func pose(t:float,rest:float,focus:Vector2,interest:float,pulse:bool,smile:float):
 var phase:=fposmod(t+2.05,4.19)
 var blink:=maxf(smoothstep(.095,.0,absf(phase-.13)),smoothstep(.07,.0,absf(phase-.368))*.72)
 var wink:=maxf(blink,maxf(rest,smile))
 for i in 2:
  var s:=float(2*i-1)
  var ear:=ears[i]
  var twitch:=sin(t*16.+i)*pow(maxf(0.,cos(t*1.39+float(i)*1.74)),12.)
  ear.rotation.z=s*(-.096-.655*rest+interest*.09+.095*twitch-.155*smile)
  ear.rotation.x=-.242+.17*interest-.32*rest+.07*twitch+.05*focus.x*s
  ear.rotation.y=s*(-.21+.35*interest)+focus.x*.21
  var eye:=pupils[i]
  eye.position.x=.373*s+.044*focus.x
  eye.position.y=.016+.052*focus.y-.046*rest
  eye.position.z=.778-.02*s*focus.x
  eye.rotation.z=s*(.105+.087*smile)
  eye.scale.y=lerpf(1.,.106,wink)
  brows[i].rotation.z=s*(.054-.29*interest-.26*rest+.22*smile)
  brows[i].position.y=.282+.07*interest-.071*rest-.053*wink
 glow.emission_energy_multiplier=lerpf(.43,.068,rest)+(.068*sin(t*2.2)+interest*.29 if pulse else 0.)
