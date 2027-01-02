# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A second, deliberate input for purchases and releases. The right-hand
## estimate stays visible. Only the original desk may execute the order.
const P=preload("res://scripts/world_paper.gd")
const L=preload("res://scripts/game_language.gd")
const LotManifest=preload("pilot_traits/manifest.gd")
var manifest:=LotManifest.new()
const CANCEL:=Rect2(107,447,171,65)
const ACCEPT:=Rect2(294,447,384,65)
var pc
var terms:Dictionary={}
var proceed:=false
var outdated:=false
var press:=-1
var contact:=Vector2i.ZERO
var epoch:=0

static func t(words:String)->String:
 return L.t(words,"services-paper")

# Format only the caption. The order always retains its original units and
# currency. Already localised ticket, workshop and account labels pass through.
static func label(words:String)->String:
 if words=="Accept":return L.t(words,"payday")
 if words in ["View flight","View agreement","Review loading","View delivery","Review dispatch","View pilot"]:
  return L.t(words,"workrooms")
 if words.ends_with(" cr"):
  var amount:=words.trim_suffix(" cr").get_slice(" · ",1)
  if words.count(" · ")==1 and amount.trim_prefix("+").is_valid_int():
   var prefix:=words.get_slice(" · ",0)
   return t(prefix)+" · "+("+" if amount.begins_with("+") else "")+t("%d cr")%amount.to_int()
  for verb:String in ["Deposit","Withdraw"]:
   var units:=words.trim_prefix(verb+" ").trim_suffix(" cr")
   if words.begins_with(verb+" ") and units.is_valid_int():return t(verb)+" "+t("%d cr")%units.to_int()
 if words.begins_with("Hire "):return t("Hire %s")%words.trim_prefix("Hire ")
 if words.begins_with("Sell × ") and words.trim_prefix("Sell × ").is_valid_int():return t("Sell × %d")%words.trim_prefix("Sell × ").to_int()
 if words.begins_with("Sign for ") and words.ends_with(" trips") and words.trim_prefix("Sign for ").trim_suffix(" trips").is_valid_int():return t("Sign for %d trips")%words.get_slice(" ",2).to_int()
 return t(words)

func setup(computer):
 pc=computer
 hide()
 mouse_filter=MOUSE_FILTER_STOP
 mouse_force_pass_scroll_events=false

# Keep prompts in the same order as the actions. Each gets a bounded area,
# including the back key when the captions are longer than the English ones.
static func footer(c:Control,extra:Array=[]):
 var keys=c.pc.ship.prompts
 var pad:bool=keys.gamepad
 var hints:Array=[]
 if c.pc.action.visible and not c.pc.action.disabled:
  hints.append(["ui_accept","Confirm"])
 hints.append_array(extra)
 if c.pc.services_button.visible:hints.append(["quick_ship","Services"])
 hints.append(["ui_cancel","Back"])
 if keys.touch:return
 var items:=[]
 for hint:Array in hints:
  var action:String=hint[0]
  var key:String=keys.glyph(action)
  if action in ["ui_accept","ui_cancel"]:
   key=keys.menu_key(action=="ui_accept") if pad else ("Enter" if action=="ui_accept" else "Esc")
  var single:bool=pad and action not in ["horizontal","grid","tab_pair","vertical"]
  items.append([key,t(hint[1]),single])
 P.legend(c,items)

func needs_review(row:Dictionary)->bool:
 if not pc.action.visible or pc.action.disabled:return false
 if not pc.confirmation.is_empty():return true
 if pc.page==pc.MAINTENANCE:return pc.wallet.shift_step<0 and row.get("price",0)>0
 if pc.page==pc.PASSAGE:
  return row.get("op","") in ["buy","cancel"] and pc.waybill.review=="" and not pc.waybill.changed(row)
 if pc.page==pc.COMPANY:
  if row.has("outside_work"):return row.data.has("op")
  return row.id.get_slice("/",0) in ["open","hand","pilot","Deposit","Withdraw","cap","staff","dispatch","supply","stop","flight"]
 if pc.page==pc.REPLY:return row.get("choice",-1)>=0 and row.get("letter")=="answer"
 if pc.page==pc.WORKS:
  return row.get("works")=="withdraw" or (row.get("works")=="deliver" and row.get("item") in ["steel","fittings","galley"])
 if row.id==pc.RefitDesk.ID:return true
 if row.id==pc.BreadDesk.ID:return row.loaf.ok
 return row.get("operation")=="release" or row.get("freight_op") in ["release","cancel"]

# Timetables update every second. Bind a ticket to its service, fare, route
# and departure, not to the changing countdown. Never copy a simulation object.
func current_terms()->Dictionary:
 if not pc.visible or not pc.sheet.visible or (not pc.desk.themed and pc.page!=pc.MAINTENANCE) or pc.index<0 or pc.index>=pc.items.size():return {}
 if not pc.action.visible or pc.action.disabled:return {}
 var row:Dictionary=pc.items[pc.index]
 var ship=pc.ship
 var world=ship.flight.avionics.world
 var data:={"page":pc.page,"id":row.id,"action":pc.action.text,"pilot":ship.profile,
  "world":world.get_instance_id(),"hull":ship.store.model,"location":pc.local_port(),"order":pc.confirmation}
 for key in ["price","data","loaf","bid","op","fare","stages","leg","site","dest","service","step","key","choice","lot","fee","attempt","station_pickup","operation","freight_op","works","item"]:
  if row.has(key):data[key]=row[key]
 if pc.page==2 and not data.order.is_empty() and pc.instrument==pc.public_yard:
  if data.order.has("fit"):data.fitting=pc.public_yard.fitting_terms(row.id)
  elif data.order.get("module")==row.id:data.fitting={"kit":true}
  elif data.order.get("yard",{}).get("module")==row.id:data.fitting={"parts":true}
 if pc.page==pc.MAINTENANCE:
  data.workshop=pc.wallet.terms(row)
  if data.workshop.is_empty():return {}
 if row.get("window",false):
  data.letter=pc.Mail.Meridian.terms(pc,row)
  if data.letter.is_empty():return {}
 if row.has("outside_work"):
  data.shift=pc.Business.Outside.terms(pc,row)
  if data.shift.is_empty():return {}
 if row.id==pc.RefitDesk.ID:
  data.refit=pc.RefitDesk.terms(pc,row)
  if data.refit.is_empty():return {}
 if pc.page==pc.WORKS:data["reservation"]=pc.captain_freight.office.mine()
 if pc.page==pc.YARD_SALES and row.has("bid"):
  if not pc.exchange.quoted_lot(row):return {}
  data["aboard"]=row.aboard
  data["cash"]=world.captain_credits
 if pc.page in [pc.WORKS,pc.SHARED_FREIGHT]:data["account"]=pc.captain_freight.account_id
 if pc.page==pc.PASSAGE:
  if pc.waybill.review!="" or pc.waybill.changed(row):return {}
  data["ticket"]=world.passage
 if pc.page==pc.COMPANY and not data.has("shift"):
  data["company"]=world.company.book.get("home",-1)
  data["cash"]=world.company.book.get("cash",0)
  data["limit"]=world.company.book.get("limit",-1)
 return data

func begin():
 if not pc.ship.prompts.device_changed.is_connected(queue_redraw):pc.ship.prompts.device_changed.connect(queue_redraw)
 if visible:return
 var source:=current_terms()
 if source.is_empty():return
 terms=source.duplicate(true)
 if terms.has("aboard"):
  var row:Dictionary=pc.items[pc.index]
  var detail:Dictionary=pc.exchange.appraisal(row)
  detail.readings=pc.exchange.assessment_lines(detail.measurements)
  manifest.begin(self,row,detail)
 proceed=false;outdated=false;press=-1;epoch+=1
 if terms.has("fitting"):
  outdated=terms.fitting.is_empty()
  pc.public_yard.review_buttons(true)
 show();queue_redraw()

func reset():
 if terms.has("fitting"):pc.public_yard.review_buttons(false)
 hide()
 manifest.reset()
 terms.clear();press=-1;proceed=false;outdated=false
 mouse_default_cursor_shape=CURSOR_ARROW

func cancel():
 var refit:=terms.has("refit")
 var changed:=outdated and terms.has("shift")
 reset()
 if changed and pc.page==pc.COMPANY and pc.visible and not pc.items.is_empty():pc.business.refresh_selection();return
 if refit:pc.draw_selection();return
 if not pc.confirmation.is_empty():
  pc.confirmation.clear()
  pc.draw_selection()

func check_terms():
 if not visible or outdated:return
 if terms==current_terms():return
 outdated=true;proceed=false;press=-1
 if terms.has("fitting"):pc.public_yard.queue_redraw()
 queue_redraw()

func finish(yes:bool):
 if not visible:return
 check_terms()
 if not yes or outdated:
  cancel();return
 var approved:Dictionary=terms.get("refit",{})
 var waybill:Dictionary=terms.get("shift",{})
 var letter:Dictionary=terms.get("letter",{})
 reset()
 if not letter.is_empty():
  pc.Mail.Meridian.confirm(pc,letter)
  return
 if not waybill.is_empty():
  pc.Business.Outside.confirm(pc,waybill)
  return
 if not approved.is_empty():
  pc.RefitDesk.confirm(pc,approved)
  return
 pc.activate()

func handle(e:InputEvent):
 if not e.is_pressed() or e.is_echo():return
 press=-1
 check_terms()
 if e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship"):cancel()
 elif terms.has("aboard") and (e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down")):
  proceed=not outdated and e.is_action_pressed("ui_down")
  queue_redraw()
 elif e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
  proceed=not outdated and e.is_action_pressed("ui_right")
  queue_redraw()
 elif e.is_action_pressed("ui_accept") or e.is_action_pressed("interact"):finish(proceed)

func _notification(what:int):
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_PAUSED,NOTIFICATION_VISIBILITY_CHANGED]:
  press=-1;proceed=false
  queue_redraw()

func _gui_input(e:InputEvent):
 if e.device==InputEvent.DEVICE_ID_EMULATION:return
 if not (e is InputEventMouseButton or e is InputEventMouseMotion or e is InputEventScreenTouch or e is InputEventScreenDrag):return
 if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:return
 var at:Vector2=e.position
 var positive:=LotManifest.ACCEPT if terms.has("aboard") else ACCEPT
 var hit:=0 if P.BACK.has_point(at) or (not terms.has("aboard") and CANCEL.has_point(at)) else 1 if positive.has_point(at) and not outdated else -1
 var finger:=Vector2i(e.device,e.index if e is InputEventScreenTouch or e is InputEventScreenDrag else -1)
 accept_event()
 if press>=0 and contact!=finger:return
 if e is InputEventMouseMotion or e is InputEventScreenDrag:
  mouse_default_cursor_shape=CURSOR_POINTING_HAND if hit>=0 else CURSOR_ARROW
  if press>=0 and hit!=press:press=-1;proceed=false;queue_redraw()
  return
 if e.pressed:
  press=hit;contact=finger
  proceed=hit==1
  queue_redraw()
 else:
  var was:=press
  press=-1
  if was>=0 and was==hit and not e.canceled:finish(was==1)
  else:proceed=false;queue_redraw()

func _draw():
 if terms.is_empty():return
 if terms.has("aboard"):
  manifest.paint(self)
  _legend("vertical")
  return
 draw_rect(Rect2(Vector2.ZERO,size),Color(P.DARK,.22))
 P.card(self,Rect2(72,149,642,397))
 P.badge(self,Vector2(132,204),"list")
 P.print_at(self,Vector2(172,214),t("Review your choice"),498,30,P.HEAD,0,1000)
 P.print_at(self,Vector2(108,272),label(pc.title.text),568,26,P.DARK,0,950)
 draw_dashed_line(Vector2(108,294),Vector2(677,294),P.RULE,2.,7.)
 var summary:String=pc.notice.text if pc.notice.text!="" else pc.description.text
 if terms.has("workshop"):
  var row:Dictionary=pc.items[pc.index]
  summary=row.body
 elif terms.has("bid"):
  summary=t("%d units")%terms.bid.units+"   ·   +"+t("%d cr")%terms.bid.cr
 elif summary.is_empty():summary=pc.figures.text
 if outdated:summary=t("This offer changed. Go back to review it again.")
 P.lines(self,Rect2(109,311,567,116),label(summary),21,P.ROSE if outdated else P.DARK)
 var a:=P.command(self,CANCEL,false,not proceed,false,press==0)
 var b:=P.command(self,ACCEPT,true,proceed,false,press==1,true,outdated)
 P.Icons.draw(self,"back",CANCEL.position+Vector2(29,33),23,a)
 P.print_at(self,CANCEL.position+Vector2(48,40),t("Back"),107,22,a,1)
 P.print_at(self,ACCEPT.position+Vector2(12,40),terms.action,360,22,b,1)
 _legend("horizontal")

func _legend(axis:String):
 P.pill(self,P.FOOTER,P.HEAD)
 var hints:=P.decision_hints(pc.ship.prompts,proceed,axis,preload("menu_pointer.gd").steering())
 P.legend(self,hints,P.FOOTER.grow_individual(-21.,0.,-21.,0.))
