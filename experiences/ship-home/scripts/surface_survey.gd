# SPDX-License-Identifier: GPL-3.0-only
# Ship Home adaptation of Pioneer Scout/ScanManager, copyright 2008-2026 Pioneer Developers.
extends RefCounted
const R:=preload("res://scripts/egregore_regions.gd")
# Target contact => commissioning station, research title, measured feature, landing report.
static var BRIEFS:Dictionary={
 18:[15,"Tidal nursery","Trace the flooded reed beds.","The paired channels enclose a sheltered nursery above the spill."],
 19:[16,"Rift sounding","Map the shear between the two banks.","The deepest return follows the inner bank of the rift."],
 20:[17,"Caldera assay","Trace the exposed mineral rim.","The outer rim exposes the longest continuous ore seam."]}.merged(R.frontier.briefs)
const Terms=preload("survey_pay/terms.gd")
const SIDE:=Terms.SIDE
const REQUIRED:=Terms.REQUIRED
const MIN_ALT:=28.0
const MAX_ALT:=85.0
const APERTURE:=0.60
var active:=-1
var mask:=0
var reports:Dictionary={}
var deferred:Dictionary={}
var contracts:Dictionary={}
var _world:WeakRef
var _focus:Dictionary={}
var hint:=""
var fix:=Vector2.INF

func _init(world=null) -> void:
 if world!=null:_world=weakref(world)

func _owner():
 return _world.get_ref() if _world else null

func surveyed(bits:int) -> int:
 var total:=0
 while bits>0:
  bits=bits&(bits-1);total+=1
 return total

func ready() -> bool:return active>=0 and valid_mask(mask) and surveyed(mask)>=REQUIRED

func fee(id:int)->int:
 if not BRIEFS.has(id):return 0
 var key:=str(id)
 if contracts.has(key):return int(contracts[key].fee)
 return Terms.price(id,BRIEFS[id][0])

func reserved(id:int)->int:
 return int(contracts.get(str(id),{}).get("held",0))

func paid(id:int)->int:
 return fee(id) if reports.has(str(id)) and contracts.get(str(id),{}).get("paid",false) else 0

func progress(id:int)->int:
 return mask if id==active else int(reports.get(str(id),deferred.get(str(id),0)))

func quote(id:int)->Dictionary:
 if not BRIEFS.has(id) or reports.has(str(id)):return {}
 return {"id":id,"site":BRIEFS[id][0],"pay":fee(id),"mask":progress(id),
  "held":reserved(id),"active":active==id,"later":deferred.has(str(id))}

# Only the selected, unsigned card has a temporary priority. The actual
# deposit moves into contracts at signing, never into a second world fund.
func reading(port:int)->int:
 if _focus.is_empty() or _focus.site!=port:return 0
 var pc=_focus.pc.get_ref()
 if not pc or not pc.visible or pc.page not in [pc.BOARD,pc.RESEARCH] or pc.index<0 or pc.index>=pc.items.size() \
   or pc.items[pc.index].id!="sounding-"+str(_focus.id) or pc.freight_port()!=port or pc.visiting() \
   or pc.ship.flight.avionics.world!=_owner() or pc.ship.profile!=_focus.profile \
   or not pc.ship.store.writable or pc.ship.crew.bridge.guest or pc.ship.flight.remote_helm \
   or not pc.ship.store.pilot or pc.ship.store.pilot.get_instance_id()!=_focus.session \
   or pc.ship.store.pilot.world!=_owner() or pc.ship.store.pilot.actor!=_focus.actor \
   or active>=0 or reserved(_focus.id)>0 or reports.has(str(_focus.id)):
  _focus={}
  return 0
 return _focus.pay

func watch(pc,id:int)->void:
 if not _focus.is_empty() and _focus.id==id and _focus.pc.get_ref()==pc and reading(_focus.site)>0:return
 _focus={}
 if active>=0 or reserved(id)>0 or not pc.ship.store.pilot or not funded(id):return
 _focus={"pc":weakref(pc),"id":id,"site":BRIEFS[id][0],"pay":fee(id),"profile":pc.ship.profile,
  "session":pc.ship.store.pilot.get_instance_id(),"actor":pc.ship.store.pilot.actor}

func funded(id:int)->bool:
 if not BRIEFS.has(id) or reports.has(str(id)):return false
 if reserved(id)>0:return true
 var w=_owner()
 var port:int=BRIEFS[id][0]
 if not w or not w.ports.has(str(port)):return false
 # available_credits already covers freight, workshops, trade and the
 # captain's selected dock shift. Leave the same wage and galley margin
 # as a fresh freight listing when offering a new commission.
 var priority:=reading(port)
 if priority>0 and _focus.id==id:return w.available_credits(port)+priority>=fee(id)
 return w.new_work_budget(port)>=fee(id)

func take(id:int,port:int)->bool:
 if active>=0 or not BRIEFS.has(id) or BRIEFS[id][0]!=port or not funded(id):return false
 var w=_owner()
 if not w:return false
 var key:=str(id)
 var terms:Dictionary=contracts[key] if contracts.has(key) else Terms.terms(id,port)
 if not Terms.valid(terms,id,port,false,false):return false
 _focus={}
 if terms.held==0:
  if w.available_credits(port)<terms.fee:return false
  w.ports[str(port)].credits-=int(terms.fee)
  terms.held=int(terms.fee)
 contracts[key]=terms
 active=id;mask=int(deferred.get(key,0));deferred.erase(key);reset_pass()
 return true

func resume(id:int)->bool:
 return BRIEFS.has(id) and deferred.has(str(id)) and take(id,BRIEFS[id][0])

func postpone(id:int)->bool:
 if id<0 or id!=active:return false
 deferred[str(id)]=mask
 active=-1;mask=0;reset_pass()
 return true

# Declining a signed commission releases the money exactly once. The
# captain can still bring the same chart back for a newly funded signing.
func cancel(id:int)->bool:
 var key:=str(id)
 var w=_owner()
 if not w or not BRIEFS.has(id) or not contracts.has(key) or (active!=id and not deferred.has(key)):return false
 if not Terms.valid(contracts[key],id,BRIEFS[id][0],active==id,false):return false
 if active==id:postpone(id)
 elif reserved(id)==0:return false
 var terms:Dictionary=contracts[key]
 w.ports[str(terms.site)].credits+=int(terms.held)
 terms.held=0
 return true

func file(port:int)->bool:
 if not ready() or not BRIEFS.has(active) or BRIEFS[active][0]!=port:return false
 var w=_owner()
 var key:=str(active)
 var terms:Dictionary=contracts.get(key,{})
 if not w or reports.has(key) or not Terms.valid(terms,active,port,true,false):return false
 if terms.held>0:
  w.captain_credits+=int(terms.held)
  terms.held=0
 elif not funded(active) or w.pay_local(port,int(terms.fee))!=terms.fee:return false
 terms.paid=true
 reports[key]=mask;active=-1;mask=0;reset_pass()
 return true

# The controller supplies its existing deed/save call. Restore the two
# purses, progress, receipt and current pass together on a failed write.
func commit(op:String,id:int,port:int,write:Callable)->bool:
 var w=_owner()
 if not w or not write.is_valid() or not BRIEFS.has(id) or BRIEFS[id][0]!=port or not w.ports.has(str(port)):return false
 var before:=save()
 var cash:int=w.captain_credits
 var till:int=w.ports[str(port)].credits
 var prior_fix:=fix
 var prior_hint:=hint
 var changed:=false
 match op:
  "take":changed=take(id,port)
  "file":changed=id==active and file(port)
  "resume":changed=resume(id)
  "postpone":changed=postpone(id)
  "cancel":changed=deferred.has(str(id)) and cancel(id)
 if not changed:return false
 if write.call():return true
 w.ports[str(port)].credits=till
 w.captain_credits=cash
 restore(before);fix=prior_fix;hint=prior_hint
 return false

func reset_pass() -> void:
 fix=Vector2.INF;hint=""

func save() -> Dictionary:
 return {"active":active,"mask":mask,"reports":reports.duplicate(),"deferred":deferred.duplicate(),
  "contracts":contracts.duplicate(true)}

static func integer(v:Variant) -> bool:
 return (v is int or v is float) and is_finite(v) and v==int(v)

static func valid_mask(v:Variant) -> bool:
 return integer(v) and v>=0 and v<(1<<(SIDE*SIDE))

func valid(v:Variant) -> bool:
 if not v is Dictionary or not integer(v.get("active")) or not valid_mask(v.get("mask")) or not v.get("reports") is Dictionary:return false
 if v.active==-1:
  if v.mask!=0:return false
 elif not BRIEFS.has(int(v.active)) or v.reports.has(str(int(v.active))):return false
 var held:Variant=v.get("deferred",{})
 if not held is Dictionary or held.size()>BRIEFS.size():return false
 for key in held:
  if not key is String or not BRIEFS.has(int(key)) or str(int(key))!=key or not valid_mask(held[key]):return false
  if int(key)==v.active or v.reports.has(key):return false
 for key in v.reports:
  if not key is String or not BRIEFS.has(key.to_int()) or str(key.to_int())!=key:return false
  if not valid_mask(v.reports[key]) or surveyed(v.reports[key])<REQUIRED:return false
 if not v.has("contracts"):return true
 var book:Variant=v.contracts
 if not book is Dictionary or book.size()!=held.size()+v.reports.size()+int(v.active>=0):return false
 for key in book:
  if not key is String or not BRIEFS.has(int(key)) or str(int(key))!=key:return false
  if int(key)!=v.active and not held.has(key) and not v.reports.has(key):return false
  if not Terms.valid(book[key],int(key),BRIEFS[int(key)][0],int(key)==v.active,v.reports.has(key)):return false
 return true

func escrow(v:Variant)->int:
 if not valid(v):return -1
 var total:=0
 for row:Dictionary in v.get("contracts",{}).values():total+=int(row.held)
 return total

func restore(v:Dictionary) -> void:
 active=int(v.active);mask=int(v.mask);reports=v.reports.duplicate()
 for key in reports:reports[key]=int(reports[key])
 deferred=v.get("deferred",{}).duplicate()
 for key in deferred:deferred[key]=int(deferred[key])
 contracts=v.get("contracts",{}).duplicate(true)
 if not v.has("contracts"):
  for id:int in BRIEFS:
   var key:=str(id)
   if id==active or deferred.has(key) or reports.has(key):
    contracts[key]=Terms.terms(id,BRIEFS[id][0],true,reports.has(key))
 for row:Dictionary in contracts.values():
  for field in ["v","site","target","fee","held"]:row[field]=int(row[field])
 _focus={}
 reset_pass()

func cell_size(id:int) -> float:return Terms.cell_size(id)

func ground_height(coast,flat:Vector2) -> float:
 var land:Array=R.ISLANDS[active]
 var polar:=Vector2(flat.x,flat.y/0.9)
 var fraction:float=polar.length()/(land[0]*coast.headland(polar.angle(),land[1]))
 return maxf(coast.SEA_Y,coast.relief(flat,land[0],land[1],fraction,land[2]))

# Fly adjacent strips in alternating directions, skipping cells already recorded.
func next_cell() -> int:
 if active<0 or ready():return -1
 for row in SIDE:
  for column in SIDE:
   var i:=row*SIDE+(column if row%2==0 else SIDE-1-column)
   if not (mask&(1<<i)):return i
 return -1

func guiding_cell(flight) -> int:
 if not flight.autopilot.survey_entry or flight.autopilot.active() or hint.is_empty():return -1
 if active<0 or flight.avionics.sector!=R.CONTACTS[active].sector:return -1
 return next_cell()

func bearing(flight,i:int) -> Vector3:
 var delta:Vector3=R.contact_position(active,0)+R.ISLAND_OFFSET-flight.location
 var step:=cell_size(active)
 # Steer laterally. Altitude is relative to terrain, shown separately as AGL.
 return Vector3(delta.x+(i%SIDE-2)*step,0,delta.z+(floori(float(i)/SIDE)-2)*step)

func entry_heading(sector:int,entry:Vector3) -> Vector3:
 if active>=0 and R.CONTACTS[active].sector==sector and entry.x>R.CONTACTS[active].p.x+R.ISLAND_OFFSET.x:
  return Vector3.LEFT
 return Vector3.RIGHT

func plot_entry(flight) -> bool:
 var i:=next_cell()
 if i<0:return false
 var row:=floori(float(i)/SIDE)
 var cell:=cell_size(active)
 var flat:=Vector2((-2.65 if row%2==0 else 2.65)*cell,(row-2)*cell)
 var center:Vector3=R.CONTACTS[active].p+R.ISLAND_OFFSET
 var local:=center+Vector3(flat.x,ground_height(flight.coast,flat)+60.0,flat.y)
 if not flight.autopilot.set_mark(flight,R.CONTACTS[active].sector,local,true):return false
 if flight.avionics.sector==R.CONTACTS[active].sector:flight.avionics.select(active)
 reset_pass()
 return true

func update_pass(flight,previous:Vector3,current:Vector3) -> bool:
 if active<0 or ready():return false
 if R.CONTACTS[active].sector!=flight.avionics.sector:
  reset_pass();return false
 var center:Vector3=R.contact_position(active,0)+R.ISLAND_OFFSET
 var offset:=current-center
 var flat:=Vector2(offset.x,offset.z)
 var cell:=cell_size(active)
 if flat.length()>cell*SIDE*1.4:
  reset_pass();return false
 var alt:=offset.y-ground_height(flight.coast,flat)
 var before:=previous-center
 var before_alt:=before.y-ground_height(flight.coast,Vector2(before.x,before.z))
 if not flight.avionics.enabled[2]:hint="Power sensors"
 elif flight.avionics.cruise or flight.avionics.boost>0:hint="Use normal thrust"
 elif alt<MIN_ALT:hint="Climb · %d m AGL"%roundi(alt)
 elif alt>MAX_ALT:hint="Descend · %d m AGL"%roundi(alt)
 else:hint="Survey · %d m AGL"%roundi(alt)
 if not flight.avionics.enabled[2] or flight.avionics.cruise or flight.avionics.boost>0 or alt<MIN_ALT or alt>MAX_ALT or before_alt<MIN_ALT or before_alt>MAX_ALT:
  fix=Vector2.INF;return false
 var start:=Vector2(before.x,before.z)
 if not fix.is_finite() or fix.distance_to(start)>8:fix=start
 if flat.distance_to(start)>cell:return false
 if flat.distance_to(fix)<3:return false
 # Pioneer uses aperture × height × travelled distance. Rasterise that swept
 # footprint into stable terrain cells to avoid counting reverse passes twice.
 var half_width:=APERTURE*minf(alt,before_alt)*0.5
 for i in SIDE*SIDE:
  if mask&(1<<i):continue
  var at:=(Vector2(i%SIDE,floori(float(i)/SIDE))+Vector2.ONE*0.5-Vector2.ONE*SIDE*0.5)*cell
  if at.distance_to(Geometry2D.get_closest_point_to_segment(at,fix,flat))<=half_width:mask|=1<<i
 fix=flat
 return ready()

func draw_grid(canvas:Control,box:Rect2,id:int,position:Vector3,heading:Vector3) -> void:
 var bits:=progress(id)
 var width:=box.size.x/SIDE
 var goal:=next_cell() if id==active else -1
 canvas.draw_rect(box,Color("11262ce8"))
 for i in SIDE*SIDE:
  var top:=box.position+Vector2(i%SIDE,floori(float(i)/SIDE))*width
  canvas.draw_rect(Rect2(top+Vector2.ONE,Vector2.ONE*(width-2)),Color("79cbb7") if bits&(1<<i) else Color("375260"))
  if i==goal:canvas.draw_rect(Rect2(top+Vector2.ONE,Vector2.ONE*(width-2)),Color("b5f8ff"),false,1.5)
 var offset:=position-R.contact_position(id,0)
 var local:=Vector2(offset.x-R.ISLAND_OFFSET.x,offset.z-R.ISLAND_OFFSET.z)/(cell_size(id)*SIDE)+Vector2.ONE*0.5
 if Rect2(Vector2.ZERO,Vector2.ONE).has_point(local):
  var p:=box.position+local*box.size
  canvas.draw_circle(p,3,Color.WHITE)
  canvas.draw_line(p,p+Vector2(heading.x,heading.z).normalized()*8,Color.WHITE,1.8,true)
