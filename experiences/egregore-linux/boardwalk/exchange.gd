# SPDX-License-Identifier: GPL-3.0-or-later
extends PanelContainer
## Only the dispatcher can quote the amount earned. No local save mutations.
const Paper=preload("shop_paper.gd")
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
 Paper.sheet(self,26)
 var box:=VBoxContainer.new()
 box.custom_minimum_size.x=494
 box.add_theme_constant_override("separation",12)
 add_child(box)
 title.text="Egregore exchange"
 box.add_child(title);Paper.typeface(title,26)
 title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 box.add_child(wallet);Paper.typeface(wallet,19,Paper.MUTED)
 wallet.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 var row:=HBoxContainer.new()
 box.add_child(row)
 less.text="−";more.text="+"
 row.add_child(less);row.add_child(rate);row.add_child(more)
 for control in [less,more]:
  control.custom_minimum_size=Vector2(58,54);Paper.style(control,Paper.GOLD,23)
 rate.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 Paper.typeface(rate,22)
 rate.add_theme_stylebox_override("normal",Paper.paint(Paper.MINT))
 rate.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 less.pressed.connect(step.bind(-1));more.pressed.connect(step.bind(1))
 note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 note.custom_minimum_size=Vector2(470,62);Paper.typeface(note,18,Paper.MUTED)
 note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 box.add_child(note)
 var buttons:=HBoxContainer.new();box.add_child(buttons)
 trade.text="Exchange";leave.text="Back"
 for b in [leave,trade]:
  b.custom_minimum_size.y=44;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  buttons.add_child(b)
 Paper.style(trade,Paper.TEAL);Paper.style(leave)
 trade.size_flags_stretch_ratio=1.7
 trade.pressed.connect(confirm);leave.pressed.connect(close)

func open(ship) -> void:
 if not feed:
  host=ship.avatar_client;feed=ship.computer.captain_freight
  feed.changed.connect(refresh);feed.exchanged.connect(finish)
  host.workshop_changed.connect(refresh)
 if not waiting:receipt="";result_sparks=-1;lots=1
 show();refresh()
 if trade.disabled:leave.grab_focus()
 else:trade.grab_focus()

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
 wallet.text="%s credits     ·     %s Sparks"%[credits,str(sparks) if active and sparks>=0 else "—"]
 limit=0;cursor=-1
 if ready:
  cursor=int(quote.cursor)
  limit=mini(int(quote.limit),floori(float(feed.balance)/quote.cost))
  lots=clampi(lots,1,maxi(1,limit))
  rate.text="%d cr   →   %d Sparks"%[lots*quote.cost,lots*quote.sparks]
 elif not waiting:rate.text="—"
 trade.text="Exchange %d credits"%(lots*int(quote.cost)) if ready and limit>0 else "Exchange"
 trade.disabled=limit==0 or not receipt.is_empty()
 less.disabled=trade.disabled or lots<=1
 more.disabled=trade.disabled or lots>=limit
 if paying:note.text="Waiting for the last payment to clear."
 elif waiting:note.text="Checking with dispatch…"
 elif receipt!="":note.text=receipt
 elif not active:note.text="Connect to dispatch to exchange credits."
 elif not docked:note.text="Dock your ship at Bazaar Island to exchange."
 elif not ready:note.text="Exchange unavailable" if feed.ready_manifest else "Checking balance…"
 elif limit==0:
  note.text="%d cr eligible for exchange"%eligible
  note.text+="\nStarter credits are for purchases only." if feed.balance>eligible else "\nEarn more from dispatch jobs, fishing or crafting."
 else:
  note.text="%d cr eligible for exchange\nAfter exchange     %d cr"%[eligible,total-lots*quote.cost]
  if sparks>=0:note.text+="    ·    %d Sparks"%(sparks+lots*quote.sparks)
 if trade.disabled and trade.has_focus():leave.grab_focus()

func confirm() -> void:
 if waiting or trade.disabled:return
 if not feed.exchange(lots,cursor):
  note.text="Balance updating. Please try again.";return
 waiting=true;refresh();leave.grab_focus()

func finish(data:Dictionary,issue:String) -> void:
 waiting=false
 if issue=="":
  result_sparks=int(data.sparks)
  receipt="Received %d Sparks  ·  Available across your account."%int(data.received)
 else:
  receipt="Reopen to check your balance." if issue=="dispatch_timeout" else issue.replace("_"," ").capitalize()
 refresh()

func close() -> void:
 hide();closed.emit()
