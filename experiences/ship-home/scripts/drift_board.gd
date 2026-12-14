# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Orders=preload("drift_orders.gd")
const Style=preload("terminal_style.gd")
const R=Orders.R

static func entry(pc) -> void:
 var ledger=pc.ship.flight.avionics.world.orbital
 var title:="Space contracts"
 var detail:="Dock at a station to pick up work. Your ship needs a free passenger seat for each survivor."
 var subtitle:="Station dispatch"
 if not ledger.job.is_empty():
  var job:Dictionary=ledger.job
  title+="   ·   "+job.title
  subtitle="Return to "+R.CONTACTS[job.port].name if ledger.ready() else R.CONTACTS[job.target].name
  detail="Payment reserved   ·   %d cr\n"%job.fee+("Dock to deliver and collect payment." if ledger.ready() else Orders.TYPES[job.family][2])
 elif Orders.station(pc.freight_port()):
  subtitle=R.CONTACTS[pc.freight_port()].name
  detail="Search wrecks, assist survivors or gather rare minerals. Take one assignment at a time. Accepted work stays on file until you finish."
 pc.add_entry(title,subtitle,detail,"orbit-desk")
 pc.items.back().cta="View contracts"
 pc.items.back().symbol="radio"

static func populate(pc) -> void:
 var w=pc.ship.flight.avionics.world
 var ledger=w.orbital
 var port:int=pc.freight_port()
 pc.atlas_count.text="%d local credits"%w.captain_credits
 pc.latest_label.text=R.CONTACTS[port].name if Orders.station(port) else "Captain’s log"
 if ledger.job.is_empty():
  for offer in ledger.offers(w,port):add_work(pc,offer,false)
  if pc.items.is_empty():
   pc.add_entry("No open assignments","Station dispatch","Check back next watch." if Orders.station(port) else "Dock at a station for new assignments.","orbit-empty")
 else:
  var job:Dictionary=ledger.job
  pc.latest_label.text="Dispatch   /   "+R.CONTACTS[job.port].name
  add_work(pc,job,true)
  if ledger.done==0:
   pc.add_entry("Release assignment","Before starting field work","Release the reservation and return the payment to the station.","orbit-release")
   pc.items.back().merge({"symbol":"back","id_check":job.id,"cta":"Release assignment"})
 var rows:Array=ledger.receipts.values()
 rows.sort_custom(func(l,r):return l.at>r.at)
 for past in rows.slice(0,4):
  var order:=Orders.plan(past.port,past.slot,past.family)
  pc.add_entry("Completed   ·   "+order.title,"Paid   ·   %d cr"%past.paid,
   R.CONTACTS[order.port].name+"   /   "+R.CONTACTS[order.target].name+"\n"+result(order),"orbit-paid")
  pc.items.back().symbol=order.symbol

static func result(job:Dictionary) -> String:
 match job.family:
  "rescue":return "Crew transferred   ·   %d survivors"%job.seats
  "power":return "Auxiliary power restored. Exit lights have 30 minutes of backup charge."
  "recorder":return "Flight log delivered to station archives."
 return "%s   × %d   ·   Received by assay office"%[job.steps[0].label,job.steps.size()]

static func add_work(pc,job:Dictionary,active:bool) -> void:
 var w=pc.ship.flight.avionics.world
 var ledger=w.orbital
 var target:Dictionary=R.CONTACTS[job.target]
 var finished:bool=active and ledger.ready()
 var body:String=Orders.TYPES[job.family][2].trim_suffix(".")
 var cta:="Plot course" if active else "Accept and plot course"
 var phase:="%.1f km"%[job.distance/1000.]
 if active:
  phase="Progress   %d / %d"%[ledger.collected(),job.steps.size()]
 if job.seats:body+="   ·   %d seats"%job.seats
 elif job.family=="assay":body+="   ·   %s × %d"%[job.steps[0].label,job.steps.size()]
 if finished:
  phase="Ready to deliver"
  body="Dock at "+R.CONTACTS[job.port].name+" for automatic handover."
  cta="Complete handover" if pc.freight_port()==job.port else "Plot return course"
 elif active and pc.ship.flight.avionics.sector==target.sector and pc.ship.flight.avionics.range_to(job.target)<8.:
  body+="\nStand and choose Stations → Spacewalk."
  cta=""
 var blocked:=""
 if job.seats and not finished and w.passengers()+job.seats>w.Deck.SEATS:blocked="Free %d seats first"%job.seats
 if not pc.ship.flight.avionics.enabled[2] and not finished:blocked="Power up sensors first"
 pc.add_entry(job.title,"%s   ·   %d cr"%[phase,job.fee],body,"orbit-job")
 pc.items.back().merge({"symbol":job.symbol,"id_check":job.id,"plan":job,"active":active,"cta":cta,"blocked":blocked})

static func select(pc,row:Dictionary) -> void:
 pc.reference_slide.hide();pc.slide_caption.hide()
 var blocked:String=row.get("blocked","")
 pc.action.visible=row.get("cta","")!=""
 pc.action.disabled=blocked!=""
 pc.action.text=blocked if blocked!="" else row.get("cta","")
 if row.id=="orbit-release" and not pc.confirmation.is_empty():pc.action.text="Confirm release"
 if not row.has("plan"):return
 var job:Dictionary=row.plan
 var ledger=pc.ship.flight.avionics.world.orbital
 pc.notice.text="Payment on docking at "+R.CONTACTS[job.port].name
 var chart:=Control.new()
 chart.custom_minimum_size=Vector2(616,168);chart.mouse_filter=Control.MOUSE_FILTER_IGNORE
 chart.draw.connect(draw.bind(chart,job,ledger.done if row.active else 0))
 pc.previews.add_child(chart);pc.previews.show()

static func activate(pc,row:Dictionary) -> void:
 var a=pc.ship.flight.avionics
 var w=a.world
 var book=w.orbital
 if row.id=="orbit-desk":
  pc.memory[0]=pc.index;pc.open(pc.ORBITAL,0);return
 var before:Dictionary=w.snapshot()
 var changed:=false
 var status:=""
 if row.id=="orbit-release":
  if pc.confirmation.get("release")!=row.id_check:
   pc.confirmation={"release":row.id_check};pc.draw_selection();return
  changed=book.release(w,row.id_check);status="Reservation released"
 elif not row.active:
  changed=book.accept(w,pc.freight_port(),row.id_check)
 elif book.job.get("id")==row.id_check:
  if book.ready() and pc.freight_port()==book.job.port:
   status=pc.ship.receive_arrivals()
  else:
   status="Course plotted" if a.navigate_to(book.destination()) else "Helm unavailable"
 if changed:
  if not pc.ship.store.save(pc.ship.rows):
   w.restore(before);pc.ship.store.region_state=before;status="Could not save assignment"
  elif not book.job.is_empty():
   status="Accepted   ·   Course plotted" if a.navigate_to(book.destination()) else "Accepted   ·   Plot course when the helm is available"
 elif status=="":status="Dispatch changed   ·   Check current offers"
 pc.confirmation.clear();pc.index=0;pc.refresh();pc.notice.text=status

static func draw(c:Control,job:Dictionary,done:int) -> void:
 var row:Dictionary=R.CONTACTS[job.target]
 var font:=c.get_theme_default_font()
 c.draw_style_box(Style.frame(Style.BG,Style.LINE),Rect2(0,0,616,168))
 c.draw_string(font,Vector2(16,28),row.name,HORIZONTAL_ALIGNMENT_LEFT,240,21,Style.INK)
 var legend:String=("%d decks"%row.plan.decks if row.kind=="wreck" else "%d rocks"%row.plan.rocks.size())
 c.draw_string(font,Vector2(315,28),legend,HORIZONTAL_ALIGNMENT_RIGHT,283,18,Style.MUTED)
 c.draw_line(Vector2(14,38),Vector2(602,38),Style.LINE,1.)
 if row.kind=="wreck":
  var n:int=row.plan.decks
  c.draw_string(font,Vector2(250,27),"Shaft",HORIZONTAL_ALIGNMENT_LEFT,233,16,Style.MUTED)
  c.draw_circle(Vector2(240,21),5,Style.MUTED)
  c.draw_circle(Vector2(326,21),5,Style.GOLD)
  c.draw_string(font,Vector2(336,27),"Objective",HORIZONTAL_ALIGNMENT_LEFT,140,16,Style.GOLD)
  for cell:Vector3i in row.plan.rooms:
   var p:=Vector2((cell.y+.5)*614./n-65-cell.z*26,95+cell.x*24)
   var tone:=Style.LINE if cell.x else Style.SELECTED
   if row.plan.rooms[cell]=="Shaft":tone=Style.MUTED
   for i in job.steps.size():
    if job.steps[i].cell==cell:tone=Style.AQUA if done&(1<<i) else Style.GOLD
   c.draw_style_box(Style.frame(tone,tone,0,0,4,0),Rect2(p-Vector2(11,10),Vector2(22,20)))
  for deck in n:
   c.draw_string(font,Vector2(614.*deck/n,156),"Deck %d"%(deck+1),HORIZONTAL_ALIGNMENT_CENTER,614./n,16,Style.MUTED)
 else:
  for rock in row.plan.rocks:
   var p:=Vector2(306+rock.at.x*2.6,103+rock.at.z*.58)
   c.draw_circle(p,rock.radius*.88,Style.MUTED if rock.sku=="ice" else Style.LINE)
   for i in job.steps.size():
    if job.steps[i].rock==rock.key:c.draw_arc(p,8,0,TAU,24,Style.AQUA if done&(1<<i) else Style.GOLD,2,true)
