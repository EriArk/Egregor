# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local navigation belongs to this hull, in the same atomic save as its fuel.
## A live dispatcher may supersede it. Never persist another pilot's helm here.
const Wire=preload("shared_flight.gd")

static func capture(f,ordered:int) -> Dictionary:
 var a=f.avionics
 var ap=f.autopilot
 var id:int=a.arrival_target if a.route>=0 else a.target
 var state:={"version":1,"target":id}
 if ordered>=0:state.target=ordered
 elif ap.mark_sector>=0:
  state.fix={"region":a.SECTORS[ap.mark_sector],"point":Wire.coords(ap.mark),"survey":ap.survey_entry}
 elif ap.destination>=0:state.target=ap.destination
 if f.mode in [f.Mode.BERTH,f.Mode.DEPARTING]:return state
 var sector:int=a.sector
 var pos:Vector3=f.location-a.ORIGINS[sector]
 var rotation:Quaternion=f.attitude.get_rotation_quaternion()
 # The charge is free. Once the tunnel opens the debit has already been made.
 # Commit to the paid entry point even if the region is still streaming.
 if a.transit>0 and a.route>=0:
  sector=a.route;pos=a.ENTRY_OFFSET;rotation=Quaternion.IDENTITY
 elif f.mode==f.Mode.LANDING:
  state.target=a.Regions.BERTH_CONTACT[f.destination]
  state.erase("fix")
  pos=f.landing_point(f.destination)+Vector3.UP*70.-a.ORIGINS[sector]
 if f.expedition.away():state.expedition=f.expedition.capture()
 state.region=a.SECTORS[sector]
 state.point=Wire.coords(pos)
 state.rotation=[rotation.x,rotation.y,rotation.z,rotation.w]
 state.pilot=ap.active() and ordered<0 and f.mode==f.Mode.FLYING
 return state

static func numbers(v:Variant,count:int,limit:float)->bool:
 if not v is Array or v.size()!=count:return false
 for n in v:
  if not (n is float or n is int) or not is_finite(n) or absf(n)>limit:return false
 return true

static func place(f,state:Dictionary)->bool:
 var a=f.avionics
 var sector:int=a.SECTORS.find(state.get("region"))
 if sector<0 or not numbers(state.get("point"),3,a.Regions.FLIGHT_RADIUS):return false
 var pos:=Wire.vector(state.point)
 if pos.length()>a.Regions.FLIGHT_RADIUS:return false
 var rotation:Variant=state.get("rotation")
 if not numbers(rotation,4,1.001):return false
 var q:=Quaternion(rotation[0],rotation[1],rotation[2],rotation[3])
 if absf(q.length_squared()-1.)>.002:return false
 f.enter_region(sector)
 var absolute:Vector3=a.ORIGINS[sector]+pos
 if f.hits_island(absolute) or f.hits_structure(absolute+Vector3.UP*.1,absolute):
  absolute=a.ORIGINS[sector]+a.ENTRY_OFFSET
 a.sector=sector;f.mode=f.Mode.FLYING
 f.lab.staff_visible(false)
 f.location=absolute;f.attitude=Basis(q.normalized())
 # Do not accelerate unattended on loading a manual flight.
 f.velocity=Vector3.ZERO;f.throttle=0.;a.cruise=false
 a.select(a.Regions.GATE_CONTACT[sector])
 a.update_traffic(0);f.sync_view()
 return true

static func restore(f,saved:Dictionary,away:bool) -> void:
 if away or f.remote_helm:return
 var a=f.avionics
 var w=a.world
 var state:Variant=saved.get("navigation")
 if not state is Dictionary or state.get("version")!=1:state={}
 if state.has("region") and not place(f,state):state={}
 if state.get("expedition") is Dictionary:
  f.expedition.restore(f,state.expedition)
  if f.expedition.away():return
 var fly:bool=state.get("pilot")==true and f.mode==f.Mode.FLYING
 var fix:Variant=state.get("fix")
 if fix is Dictionary and numbers(fix.get("point"),3,a.Regions.FLIGHT_RADIUS):
  var region:int=a.SECTORS.find(fix.get("region"))
  if region>=0 and f.autopilot.set_mark(f,region,Wire.vector(fix.point),fix.get("survey")==true):
   if fly:f.autopilot.resume(f)
   return
 # Legacy profiles have a contract but no chart selection. Preserve an explicit
 # diversion when there is one, including a target in a different region.
 var id:Variant=state.get("target")
 if not w.whole(id,0,a.CATALOG.size()-1) or int(id) not in a.chart_contacts(a.CATALOG[int(id)].sector):
  id=w.orbital.destination()
  var key:String=w.cargo_contract()
  if id<0 and not key.is_empty():
   var job:Dictionary=w.jobs[key]
   id=job.dest if job.phase=="aboard" else job.source
 if id<0 or (f.mode==f.Mode.BERTH and id==a.Regions.BERTH_CONTACT[f.berth]):return
 if a.navigate_to(int(id)):
  if fly:f.autopilot.resume(f)
  else:a.reply_time=0
