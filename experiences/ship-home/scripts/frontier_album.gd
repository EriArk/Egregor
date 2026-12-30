# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The only saved data is the first sounding-v1 island ID for each biome.
## A recording confers no survey, claim, cargo, passage or payment.
const Plan=preload("atlas_region_plan.gd")
const L=preload("game_language.gd")
const TRACKS:={
 "orchard":["Golden crossing","Wings skim the recorder. Under the flutter I can hear the far tree humming."],
 "autumn":["Amber spiral","The leaves stir all at once. Two winged seeds spin down side by side."],
 "fen":["Lantern bloom","I can count the lilies by ear. Each opens with a soft sigh that rings like a bell."],
 "reed":["Rain fountains","A drop of dew hops from cup to cup. Same drop, a different note from every reed."],
 "prism":["Countertide","For an instant the two opals sound like one. They pass and the notes drift apart."],
 "steppe":["Wind choir","Down in the grass I hear sand hissing past. High up, the hollow spires sing back."],
 "ember":["Glassfall","A low thump, then a tiny ticking sound. That’s the hot glass cooling."]}
var _first:Dictionary[String,int]={}

static func t(source:String)->String:return L.t(source,"frontier-album")
func has(biome:String)->bool:return _first.has(biome)
func includes(id:int)->bool:return _first.find_key(id)!=null
func empty()->bool:return _first.is_empty()
func payload()->Array:return _first.values()

# Settled islands are valid too. Resolve the complete plan because earlier
# echoes can displace a landform and change this slot's habitat.
static func island(book,id:int)->Dictionary:
 if id<24 or id>=book.LIMIT:return {}
 var plan:=Plan.new(book.catalogue(),floori(id/6.))
 var slot:=id%6
 if slot>=plan.echoes.size():return {}
 var entry:=plan.echoes[slot]
 if entry.kind!="island" or not TRACKS.has(entry.habitat.biome):return {}
 return entry

func restore(book,data:Variant)->bool:
 if not data is Array or data.size()>TRACKS.size():return false
 var found:Dictionary[String,int]={}
 for value in data:
  if not book.number(value):return false
  var entry:=island(book,int(value))
  if entry.is_empty() or found.has(entry.habitat.biome):return false
  found[entry.habitat.biome]=int(value)
 _first=found
 return true

func owner(ship)->bool:
 return ship.store.frontier.album==self and ship.profile!="" and ship.profile==ship.store.owner \
  and not ship.crew.bridge.guest and not ship.flight.remote_helm

func record(ship,id:int)->bool:
 var store=ship.store
 var book=store.frontier
 var visit=ship.frontier
 if not owner(ship) or not book.available(ship) or not visit is Object or not visit.has_method("observed"):return false
 if not visit.active or not visit.visiting or visit.id!=id:return false
 var trip=ship.flight.expedition
 if trip.region!=floori(id/6.) or trip.selected!=id%6:return false
 if visit.entry.get("kind")!="island" or not visit.entry.get("habitat") is Dictionary:return false
 var entry:=island(book,id)
 if entry.is_empty() or visit.entry.get("key")!=entry.key:return false
 var biome:String=entry.habitat.biome
 if has(biome) or visit.entry.habitat.get("biome")!=biome:return false
 if not visit.observed():return false
 # Home stages these snapshots in its saving signal, before the atomic rename.
 var deed = preload("pilot_deeds/deeds.gd").watch(ship,"island",id)
 var old:=[store.tracked_job,store.region_state,store.systems,store.suit,store.meadows,store.territories]
 _first[biome]=id
 if deed.save():return true
 _first.erase(biome)
 store.tracked_job=old[0];store.region_state=old[1];store.systems=old[2]
 store.suit=old[3];store.meadows=old[4];store.territories=old[5]
 return false

func append_pages(ship,pages:Array)->void:
 if not owner(ship):return
 var book=ship.store.frontier
 for biome:String in _first:
  var id:=_first[biome]
  var title:=t(TRACKS[biome][0])
  var place:String=book.t(Plan.Biome.PALETTES[biome].name)
  var address:String=book.address(id)
  pages.append({"key":"album/"+biome,"album":biome,"pilot":ship.profile,"frontier":id,
   "title":title,"art":"receiver","tip":t(TRACKS[biome][1]),"origin":place,"endpoint":address,
   "goal":-1,"pay":0,"steps":[[place,true],[address,true]],"drop":"","locked":""})

func owns_page(ship,row:Dictionary)->bool:
 return owner(ship) and row.pilot==ship.profile and _first.get(row.album)==row.frontier

# Only monitor a replay this journal actually started. An unplayed page must
# never stop a field take or the recorder click when the menu closes.
class Player extends Node:
 var biome:=""
 var elapsed:=0.
 var voice

 func _ready()->void:
  set_process(false)
  get_parent().visibility_changed.connect(func():
   if not get_parent().is_visible_in_tree():stop())

 func _exit_tree()->void:stop()

 func stop()->void:
  if is_instance_valid(voice) and voice.current==biome:voice.stop_replay()
  voice=null;biome="";elapsed=0.
  set_process(false)

 func listen(ship,key:String)->bool:
  var bank=ship.sound.get("soundings")
  if not bank or not bank.replay(key):return false
  voice=bank;biome=key;elapsed=0.
  set_process(true)
  return true

 func _process(dt:float)->void:
  var journal=get_parent()
  var ship=journal.ship
  if not is_instance_valid(voice) or voice.current!=biome or not voice.replaying():
   stop();journal.present(journal.selected)
   return
  if ship.suspended_for_focus or ship.transit_locked:return
  var before:=floori(elapsed*10.)
  elapsed+=dt
  if before!=floori(elapsed*10.):journal.queue_redraw()

# Stereo RMS in 100 ms bins from the seven original Ogg files. Heights are
# 34 * (RMS / max RMS)^0.65. Browsing a page doesn't load or decode sound.
const WAVES:={
 "orchard":"0103040609070708080606060d0b0d0f13181d1f1b18141212141616171b1c1e1f1f21221f1e1a18161412111212161b1b1e1a13100c0a080a080505060706040403020101000000",
 "autumn":"0204060708070807070706070d110f1312141311101213121111121415151a1c1c1f222121221e1b19151615181717191a181a1d19161215120f0b0e0d0d09050303030101000000",
 "fen":"010406080910111111110f0e171515151917181e1c1c1c1918181b1b171714161617201d1b1b1d20221d1c1a191819191918161514131312110f100e0d0d0b0a090a080706050301",
 "reed":"00010204090f0b0b090c0c0c1c171014171a1912101b19161a1c18141a1e171318182119162022191f1d17141a1b18131114151518150f0d14130f0b0c0b0c070906040804020100",
 "prism":"0204050e0d0d0c0b100f0d0e1413131514181312131616181c171b1b17191a191c2122212220211d1e1f201b1e19191a191a1514140f100f151215130f0f0e0b0b08080806060401",
 "steppe":"030506080a0a0b0b0c0e0d0f0e0e0f131516181817191918191a1c1b1b1c1d1f1f1e202220211f1d2021211f1b1b1a161212110e100f0e1010100f0f0d0f0d0c0c09090705040201",
 "ember":"020405060710100e0d0a0909201e19171b1915131210100f0e0f1010171818181922201c1b171514131415151412100f0f0e0f0f0d0f110e10100e0d0c0d0b0b0709080605040200",
}

func notes(j,row:Dictionary)->void:
 j.text(Vector2(693,166),t("Field recordings"),30,j.INK,332)
 j.box(Rect2(1031,126,96,52),j.POOL,23)
 j.text(Vector2(1031,160),"%d / %d"%[_first.size(),TRACKS.size()],22,j.TEAL,96,HORIZONTAL_ALIGNMENT_CENTER)
 j.text(Vector2(694,226),t("First recorded at"),19,j.PEN,435)
 j.Icons.draw(j,"pin",Vector2(709,266),29,j.PLUM)
 j.text(Vector2(737,277),row.endpoint,33,j.INK,391)
 j.text(Vector2(738,313),row.origin,22,j.TEAL,390)
 var active:bool=j.take.biome==row.album
 var bars:PackedByteArray=WAVES[row.album].hex_decode()
 var heard:=mini(bars.size(),floori(j.take.elapsed*10.))
 var mint:=Color("92e1cf")
 var gold:=Color("ffcf79")
 j.box(Rect2(692,341,440,113),Color("143b40"),12)
 for i in bars.size():
  var h:=maxi(1,bars[i])
  j.draw_rect(Rect2(716+i*5.5,387-h,3.5,h*2),gold if i<heard else mint)
 if active:
  var x:=715.+heard*5.5
  j.draw_line(Vector2(x,352),Vector2(x,422),gold,1.5)
  j.draw_circle(Vector2(x,352),3.4,gold)
 j.Icons.draw(j,"radio",Vector2(728,437),19,gold)
 j.text(Vector2(748,443),t("Playing" if active else "Stereo"),17,j.PAPER,254)
 j.text(Vector2(1003,443),"00:%02d / 00:07"%floori(heard/10.),16,mint,105,HORIZONTAL_ALIGNMENT_RIGHT)
 if j.message!="":j.paragraph(Vector2(694,466),j.message,425,64,19,j.PLUM)

# Small screen-printed illustrations in the journal's existing taped frame.
# These are impressions of the observation, not photographs or world maps.
const SKY:={
 "orchard":["5dbec8","fff5b7","ffe690"],"autumn":["dc8870","ffe9ab","ffbd57"],
 "fen":["27294e","4b9b96","91fff5"],"reed":["62a8b1","e9efb7","e4fffe"],
 "prism":["505095","ffa9ab","7efffa"],"steppe":["6598ac","ffd079","fff1ac"],
 "ember":["3b3455","d6603c","ffc454"]}

static func postcard(j,biome:String)->void:
 var pigment:Dictionary=Plan.Biome.PALETTES[biome]
 var sky:=Color(SKY[biome][0])
 var mist:=Color(SKY[biome][1])
 var shine:=Color(SKY[biome][2])
 var earth:=Color(pigment.ground)
 var ink:=Color(pigment.rock).lerp(Color("112c3c"),.58)
 var wet:=biome in ["fen","reed","prism"]
 var centre:=Vector2(263,74)
 j.draw_polygon(PackedVector2Array([Vector2(10,10),Vector2(431,10),Vector2(431,161),Vector2(10,161)]),
  PackedColorArray([sky,sky,mist,mist]))
 for r in [63,51,42,35]:j.draw_circle(centre,r,Color(shine,.09),true,-1,true)
 j.draw_circle(centre,31,Color("fff5cb"),true,-1,true)
 for i in 5:
  var p:=Vector2(36+i*71,49.+17.*sin(i*2.))
  j.draw_line(p,p+Vector2(38,0),Color(mist,.38),2.8,true)
 for layer in 3:
  var hills:=PackedVector2Array([Vector2(10,216)])
  for i in 33:
   var y:=111.+layer*28.+sin(.47*i+layer*1.3)*13.+cos(i*.87+layer)*5.
   hills.append(Vector2(10.+421.*i/32.,y))
  hills.append(Vector2(431,216))
  j.draw_colored_polygon(hills,[mist.lerp(ink,.26),earth.lerp(ink,.45),earth][layer])
 if wet:
  j.draw_rect(Rect2(10,149,421,67),Color(pigment.water).lerp(ink,.36))
  for i in 26:
   var p:=Vector2(21+i*113%350,154+i*37%58)
   j.draw_line(p,p+Vector2(12+i*17%39,0),Color(shine,.3),2.,true)
 var leaf:=Color(pigment.leaf)
 match biome:
  "orchard","autumn":grove(j,biome=="autumn",ink,leaf,shine)
  "fen","reed":marsh(j,biome=="fen",ink,leaf,shine)
  _:stones(j,biome,ink,leaf,shine)
 # Near bank, kept off the focal line.
 for i in 34:
  var base:=Vector2(15+i*12.4,216)
  var height:=9.+pow(absf(i-16.)/16.,3.)*37.+7.*sin(i*1.7)
  j.draw_colored_polygon(PackedVector2Array([base+Vector2(-5,0),
   base+Vector2(11. if i<16 else -11.,-height),base+Vector2(5,0)]),ink.lerp(earth,.36))

static func petal(j,p:Vector2,reach:Vector2,color:Color)->void:
 var side:=reach.orthogonal()*.22
 var mid:=p+reach*.48
 j.draw_colored_polygon(PackedVector2Array([p,mid+side,p+reach,mid-side]),color)
 j.draw_colored_polygon(PackedVector2Array([p,mid+side,p+reach]),color.lightened(.33))

static func grove(j,autumn:bool,ink:Color,leaf:Color,shine:Color)->void:
 for side in [-1,1]:
  var root:=Vector2(220+side*132,181)
  var crown:=root+Vector2(-side*13,-95+side*11)
  j.draw_line(root-Vector2(31,0),root+Vector2(38,0),Color(ink,.32),5.,true)
  j.draw_line(root,crown,ink,11.,true)
  for k in 5:
   var bough:=crown+Vector2((k-2)*22,abs(k-2)*12+sin(k*4.)*8)
   j.draw_line(crown+Vector2(0,42),bough,ink,5.,true)
   j.draw_circle(bough,28,leaf.lerp(ink,.51),true,-1,true)
   j.draw_circle(bough-Vector2(3,10),24,leaf.lerp(ink,.21),true,-1,true)
   j.draw_circle(bough-Vector2(9,16),18,leaf,true,-1,true)
   for n in 5:
    var at:=bough+Vector2.from_angle(n*2.+k)*14.-Vector2(3,10)
    j.draw_circle(at,3.+n%2,shine if autumn else Color("ffeddf"),true,-1,true)
 for i in 18:
  var f:=i/17.
  if autumn:
   var p:=Vector2(220+cos(f*TAU*1.7)*(62-26*f),40+128*f)
   petal(j,p,Vector2.from_angle(i*1.8)*19.,Color("c13624") if i%2 else Color("f98829"))
  else:
   var p:=Vector2(134+f*166,111+sin(f*TAU)*24.+sin(i*7.)*11.)
   j.draw_circle(p,5,Color("ce7819"),true,-1,true)
   j.draw_circle(p,3.3,Color("fff479"),true,-1,true)
   petal(j,p,Vector2(-5,-9),Color("fff9da"))

static func marsh(j,fen:bool,ink:Color,leaf:Color,shine:Color)->void:
 for i in 24:
  var x:=24.+i*17.
  var base:=Vector2(x,151)
  petal(j,base,Vector2(9,-14.-17.*cos(i*1.9)),ink.lerp(leaf,.34))
 for i in 3:
  var p:=Vector2(92+i*125,176-i%2*24)
  if fen:
   j.draw_line(p-Vector2(39,0),p+Vector2(39,0),leaf.lightened(.16),6.,true)
   j.draw_circle(p-Vector2(0,20),42,Color(shine,.17),true,-1,true)
   for k in range(-3,4):
    petal(j,p,Vector2(0,-53+abs(k)*4).rotated(k*.35),shine.lerp(Color("ffe189"),abs(k)*.27))
   for k in 10:
    var mote:=p+Vector2(28.*cos(k*3.4+i),-58-k*7.)
    j.draw_circle(mote,4.,Color(shine,.23))
    j.draw_circle(mote,1.9,shine)
  else:
   var cup:=p-Vector2(0,48)
   j.draw_line(p,cup,ink,5.,true)
   for k in [-1,1]:petal(j,p,Vector2(k*37,-37),leaf)
   for k in range(-2,3):petal(j,cup,Vector2(k*14,-26),Color("d09a3e"))
   if i<2:
    for n in 17:
     var f:=(n+1)/18.
     var drop:=cup+Vector2(f*125,-23.-sin(PI*f)*57.+(i*2-1)*24*f)
     j.draw_circle(drop,2.2+n%3,Color("1e797c"),true,-1,true)
     j.draw_circle(drop-Vector2(0,1),1.6+n%3,shine,true,-1,true)

static func stones(j,biome:String,ink:Color,leaf:Color,shine:Color)->void:
 for side in [-1,1]:
  var base:=Vector2(220+side*129,185)
  for i in 5:
   var foot:=base+Vector2((i-2)*23,8*sin(i*2.))
   if biome=="prism":
    petal(j,foot,Vector2(16*(i-2),-90+abs(i-2)*25),leaf.lerp(ink,.14*i))
   else:
    var pipe:=foot-Vector2(0,76.+24.*sin(i*1.57+side*2.)+(24 if biome=="steppe" else 0))
    var stone:=ink if biome=="ember" else Color("b25b32")
    j.draw_line(pipe,foot,stone,25,true)
    j.draw_line(pipe-Vector2(7,0),foot-Vector2(7,0),stone.lightened(.15),8,true)
    j.draw_line(pipe-Vector2(12,0),pipe+Vector2(12,0),shine,7,true)
    j.draw_line(pipe-Vector2(9,0),pipe+Vector2(9,0),ink,4,true)
  for n in 18:
   var f:=n/17.
   var p:=Vector2(220.+side*(115.-f*161.),87.-40.*sin(f*PI)+side*f*46.)
   match biome:
    "prism":
     if n%2:petal(j,p,Vector2(7,17),shine if side==1 else Color("ce88ff"))
    "steppe":
     p.y+=15.+20.*sin(f*TAU)
     j.draw_line(p,p+Vector2(16,0),Color(shine,.8),2.,true)
    "ember":
     p.y=97.-57.*sin(f*PI)+13.*sin(n*7.2)
     petal(j,p,Vector2(6,8+n%8),shine if n%2 else leaf)
