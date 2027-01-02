# SPDX-License-Identifier: GPL-3.0-or-later
extends PanelContainer
## Only the dispatcher can quote the amount earned. No local save mutations.
const Paper=preload("res://scripts/world_paper.gd")
const Nav=preload("stall_controls.gd")

func t(source:String)->String:return Nav.t(source)

func input_surface()->String:
 return "exchange/%s/%s/%s"%[waiting,not receipt.is_empty(),cursor]
signal closed
var title:=Label.new()
var wallet:=Label.new()
var rate:=Label.new()
var note:=Label.new()
var trade:=Button.new()
var less:=Button.new()
var more:=Button.new()
var leave:=Button.new()
var feed
var host
var lots:=1
var limit:=0
var cursor:=-1
var waiting:=false
var receipt:=""
var result_sparks:=-1

func _ready() -> void:
 hide()
 Paper.stationery(self,19)
 Paper.panel(self,26,21)
 var box:=VBoxContainer.new()
 box.custom_minimum_size.x=552
 box.add_theme_constant_override("separation",12)
 add_child(box)
 title.text=t("Egregore exchange")
 box.add_child(title);Paper.heading(title,"market",Paper.HEAD,28)
 title.add_theme_font_size_override("font_size",26)
 title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 box.add_child(wallet);wallet.add_theme_color_override("font_color",Paper.MUTED)
 wallet.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 var row:=HBoxContainer.new()
 box.add_child(row)
 less.text="−";more.text="+"
 row.add_child(less);row.add_child(rate);row.add_child(more)
 for control in [less,more]:
  control.custom_minimum_size=Vector2(64,54);Paper.button(control,"",Paper.SEA)
  control.add_theme_font_size_override("font_size",25)
 less.accessibility_name=t("Decrease amount");more.accessibility_name=t("Increase amount")
 rate.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 rate.add_theme_font_size_override("font_size",22)
 rate.add_theme_color_override("font_color",Paper.HEAD)
 rate.add_theme_stylebox_override("normal",Paper.frame(Paper.SELECTED,Paper.RULE,10,10,19))
 rate.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 less.pressed.connect(step.bind(-1));more.pressed.connect(step.bind(1))
 note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 note.custom_minimum_size=Vector2(470,62);note.add_theme_font_size_override("font_size",18)
 note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 box.add_child(note)
 var buttons:=HBoxContainer.new();box.add_child(buttons)
 trade.text=t("Exchange");leave.text=t("Back")
 for b in [leave,trade]:
  b.custom_minimum_size.y=50;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  buttons.add_child(b)
 Paper.button(trade,"",Paper.HEAD);Paper.selection(trade,true)
 Paper.button(leave,"back")
 trade.size_flags_stretch_ratio=1.7
 trade.pressed.connect(confirm);leave.pressed.connect(close)

func open(ship) -> void:
 if not feed:
  host=ship.avatar_client;feed=ship.computer.captain_freight
  feed.changed.connect(refresh);feed.exchanged.connect(finish)
  host.workshop_changed.connect(refresh)
 if not waiting:receipt="";result_sparks=-1;lots=1
 show();refresh()
 leave.grab_focus()

func step(delta:int) -> void:
 if waiting or limit<=0:return
 lots=clampi(lots+delta,1,limit);refresh()

func refresh() -> void:
 if not visible:return
 var active:bool=feed.account_enabled()
 var quote:Dictionary=feed.exchange_quote
 var eligible:=int(quote.get("eligible",feed.balance))
 var docked:bool=feed.site==feed.ship.flight.Regions.BAZAAR_CONTACT
 var paying:bool=feed.ship.computer.wallet.pending()
 var ready:bool=not paying and active and docked and feed.ready_manifest and not waiting and quote.get("policy")=="carrier-v1"
 var sparks:int=result_sparks if result_sparks>=0 else int(host.inventory.get("sparks",-1))
 var total:int=feed.ship.flight.avionics.world.captain_credits+feed.balance
 var credits:String=str(total) if active and (feed.ready_manifest or result_sparks>=0) else "—"
 wallet.text=t("%s credits     ·     %s Sparks")%[credits,str(sparks) if active and sparks>=0 else "—"]
 limit=0;cursor=-1
 if ready:
  cursor=int(quote.cursor)
  limit=mini(int(quote.limit),floori(float(feed.balance)/quote.cost))
  lots=clampi(lots,1,maxi(1,limit))
  rate.text=t("%d cr   →   %d Sparks")%[lots*quote.cost,lots*quote.sparks]
 elif not waiting:rate.text="—"
 trade.text=t("Exchange %d credits")%(lots*int(quote.cost)) if ready and limit>0 else t("Exchange")
 var current:=get_viewport().gui_get_focus_owner()
 trade.disabled=limit==0 or not receipt.is_empty()
 less.disabled=trade.disabled or lots<=1
 more.disabled=trade.disabled or lots>=limit
 if paying:note.text=t("Waiting for confirmation of your last payment.")
 elif waiting:note.text=t("Checking with dispatch…")
 elif receipt!="":note.text=receipt
 elif not active:note.text=t("Connect to dispatch to exchange credits.")
 elif not docked:note.text=t("Dock at Bazaar Island first to exchange credits.")
 elif not ready:note.text=t("Exchange unavailable") if feed.ready_manifest else t("Checking balance…")
 elif limit==0:
  note.text=t("%d cr eligible for exchange")%eligible
  if feed.freight_support!=null and feed.freight_support>0:
   if feed.starter_remaining!=null and feed.starter_remaining>0:
    note.text+=t("\nStarter credits and freight supplements are for purchases only.")
   else:note.text+=t("\nFreight supplements are for purchases only.")
  elif feed.balance>eligible:note.text+=t("\nStarter credits are for purchases only.")
  elif feed.payment_version==2:note.text+=t("\nTry a dispatch job to earn more credits.")
  else:note.text+=t("\nTry a dispatch job, fishing or crafting to earn more credits.")
 else:
  note.text=t("%d cr eligible for exchange\nAfter exchange     %d cr")%[eligible,total-lots*quote.cost]
  if sparks>=0:note.text+=t("    ·    %d Sparks")%(sparks+lots*quote.sparks)
 if current in [trade,less,more] and not Nav.available(current):leave.grab_focus()

func _input(e:InputEvent):
 if not is_visible_in_tree():return
 var sheet=feed.ship.market_sheet
 if sheet and sheet.visible:return
 var d:=Nav.direction(e)
 if d==Vector2i.ZERO:return
 var focus:=get_viewport().gui_get_focus_owner()
 var top:=focus==less or focus==more
 if d.x:
  Nav.focus((less if d.x<0 else more) if top else (leave if d.x<0 else trade))
 elif d.y<0 and not top:
  var left:=focus==leave
  Nav.focus(less if not less.disabled and (left or more.disabled) else more)
 elif d.y>0 and top:Nav.focus(leave if focus==less or trade.disabled else trade)
 get_viewport().set_input_as_handled()

func confirm() -> void:
 if waiting or trade.disabled:return
 if not feed.exchange(lots,cursor):
  note.text=t("Balance updating. Please try again.");return
 waiting=true;refresh();leave.grab_focus()

func finish(data:Dictionary,issue:String) -> void:
 waiting=false
 if issue=="":
  result_sparks=int(data.sparks)
  receipt=t("Received %d Sparks  ·  Shared across your account.")%int(data.received)
 else:
  receipt=t("Reopen the exchange to check your balance.") if issue=="dispatch_timeout" else issue.replace("_"," ").capitalize()
 refresh()

func close() -> void:
 hide();closed.emit()
