# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Station A retains one regular ferry while guiding a new one in. The
## switch happens only after the crew acknowledges a fully latched ship.
const Lang=preload("../game_language.gd")
const Plan=preload("../atlas_region_plan.gd")
const Lights=preload("pilotage.gd")
const Terminal=preload("terminal.gd")
const PREFIX:="frontier/skyport/"
const HISTORY:="frontier/skiff/"
const INTERVAL:=180
# port -> [island on the regular line or -1, requested island or -1, lights]
var records:Dictionary[int,Array]={}
var _routes:Dictionary[int,int]={}
var terminal:=Terminal.new()

static func t(line:String)->String:return Lang.t(line,"frontier-skyport")
static func key(port:int,old:=false)->String:return (HISTORY if old else PREFIX)+str(port)
func line(port:int)->int:return records[port][0] if records.has(port) else -1
func incoming(port:int)->int:return records[port][1] if records.has(port) else -1
func lit(port:int)->int:return records[port][2] if records.has(port) else 0
func linked(stop:int)->int:
 return _routes[stop] if _routes.has(stop) else terminal.serving(stop)

func interval(stop:int,normal:int)->int:
 var extra:=terminal.serving(stop)>=0
 if extra and _routes.has(stop):return mini(normal,Terminal.EXPRESS)
 return mini(normal,INTERVAL) if extra or _routes.has(stop) else normal

func frequency(stop:int)->String:
 if interval(stop,INTERVAL)==Terminal.EXPRESS:return Terminal.t("Barter every 120 s")
 return t("Barter every 180 s")

static func station(book,port:int)->bool:
 return port>=24 and port<book.LIMIT and port%6==0 and Plan.kind_at(book.catalogue(),floori(port/6.),0)=="station"

static func allows(book,sites:Dictionary,port:int,stop:int)->bool:
 if not station(book,port) or not book.Yards.valid_site(book,sites,stop):return false
 return book.Yards.source(book,stop)==port

static func stops(book,port:int)->Array[int]:
 var list:Array[int]=[]
 if not station(book,port):return list
 for i in range(1,6):
  if allows(book,book.sites,port,port+i):list.append(port+i)
 # Only established settlements and actual connected colonies have a
 # dispatcher. A survey, a launch in flight or a camp is not an offer.
 var far:Array[int]=[]
 for id:int in book.sites:
  if book.sites[id]==8 and floori(id/6.)!=floori(port/6.) and allows(book,book.sites,port,id):far.append(id)
 far.sort()
 list.append_array(far)
 return list

func _replace(port:int,regular:int,pending:int,count:int)->void:
 var prior:=line(port)
 if prior>=0:_routes.erase(prior)
 if regular<0 and pending<0:
  records.erase(port)
  return
 records[port]=[regular,pending,count]
 if regular>=0:_routes[regular]=port

func payload()->Array:
 var data:=[]
 for port:int in records:
  var row:=[port,line(port),incoming(port),lit(port)]
  if terminal.phase(port)!=Terminal.VACANT:row.append(terminal.receipt(port))
  data.append(row)
 return data

func restore(book,sites:Dictionary,data:Variant)->bool:
 if not data is Array or data.size()>Plan.Atlas.SETTLED:return false
 var checked:Dictionary[int,Array]={}
 var paired:Dictionary[int,int]={}
 var works:=Terminal.new()
 for row in data:
  if not row is Array or row.size() not in [4,5]:return false
  for i in 4:
   var x:Variant=row[i]
   if not book.number(x) or x< -1 or x>=book.LIMIT:return false
  var port:=int(row[0])
  var regular:=int(row[1])
  var pending:=int(row[2])
  var count:=int(row[3])
  if checked.has(port) or regular==pending or not station(book,port):return false
  if count<0 or count>3 or (pending<0 and count!=0):return false
  if regular!=-1:
   if paired.has(regular) or not allows(book,sites,port,regular):return false
   paired[regular]=port
  if pending!=-1 and not allows(book,sites,port,pending):return false
  if row.size()==5 and (regular<0 or not works.restore_order(book,sites,port,row[4])):return false
  checked[port]=[regular,pending,count]
 records=checked;_routes=paired;terminal=works
 return true

func mark(ship,port:int)->bool:
 var book=ship.store.frontier
 if self!=book.berths or not book.available(ship) or not records.has(port):return false
 if not book.mark(ship,port):return false
 if ship.frontier.active and ship.frontier.id==port:ship.frontier.harbour.guide(ship.frontier)
 return true

func change(ship,action:String,port:int,stop:int,lane:=-1)->String:
 var store=ship.store
 var book=store.frontier
 var v=ship.frontier
 var err:String=book.t("Check the current assignment")
 if self!=book.berths or ship.profile=="" or store.owner!=ship.profile or ship.paused:return err
 if not book.available(ship):return book.t("Solo flight required")
 if not v.active or not v.visiting or v.id!=port or v.ship!=ship or not v.harbour.inside():return err
 var trip=ship.flight.expedition
 if trip.region!=floori(port/6.) or trip.selected!=0 or not trip.plan or trip.plan.id!=trip.region:return err
 if v.entry.kind!="station" or v.entry.key!=trip.plan.echoes[0].key or not allows(book,book.sites,port,stop):return err
 if v.contact.is_empty() or v.nearby()!=v.contact:return err
 var old:=line(port)
 var next:=incoming(port)
 var count:=lit(port)
 var craft:Lights=v.harbour.flight
 var deed = preload("../pilot_deeds/deeds.gd").watch(ship,"ferry",port)
 var item:=[old,next,count]
 match action:
  "sky_call":
   if v.contact not in ["sky_officer","sky_map","sky_signal"] or next>=0 or old==stop:return err
   item=[old,stop,0]
  "sky_light":
   if v.contact!="sky_signal" or next!=stop or craft.destination!=stop or count!=craft.step:return err
   if count>=3 or craft.held or lane<0 or craft.wanted()!=lane:return err
   if Lights.CALLS[Lights.pattern(port,stop)][count]!=lane:return err
   item=[old,next,count+1]
  "sky_berth":
   if v.contact!="sky_signal" or next!=stop or count!=3 or craft.destination!=stop:return err
   if craft.phase!=Lights.BERTH or craft.step!=3 or not v.confirm:return err
   item=[next,-1,0]
  "sky_release":
   if next!=stop or not v.confirm or v.contact not in ["sky_officer","sky_map","sky_signal"]:return err
   item=[old,-1,0]
  _:return err
 var prior:=[store.tracked_job,store.region_state,store.systems,store.suit,store.meadows,store.territories,book.pin]
 _replace(port,item[0],item[1],item[2])
 if not records.has(port) and book.pin==port:book.pin=-1
 if item[1]<0:
  if store.tracked_job==key(port):store.tracked_job=""
 elif store.tracked_job.is_empty():store.tracked_job=key(port)
 if deed.save():return ""
 _replace(port,old,next,count)
 store.tracked_job=prior[0];store.region_state=prior[1];store.systems=prior[2]
 store.suit=prior[3];store.meadows=prior[4];store.territories=prior[5];book.pin=prior[6]
 return book.t("Save failed. Nothing changed.")

func active_keys(keys:Dictionary)->void:
 terminal.active_keys(keys)
 for port:int in records:
  if incoming(port)>=0:keys[key(port)]=true

func card(book,port:int,archive:bool)->Dictionary:
 var destination:=line(port) if archive else incoming(port)
 if destination<0:return {}
 var count:=3 if archive else lit(port)
 var a:String=book.address(port)
 var b:String=book.address(destination)
 var steps:=[]
 var sequence:Array=Lights.CALLS[Lights.pattern(port,destination)]
 for i in 3:steps.append([t(Lights.LAMP_NAMES[sequence[i]]),i<count])
 steps.append([t("Welcome the ferry"),archive])
 var tip:=t("Regular service to %s")%b if archive else t("At the signal desk") + "  ·  "+str(steps[count][0])
 return {"key":key(port,archive),"skyport":port,"frontier":port,
  "title":t("Light the way")+"  ·  "+a,"tip":tip,"art":"receiver","goal":-1,"steps":steps,
  "pay":0,"drop":"","locked":"","origin":a,"endpoint":b}

func pages(book,out:Array,archive:bool,compact:bool)->void:
 terminal.pages(book,out,archive,compact)
 for port:int in records:
  if (line(port) if archive else incoming(port))<0:continue
  out.append({"key":key(port,archive),"field_card":port} if compact else card(book,port,archive))
