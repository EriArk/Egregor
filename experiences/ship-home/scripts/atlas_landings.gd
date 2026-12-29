# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An address belongs either to an existing civil row or to this pilot's
## own work at that exact site. Never turn guessed numbers into discoveries.
const Plan=preload("atlas_region_plan.gd")
const Card=preload("atlas_card.gd")
const Symbols=preload("bridge_symbols.gd")
const REMOTE:="Distant regions"
const TRAMS:="Tram stops"
const ALL:="All places"
const LETTERS:="abcdef"
const TAG:={"station":"Stations","island":"Islands"}
var civil:Dictionary[int,Dictionary]={}
var chart:Plan.Atlas
var routes:Array[Dictionary]=[]
var logbook

func reset()->void:
 civil.clear();routes.clear()
 chart=null
 logbook=null

func register(atlas:Plan.Atlas,book,rows:Array[Dictionary])->void:
 reset()
 chart=atlas
 logbook=book
 for row in rows:
  if row.level==2 and row.zone>=0 and not chart.ports.has(row.id):
   civil[row.id]=row

static func written(book,id:int)->bool:
 return book!=null and (book.sites.has(id) or book.studies.has(id) or book.springs.records.has(id) or book.yards.records.has(id) or book.album.includes(id) or id==book.prospect or id==book.order)

func exact(key:String,tag:String)->Dictionary:
 if not chart or key.length()<4 or key.length()>7 or not key.begins_with("eg"):return {}
 var slot:=LETTERS.find(key.right(1))
 if slot<0:return {}
 var code:=key.substr(2,key.length()-3)
 if not code.is_valid_int() or code.begins_with("+"):return {}
 var region:=code.to_int()-1
 var id:=region*6+slot
 if not civil.has(region):
  if id<24 or not written(logbook,id):return {}
  if region>=chart.zones.size() or chart.zones[region]>=0:return {}
 var kind:=Plan.kind_at(chart,region,slot)
 if kind.is_empty() or (tag!=ALL and tag!=REMOTE and tag!=TAG.get(kind,"")):return {}
 return destination(region,slot,kind)

func destination(region:int,slot:int,kind:String)->Dictionary:
 var id:=region*6+slot
 var row:Dictionary=civil.get(region,{"id":region,"zone":-1,"parent":-1,"level":2,"contact":-1}).duplicate()
 row.key="site%d"%id
 row.title=chart.title(region)+" "+Plan.LABELS[slot]
 row.slot=slot
 row.nature=kind
 row.count=0
 row.icon=Symbols.contact(kind) if kind in ["station","island"] else "modules"
 return row

static func stops(book,atlas:Plan.Atlas,region:int)->Array[int]:
 var list:Array[int]=[]
 var settled:=atlas.zones[region]>=0
 for slot in Plan.echo_count(atlas,region):
  if book.staffed(Plan.kind_at(atlas,region,slot),settled,region*6+slot):list.append(slot)
 return list

# Only ready towns in the captain's existing log can contribute a personal
# line. The usual search tree and every story overlay stay independent.
func timetable()->Array[Dictionary]:
 if not routes.is_empty() or not chart:return routes
 var known:=civil.keys()
 var added:={}
 for id:int in logbook.sites:
  if logbook.stage(id)!=2:continue
  var region:=floori(id/6.)
  if not added.has(region):
   added[region]=true
   known.append(region)
 known.sort()
 var priority:int=logbook.passengers.goal(logbook.passengers.target)
 for region:int in known:
  var calls:=stops(logbook,chart,region)
  if calls.size()<2:continue
  for slot in calls:
   var row:=destination(region,slot,Plan.kind_at(chart,region,slot))
   row.calls=calls
   if region*6+slot==priority:routes.push_front(row)
   else:routes.append(row)
 return routes

static func connections(c,row:Dictionary,book,lines:Array[Dictionary])->void:
 if row.nature not in ["island","station"]:return
 if not row.has("calls"):row.calls=stops(book,c.scene.catalog,row.id)
 if row.calls.size()<2 or row.slot not in row.calls:return
 var others:=PackedStringArray()
 for slot:int in row.calls:
  if slot!=row.slot:others.append(Plan.LABELS[slot])
 lines.append(Card.entry(Card.t("Tram to %s")%", ".join(others),c.SEA))
 var id:int=row.id*6+row.slot
 var guests=book.passengers
 if guests.target>=0 and guests.goal(guests.target)==id:
  var person:String=guests.person(guests.target)
  lines.append(Card.entry(guests.t("Welcome %s" if guests.arrived else "Reserved for %s")%person,c.GOLD))
 elif guests.records.has(id):lines.append(Card.entry(Card.t("Exchange with %s")%guests.person(id),c.INK))
 if book.towing:lines.append(Card.entry(guests.t("Finish the escort before boarding"),c.GOLD))

# Only four to six cheap type lookups per civil region, cached with its
# directory row. A later language change translates these keys at draw time.
static func groups(atlas:Plan.Atlas,row:Dictionary)->Dictionary:
 if not row.has("landings"):
  var list:={}
  for i in Plan.echo_count(atlas,row.id):
   var kind:=Plan.kind_at(atlas,row.id,i)
   if not list.has(kind):list[kind]=PackedStringArray()
   list[kind].append(Plan.LABELS[i])
  row.landings=list
 return row.landings

# The civil close-up covers a thin strip on one side of the disc.
# A personal sounding may be anywhere within the full chart radius.
const CENTRE:=Vector2(704,223)
const RADIUS:=58.
static func project(p:Vector3)->Vector2:
 return CENTRE+Vector2(p.x,p.z)*(RADIUS/Plan.Atlas.RADIUS)

static func draw_log(c,atlas:Plan.Atlas,row:Dictionary)->void:
 var place:=atlas.positions[row.id]
 c.draw_circle(CENTRE,RADIUS,Color(c.SEA,.07))
 for radius in [RADIUS*.5,RADIUS]:
  c.draw_arc(CENTRE,radius,0.,TAU,48,c.BORDER,1.5,true)
 for arm in [Vector2.RIGHT,Vector2.DOWN]:
  c.draw_line(CENTRE-arm*RADIUS,CENTRE+arm*RADIUS,c.BORDER,1.,true)
 for port:int in atlas.ports:
  c.draw_circle(project(atlas.positions[port]),2.25,c.SEA,true,-1.,true)
 c.marker_ring(project(place),5.,c.GOLD)
 Card.label(c,Vector2(792,214),Card.t("Outside jump network"),c.GOLD,20,301)
 Card.label(c,Vector2(792,248),"X %+.0f    Y %+.0f    Z %+.0f"%[place.x,place.y,place.z],c.INK,18,301)

static func stop(book,row:Dictionary,lines:Array[Dictionary],c)->void:
 var id:int=6*row.id+row.slot
 var caption:String
 match row.nature:
  "station":caption=book.t("Flight office")
  "island":
   caption=book.t("Trade post") if row.zone>=0 else book.status(id)
   if book.yards.running(id) or book.yards.ready(id):caption+="   ·   "+book.Yards.Lang.t("Workshop","frontier-workshop")
  _:caption=book.t("Survey complete" if book.studies.get(id,0)==63 else "Signal survey")
 var kind:String=Card.t("Signal" if row.nature in ["tear","knot"] else str(row.nature).capitalize())
 lines.append(Card.entry(kind+"   ·   "+caption,c.INK))
 if row.nature!="island":return
 var water:String="Underground spring"
 match book.springs.value(id):
  book.Springs.VEIN:water="Touch the spring"
  book.Springs.WATER:water="Sound the mineral vein"
  book.Springs.BOTH:water="Water and stone sing together"
 lines.append(Card.entry(book.Springs.t(water),c.SEA))

static func describe(c,row:Dictionary,lines:Array[Dictionary])->void:
 var f=c.helm.f
 var book=f.get_parent().store.frontier
 if row.has("slot"):
  stop(book,row,lines,c)
  connections(c,row,book,lines)
 else:
  var landings:=groups(c.scene.catalog,row)
  for kind:String in landings:
   lines.append(Card.entry(Card.t(kind.capitalize())+"    "+", ".join(landings[kind]),c.INK))
 lines.append(Card.entry(Card.t("Solo flight outside the network"),c.GOLD))
 if f.expedition.region==row.id:
  lines.append(Card.entry(Card.t("Already here"),c.INK))
 else:
  var due:=0 if book.paid_for(row.id) else int(c.helm.a.JUMP_COST)
  lines.append(Card.entry(Card.t("Fuel %d   ·   Free return to the network")%due,c.INK))

