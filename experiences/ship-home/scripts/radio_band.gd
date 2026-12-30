# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Harbour=preload("broadcast/harbour.gd")
const Siskin=preload("siskin/radio.gd")
## A stable band for each region. One nearby transmitter per band keeps
## overlapping sources legible. Unrelated arrivals never move a frequency.
const BANDS=["station","ship","request","fauna","hostile","capsule","echo","visitor"]
const REACH={"station":15500.,"ship":6800.,"fauna":4400.,"hostile":4500.,"capsule":5200.,"echo":6400.,"visitor":2100.}
const LOW=88.
const HIGH=108.
const CAPTURE=.16
const WIDTH=1.06
var channels:Array[Dictionary]=[]

static func band_of(a,id:int)->String:
 var entry:Dictionary=a.CATALOG[id]
 if entry.has("visitor"):return "visitor" if id==a.Regions.BEACON else ""
 match entry.kind:
  "ship":return "ship" if a.world.FLEET.has(id) else ""
  "signal","relic":return "echo"
  "hostile":return "" if id==a.hostile_id and a.disabled_time>0 else "hostile"
 return entry.kind if REACH.has(entry.kind) else ""

func sample(a):
 channels.clear()
 if not a.enabled[2] or a.transit>0:return
 var nearest:={}
 for id in a.contacts():
  var kind:=band_of(a,id)
  if kind.is_empty():continue
  var distance:float=a.range_to(id)
  if distance>REACH[kind] or (nearest.has(kind) and nearest[kind].distance<=distance):continue
  var tone:=kind
  if kind=="capsule" or (kind=="ship" and a.local_distress(id)):tone="rescue"
  nearest[kind]={"kind":kind,"tone":tone,"source":id,"key":kind+"/"+str(id),"distance":distance,"reach":REACH[kind]}
 var packet:Dictionary=a.world.calls.carrier(a)
 if not packet.is_empty():nearest.request=packet
 var distress:=Siskin.carrier(a,a.world.calls.RANGE_M)
 if not distress.is_empty():nearest.siskin=distress
 for kind in nearest:
  var row:Dictionary=nearest[kind]
  row.mhz=frequency(a.sector,kind,row.key)
  row.elevation=float(int(("antenna/v1/%d/"%a.sector+str(row.key)).hash()%145)-72)
  row.power=1.-.46*clampf(row.distance/row.reach,0.,1.)
  channels.append(row)
 channels.sort_custom(func(l,r):return l.mhz<r.mhz)

static func frequency(region:int,kind:String,key:String)->float:
 # The adjacent slots centre on 96.7 and 99.2 with at most 0.4 MHz jitter.
 # Keep the original permutation and leave room for both moving carriers.
 if key==Siskin.KEY:return 98.
 var prefix:="radio/v1/%d/"%region
 var slot:=posmod(BANDS.find(kind)*3+(prefix.hash()%BANDS.size()),BANDS.size())
 return LOW+1.2+slot*2.5+((prefix+key).hash()%9-4)*.1

func closest(mhz:float)->Dictionary:
 var best:={}
 var delta:=WIDTH
 for channel in channels:
  var next:=absf(mhz-channel.mhz)
  if next<delta:best=channel;delta=next
 return best

static func quality(mhz:float,row:Dictionary)->float:
 if row.is_empty():return 0.
 return 1.-smoothstep(.05,WIDTH,absf(mhz-row.mhz))

static func aligned(mhz:float,row:Dictionary)->bool:
 return not row.is_empty() and absf(mhz-row.mhz)<=CAPTURE

# The freight label names the job, including the empty leg to its source.
# Keep special calls with their own transmitter.
static func ship_report(w,id:int)->String:
 if not w.ships.has(str(id)) or (id==w.R.SISKIN and not w.siskin.released()):return w.transmission(id)
 var ship:Dictionary=w.ships[str(id)]
 var labels:={"idle":"Standing by for a run","fuel_stop":"Heading for the pumps","flight":"Under way",
  "queue":"Waiting for a berth","service":"Transferring cargo","distress":"Drive’s out"}
 if not labels.has(ship.phase):return w.transmission(id)
 var parts:=PackedStringArray([Harbour.t("Drive damaged" if ship.raided and ship.phase=="flight" else labels[ship.phase])])
 if w.jobs.has(ship.job):parts.append(Harbour.goods(w.GOODS[w.jobs[ship.job].good]))
 parts.append(Harbour.place(w.R.CONTACTS[w.destination(id)].name))
 parts.append(Harbour.t("Fuel %d/%d")%[ship.fuel,w.HAULER_TANK])
 return " · ".join(parts)

# Read current public information only after tuning. Beacon identity and
# unlock still belong to the optical encounter. No simulated discoveries.
static func readout(a,row:Dictionary)->Array:
 var w=a.world
 var id:int=row.source
 var title:String=a.CATALOG[id].name
 var detail:=""
 match row.kind:
  "station":
   title=Harbour.place(title)
   detail=w.bulletin(a.sector).get_slice("\n",0)
   if detail=="No recent arrivals.":detail=Harbour.L.t(detail,"quilt-signs")
   if w.ports.has(str(id)):
    detail=preload("trade_office/stock.gd").radio(w,id)+"\n"+detail
  "ship":
   if a.sky and a.sky.has(id):
    var lane=a.sky.lanes[id]
    detail=Harbour.t("Inbound · %s" if lane[3]==1 else "Holding · %s")%Harbour.place(a.CATALOG[lane[2] if lane[3]==1 else lane[1]].name)
   else:detail=ship_report(w,id)
  "fauna":detail=Harbour.t("Two tones, in step. Move closer to scan the creature.")
  "hostile":detail=Harbour.t("Encrypted traffic. We have a fix on the transmitter, nothing more.")
  "capsule":detail=Harbour.t("Distress beacon. Close to 850 m and hail the pod.")
  "echo":detail=Harbour.t("The echo keeps coming back on the same carrier. That marks the source.")
  "visitor":
   if not w.lumi:title=Harbour.t("Unknown harmonic")
   detail=Harbour.t("The light flashes in time with the signal. Close to 420 m." if not w.lumi else "That familiar call from Pale Harbour.")
 return [title,detail]
