# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Tales=preload("signal_tales/words.gd")
const Orders=preload("drift_orders.gd")
const Style=preload("terminal_style.gd")
const R=Orders.R
const Ports=preload("school_map/words.gd")
const OreWords=preload("drift_pay/ore_words.gd")

# Only the station board owns these display strings. Signals and the
# captain's journal retain their own text and lookup keys.
static func _label(localized:bool,source:String)->String:
 return preload("game_language.gd").t(source,"station") if localized else source

static func accepted(pc) -> void:
 var ledger=pc.ship.flight.avionics.world.orbital
 if not ledger.job.is_empty():
  var job:Dictionary=ledger.job
  add_work(pc,job,true)

static func history(pc) -> void:
 var ledger=pc.ship.flight.avionics.world.orbital
 var rows:Array=ledger.receipts.values()
 rows.sort_custom(func(l,r):return l.at>r.at)
 for past in rows.slice(0,4):
  var order:=Orders.recover(past,pc.ship.flight.avionics.world.now)
  if order.is_empty():continue
  var translated:bool=order.has("outcome") or order.family=="mining"
  var caption:=OreWords.title(order) if order.family=="mining" else Tales.title(order.title)
  var credit:=Orders.deposit(past)
  pc.add_entry(Tales.t("Completed   ·   %s")%caption if translated else "Completed   ·   "+order.title,
   Tales.t("Paid   ·   %d cr")%credit if translated else "Paid   ·   %d cr"%credit,
   Ports.port_name(order.port)+"   /   "+R.CONTACTS[order.target].name+"\n"+result(order),"orbit-paid")
  pc.items.back().symbol=order.symbol

static func result(job:Dictionary) -> String:
 if job.has("outcome"):return Tales.t(job.outcome)
 match job.family:
  "mining":return OreWords.result(job)
  "rescue":return preload("game_language.gd").t("Crew safe ashore   ·   %d rescued","station")%job.seats
  "power":return preload("game_language.gd").t("Auxiliary power is back. The exit lights can run for 30 minutes on the reserve.","station")
  "recorder":return preload("game_language.gd").t("The station archive now has the log of the last flight.","station")
 return preload("game_language.gd").t("%s × %d   ·   Samples accepted for assay","station")%[preload("game_language.gd").t(job.steps[0].label,"station"),job.steps.size()]

static func add_work(pc,job:Dictionary,active:bool,packet:Dictionary={}) -> void:
 var w=pc.ship.flight.avionics.world
 var ledger=w.orbital
 var target:Dictionary=R.CONTACTS[job.target]
 var finished:bool=active and ledger.ready()
 var mining:bool=job.family=="mining"
 var localized:bool=mining or (pc.page==pc.BOARD and pc.ship.desktop_input!=null)
 var body:=_label(localized,Orders.TYPES[job.family][2].trim_suffix("."))
 if mining and active:body=OreWords.goal(job)
 var cta:="Open journal" if active else "Accept"
 var phase:=Ports.contact(job.target)
 if active:
  phase=_label(localized,"Progress   %d / %d")%[ledger.collected(),job.steps.size()]
 if job.seats:body+="   ·   "+_label(localized,"%d seats")%job.seats
 elif job.family=="assay":body+="   ·   %s × %d"%[_label(localized,job.steps[0].label),job.steps.size()]
 if job.has("message"):body=Tales.t(job.message)
 if finished:
  phase=_label(localized,"Ready to deliver")
  body=OreWords.handover(job) if mining else _label(localized,"Dock at %s for automatic handover.")%Ports.port_name(job.port)
  cta="Complete handover" if pc.freight_port()==job.port else "Open journal"
 elif active and pc.ship.flight.avionics.sector==target.sector and pc.ship.flight.avionics.range_to(job.target)<8.:
  if mining:body=OreWords.progress(job,ledger.collected())
  body+="\n"+_label(localized,"Stand and choose Stations → Spacewalk.")
  cta=""
 var blocked:=""
 if job.seats and not finished and w.passengers()+job.seats>w.seat_limit:blocked=_label(localized,"Free %d seats first")%job.seats
 if not pc.ship.flight.avionics.enabled[2] and not finished:blocked=_label(mining,"Power up sensors first")
 var title:String=Tales.title(job.title) if job.has("message") else job.title
 if mining:
  title=OreWords.t(job.title)
  phase=OreWords.progress(job,ledger.collected()) if active else OreWords.title(job).replace("× ","×")
 if not active and packet.is_empty():
  body=Orders.Pay.goal(job)
  blocked=signal_blocked(pc.ship,job)
 if not packet.is_empty():
  title=w.Calls.CALLS[job.family][0]
  phase=R.NAMES[packet.region]
  blocked=signal_blocked(pc.ship,job)
 var view:Dictionary={}
 if not active and packet.is_empty() and blocked.is_empty():
  view=preload("yard_finance/additional.gd").orbit_preview(pc,job)
 var credit:int=view.get("expected",job.fee)
 var amount:=("≈" if credit!=job.fee else "")+(Ports.credits(credit) if localized else "%d cr"%credit)
 pc.add_entry(title,phase+"   ·   "+amount,body,"orbit-job")
 if credit!=job.fee:pc.items.back().expected=credit
 if not packet.is_empty():pc.items.back().merge({"signal_offer":true,"source":packet.source})
 pc.items.back().merge({"symbol":job.symbol,"id_check":job.id,"plan":job,"active":active,"cta":cta,"blocked":blocked})

static func select(pc,row:Dictionary) -> void:
 var blocked:String=row.get("blocked","")
 pc.action.visible=row.get("cta","")!=""
 pc.action.disabled=blocked!=""
 pc.action.text=Tales.Language.t(row.get("cta",""),"payday") if row.has("signal_offer") else row.get("cta","")
 if blocked!="":pc.notice.text=blocked
 if not row.has("plan"):return
 if row.active and row.cta!="Complete handover":
  pc.action.text="Open journal";pc.action.disabled=false;pc.action.show()
 var job:Dictionary=row.plan
 var ledger=pc.ship.flight.avionics.world.orbital
 update_terms(pc,row)
 # Keep the deck plans and live objectives with the work in progress.
 if pc.page==pc.BOARD and not row.active and not row.has("signal_offer"):return
 var chart:=Control.new()
 chart.custom_minimum_size=Vector2(616,168);chart.mouse_filter=Control.MOUSE_FILTER_IGNORE
 chart.draw.connect(draw.bind(chart,job,ledger.done if row.active else 0,pc.page==pc.BOARD and pc.ship.desktop_input!=null))
 pc.previews.add_child(chart);pc.previews.show()

static func update_terms(pc,row:Dictionary) -> void:
 if row.get("blocked","")!="" and not row.active:return
 if pc.page==pc.SIGNALS:
  pc.notice.text=""
  if pc.items.size()>1:
   var kit:String="EVA + repair tool" if row.plan.family=="power" else "EVA suit"
   if row.plan.seats:kit+="  ·  %d seat%s"%[row.plan.seats,"s" if row.plan.seats>1 else ""]
   pc.notice.text=kit+"   ·   Return to "+Ports.port_name(row.plan.port)
  return
 var a=pc.ship.flight.avionics
 var job:Dictionary=row.plan
 if job.family=="mining":
  pc.notice.text=row.get("blocked","")
  if pc.notice.text=="" and not (row.active and a.world.orbital.ready()):pc.notice.text=OreWords.tools()
  pc.set_meta("offer_note",pc.notice.text)
  return
 # The offer already names its destination, work and handover.
 # Rotation of the board is not a delivery deadline.
 pc.notice.text=row.get("blocked","") if not row.active else ""
 pc.set_meta("offer_note",pc.notice.text)

static func signal_blocked(h,job:Dictionary)->String:
 var a=h.flight.avionics
 var w=a.world
 if h.crew.bridge.guest or h.flight.remote_helm:return Tales.t("Only the captain can accept")
 if h.eva.active or h.fighter.active:return Tales.t("Return to the ship first")
 var watch:=Orders.Pay.watch_block(h)
 if watch!="":return watch
 if not w.orbital.job.is_empty():return Tales.t("Finish active EVA job first")
 if not a.enabled[2]:return Tales.Language.t("Power up sensors first","station")
 if job.slot>=0:return w.orbital.blocked(w,job)
 if w.orbital.covered(job):return Orders.RadioClaims.reason()
 if job.seats and w.passengers()+job.seats>w.seat_limit:return Tales.Language.t("Free %d seats first","station")%job.seats
 if not w.orbital.funded(w,job):return Tales.t("Funding unavailable")
 return ""

# Both views reserve the very same decoded incident. Never select a route here.
static func take_signal(h,job:Dictionary)->String:
 var reason:=signal_blocked(h,job)
 if reason!="":return reason
 var w=h.flight.avionics.world
 var before:Dictionary=w.snapshot()
 if not w.calls.accept(w,job.id,job):return Tales.t("Signal no longer available")
 if h.computer.save_order():return ""
 w.restore(before);h.store.region_state=before
 return Tales.Language.t("Could not save assignment","station")

static func activate(pc,row:Dictionary) -> void:
 var a=pc.ship.flight.avionics
 var w=a.world
 var book=w.orbital
 if row.get("active",false) and row.cta!="Complete handover":
  if book.job.get("id")==row.id_check:pc.ship.menu.desk_journal(row.id_check)
  else:pc.refresh()
  return
 if row.has("signal_offer"):
  var error:=take_signal(pc.ship,row.plan)
  pc.confirmation.clear()
  if error!="":
   pc.refresh();pc.notice.text=error;return
  pc.refresh()
  pc.select(pc.items.size()-1)
  pc.notice.text=Tales.Language.t("Accepted  ·  Start → Journal","contact-signs")
  return
 var before:Dictionary=w.snapshot()
 var changed:=false
 var status:=""
 if not row.active:
  var reason:=signal_blocked(pc.ship,row.plan)
  if reason!="":
   pc.confirmation.clear();pc.refresh();pc.notice.text=reason;return
  if row.id_check==row.plan.id:changed=book.accept_shown(w,pc.freight_port(),row.plan)
  if changed and w.get("finance") and w.finance.extra_enabled():pc.YardSale.depart(pc)
 elif book.job.get("id")==row.id_check:
  if book.ready() and pc.freight_port()==book.job.port:
   status=pc.ship.receive_arrivals()

 if changed:
  if not pc.save_order():
   w.restore(before);pc.ship.store.region_state=before;changed=false;status="Could not save assignment"
 elif status=="":status="Dispatch changed   ·   Check current offers"
 pc.confirmation.clear();pc.index=0
 pc.refresh()
 if changed and not book.job.is_empty() and pc.page==pc.BOARD:
  var index:int=pc.items.find_custom(func(item):return item.get("id_check")==book.job.id)
  if index>=0:pc.select(index)
 pc.notice.text=status

# All matching seams are candidates. Collected units do not identify rocks.
static func veins(job:Dictionary)->Dictionary:
 var keys:={}
 if job.family=="mining":
  for node:Dictionary in R.CONTACTS[job.target].plan.nodes:
   if node.sku==job.sku:keys[node.key]=true
 return keys

static func draw(c:Control,job:Dictionary,done:int,localized:=false) -> void:
 var row:Dictionary=R.CONTACTS[job.target]
 var font:=OreWords.L.font_for(OreWords.L.current()) if job.family=="mining" else c.get_theme_default_font()
 c.draw_style_box(Style.frame(Style.BG,Style.LINE),Rect2(0,0,616,168))
 c.draw_string(font,Vector2(16,28),row.name,HORIZONTAL_ALIGNMENT_LEFT,240,21,Style.INK)
 var legend:String=(_label(localized,"%d decks")%row.plan.decks if row.kind=="wreck" else _label(localized,"%d rocks")%row.plan.rocks.size())
 if job.family=="mining":legend=OreWords.L.t("%.1f km","mission")%(job.distance/1000.)
 c.draw_string(font,Vector2(315,28),legend,HORIZONTAL_ALIGNMENT_RIGHT,283,18,Style.MUTED)
 c.draw_line(Vector2(14,38),Vector2(602,38),Style.LINE,1.)
 if row.kind=="wreck":
  var n:int=row.plan.decks
  c.draw_string(font,Vector2(250,27),_label(localized,"Shaft"),HORIZONTAL_ALIGNMENT_LEFT,233,16,Style.MUTED)
  c.draw_circle(Vector2(240,21),5,Style.MUTED)
  c.draw_circle(Vector2(326,21),5,Style.GOLD)
  c.draw_string(font,Vector2(336,27),_label(localized,"Objective"),HORIZONTAL_ALIGNMENT_LEFT,140,16,Style.GOLD)
  for cell:Vector3i in row.plan.rooms:
   var p:=Vector2((cell.y+.5)*614./n-65-cell.z*26,95+cell.x*24)
   var tone:=Style.LINE if cell.x else Style.SELECTED
   if row.plan.rooms[cell]=="Shaft":tone=Style.MUTED
   for i in job.steps.size():
    if job.steps[i].cell==cell:tone=Style.AQUA if done&(1<<i) else Style.GOLD
   c.draw_style_box(Style.frame(tone,tone,0,0,4,0),Rect2(p-Vector2(11,10),Vector2(22,20)))
  for deck in n:
   c.draw_string(font,Vector2(614.*deck/n,156),_label(localized,"Deck %d")%(deck+1),HORIZONTAL_ALIGNMENT_CENTER,614./n,16,Style.MUTED)
 else:
  var candidates:=veins(job)
  for rock in row.plan.rocks:
   var p:=Vector2(306+rock.at.x*2.6,103+rock.at.z*.58)
   c.draw_circle(p,rock.radius*.88,Style.MUTED if rock.sku=="ice" else Style.LINE)
   if job.family=="mining":
    if candidates.has(rock.key):c.draw_arc(p,8,0,TAU,24,Style.GOLD,2,true)
    continue
   for i in job.steps.size():
    if job.steps[i].rock==rock.key:c.draw_arc(p,8,0,TAU,24,Style.AQUA if done&(1<<i) else Style.GOLD,2,true)
