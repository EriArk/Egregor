# SPDX-License-Identifier: GPL-3.0-or-later
extends "district_quay.gd"
## One dispatch bench off the shoreward side of a quay. The public winch,
## net pen and original service counter all stay in their existing footprints.
const Staff=preload("shift_worker.gd")
const Shop=preload("workrooms/partner.gd")
const L=preload("game_language.gd")
const OFFSET:=Vector3(11.94,0,-1.48)
const BENCH:=Vector3(.08,.69,-.36)
const MOSS:="325656"
const WALNUT:="693e32"
const JADE:="99e4dc"
var contact:int
var product_class:int
var signboard:Label3D
var display:Label3D
var packer:Staff
var pilot:Staff
var local_hand:Staff
var local_pilot:Staff
var parcel:=Node3D.new()
var press:=Node3D.new()
var lamp:=OmniLight3D.new()
var open_title:String
var packing:=false
var in_range:=false
var _loading_start:=0.
var _loading_duration:=0.
var _recalled:=false

func install(quay:Node3D,art:ShipInterior,layer:int,site:int,district:Dictionary) -> void:
 contact=site;product_class=district.output;role=district.id;tone=district.color
 open_title=["ISLAND PACKERS","METAL WORKS","SAMPLE LAB"][product_class]
 parent.name="Workroom";parent.position=OFFSET;quay.add_child(parent)
 kit.body.collision_layer=layer;kit.body.collision_mask=0;parent.add_child(kit.body)
 origin=-OFFSET
 planks(1.17,8.81,-4.76,-1.47)
 for i in 4:
  var p:=Vector3(1.38+2.37*i,0,-4.63)
  pipe(p-Vector3.UP*1.88,p+Vector3.UP*.67,.07,TEAK)
  pipe(p+Vector3.UP*.58,p+Vector3.UP*.72,.082,BRASS)
  if i%2==0:lantern(p+Vector3.UP*.81)
  if i!=3:pipe(p+Vector3.UP*.52,p+Vector3(2.37,.52,0),.038,TEAK)
 solid(Vector3(4.99,.32,-4.63),Vector3(7.29,.64,.14))
 box(Vector3(2.46,1.,-4.57),Vector3(1.87,.34,.05),INK)
 art.label(parent,"WORKROOM  →",Vector3(2.46,1.,-4.533)-OFFSET,0.,42,Color(CREAM))
 for i in 2:pipe(Vector3(1.88+i*1.23,.45,-4.62),Vector3(1.88+i*1.23,1.16,-4.62),.035,INK)
 origin=Vector3.ZERO
 planks(-3.13,3.13,-3.28,2.)
 for x in [-3.,0.,3.]:
  for z in [-3.15,-.74,1.85]:
   pipe(Vector3(x,-2.4,z),Vector3(x,-.03,z),.12,TEAK)
   pipe(Vector3(x,-.82,z),Vector3(x+.61,-.04,z),.068,WALNUT)
 for z in [-3.19,1.9]:
  solid(Vector3(0,.34,z),Vector3(6.2,.68,.11))
  for i in 5:
   var post:=Vector3(-3.+i*1.5,.02,z)
   pipe(post,post+Vector3.UP*.67,.057,INK)
   pipe(post+Vector3.UP*.56,post+Vector3.UP*.71,.069,BRASS)
   if i==0 or i==4:lantern(post+Vector3.UP*.83)
  for y in [.24,.57]:box(Vector3(0,y,z),Vector3(6.08,.059,.063),TEAK)
 solid(Vector3(3.03,.35,-.66),Vector3(.12,.70,5.1))
 box(Vector3(3.03,.51,-.66),Vector3(.10,.17,5.1),INK)
 shell(art)
 lighting()
 equipment(art)
 kit.flush(parent,art,86.)
 kit.batches.clear()
 kit.body=null
 motion_parts(art)
 # Load resident scenes only on an occupied lot, near a visitor.
 show_team(false,false)

func shell(art:ShipInterior) -> void:
 for side:float in [-1.,1.]:
  var x:=side*2.68
  for z in [-.76,1.62]:
   var post:=Vector3(x,0,z)
   pipe(post,post+Vector3.UP*2.24,.098,WALNUT)
   for y in [0.,.32,1.75,2.10]:pipe(post+Vector3.UP*y,post+Vector3.UP*(y+.10),.11,BRASS)
   pipe(post+Vector3.UP*1.50,post+Vector3(-side*.57,2.18,0),.064,TEAK)
  box(Vector3(x,.44,.42),Vector3(.075,.87,2.39),tone)
  box(Vector3(x,.88,.42),Vector3(.132,.078,2.41),TEAK)
  # Twin folded roofs and a raised skylight along the ridge.
  for i in 10:
   var run:=.32*i+.16
   var p:=Vector3(side*run,2.93-.26*run,.37)
   box(p,Vector3(.34,.11,3.56),MOSS if i%2 else INK,-side*.255)
   box(p+Vector3.UP*.067,Vector3(.032,.061,3.59),tone,-side*.255)
   box(p+Vector3.FORWARD*1.81,Vector3(.34,.17,.09),TEAK,-side*.255)
  box(Vector3(3.1*side,2.08,.37),Vector3(.16,.12,3.66),BRASS)
  box(Vector3(side*.54,3.04,.34),Vector3(.085,.25,2.34),JADE)
  for z in [-.8,-.26,.29,.84,1.43]:box(Vector3(side*.54,3.05,z),Vector3(.11,.37,.053),WALNUT)
  lantern(Vector3(2.3*side,1.84,-1.0))
  # Recessed storage and shutters, leaving the centre open to sea.
  for i in 7:box(Vector3(x*.72,.16+i*.26,1.62),Vector3(1.45,.249,.084),tone)
  for y in [.63,1.12,1.61]:
   box(Vector3(x*.72,y,1.45),Vector3(1.45,.075,.36),TEAK)
   for i in 4:
    var base:=Vector3(x*.72-.51+i*.34,y+.037,1.43)
    if product_class==1:crate(base,.259,IRON if i%2 else BRASS)
    else:drum(base,.102,.21+.07*(i%2),[INK,BRASS,TEAK,MOSS][i])
 box(Vector3(0,3.22,.34),Vector3(1.4,.13,2.59),INK)
 box(Vector3(0,.41,1.61),Vector3(2.62,.82,.1),WALNUT)
 box(Vector3(0,.85,1.61),Vector3(2.65,.08,.18),TEAK)
 for x in [-1.20,1.20]:box(Vector3(x,1.51,1.62),Vector3(.055,1.35,.058),TEAK)
 box(Vector3(0,1.85,1.62),Vector3(2.65,.052,.052),TEAK)
 box(Vector3(0,2.16,-.85),Vector3(5.56,.18,.21),WALNUT)
 box(Vector3(0,2.30,-1.31),Vector3(3.84,.56,.128),INK)
 for y in [2.04,2.56]:box(Vector3(0,y,-1.382),Vector3(3.85,.024,.019),BRASS)
 for x in [-1.79,1.79]:
  pipe(Vector3(x,2.29,-1.39),Vector3(x,2.29,-1.41),.069,"ffda94")
 art.label(parent,open_title,Vector3(0,2.3,-1.39),PI,76,Color(CREAM))
 signboard=parent.get_child(-1);signboard.visibility_range_end=50.
 solid(Vector3(0,.74,.43),Vector3(5.51,1.48,2.56))

func lighting() -> void:
 # A single, unshadowed work light under the canopy. Far shots only
 # need the luminous glass, and unloaded districts need no active lights.
 lamp.position=Vector3(.08,1.64,-.72)
 lamp.light_color=Color("ffd9a6");lamp.light_energy=2.38
 lamp.omni_range=4.1;lamp.distance_fade_enabled=true
 lamp.distance_fade_begin=10;lamp.distance_fade_length=12
 lamp.hide();parent.add_child(lamp)
 for side:float in [-1.,1.]:
  var x:=side*.93
  pipe(Vector3(x,1.93,-.54),Vector3(x,2.59,-.54),.017,IRON)
  pipe(Vector3(x,1.91,-.54),Vector3(x,1.98,-.54),.082,BRASS)
  pipe(Vector3(x,1.86,-.54),Vector3(x,1.91,-.54),.164,INK)
  pipe(Vector3(x,1.84,-.54),Vector3(x,1.86,-.54),.169,BRASS)
  bud(Vector3(x,1.81,-.54),Vector3(.097,.079,.097),0.,"ffda94")
  for i in 3:
   var start:=Vector3(side*(2.05+.19*i),.28,-.769)
   pipe(start,start+Vector3.FORWARD*.02,.036,JADE if i!=1 else BRASS)

func equipment(art:ShipInterior) -> void:
 # Raised floor behind the rollers keeps the shared Bazaar eye line.
 box(Vector3(0,.067,.94),Vector3(5.32,.134,1.28),TEAK)
 box(Vector3(0,.28,-.295),Vector3(5.24,.56,.82),INK)
 for i in 26:
  box(Vector3(-2.5+.2*i,.294,-.723),Vector3(.186,.45,.052),tone if i%5 else WALNUT)
 for y in [.08,.526]:box(Vector3(0,y,-.761),Vector3(5.23,.035,.035),BRASS)
 for i in 30:
  var p:=Vector3(-2.04+.127*i,.559,-.66)
  pipe(p,p+Vector3.BACK*.72,.059,IRON if i%2 else "a9bfbd")
 for z in [-.708,.078]:box(Vector3(-.187,.56,z),Vector3(3.94,.11,.065),TEAK)
 # From negative Z the press is at the left of the counter.
 for z in [-.61,.027]:
  pipe(Vector3(1.32,.61,z),Vector3(1.32,1.42,z),.048,BRASS)
 box(Vector3(1.32,1.44,-.29),Vector3(.44,.17,.88),tone)
 box(Vector3(1.32,1.44,-.744),Vector3(.34,.046,.034),JADE)
 for x in [2.05,2.34]:
  drum(Vector3(x,.56,-.25),.139,.43,BRASS if product_class==1 else IRON)
  pipe(Vector3(x,.99,-.25),Vector3(x,1.4,-.25),.033,BRASS)
  pipe(Vector3(x,1.4,-.25),Vector3(1.44,1.4,-.25),.033,BRASS)
 # A mechanical gauge and lamp over the receiving end.
 box(Vector3(-2.23,.65,-.28),Vector3(.70,.18,.89),TEAK)
 pipe(Vector3(-2.26,.7,.01),Vector3(-2.26,1.46,.01),.042,BRASS)
 pipe(Vector3(-2.26,1.24,.01),Vector3(-2.26,1.24,-.11),.234,INK)
 pipe(Vector3(-2.26,1.24,-.11),Vector3(-2.26,1.24,-.13),.20,CREAM)
 for i in 9:
  var d:=Vector3(cos(i*PI/8),sin(i*PI/8),0)
  pipe(Vector3(-2.26,1.24,-.14)+.14*d,Vector3(-2.26,1.24,-.14)+.18*d,.012,INK)
 pipe(Vector3(-2.26,1.24,-.15),Vector3(-2.34,1.36,-.15),.016,"c7432e")
 box(Vector3(.05,.28,-.796),Vector3(2.51,.36,.096),INK)
 art.label(parent,"",Vector3(.05,.28,-.857),PI,42,Color(JADE))
 display=parent.get_child(-1);display.visibility_range_end=21.
 for x in [-2.25,2.28]:
  crate(Vector3(x,.012,-1.09),.49,tone)
  crate(Vector3(x,.50,-1.12),.46,WALNUT)
  solid(Vector3(x,.47,-1.1),Vector3(.54,.94,.54))

func motion_parts(art:ShipInterior) -> void:
 press.position=Vector3(1.32,1.28,-.29)
 parent.add_child(press);parent.add_child(parcel)
 pipe(Vector3.ZERO,Vector3.UP*.35,.078,IRON)
 box(Vector3.ZERO,Vector3(.46,.08,.56),BRASS)
 kit.flush(press,art,32.);kit.batches.clear()
 crate(Vector3.ZERO,.39,tone if product_class==0 else IRON)
 match product_class:
  0:
   for i in 3:bud(Vector3((i-1)*.104,.397,0),Vector3(.064,.066,.151),.12,"98c1bd" if role=="fishery" else "e4a454")
  1:
   for i in 3:box(Vector3(0,.423+.076*i,0),Vector3(.30,.074,.18),BRASS if i==1 else "aebcb8")
  2:
   for i in 3:drum(Vector3((i-1)*.12,.396,0),.046,.15,"4cb4c9")
 kit.flush(parcel,art,32.);kit.batches.clear()

func _duty(member:Staff,active:bool) -> void:
 if member and member.visible!=active:member.duty(active)

func show_team(hand:bool,flyer:bool,local:=false) -> void:
 _duty(packer,hand and not local)
 _duty(pilot,flyer and not local)
 _duty(local_hand,hand and local)
 _duty(local_pilot,flyer and local)
 if not in_range:parcel.hide()

func worker(shop,job:String,at:Vector3,span:float,local:=false) -> Staff:
 var resident:=Staff.new()
 var info:Dictionary=Shop.resident(contact,job) if local else shop.person(job)
 if local:
  resident.resident_name=info.name
  resident.bench_side=1 if job=="hand" else -1
 var key:=("workshop/%d/%s" if local else "workroom/%d/%s")%[contact,job]
 resident.place(parent,at,span,info.portrait,Color(tone) if job=="hand" else Color(INK),float(contact),
  key,"fitter" if job=="hand" else "attendant")
 return resident

func target() -> Vector3:
 return parent.to_global(BENCH)

func _local_notice(order:Dictionary,flight:Dictionary) -> String:
 var names:=L.t(local_hand.resident_name,"workrooms")
 if flight.is_empty():names+="      ·      "+L.t(local_pilot.resident_name,"workrooms")
 var note:=""
 match flight.get("phase",""):
  "pickup":note=L.t("Loading at the pier","workrooms")
  "outbound":note=L.t("On delivery run","workrooms")
  "return":note=L.t("Returning to port","workrooms")
  "unload","cancel":note=L.t("Cargo recalled","workrooms")
  _:
   if order.get("stage")=="ready":note=L.t("On the pier","workrooms")+" × "+str(order.units)
   elif order.get("stage")=="aboard":note=L.t("In your hold","workrooms")
 return names if note.is_empty() else names+"\n"+note

func sync(w,near:bool) -> void:
 if not near and not in_range:return
 in_range=near
 if lamp.visible!=near:lamp.visible=near
 if not near:
  if local_hand and local_hand.visible:display.text=""
  show_team(false,false)
  return
 var shop=w.company
 var b:Dictionary=shop.book
 var ours:bool=b.get("home",-1)==contact
 # Only offices get a bench. A first visit can meet the resident pair
 # without opening their till or projecting another island's current order.
 var partner=w.get("workshop") if not ours else null
 var here:bool=partner!=null and partner.active(contact)
 var local:bool=here or (partner!=null and partner.between_orders())
 var order:Dictionary={}
 var flight:Dictionary={}
 if ours:
  order=b.order;flight=b.flight
 elif here:
  order=partner.book.order;flight=partner.book.flight
 var work:bool=local or (ours and b.hand)
 var flying:=not flight.is_empty()
 var waiting:bool=not flying and (local or (ours and b.pilot))
 var stage:String=order.get("stage","idle")
 var title:String=shop.MARKS[b.mark].to_upper() if ours else open_title
 var state:String="FOR LEASE" if b.is_empty() else "LOCAL TRADE"
 if ours:
  if work and not packer:packer=worker(shop,"hand",Vector3(.66,.134,.68),.46)
  if waiting and not pilot:pilot=worker(shop,"pilot",Vector3(-1.21,.134,.73),.41)
  var owner_face:=L.font_for(L.current())
  if display.font!=owner_face:display.font=owner_face
  state=L.t("Pilot away" if flying else "Taking orders","workrooms")
  if stage=="packing":state=L.t("Packing · %s","workrooms")%L.t(shop.person("hand").name,"workrooms")
  elif stage=="ready":state=L.t("Ready × %d","workrooms")%b.order.units
  elif stage=="aboard":state=L.t("On your ship","workrooms")
  elif stage=="transit":state=L.t("In transit","workrooms")
  elif b.has("agreement") and not flying:state=L.t("On contract","workrooms")
 elif local:
  if not local_hand:local_hand=worker(partner,"hand",Vector3(.66,.134,.56),.46,true)
  if waiting and not local_pilot:local_pilot=worker(partner,"pilot",Vector3(-1.21,.134,.58),.41,true)
  state=_local_notice(order,flight)
  var face:=L.font_for(L.current())
  if display.font!=face:display.font=face
 if signboard.text!=title:signboard.text=title
 if display.text!=state:
  display.font_size=30 if state.contains("\n") else 42
  display.text=state
 show_team(work,waiting,local)
 packing=ours and stage=="packing"
 if not packing and not is_equal_approx(press.position.y,1.28):press.position.y=1.28
 var ashore:=packing or stage=="ready"
 if parcel.visible!=ashore:parcel.visible=ashore
 _loading_duration=0.
 if stage=="ready":
  # A counter shift is already packed. Roll that same crate out only
  # during pickup, reversing the paid leg on a recall before departure.
  if local and flight.get("phase") in ["pickup","cancel"]:
   _loading_start=flight.start-flight.offset
   _loading_duration=flight.duration
   _recalled=flight.phase=="cancel"
  else:
   var shelf:=Vector3(.66 if local else -1.70,.63,-.29)
   if parcel.position!=shelf:parcel.position=shelf
 animate(w.now+w.fraction)

func animate(clock:float) -> void:
 if not in_range:return
 if packer and packer.visible:packer.step(clock)
 if pilot and pilot.visible:pilot.step(clock+4.)
 if local_hand and local_hand.visible:local_hand.step(clock)
 if local_pilot and local_pilot.visible:local_pilot.step(clock+4.)
 if packing:
  var u:=fposmod(clock,5.)/5.
  parcel.position=Vector3(1.32-smoothstep(.25,.94,u)*3.02,.63,-.29)
  press.position.y=1.32-.12*sin(PI*smoothstep(.0,.25,u))
 elif _loading_duration>0.:
  var u:=clampf((clock-_loading_start)/_loading_duration,0.,1.)
  parcel.position=Vector3(lerpf(.66,-1.70,1.-u if _recalled else u),.63,-.29)
