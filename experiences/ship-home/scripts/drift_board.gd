# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Tales=preload("signal_tales/words.gd")
const Orders=preload("drift_orders.gd")
const Style=preload("terminal_style.gd")
const R=Orders.R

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
  var order:=Orders.plan(past.port,past.slot,past.family)
  pc.add_entry(Tales.t("Completed   ·   %s")%Tales.title(order.title) if order.has("outcome") else "Completed   ·   "+order.title,
   Tales.t("Paid   ·   %d cr")%past.paid if order.has("outcome") else "Paid   ·   %d cr"%past.paid,
   R.CONTACTS[order.port].name+"   /   "+R.CONTACTS[order.target].name+"\n"+result(order),"orbit-paid")
  pc.items.back().symbol=order.symbol

static func result(job:Dictionary) -> String:
 if job.has("outcome"):return Tales.t(job.outcome)
 match job.family:
  "rescue":return preload("game_language.gd").t("Crew safe ashore   ·   %d rescued","station")%job.seats
  "power":return preload("game_language.gd").t("Auxiliary power is back. The exit lights can run for 30 minutes on the reserve.","station")
  "recorder":return preload("game_language.gd").t("The station archive now has the log of the last flight.","station")
 return preload("game_language.gd").t("%s × %d   ·   Samples accepted for assay","station")%[preload("game_language.gd").t(job.steps[0].label,"station"),job.steps.size()]

static func add_work(pc,job:Dictionary,active:bool,packet:Dictionary={}) -> void:
 var w=pc.ship.flight.avionics.world
 var ledger=w.orbital
 var target:Dictionary=R.CONTACTS[job.target]
 var finished:bool=active and ledger.ready()
 var localized:bool=pc.page==pc.BOARD and pc.ship.desktop_input!=null
 var body:=_label(localized,Orders.TYPES[job.family][2].trim_suffix("."))
 var cta:="Open journal" if active else "Accept"
 var phase:="%.1f km"%[job.distance/1000.]
 if active:
  phase=_label(localized,"Progress   %d / %d")%[ledger.collected(),job.steps.size()]
 if job.seats:body+="   ·   "+_label(localized,"%d seats")%job.seats
 elif job.family=="assay":body+="   ·   %s × %d"%[_label(localized,job.steps[0].label),job.steps.size()]
 if job.has("message"):body=Tales.t(job.message)
 if finished:
  phase=_label(localized,"Ready to deliver")
  body=_label(localized,"Dock at %s for automatic handover.")%R.CONTACTS[job.port].name
  cta="Complete handover" if pc.freight_port()==job.port else "Open journal"
 elif active and pc.ship.flight.avionics.sector==target.sector and pc.ship.flight.avionics.range_to(job.target)<8.:
  body+="\n"+_label(localized,"Stand and choose Stations → Spacewalk.")
  cta=""
 var blocked:=""
 if job.seats and not finished and w.passengers()+job.seats>w.seat_limit:blocked=_label(localized,"Free %d seats first")%job.seats
 if not pc.ship.flight.avionics.enabled[2] and not finished:blocked="Power up sensors first"
 var title:String=Tales.title(job.title) if job.has("message") else job.title
 if not packet.is_empty():
  title=w.Calls.CALLS[job.family][0]
  phase=R.NAMES[packet.region]
  blocked=signal_blocked(pc.ship,job)
 pc.add_entry(title,"%s   ·   %d cr"%[phase,job.fee],body,"orbit-job")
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
   pc.notice.text=kit+"   ·   Return to "+R.CONTACTS[row.plan.port].name
  return
 var a=pc.ship.flight.avionics
 var job:Dictionary=row.plan
 var kit:="EVA + repair tool" if job.family=="power" else "EVA suit"
 var match_route:bool=a.target==job.target or (row.active and a.target==a.world.orbital.destination())
 var shift:int=Orders.SHIFT-posmod(a.world.now,Orders.SHIFT)
 var timing:String="No deadline" if row.active else "Offer %d:%02d"%[shift/60,shift%60]
 var effort:="%d objectives"%job.steps.size() if job.steps.size()>1 else "1 objective"
 var route:String="Return to "+R.CONTACTS[job.port].name
 if match_route:route="On course"
 pc.notice.text="%s   ·   %s   ·   %s   ·   %s"%[kit,effort,route,timing]
 if pc.page==pc.BOARD:
  pc.notice.text=("" if row.active else pc.desk.t("Return to %s   ·   Offer %d:%02d")%[R.CONTACTS[job.port].name,shift/60,shift%60])
 pc.set_meta("offer_note",pc.notice.text)

static func signal_blocked(h,job:Dictionary)->String:
 var a=h.flight.avionics
 var w=a.world
 if h.crew.bridge.guest or h.flight.remote_helm:return Tales.t("Only the captain can accept")
 if h.eva.active or h.fighter.active:return Tales.t("Return to the ship first")
 if not w.orbital.job.is_empty():return Tales.t("Finish active EVA job first")
 if not a.enabled[2]:return Tales.Language.t("Power up sensors first","station")
 if job.seats and w.passengers()+job.seats>w.seat_limit:return Tales.Language.t("Free %d seats first","station")%job.seats
 if not w.orbital.funded(w,job):return Tales.t("Funding unavailable")
 return ""

# Both views reserve the very same decoded incident. Never select a route here.
static func take_signal(h,job:Dictionary)->String:
 var reason:=signal_blocked(h,job)
 if reason!="":return reason
 var w=h.flight.avionics.world
 var before:Dictionary=w.snapshot()
 if not w.calls.accept(w,job.id):return Tales.t("Signal no longer available")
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
  changed=book.accept(w,pc.freight_port(),row.id_check)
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

static func draw(c:Control,job:Dictionary,done:int,localized:=false) -> void:
 var row:Dictionary=R.CONTACTS[job.target]
 var font:=c.get_theme_default_font()
 c.draw_style_box(Style.frame(Style.BG,Style.LINE),Rect2(0,0,616,168))
 c.draw_string(font,Vector2(16,28),row.name,HORIZONTAL_ALIGNMENT_LEFT,240,21,Style.INK)
 var legend:String=(_label(localized,"%d decks")%row.plan.decks if row.kind=="wreck" else _label(localized,"%d rocks")%row.plan.rocks.size())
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
  for rock in row.plan.rocks:
   var p:=Vector2(306+rock.at.x*2.6,103+rock.at.z*.58)
   c.draw_circle(p,rock.radius*.88,Style.MUTED if rock.sku=="ice" else Style.LINE)
   for i in job.steps.size():
    if job.steps[i].rock==rock.key:c.draw_arc(p,8,0,TAU,24,Style.AQUA if done&(1<<i) else Style.GOLD,2,true)
