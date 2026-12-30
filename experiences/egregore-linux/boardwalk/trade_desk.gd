# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://market/plaza/scripts/service_menu.gd"
## The SDK still owns the plaza, pagination, seller models and receipts.
## Only public stalls and the rental desk use this presentation.
const Paper=preload("shop_paper.gd")
const Order=preload("res://scripts/shop_order.gd")
const Counter=preload("res://scripts/world_paper.gd")
const Nav=preload("stall_controls.gd")
var board:=Control.new()
const Tile=preload("listing_card.gd")
var order:=Order.new()
var in_cart:=false
var cursor:=""
var cart_owner:=""
var last_funds:=-1
var balance:=Label.new()
var basket:=Button.new()
var prompt:=Control.new()
var heading:=Label.new()
var pause_poll:=0.
var confirm_sheet
var return_page:=""
var pending_page:=""
var portraits:SubViewport
var portrait_slot:=-1
var faces:Array[AtlasTexture]=[]
var bookmarks:={}
var render_id:=0
var pending_focus:=""
var restore_focus:=false

func t(source:String)->String:return Nav.t(source)

func input_surface()->String:
 return "stalls/%s/%s/%s/%s"%[page,in_cart,order.phase,render_id]

func covered()->bool:
 var sheet=square.ship.market_sheet
 return sheet and sheet.visible

func _ready():
 super()
 Counter.stationery(self,18)
 var header:=title.get_parent()
 subtitle.hide()
 title.hide()
 header.add_child(heading);header.move_child(heading,0)
 heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 Paper.typeface(heading,20,Paper.PAPER)
 heading.add_theme_stylebox_override("normal",Paper.paint(Counter.SEA,23,6,Counter.CREAM,3))
 heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 heading.clip_text=true
 var spacer:=Control.new();spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 header.add_child(spacer);header.move_child(spacer,1)
 basket.hide()
 detail.add_theme_constant_override("separation",12)
 header.add_theme_constant_override("separation",12)
 header.add_child(basket);header.add_child(balance)
 header.move_child(close_button,-1)
 balance.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 balance.add_theme_stylebox_override("normal",Paper.paint(Color("805537"),24,0,Counter.CREAM,3))
 balance.custom_minimum_size=Counter.WALLET.size
 balance.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 balance.clip_text=true
 balance.draw.connect(func():Counter.coin(balance,Vector2(22,24),1.17))
 Paper.typeface(balance,18,Paper.PAPER)
 Paper.style(basket,Paper.GOLD);basket.pressed.connect(toggle_cart)
 Paper.style(close_button,Paper.PAPER)
 close_button.pressed.disconnect(close);close_button.pressed.connect(back)
 close_button.custom_minimum_size=Counter.BACK.size
 close_button.text="‹   "+t("Back")
 close_button.set_meta("service_key","back")
 basket.set_meta("service_key","basket")
 for key in ["Retry","Resolve"]:
  var b:=find_child(key,true,false) as Button
  b.text=t(b.text);b.set_meta("service_key",key)
  Paper.style(b,Paper.GOLD,17)
 Paper.typeface(note,18,Paper.PAPER);Paper.typeface(hint,17,Paper.PAPER)
 note.get_parent().add_child(prompt)
 prompt.custom_minimum_size.y=31;prompt.draw.connect(draw_keys)
 stock_actions.alignment=BoxContainer.ALIGNMENT_CENTER
 stock_actions.add_theme_constant_override("separation",10)
 arrange_counter(header,note.get_parent())
 client.unavailable.connect(func(_reason):reset_cart();if_visible_render())

# The inherited vertical column used to move both panes whenever a tab,
# error message or listing action appeared. Keep these controls on fixed rails.
func arrange_counter(header:HBoxContainer,footer:HBoxContainer):
 add_theme_stylebox_override("panel",StyleBoxEmpty.new())
 var holder:=Control.new()
 add_child(holder);holder.add_child(board)
 board.size=Counter.CANVAS
 board.draw.connect(func():Counter.panels(board,page=="places"))
 holder.resized.connect(fit_counter.bind(holder))
 var column:=body.get_parent()
 column.hide()
 header.reparent(board,false)
 tabs.reparent(header,false);header.move_child(tabs,0)
 tabs.add_theme_constant_override("separation",12)
 tabs.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
 header.position=Counter.HEADER.position;header.size=Counter.HEADER.size
 footer.reparent(board,false)
 stock_actions.reparent(footer,false);footer.move_child(stock_actions,0)
 prompt.size_flags_vertical=Control.SIZE_SHRINK_CENTER
 for message in [note,hint]:
  message.autowrap_mode=TextServer.AUTOWRAP_OFF
  message.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  message.clip_text=true
 footer.position=Counter.FOOTER.position;footer.size=Counter.FOOTER.size
 for scroll in [shelf,inspector]:
  scroll.reparent(board,false)
  var rect:=Counter.SHELF if scroll==shelf else Counter.DETAILS
  scroll.custom_minimum_size=Vector2.ZERO
  scroll.position=rect.position;scroll.size=rect.size
  var pad:=Counter.INSET-Counter.RING if scroll==shelf else Counter.INSET
  var margins:=Paper.paint(Color.TRANSPARENT,0,pad)
  margins.content_margin_top=22
  margins.content_margin_bottom=Counter.INSET if scroll==shelf else int(Counter.DETAILS.end.y-Counter.ACTION.end.y)
  scroll.add_theme_stylebox_override("panel",margins)
 inspector.focus_mode=Control.FOCUS_ALL
 inspector.add_theme_stylebox_override("focus",Counter.frame(Color.TRANSPARENT,Counter.HONEY,0,0,34,3))
 detail.size_flags_vertical=Control.SIZE_EXPAND_FILL
 content.add_theme_constant_override("separation",11)
 fit_counter(holder)

func fit_counter(holder:Control):
 var ratio:=minf(holder.size.x/Counter.CANVAS.x,holder.size.y/Counter.CANVAS.y)
 board.scale=Vector2.ONE*ratio
 board.position=(holder.size-Counter.CANVAS*ratio)*.5

func _draw():
 Counter.backdrop(self)

func stall_heading(parent:Control,words:String,icon:String):
 var row:=HBoxContainer.new()
 row.add_theme_constant_override("separation",10)
 parent.add_child(row)
 var mark:=Control.new();row.add_child(mark)
 mark.custom_minimum_size=Vector2(52,51)
 mark.draw.connect(func():Counter.badge(mark,Vector2(25,25),icon))
 Paper.label(row,words,31,Counter.HEAD,HORIZONTAL_ALIGNMENT_LEFT)

func supports_cart()->bool:
 return OS.get_environment(Order.PATH)!="" and square.ship.market_sheet!=null and client.world_key=="festival"

func reset_cart():
 if is_instance_valid(confirm_sheet) and confirm_sheet.respond.is_valid():confirm_sheet.dismiss()
 confirm_sheet=null;cart_owner="";cursor="";pending_page="";in_cart=false;order.reset()

func open(kind:String,slot:=1):
 reset_cart();return_page="";bookmarks.clear();pending_focus=""
 super(kind,slot)

func close():
 if order.phase=="sending":return
 reset_cart()
 super()

func back():
 if order.phase=="sending":return
 if order.phase in ["quoting","review"]:order.cancel();render();return
 if in_cart:toggle_cart();return
 if service=="stall" and page=="mine":switch("goods");return
 if page=="sellers":switch("places");return
 if page=="goods" and return_page!="":switch(return_page);return
 close()

func refresh(after:=""):
 if page in ["goods","mine"]:pending_page=after
 super(after)

func received(method:String,value:Dictionary):
 if method in ["bazaar.listings","bazaar.own_listings"] and not queued_refresh and request_view==view_serial and request_slot==selected and request_page==page:
  if cursor!=pending_page:bookmarks.erase(bookmark());focused_row=0;shelf.scroll_vertical=0
  if page=="mine":cursor=pending_page
 if method=="bazaar.checkout" and value.get("confirmed",false):
  square.ship.avatar_client.refresh_workshop()
 if method=="bazaar.world" and value.get("player_id")!=world_data.get("player_id"):
  bookmarks.clear();pending_focus=""
 if method=="bazaar.world" and cart_owner!="" and value.get("player_id")!=cart_owner:reset_cart()
 if method=="bazaar.listings" and not queued_refresh and request_view==view_serial and request_slot==selected and page=="goods":
  cursor=pending_page
  var items:Array=value.get("items",[])
  for key in order.lines.keys():
   var line:Dictionary=order.lines[key]
   if line.after!=cursor:continue
   if not items.any(func(row):return row.id==key and row.revision==line.revision and int(row.price)==line.price):
    order.lines.erase(key);receipt_message=t("A listing changed. We removed it from your basket. Check the rest.")
 super(method,value)

func switch(target:String):
 if order.phase!="browse":return
 remember_selection()
 pending_focus=""
 if page=="goods" and target!="goods":reset_cart()
 cursor="";pending_page="";shelf.scroll_vertical=0;inspector.scroll_vertical=0
 if target=="goods" and page=="places":return_page="places"
 if target=="places":return_page=""
 super(target)

func _process(delta:float):
 super(delta)
 if not visible:return
 if order.phase=="browse":
  if last_funds!=funds() or (restore_focus and not covered()):render()
  return
 pause_poll-=delta
 if pause_poll>0:return
 pause_poll=.08
 if not order.poll():return
 match order.phase:
  "review":
   confirm_sheet=square.ship.market_sheet
   confirm_sheet.review_order(order,answer_cart)
  "complete","uncertain","stopped":
   var paid:=order.received
   var done:=order.phase=="complete"
   var pending:=order.phase=="uncertain"
   receipt_message=t("Purchased %d · In your profile")%paid if done else (t("Payment pending · Check receipt") if pending else order.message)
   if paid>0 and not done:receipt_message=t("%d bought. ")%paid+t(receipt_message)
   resolve_needed=pending
   if pending or done:reset_cart()
   else:order.phase="browse";order.message=""
   if paid>0:square.ship.avatar_client.refresh_workshop()
   if pending:render()
   else:refresh();render()
  "browse":
   if is_instance_valid(confirm_sheet) and confirm_sheet.respond.is_valid():confirm_sheet.dismiss()
   render()
  _:render()

func answer_cart(confirmed:bool):
 if not visible or order.phase!="review":return
 if confirmed:order.buy()
 else:order.cancel()
 render()

func toggle_cart():
 if order.phase!="browse" or not basket.visible:return
 in_cart=not in_cart;render()
 if in_cart:focus_basket()
 else:focus_shelf()

func begin():
 if not basket.visible or order.phase!="browse" or not can_trade():return
 if order.lines.is_empty():
  if not server_items.is_empty() and not in_cart and may_buy(server_items[focused_row]):buy_good(server_items[focused_row])
  if order.lines.is_empty():return
 if funds()>=0 and funds()<order.total():in_cart=true;render();return
 if cart_owner!=world_data.get("player_id"):reset_cart();render();return
 in_cart=true;order.stall=selected;order.start(cart_owner,false);render()

func bookmark()->String:
 return "goods/"+str(selected) if page=="goods" else page

func remember_selection():
 if page in ["goods","mine"] and focused_row>=0 and focused_row<server_items.size():
  bookmarks[bookmark()]={"id":server_items[focused_row].id,"index":focused_row}

func focus_shelf():
 if Nav.available(focus_after) and content.is_ancestor_of(focus_after):Nav.focus(focus_after)
 else:Nav.focus(close_button)

func focus_basket():
 var purchase:=detail.find_child("Purchase",true,false) as Button
 if Nav.available(purchase):Nav.focus(purchase)
 else:Nav.focus(basket)

func focus_detail():
 var row:=Nav.buttons(detail)
 if row.is_empty():Nav.focus(inspector)
 else:Nav.focus(row[0])

func navigate(d:Vector2i):
 var here:=get_viewport().gui_get_focus_owner()
 var head:=Nav.buttons(title.get_parent())
 var foot:=Nav.buttons(note.get_parent())
 if not Nav.available(here) or not board.is_ancestor_of(here):focus_shelf();return
 if here in head or here in foot:
  var top:=here in head
  if d.x:Nav.step(head if top else foot,here,d.x)
  elif (d.y>0)==top:
   if in_cart:focus_detail()
   elif Nav.available(focus_after) and content.is_ancestor_of(focus_after):focus_shelf()
   elif not Nav.buttons(detail).is_empty():focus_detail()
   elif top and not foot.is_empty():Nav.focus(foot[0])
   else:Nav.focus(head[0])
  return
 if here==inspector or detail.is_ancestor_of(here):
  if d.x<0:focus_shelf();return
  if not d.y:return
  var choices:=Nav.buttons(detail)
  var i:=choices.find(here)
  if i>=0 and i+d.y>=0 and i+d.y<choices.size():Nav.focus(choices[i+d.y]);return
  var scroll:=inspector.scroll_vertical
  inspector.scroll_vertical+=d.y*110
  if inspector.scroll_vertical==scroll:
   if d.y<0:Nav.focus(basket if basket.visible else close_button)
   elif here==inspector and not choices.is_empty():Nav.focus(choices[0])
   elif not foot.is_empty():Nav.focus(foot[0])
  elif here!=inspector:Nav.focus(inspector)
  return
 var tiles:=Nav.buttons(content)
 var i:=tiles.find(here)
 if i<0:focus_shelf();return
 if page=="places":
  # The map projects two banks of six stalls, column first.
  if d.x and (i<6)==(d.x>0):Nav.focus(tiles[i+6*d.x]);return
  if d.y and (i%6+d.y) in range(6):Nav.focus(tiles[i+d.y]);return
 elif here.get_parent() is GridContainer:
  var grid:=here.get_parent() as GridContainer
  var n:=Nav.grid_index(i,grid.columns,grid.get_child_count(),d)
  if n>=0:Nav.focus(tiles[n]);return
  if d.y>0 and tiles.size()>grid.get_child_count():Nav.focus(tiles[grid.get_child_count()]);return
 elif d.y and i+d.y>=0 and i+d.y<tiles.size():Nav.focus(tiles[i+d.y]);return
 if d.x>0:focus_detail()
 elif d.y<0:Nav.focus(head[0])
 elif d.y>0:
  if not foot.is_empty():Nav.focus(foot[0])
  else:focus_detail()

func _input(e:InputEvent):
 if not visible or covered():return
 if order.phase!="browse":
  if e.is_action_pressed("ui_cancel"):back()
  if e is InputEventKey or e is InputEventJoypadButton:get_viewport().set_input_as_handled()
  return
 var d:=Nav.direction(e)
 if d!=Vector2i.ZERO:
  navigate(d);get_viewport().set_input_as_handled();return
 if basket.visible and (e.is_action_pressed("pick_item") or e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_TAB):
  toggle_cart();get_viewport().set_input_as_handled();return
 if basket.visible and (e is InputEventJoypadButton and e.is_action_pressed("decorate") or e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_C):
  begin();get_viewport().set_input_as_handled();return
 if tabs.visible and (e.is_action_pressed("previous_item") or e.is_action_pressed("next_item")):
  var step:=-1 if e.is_action_pressed("previous_item") else 1
  var index:int=["places","sellers","mine"].find(page)
  switch(tabs.get_child(posmod(index+step,tabs.get_child_count())).get_meta("service_key"))
  get_viewport().set_input_as_handled();return
 super(e)

func funds()->int:
 return int(square.ship.avatar_client.inventory.get("sparks",-1))

func update_guidance():
 super()
 if not cue:return
 if shoulder_hint.visible:shoulder_hint.get_child(2).text=t("Tabs")
 prompt.custom_minimum_size.x=421 if basket.visible else 140
 prompt.queue_redraw()

func draw_keys():
 var pad:bool=cue.gamepad
 var key:String=cue.glyph("pick_item") if pad else "Tab"
 var buy:String=cue.glyph("decorate") if pad else "C"
 var x:=0.
 if basket.visible:
  x=Counter.hint(prompt,Vector2(x,16),key,t("Items") if in_cart else t("Basket"),pad)
  x=Counter.hint(prompt,Vector2(x,16),buy,t("Buy"),pad)
  Counter.hint(prompt,Vector2(x,16),cue.menu_key(false) if pad else "Esc",t("Back"),pad)
 else:Counter.hint(prompt,Vector2(x,16),cue.menu_key(false) if pad else "Esc",t("Back"),pad)

func render():
 if not title:return
 render_id+=1
 var previous:=get_viewport().gui_get_focus_owner()
 var key:String=previous.get_meta("service_key","") if previous and is_ancestor_of(previous) else ""
 if pending_focus!="":key=pending_focus
 destroy_preview()
 for group in [tabs,stock_actions,content,detail]:clear(group)
 focus_after=null
 anchor_left=0;offset_left=0;offset_right=0;offset_top=0;offset_bottom=0
 tabs.visible=service=="office" and page!="goods"
 stock_actions.hide()
 inspector.show()
 var amount:=funds();last_funds=amount
 balance.visible=amount>=0;balance.text="     "+t("%d Sparks")%amount
 Paper.typeface(balance,18 if amount<1000 else 16 if amount<100000 else 14,Paper.PAPER)
 heading.visible=not tabs.visible
 board.queue_redraw()
 note.get_parent().size=Counter.FOOTER.size
 title.get_parent().size=Counter.HEADER.size
 basket.visible=page=="goods" and supports_cart() and client.has_checkout and place().get("tenant_id")!=world_data.get("player_id")
 basket.text="‹  "+t("Back to items") if in_cart else (t("Basket  ·  %d  /  %d Sparks")%[order.units(),order.total()] if order.units()>0 else t("Basket   ·   Empty"))
 title.text={"places":t("Stall rentals"),"sellers":t("Choose a keeper"),"mine":t("My listings")}.get(page,t("Stall %02d")%selected)
 basket.clip_text=true;basket.custom_minimum_size.x=304
 basket.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 basket.tooltip_text=basket.text
 if page=="goods" and place().get("tenant_name"):title.text+="   ·   "+str(place().tenant_name)
 heading.text="  "+title.text+"  "
 heading.custom_minimum_size.x=clampf(heading.get_theme_default_font().get_string_size(heading.text,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x+32,172,368)
 note.text="";hint.text=""
 if not client.has_checkout or not world_data.get("payments_available",false):note.text=t("Browsing only")
 if not receipt_message.is_empty() and not loading:note.text=t(receipt_message)
 if not order.message.is_empty():note.text=t(order.message)
 if not client.endpoint_override.is_empty():note.text=t("Test Sparks   ")+note.text
 if loading:hint.text=t("Checking with the market…")
 elif status!="":hint.text=t(status)
 if order.phase=="quoting":hint.text=t("Checking prices…")
 if order.phase=="sending":hint.text=t("Paid for %d · Waiting for receipt…")%order.received
 for message in [note,hint]:message.tooltip_text=message.text
 hint.visible=hint.text!=""
 find_child("Retry",true,false).visible=hint.visible and not loading and order.phase=="browse"
 find_child("Resolve",true,false).visible=resolve_needed and client.has_checkout and not loading
 close_button.disabled=order.phase=="sending"
 basket.disabled=order.phase!="browse"
 if tabs.visible:
  for entry in [["places",t("Stalls")],["sellers",t("Keepers")],["mine",t("My listings")]]:
   var tab:=Paper.button(tabs,entry[1],switch.bind(entry[0]),Paper.TEAL if page==entry[0] else Paper.PAPER)
   tab.custom_minimum_size=Vector2(154,Counter.HEADER.size.y)
   tab.set_meta("service_key",entry[0]);tab.toggle_mode=true;tab.set_pressed_no_signal(page==entry[0])
   if page==entry[0]:
    for state in ["pressed","hover_pressed"]:tab.add_theme_stylebox_override(state,Paper.paint(Counter.SEA,23,7,Counter.CREAM,3))
    for state in ["pressed","hover_pressed","focus"]:tab.add_theme_color_override("font_"+state+"_color",Color.WHITE)
 update_guidance()
 match page:
  "places":render_places()
  "sellers":render_sellers()
  _:render_goods()
 restore_focus=covered()
 if restore_focus:return
 if not loading:pending_focus=""
 if key!="":
  for control in board.find_children("*","Button",true,false):
   if control.get_meta("service_key","")!=key or not control.is_visible_in_tree():continue
   if Nav.available(control):Nav.focus(control);return
   if loading:pending_focus=key
 if in_cart:focus_basket()
 elif Nav.available(focus_after):Nav.focus(focus_after)
 else:Nav.focus(close_button)

func render_places():
 super()
 for tag in content.get_child(0).labels:tag.text=t(tag.text)
 for marker in content.get_child(0).markers.values():
  var slot:=int(marker.text)
  var index:int=world_data.get("places",[]).find_custom(func(r):return int(r.slot)==slot)
  var entry:Dictionary=world_data.places[index] if index>=0 else {}
  var rented:bool=entry.get("tenant_id")!=null
  var yours:bool=rented and entry.tenant_id==world_data.get("player_id")
  var fill:=Paper.GOLD if yours else Color("e0d6ee") if rented else Paper.MINT if entry.get("weekly_price")!=null else Color("dddace")
  for state in ["normal","pressed","hover","hover_pressed","focus"]:
   marker.add_theme_stylebox_override(state,Paper.paint(Color.TRANSPARENT if state=="focus" else fill,7,0,Paper.TEAL if state=="normal" else Color("9d490d"),1 if state=="normal" else 3))
   marker.add_theme_color_override("font_"+state+"_color",Paper.INK)
  marker.add_theme_stylebox_override("focus",Counter.frame(Color.TRANSPARENT,Counter.HONEY,0,0,9,3))
  Paper.typeface(marker,15)
  marker.pressed.connect(focus_detail)
 var legend:=HBoxContainer.new();legend.alignment=BoxContainer.ALIGNMENT_CENTER;content.add_child(legend)
 legend.add_theme_constant_override("separation",12)
 for entry in [[t("Available"),Paper.MINT],[t("Occupied"),Color("e0d6ee")],[t("Yours"),Paper.GOLD]]:
  var l:=Paper.label(legend,entry[0],16)
  l.add_theme_stylebox_override("normal",Paper.paint(entry[1],17,6))

func select_place(slot:int):
 selected=slot
 focus_after=content.get_child(0).markers[slot]
 for marker in content.get_child(0).markers.values():marker.set_pressed_no_signal(int(marker.text)==slot)
 clear(detail)
 var row:=place()
 stall_heading(detail,t("Stall %02d   ·   %s row")%[slot,t("West") if slot<=6 else t("East")],"market")
 if row.get("tenant_id")!=null:
  var yours:bool=row.tenant_id==world_data.get("player_id")
  Paper.label(detail,t("Your stall") if yours else str(row.tenant_name) if row.get("tenant_name") else t("Occupied"),22,Paper.TEAL)
  if row.get("expires_at")!=null:Paper.label(detail,t("Until %s")%str(row.expires_at).left(10),18,Paper.MUTED)
  detail.add_spacer(false)
  Paper.button(detail,t("Manage stall") if yours else t("Browse wares"),switch.bind("goods"),Paper.TEAL).custom_minimum_size.y=Counter.ACTION.size.y
  return
 if world_data.get("owner_id")!=null and world_data.owner_id==world_data.get("player_id"):
  Paper.label(detail,t("You manage this market."));return
 if row.get("weekly_price")==null or world_data.get("seller_price")==null or not row.has("revision"):
  Paper.label(detail,t("Checking availability…") if loading else t("Not available to rent"));return
 var fee:=int(world_data.seller_price)
 var cost:=int(row.weekly_price)
 Paper.label(detail,t("Available"),20,Paper.TEAL)
 detail.add_spacer(false)
 Paper.label(detail,t("7 days    ·    %d Sparks")%cost)
 Paper.label(detail,t("Keeper    ·    %d Sparks")%fee)
 var total:=Paper.label(detail,t("%d Sparks total")%(cost+fee),23)
 total.add_theme_stylebox_override("normal",Paper.paint(Paper.MINT))
 Paper.label(detail,t("No automatic renewal"),17,Paper.MUTED)
 if funds()>=0 and cost+fee>funds():Paper.label(detail,t("Need %d more Sparks")%(cost+fee-funds()),18,Color("963b26"))
 detail.add_spacer(false)
 var choose_keeper:=Paper.button(detail,t("Choose keeper"),switch.bind("sellers"),Paper.TEAL)
 choose_keeper.disabled=not can_trade();choose_keeper.custom_minimum_size.y=Counter.ACTION.size.y

# Share a single still render across the twelve buttons. No per-tile viewport
# or recurring animation cost while choosing a keeper.
func build_faces():
 if DisplayServer.get_name()=="headless" or (portraits and portrait_slot==selected):return
 if portraits:
  portraits.queue_free()
  faces.clear()
 portrait_slot=selected
 portraits=SubViewport.new();portraits.own_world_3d=true;portraits.transparent_bg=true
 portraits.size=Vector2i(576,432);portraits.render_target_update_mode=SubViewport.UPDATE_ONCE
 add_child(portraits)
 var cast:=Population.new();portraits.add_child(cast);cast.set_process(false)
 for index in SELLERS.size():
  var col:=index%4;var y:=floori(index/4.)
  var at:=Vector3((col-1.5)*1.96,(1.-y)*1.96-.86,0)
  var npc:=cast.figure(SELLERS[index],at,.48,-1,Population.keeper_key(SELLERS[index],selected))
  if npc.visual is Population.Citizen:
   npc.visual.set_process(false)
   npc.visual.head.still(npc.visual.look.joy)
  npc.node.rotation.y=.23;npc.player.pause()
  var sprite:=AtlasTexture.new();sprite.atlas=portraits.get_texture()
  sprite.region=Rect2(col*144,y*144,144,144);sprite.filter_clip=true;faces.append(sprite)
 var light:=DirectionalLight3D.new();portraits.add_child(light)
 light.rotation_degrees=Vector3(-28,-34,0);light.light_energy=1.4
 var env:=WorldEnvironment.new();env.environment=Environment.new()
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=Color("fff3d9");env.environment.ambient_light_energy=.95
 portraits.add_child(env)
 var camera:=Camera3D.new();portraits.add_child(camera)
 camera.position.z=8;camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=5.88
 RenderingServer.frame_post_draw.connect(cast.queue_free,CONNECT_ONE_SHOT)

func render_sellers():
 build_faces()
 var grid:=GridContainer.new()
 grid.columns=3;grid.add_theme_constant_override("v_separation",12);grid.add_theme_constant_override("h_separation",10)
 content.add_child(grid)
 for i in SELLERS.size():
  var tile:=Paper.button(grid,t(NAMES[i]),select_seller.bind(i))
  tile.custom_minimum_size.y=105
  if not faces.is_empty():
   tile.icon=faces[i];tile.add_theme_constant_override("icon_max_width",62)
   tile.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
   tile.clip_text=true
   tile.add_theme_constant_override("h_separation",1)
   Paper.typeface(tile,18)
  tile.tooltip_text=tile.text
  tile.set_meta("service_key","keeper-%d"%i)
  tile.focus_entered.connect(select_seller.bind(i))
  tile.pressed.connect(focus_detail)
  if i==seller:focus_after=tile
 select_seller(seller)

func select_seller(index:int):
 focus_after=content.get_child(0).get_child(index)
 if index==seller and is_instance_valid(preview_actor):return
 seller=index;destroy_preview();clear(detail)
 Paper.label(detail,t(NAMES[index]),24)
 make_preview(SELLERS[index])
 preview.get_parent().custom_minimum_size.y=198
 view_camera.position=Vector3(0,1.22,2.82);view_camera.look_at(Vector3(0,.82,0))
 var row:=place()
 var fee:=int(world_data.get("seller_price",0))
 var valid:bool=fee>0 and row.get("weekly_price")!=null and row.has("revision") and row.get("tenant_id")==null and seller_offers.any(func(x):return x.id==SELLERS[index] and x.price!=null and int(x.price)==fee)
 if not valid:
  Paper.label(detail,t("Checking availability…") if loading else t("Pick a vacant stall and an available keeper to run it."),18)
  detail.add_spacer(false)
  Paper.button(detail,t("View stalls"),switch.bind("places")).custom_minimum_size.y=Counter.ACTION.size.y;return
 var cost:=int(row.weekly_price)
 Paper.label(detail,t("Stall %02d   ·   7 days")%selected,20)
 Paper.label(detail,t("%d rent   +   %d keeper")%[cost,fee],18,Paper.MUTED)
 var args={"action":"rent","slot":selected,"revision":row.revision,"price":cost,"species":SELLERS[index],"seller_price":fee}
 var shortfall:=funds()>=0 and funds()<cost+fee
 if shortfall:Paper.label(detail,t("Need %d more Sparks")%(cost+fee-funds()),18,Color("963b26"))
 detail.add_spacer(false)
 var rent:=Paper.button(detail,t("Rent for %d Sparks")%(cost+fee),checkout.bind(args),Paper.TEAL)
 rent.set_meta("service_key","rent-%d-%d"%[selected,index])
 rent.custom_minimum_size.y=Counter.ACTION.size.y
 rent.disabled=not can_trade() or shortfall or world_data.get("owner_id")==world_data.get("player_id")

func render_goods():
 var mine:=page=="mine"
 var counter:=place()
 var owns:bool=counter.get("tenant_id")!=null and counter.tenant_id==world_data.get("player_id")
 stall_heading(content,t("Your items") if mine else t("Market wares"),"bag" if mine else "market")
 var grid:=GridContainer.new();grid.columns=3
 var gap:=Counter.PITCH-Counter.TILE-Vector2.ONE*Counter.RING*2
 grid.add_theme_constant_override("v_separation",int(gap.y));grid.add_theme_constant_override("h_separation",int(gap.x))
 content.add_child(grid)
 if not mine and client.has_checkout:
  stock_actions.show()
  if owns and counter.get("species")!=null:
   var list_item:=Paper.button(stock_actions,t("List an item"),checkout.bind({"action":"list","slot":selected,"price":INITIAL_ASK}),Paper.TEAL)
   list_item.disabled=not can_trade();list_item.set_meta("service_key","list")
   if not list_item.disabled:focus_after=list_item
   if counter.get("recent_sale") is Dictionary and note.text=="":
    note.text=t("Sold %s  ·  +%d Sparks")%[counter.recent_sale.title,int(counter.recent_sale.price)]
  if owns and client.has_counter:Paper.button(stock_actions,t("My listings"),switch.bind("mine"),Paper.PAPER)
  var bag:=Paper.button(stock_actions,t("Profile items"),checkout.bind({"action":"inventory"}),Paper.PAPER)
  bag.disabled=loading or order.phase!="browse";bag.set_meta("service_key","inventory")
  if not focus_after and not bag.disabled:focus_after=bag
  for item in stock_actions.get_children():
   item.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
   item.custom_minimum_size.x=216
 if server_items.is_empty():
  Paper.label(content,t("Checking stock…") if loading else (t("No items listed.") if goods_confirmed else t("Stock unavailable")),21,Paper.MUTED)
  if not mine and goods_confirmed and not loading and counter.get("tenant_id")==null and counter.get("weekly_price")!=null and world_data.get("seller_price")!=null and can_trade() and world_data.get("owner_id")!=world_data.get("player_id"):
   Paper.label(detail,t("Available for 7 days"),23)
   var cost:=int(counter.weekly_price)+int(world_data.seller_price)
   Paper.label(detail,t("%d Sparks including keeper")%cost,20)
   detail.add_spacer(false)
   focus_after=Paper.button(detail,t("Rental details"),open.bind("office",selected),Paper.TEAL)
   focus_after.custom_minimum_size.y=Counter.ACTION.size.y
  elif in_cart:draw_order()
  else:
   stall_heading(detail,t("Listing") if mine else t("Item"),"ticket")
   Paper.label(detail,t("Something to sell? List it at your stall.") if mine else t("When items are listed, select one to see the details."),18,Paper.MUTED)
  return
 var saved:Dictionary=bookmarks.get(bookmark(),{})
 if not saved.is_empty():
  var prior:int=server_items.find_custom(func(entry):return entry.id==saved.id)
  focused_row=prior if prior>=0 else int(saved.index)
 focused_row=clampi(focused_row,0,server_items.size()-1)
 for i in server_items.size():
  var item:Dictionary=server_items[i]
  var info:Dictionary=item.get("presentation",{})
  var tile:=Tile.new()
  tile.item_title=info.get("title",t("Item"));tile.game=info.get("game","");tile.face=Goods.illustration(info)
  tile.price=str(int(item.price))
  tile.condition={"sold":t("Sold"),"withdrawn":t("Returned")}.get(item.get("state",""),"")
  tile.selected=order.lines.has(item.id);tile.available=basket.visible and may_buy(item)
  tile.accessibility_name=tile.item_title+" · "+t("%d Sparks")%int(item.price)
  tile.tooltip_text=tile.item_title
  tile.set_meta("service_key","listing-"+str(item.id));grid.add_child(tile)
  tile.focus_entered.connect(inspect_good.bind(i,grid))
  tile.pressed.connect(choose.bind(i,grid))
  if i==focused_row:focus_after=tile
 if next_page!="":Paper.button(content,t("More items  ›"),refresh.bind(next_page)).disabled=loading or order.phase!="browse"
 if cursor!="" or (mine and pending_page!=""):Paper.button(content,t("First page"),refresh.bind("")).disabled=loading or order.phase!="browse"
 if in_cart:draw_order()
 else:inspect_good(focused_row,grid)

func choose(index:int,grid:Control):
 if order.phase!="browse":return
 inspect_good(index,grid)
 if may_buy(server_items[index]):buy_good(server_items[index])
 else:
  for b in detail.get_children():
   if b is Button and not b.disabled:b.grab_focus();return

func buy_good(offer:Dictionary):
 if not may_buy(offer) or order.phase!="browse":return
 if not supports_cart():super(offer);return
 if not basket.visible:return
 var info:Dictionary=offer.presentation
 var line={"id":offer.id,"kind":"listing","price":int(offer.price),"revision":offer.revision,"after":cursor,
  "title":info.title,"info":info}
 cart_owner=world_data.player_id
 order.change(line,-1 if order.lines.has(offer.id) else 1)
 receipt_message="";render()

func inspect_good(index:int,offers:Control):
 focused_row=index
 remember_selection()
 focus_after=offers.get_child(index)
 for tile in offers.get_children():tile.inspected=tile.get_index()==index
 if in_cart:return
 clear(detail)
 var row:Dictionary=server_items[index]
 var info:Dictionary=row.presentation
 Paper.art(detail,info,171)
 Paper.label(detail,info.get("title",t("Item")),24)
 if info.get("game","")!="":Paper.label(detail,info.game,17,Paper.MUTED)
 for fact in info.get("facts",[]):Paper.label(detail,"%s   ·   %s"%[fact.label,fact.value],17)
 var price:=int(row.price)
 if may_buy(row):
  Paper.label(detail,t("%d Sparks")%price,23,Color("865021"))
  var added:=order.lines.has(row.id)
  var caption:=t("Remove from basket") if added else t("Add to basket") if supports_cart() else t("Buy for %d Sparks")%price
  detail.add_spacer(false)
  var add:=Paper.button(detail,caption,buy_good.bind(row),Paper.RED if added else Paper.TEAL)
  add.set_meta("service_key","add-"+str(row.id))
  add.custom_minimum_size.y=Counter.ACTION.size.y
 elif row.get("state") in ["sold","withdrawn"]:
  Paper.label(detail,t("Returned to your profile") if row.state=="withdrawn" else t("Sold for %d Sparks")%price,21,Paper.TEAL)
 elif page=="mine" or (row.get("seller_id")!=null and row.seller_id==world_data.get("player_id")):
  Paper.label(detail,t("%d Sparks")%price,22)
  if not client.has_counter:return
  detail.add_spacer(false)
  for action in ["reprice","withdraw"]:
   var slot:=selected
   for place_row in world_data.get("places",[]):
    if row.has("place_id") and place_row.get("id")==row.place_id:slot=int(place_row.slot);break
   var args={"action":action,"slot":slot,"listing_id":row.id,"revision":row.revision,"price":price}
   var b:=Paper.button(detail,t("Change price") if action=="reprice" else t("Take back"),checkout.bind(args),Paper.TEAL if action=="reprice" else Paper.RED)
   b.custom_minimum_size.y=Counter.ACTION.size.y
   b.set_meta("service_key",action+"-"+str(row.id))
   b.disabled=loading or resolve_needed or (action=="reprice" and not can_trade())

func draw_order():
 stall_heading(detail,t("Basket"),"basket")
 if order.lines.is_empty():
  Paper.label(detail,t("Your basket is empty"),20,Paper.MUTED)
  detail.add_spacer(false)
  Paper.button(detail,t("Browse items"),toggle_cart,Paper.TEAL).custom_minimum_size.y=Counter.ACTION.size.y
  return
 var scroll:=ScrollContainer.new();scroll.custom_minimum_size.y=170;detail.add_child(scroll)
 scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
 scroll.follow_focus=true;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 var list:=VBoxContainer.new();list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(list)
 for line in order.lines.values():
  var row:=HBoxContainer.new();list.add_child(row)
  row.add_theme_constant_override("separation",13)
  row.custom_minimum_size.y=83
  Paper.art(row,line.info,66)
  var l:=Paper.label(row,line.title+"\n"+t("%d Sparks")%line.price,19,Counter.TEXT,HORIZONTAL_ALIGNMENT_LEFT)
  l.size_flags_stretch_ratio=4.
  var remove:=Paper.button(row,"−",drop.bind(line,-1),Paper.RED)
  remove.size_flags_vertical=Control.SIZE_SHRINK_CENTER
  remove.set_meta("service_key","remove-"+str(line.id))
  remove.accessibility_name=t("Remove %s")%line.title;remove.disabled=order.phase!="browse"
 Paper.button(detail,t("Clear basket"),drop.bind({},0)).disabled=order.phase!="browse"
 var after:=funds()-order.total()
 if funds()>=0:Paper.label(detail,t("After purchase   %d Sparks")%after if after>=0 else t("Need %d more Sparks")%-after,18)
 var pay:=Paper.button(detail,t("Buy for %d Sparks")%order.total(),begin,Paper.TEAL)
 pay.custom_minimum_size.y=Counter.ACTION.size.y
 pay.add_theme_font_size_override("font_size",22)
 pay.set_meta("service_key","purchase")
 pay.name="Purchase";pay.disabled=not can_trade() or order.phase!="browse" or (funds()>=0 and after<0)

func drop(line:Dictionary,amount:int):
 if order.phase!="browse":return
 if amount==0:order.lines.clear()
 else:order.change(line,amount)
 render()
