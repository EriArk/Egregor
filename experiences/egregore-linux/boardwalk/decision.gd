# SPDX-License-Identifier: GPL-3.0-or-later
extends CanvasLayer
## Review sheets belong to the standalone host, even when the request came
## from a festival game, a recovery button or a different SDK client.
const Paper=preload("shop_paper.gd")
const World=preload("res://scripts/world_paper.gd")
const Nav=preload("stall_controls.gd")
const WAIT=.10
var path:=OS.get_environment("EGREGORE_COUNTER")
var remaining:=0.
var showing:=""
var ticket:=""
var prior:Control
var column:=VBoxContainer.new()
var card:=PanelContainer.new()
var amount:=""
var replace_amount:=true
var number:Label
var submit:Button
var operation:=""
var previous_mouse:int
var respond:Callable
var last_frame:=""
var page_id:=0
var grid:GridContainer
var actions:HBoxContainer
var list:ScrollContainer

func t(source:String)->String:return Nav.t(source)

func input_surface()->String:return "receipt/"+str(page_id)

func _ready():
 layer=125;hide();process_mode=Node.PROCESS_MODE_ALWAYS
 var shade:=ColorRect.new();shade.color=Color("081f22ab")
 add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var middle:=Control.new();shade.add_child(middle)
 middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 middle.add_child(card);World.stationery(card,18);World.panel(card,24,18)
 # Fit the review, including the four keypad rows, on a 540 px viewport.
 middle.resized.connect(fit_card)
 card.minimum_size_changed.connect(fit_card,CONNECT_DEFERRED)
 card.add_child(column);column.add_theme_constant_override("separation",12)

func fit_card():
 var area:Vector2=card.get_parent_control().size-Vector2(32,30)
 card.reset_size()
 if area.x<=0 or area.y<=0 or card.size.x<=0 or card.size.y<=0:return
 card.position=((card.get_parent_control().size-card.size)*.5).round()
 card.pivot_offset=card.size*.5
 card.scale=Vector2.ONE*minf(1.,minf(area.x/card.size.x,area.y/card.size.y))

func _process(delta:float):
 remaining-=delta
 if remaining>0. or path=="" or respond.is_valid():return
 remaining=WAIT
 if not FileAccess.file_exists(path):return
 var file:=FileAccess.open(path,FileAccess.READ)
 if not file:return
 var frame:=file.get_as_text()
 if frame==last_frame:return
 var state=JSON.parse_string(frame)
 if state is Dictionary:
  last_frame=frame
  if state.is_empty():dismiss()
  elif state.get("ticket","")!="":present(state)

func start(width:int):
 if not visible:
  prior=get_viewport().gui_get_focus_owner()
  previous_mouse=Input.mouse_mode;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 for child in column.get_children():column.remove_child(child);child.queue_free()
 column.custom_minimum_size.x=width
 amount="";replace_amount=true;operation=""
 number=null;submit=null;grid=null;actions=null;list=null
 page_id+=1
 show();fit_card.call_deferred()

func dismiss():
 if not visible:return
 hide();ticket="";respond=Callable()
 if is_instance_valid(prior):Nav.focus(prior)
 prior=null
 Input.mouse_mode=previous_mouse

func send(op:String,index:=-1):
 if not visible:return
 if respond.is_valid():
  var callback:=respond;dismiss();callback.call(op=="confirm");return
 if ticket=="":return
 var cmd:={"ticket":ticket,"op":op}
 if op=="pick":cmd.index=index
 if op=="price":
  if amount.to_int()<1 or amount.to_int()>2147483647:return
  cmd.price=amount.to_int()
 ticket=""
 print("egregore/counter "+JSON.stringify(cmd))
 # Keep input captured through the button release and until the host responds.
 start(444)
 Paper.label(column,t("Checking with the market…"),23)

func buttons(caption:String,op:String):
 actions=HBoxContainer.new();column.add_child(actions)
 actions.add_theme_constant_override("separation",12)
 var back:=Paper.button(actions,t("Back"),send.bind("back"))
 if caption!="":
  submit=Paper.button(actions,caption,send.bind(op),Paper.TEAL)
  submit.size_flags_stretch_ratio=1.8
 back.grab_focus()

func line(key:String,value:String):
 var row:=HBoxContainer.new();column.add_child(row)
 Paper.label(row,key,18,Paper.MUTED,HORIZONTAL_ALIGNMENT_LEFT)
 Paper.label(row,value,19,Paper.INK,HORIZONTAL_ALIGNMENT_RIGHT)

func review_order(order,reply:Callable):
 if visible:return
 start(522);respond=reply
 Paper.label(column,t("Stall %02d   ·   Review order")%order.stall,26)
 list=ScrollContainer.new();column.add_child(list)
 var scroll:=list
 scroll.custom_minimum_size.y=mini(order.units()*52,246)
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 var stack:=VBoxContainer.new();stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(stack)
 for item in order.lines.values():
  var row:=HBoxContainer.new();stack.add_child(row)
  Paper.art(row,item.info,42)
  Paper.label(row,item.title,18,Paper.INK,HORIZONTAL_ALIGNMENT_LEFT)
  Paper.label(row,t("%d Sparks")%item.price,18,Paper.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 if order.units()>1:Paper.label(column,t("We charge for each item separately. If stock changes, we stop the order."),16,Paper.MUTED)
 buttons(t("Buy for %d Sparks")%order.total(),"confirm")

func present(state:Dictionary):
 if state.ticket==showing:return
 showing=state.ticket;ticket=showing
 var picking:bool=state.get("picker",false)
 start(782 if picking else 506)
 operation=state.get("action","")
 var slot:=int(state.get("slot",0))
 var action:String={"list":"List an item","inventory":"Profile items","buy":"Buy item","reprice":"Change price",
  "withdraw":"Take item back","weekly":"Weekly rent","rent":"Rent a stall","festival":"Festival ticket",
  "build":"Build a counter","store":"Review purchase"}.get(operation,"Review payment")
 var retry:bool=state.get("retry",false)
 if retry:action="Check previous payment"
 Paper.label(column,t(action)+(t("   ·   Stall %02d")%slot if slot>0 and operation!="inventory" else ""),26)
 if picking:
  picker(state);return
 var subject:String=state.get("subject","")
 var origin:String=state.get("origin","")
 if subject!="":
  if operation in ["inventory","buy","reprice","list","withdraw"]:
   Paper.art(column,{"game":origin,"title":subject},68)
  Paper.label(column,subject,23,Paper.TEAL)
  if origin!="":Paper.label(column,origin,17,Paper.MUTED)
 var price:=int(state.get("price",0))
 if retry:
  Paper.label(column,t("Check the original receipt. If the payment went through, you won’t pay twice."),17,Paper.MUTED)
 if operation in ["list","reprice","weekly"] and not retry:
  keypad(price);return
 if operation=="rent":
  line(t("7 days"),t("%d Sparks")%price)
  line(str(state.get("keeper",t("Keeper"))),t("%d Sparks")%int(state.seller_price))
  price+=int(state.seller_price)
  Paper.label(column,t("Your rental ends automatically after 7 days."),17,Paper.MUTED)
 if operation=="inventory":
  Paper.label(column,t(str(state.get("state","")).capitalize()),18)
  buttons("","");return
 if operation=="withdraw":
  Paper.label(column,t("Remove this listing and return the item to your profile?"),18)
  buttons(t("Take back"),"confirm");return
 if subject=="" and operation!="rent":Paper.label(column,state.get("text",""),18)
 if retry:
  line(t("Original amount"),t("%d Sparks")%price)
  buttons(t("Check receipt"),"confirm")
 else:
  var caption:String={"rent":"Rent for %d Sparks","festival":"Play for %d Sparks","build":"Build for %d Sparks"}.get(operation,"Buy for %d Sparks")
  buttons(t(caption)%price,"confirm")

func picker(state:Dictionary):
 var rows:Array=state.get("items",[])
 var first:Button
 if rows.is_empty():
  Paper.label(column,t("No items on this page.") if state.get("next",false) else t("No items available."),21,Paper.MUTED)
 else:
  var scroll:=ScrollContainer.new();column.add_child(scroll)
  scroll.follow_focus=true;scroll.custom_minimum_size.y=mini(365,ceili(rows.size()/3.)*96)
  scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
  grid=GridContainer.new();grid.columns=3;scroll.add_child(grid)
  grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
  for i in rows.size():
   var row:Dictionary=rows[i]
   var tile:=Paper.button(grid,str(row.title)+"\n"+str(row.get("game","")),send.bind("pick",i))
   tile.icon=Paper.Goods.illustration(row)
   tile.add_theme_constant_override("icon_max_width",44)
   tile.clip_text=true;tile.custom_minimum_size.y=90
   tile.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
   tile.tooltip_text=tile.text
   Paper.typeface(tile,16)
   if operation=="inventory":tile.text+="\n"+t(str(row.state).capitalize())
   if not first:first=tile
 buttons(t("Next page") if state.get("next",false) else "","more")
 if first:first.grab_focus()

func keypad(price:int):
 amount=str(price)
 number=Paper.label(column,"",26)
 number.add_theme_stylebox_override("normal",Paper.paint(Paper.MINT,18,6))
 grid=GridContainer.new();grid.columns=3;column.add_child(grid)
 for key in ["1","2","3","4","5","6","7","8","9","Clear","0","⌫"]:
  var b:=Paper.button(grid,t(key),digit.bind(key))
  b.custom_minimum_size.y=42
 buttons(t({"list":"List for sale","reprice":"Save price","weekly":"Set rent"}[operation]),"price")
 refresh_amount()
 grid.get_child(0).grab_focus()

func digit(key:String):
 if key=="Clear":amount=""
 elif key=="⌫":amount=amount.left(-1)
 else:
  var candidate:String=key if replace_amount else amount+key
  if candidate.length()>10 or candidate.to_int()>2147483647:return
  amount=str(candidate.to_int())
 replace_amount=false
 refresh_amount()

func refresh_amount():
 number.text=t("%s Sparks")%(amount if amount!="" else "—")
 if amount.to_int()<1 and submit.has_focus():actions.get_child(0).grab_focus()
 submit.disabled=amount.to_int()<1

func face(ok:bool):
 if not ok:send("back");return
 var focus:=get_viewport().gui_get_focus_owner()
 if focus is Button and card.is_ancestor_of(focus) and Nav.available(focus):focus.pressed.emit()

func _input(e:InputEvent):
 if not visible or e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:return
 if e is InputEventKey and e.pressed and not e.echo:
  if number and e.unicode>=48 and e.unicode<=57:digit(String.chr(e.unicode))
  elif number and e.keycode==KEY_BACKSPACE:digit("⌫")
  elif e.is_action_pressed("ui_cancel"):face(false)
  elif e.is_action_pressed("ui_accept"):face(true)
  else:navigate(e)
 elif e is InputEventJoypadButton and e.pressed:
  if e.is_action_pressed("pause_ship"):face(false)
  else:navigate(e)
 get_viewport().set_input_as_handled()

func navigate(e:InputEvent):
 if not actions:return
 var d:=Nav.direction(e)
 if d==Vector2i.ZERO:return
 var focus:=get_viewport().gui_get_focus_owner()
 if not focus or not card.is_ancestor_of(focus):
  actions.get_child(0).grab_focus();return
 if list and d.y:
  list.scroll_vertical+=d.y*52
  return
 if focus.get_parent()==actions:
  if d.x:Nav.step(Nav.buttons(actions),focus,d.x)
  elif d.y<0 and grid:
   var n:=grid.get_child_count()
   var first:=n-1-(n-1)%grid.columns
   Nav.focus(grid.get_child(first if focus==actions.get_child(0) else n-1))
 elif grid and focus.get_parent()==grid:
  var index:=Nav.grid_index(focus.get_index(),grid.columns,grid.get_child_count(),d)
  if index>=0:Nav.focus(grid.get_child(index))
  elif d.y>0:Nav.focus(actions.get_child(0))
