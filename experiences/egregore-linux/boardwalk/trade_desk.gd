# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://market/plaza/scripts/service_menu.gd"
## The SDK still owns the plaza, pagination, seller models and receipts.
## Only public stalls and the rental desk use this presentation.
const Paper=preload("shop_paper.gd")
const Order=preload("res://scripts/shop_order.gd")
const Counter=preload("res://scripts/shop_counter.gd")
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

func _ready():
 super()
 theme=Theme.new()
 theme.default_font=Counter.face()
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
 close_button.text="‹   Back"
 for key in ["Retry","Resolve"]:Paper.style(find_child(key,true,false),Paper.GOLD,17)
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
 reset_cart();return_page=""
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
 if method=="bazaar.checkout" and value.get("confirmed",false):
  square.ship.avatar_client.refresh_workshop()
 if method=="bazaar.world" and cart_owner!="" and value.get("player_id")!=cart_owner:reset_cart()
 if method=="bazaar.listings" and not queued_refresh and request_view==view_serial and request_slot==selected and page=="goods":
  cursor=pending_page
  var items:Array=value.get("items",[])
  for key in order.lines.keys():
   var line:Dictionary=order.lines[key]
   if line.after!=cursor:continue
   if not items.any(func(row):return row.id==key and row.revision==line.revision and int(row.price)==line.price):
    order.lines.erase(key);receipt_message="A listing changed. Check the remaining items."
 super(method,value)

func switch(target:String):
 if order.phase!="browse":return
 if page=="goods" and target!="goods":reset_cart()
 if target=="goods" and page=="places":return_page="places"
 if target=="places":return_page=""
 super(target)

func _process(delta:float):
 super(delta)
 if not visible:return
 if order.phase=="browse":
  if last_funds!=funds():render()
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
   receipt_message="Purchased %d · In your profile"%paid if done else ("Payment pending · Check receipt" if pending else order.message)
   if paid>0 and not done:receipt_message="%d bought. "%paid+receipt_message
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
 if in_cart:
  var b:=detail.find_child("Purchase",true,false)
  if b and not b.disabled:b.grab_focus()
  else:basket.grab_focus()

func begin():
 if not basket.visible or order.phase!="browse" or not can_trade():return
 if order.lines.is_empty():
  if not server_items.is_empty() and not in_cart and may_buy(server_items[focused_row]):buy_good(server_items[focused_row])
  if order.lines.is_empty():return
 if funds()>=0 and funds()<order.total():in_cart=true;render();return
 if cart_owner!=world_data.get("player_id"):reset_cart();render();return
 in_cart=true;order.stall=selected;order.start(cart_owner,false);render()

func _input(e:InputEvent):
 if not visible:return
 if order.phase!="browse":
  if e.is_action_pressed("ui_cancel"):back()
  if e is InputEventKey or e is InputEventJoypadButton:get_viewport().set_input_as_handled()
  return
 if basket.visible and (e.is_action_pressed("pick_item") or e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_TAB):
  toggle_cart();get_viewport().set_input_as_handled();return
 if basket.visible and (e is InputEventJoypadButton and e.is_action_pressed("decorate") or e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_C):
  begin();get_viewport().set_input_as_handled();return
 super(e)

func funds()->int:
 return int(square.ship.avatar_client.inventory.get("sparks",-1))

func update_guidance():
 super()
 if not cue:return
 prompt.custom_minimum_size.x=398 if basket.visible else 125
 prompt.queue_redraw()

func draw_keys():
 var pad:bool=cue.gamepad
 var key:String=cue.glyph("pick_item") if pad else "Tab"
 var buy:String=cue.glyph("decorate") if pad else "C"
 var x:=0.
 if basket.visible:
  x=Counter.hint(prompt,Vector2(x,16),key,"Items" if in_cart else "Basket",pad)
  x=Counter.hint(prompt,Vector2(x,16),buy,"Buy",pad)
  Counter.hint(prompt,Vector2(x,16),cue.menu_key(false) if pad else "Esc","Back",pad)
 else:Counter.hint(prompt,Vector2(x,16),cue.menu_key(false) if pad else "Esc","Back",pad)

func render():
 if not title:return
 var previous:=get_viewport().gui_get_focus_owner()
 var key:String=previous.get_meta("service_key","") if previous and is_ancestor_of(previous) else ""
 destroy_preview()
 for group in [tabs,stock_actions,content,detail]:clear(group)
 focus_after=null
 anchor_left=0;offset_left=0;offset_right=0;offset_top=0;offset_bottom=0
 tabs.visible=service=="office" and page!="goods"
 stock_actions.hide()
 inspector.show()
 var amount:=funds();last_funds=amount
 balance.visible=amount>=0;balance.text="     %d Sparks"%amount
 Paper.typeface(balance,18 if amount<1000 else 16 if amount<100000 else 14,Paper.PAPER)
 heading.visible=not tabs.visible
 board.queue_redraw()
 note.get_parent().size=Counter.FOOTER.size
 title.get_parent().size=Counter.HEADER.size
 basket.visible=page=="goods" and supports_cart() and client.has_checkout and place().get("tenant_id")!=world_data.get("player_id")
 basket.text="  ‹  Back to items  " if in_cart else ("  Basket   ·   %d   /   %d Sparks  "%[order.units(),order.total()] if order.units()>0 else "  Basket   ·   Empty  ")
 title.text={"places":"Stall rentals","sellers":"Choose a keeper","mine":"My listings"}.get(page,"Stall %02d"%selected)
 if page=="goods" and place().get("tenant_name"):title.text+="   ·   "+str(place().tenant_name)
 heading.text="  "+title.text+"  "
 heading.custom_minimum_size.x=clampf(heading.get_theme_default_font().get_string_size(heading.text,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x+32,172,368)
 note.text="";hint.text=""
 if not client.has_checkout or not world_data.get("payments_available",false):note.text="Browsing only"
 if not receipt_message.is_empty() and not loading:note.text=receipt_message
 if not order.message.is_empty():note.text=order.message
 if not client.endpoint_override.is_empty():note.text="Test Sparks   "+note.text
 if loading:hint.text="Checking with the market…"
 elif status!="":hint.text=status
 if order.phase=="quoting":hint.text="Checking prices…"
 if order.phase=="sending":hint.text="Paid for %d · Waiting for receipt…"%order.received
 hint.visible=hint.text!=""
 find_child("Retry",true,false).visible=hint.visible and not loading and order.phase=="browse"
 find_child("Resolve",true,false).visible=resolve_needed and client.has_checkout and not loading
 close_button.disabled=order.phase=="sending"
 basket.disabled=order.phase!="browse"
 if tabs.visible:
  for entry in [["places","Stalls"],["sellers","Keepers"],["mine","My listings"]]:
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
 for control in find_children("*","Button",true,false):
  if key!="" and not control.disabled and control.get_meta("service_key","")==key:focus_after=control;break
 if focus_after and not focus_after.disabled:focus_after.grab_focus()
 else:close_button.grab_focus()

func render_places():
 super()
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
  Paper.typeface(marker,15)
 var legend:=HBoxContainer.new();legend.alignment=BoxContainer.ALIGNMENT_CENTER;content.add_child(legend)
 legend.add_theme_constant_override("separation",12)
 for entry in [["Available",Paper.MINT],["Occupied",Color("e0d6ee")],["Yours",Paper.GOLD]]:
  var l:=Paper.label(legend,entry[0],16)
  l.add_theme_stylebox_override("normal",Paper.paint(entry[1],17,6))

func select_place(slot:int):
 selected=slot
 for marker in content.get_child(0).markers.values():marker.set_pressed_no_signal(int(marker.text)==slot)
 clear(detail)
 var row:=place()
 stall_heading(detail,"Stall %02d   ·   %s row"%[slot,"West" if slot<=6 else "East"],"market")
 if row.get("tenant_id")!=null:
  var yours:bool=row.tenant_id==world_data.get("player_id")
  Paper.label(detail,"Your stall" if yours else str(row.tenant_name) if row.get("tenant_name") else "Occupied",22,Paper.TEAL)
  if row.get("expires_at")!=null:Paper.label(detail,"Until "+str(row.expires_at).left(10),18,Paper.MUTED)
  detail.add_spacer(false)
  Paper.button(detail,"Manage stall" if yours else "Browse wares",switch.bind("goods"),Paper.TEAL).custom_minimum_size.y=Counter.ACTION.size.y
  return
 if world_data.get("owner_id")!=null and world_data.owner_id==world_data.get("player_id"):
  Paper.label(detail,"You manage this market.");return
 if row.get("weekly_price")==null or world_data.get("seller_price")==null or not row.has("revision"):
  Paper.label(detail,"Checking availability…" if loading else "Not available to rent");return
 var fee:=int(world_data.seller_price)
 var cost:=int(row.weekly_price)
 Paper.label(detail,"Available",20,Paper.TEAL)
 detail.add_spacer(false)
 Paper.label(detail,"7 days    ·    %d Sparks"%cost)
 Paper.label(detail,"Keeper    ·    %d Sparks"%fee)
 var total:=Paper.label(detail,"%d Sparks total"%(cost+fee),23)
 total.add_theme_stylebox_override("normal",Paper.paint(Paper.MINT))
 Paper.label(detail,"No automatic renewal",17,Paper.MUTED)
 if funds()>=0 and cost+fee>funds():Paper.label(detail,"Need %d more Sparks"%(cost+fee-funds()),18,Color("963b26"))
 detail.add_spacer(false)
 var choose_keeper:=Paper.button(detail,"Choose keeper",switch.bind("sellers"),Paper.TEAL)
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
  var tile:=Paper.button(grid,NAMES[i],select_seller.bind(i))
  tile.custom_minimum_size.y=105
  if not faces.is_empty():
   tile.icon=faces[i];tile.add_theme_constant_override("icon_max_width",62)
   tile.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
   tile.clip_text=true
   tile.add_theme_constant_override("h_separation",1)
   Paper.typeface(tile,18)
  tile.set_meta("service_key","keeper-%d"%i)
  tile.focus_entered.connect(select_seller.bind(i))
  if i==seller:focus_after=tile
 select_seller(seller)

func select_seller(index:int):
 if index==seller and is_instance_valid(preview_actor):return
 seller=index;destroy_preview();clear(detail)
 Paper.label(detail,NAMES[index],24)
 make_preview(SELLERS[index])
 preview.get_parent().custom_minimum_size.y=198
 view_camera.position=Vector3(0,1.22,2.82);view_camera.look_at(Vector3(0,.82,0))
 var row:=place()
 var fee:=int(world_data.get("seller_price",0))
 var valid:bool=fee>0 and row.get("weekly_price")!=null and row.has("revision") and row.get("tenant_id")==null and seller_offers.any(func(x):return x.id==SELLERS[index] and x.price!=null and int(x.price)==fee)
 if not valid:
  Paper.label(detail,"Checking availability…" if loading else "Choose a free stall and an available keeper.",18)
  detail.add_spacer(false)
  Paper.button(detail,"View stalls",switch.bind("places")).custom_minimum_size.y=Counter.ACTION.size.y;return
 var cost:=int(row.weekly_price)
 Paper.label(detail,"Stall %02d   ·   7 days"%selected,20)
 Paper.label(detail,"%d rent   +   %d keeper"%[cost,fee],18,Paper.MUTED)
 var args={"action":"rent","slot":selected,"revision":row.revision,"price":cost,"species":SELLERS[index],"seller_price":fee}
 var shortfall:=funds()>=0 and funds()<cost+fee
 if shortfall:Paper.label(detail,"Need %d more Sparks"%(cost+fee-funds()),18,Color("963b26"))
 detail.add_spacer(false)
 var rent:=Paper.button(detail,"Rent for %d Sparks"%(cost+fee),checkout.bind(args),Paper.TEAL)
 rent.custom_minimum_size.y=Counter.ACTION.size.y
 rent.disabled=not can_trade() or shortfall or world_data.get("owner_id")==world_data.get("player_id")

func render_goods():
 var mine:=page=="mine"
 var counter:=place()
 var owns:bool=counter.get("tenant_id")!=null and counter.tenant_id==world_data.get("player_id")
 stall_heading(content,"Your items" if mine else "Market wares","bag" if mine else "market")
 var grid:=GridContainer.new();grid.columns=3
 var gap:=Counter.PITCH-Counter.TILE-Vector2.ONE*Counter.RING*2
 grid.add_theme_constant_override("v_separation",int(gap.y));grid.add_theme_constant_override("h_separation",int(gap.x))
 content.add_child(grid)
 if not mine and client.has_checkout:
  stock_actions.show()
  if owns and counter.get("species")!=null:
   var list_item:=Paper.button(stock_actions,"List an item",checkout.bind({"action":"list","slot":selected,"price":INITIAL_ASK}),Paper.TEAL)
   list_item.disabled=not can_trade();list_item.set_meta("service_key","list")
   if not list_item.disabled:focus_after=list_item
   if counter.get("recent_sale") is Dictionary and note.text=="":
    note.text="Sold %s  ·  +%d Sparks"%[counter.recent_sale.title,int(counter.recent_sale.price)]
  if owns and client.has_counter:Paper.button(stock_actions,"My listings",switch.bind("mine"),Paper.PAPER)
  var bag:=Paper.button(stock_actions,"Profile items",checkout.bind({"action":"inventory"}),Paper.PAPER)
  bag.disabled=loading or order.phase!="browse";bag.set_meta("service_key","inventory")
  if not focus_after and not bag.disabled:focus_after=bag
  for item in stock_actions.get_children():
   item.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
   item.custom_minimum_size.x=216
 if server_items.is_empty():
  Paper.label(content,"Checking stock…" if loading else ("No items listed." if goods_confirmed else "Stock unavailable"),21,Paper.MUTED)
  if not mine and goods_confirmed and not loading and counter.get("tenant_id")==null and counter.get("weekly_price")!=null and world_data.get("seller_price")!=null and can_trade() and world_data.get("owner_id")!=world_data.get("player_id"):
   Paper.label(detail,"Available for 7 days",23)
   var cost:=int(counter.weekly_price)+int(world_data.seller_price)
   Paper.label(detail,"%d Sparks including keeper"%cost,20)
   detail.add_spacer(false)
   focus_after=Paper.button(detail,"Rental details",open.bind("office",selected),Paper.TEAL)
   focus_after.custom_minimum_size.y=Counter.ACTION.size.y
  elif in_cart:draw_order()
  else:
   stall_heading(detail,"Listing" if mine else "Item","ticket")
   Paper.label(detail,"List an item at your stall." if mine else "Select a listing to see its details.",18,Paper.MUTED)
  return
 focused_row=clampi(focused_row,0,server_items.size()-1)
 for i in server_items.size():
  var item:Dictionary=server_items[i]
  var info:Dictionary=item.get("presentation",{})
  var tile:=Tile.new()
  tile.item_title=info.get("title","Item");tile.game=info.get("game","");tile.face=Goods.illustration(info)
  tile.price=str(int(item.price))
  tile.condition={"sold":"Sold","withdrawn":"Returned"}.get(item.get("state",""),"")
  tile.selected=order.lines.has(item.id);tile.available=basket.visible and may_buy(item)
  tile.accessibility_name=tile.item_title+" · "+tile.price+" Sparks"
  tile.tooltip_text=tile.item_title
  tile.set_meta("service_key","listing-"+str(item.id));grid.add_child(tile)
  tile.focus_entered.connect(inspect_good.bind(i,grid))
  tile.pressed.connect(choose.bind(i,grid))
  if i==focused_row:focus_after=tile
 if next_page!="":Paper.button(content,"More items  ›",refresh.bind(next_page)).disabled=loading or order.phase!="browse"
 if cursor!="" or (mine and pending_page!=""):Paper.button(content,"First page",refresh.bind("")).disabled=loading or order.phase!="browse"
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
 for tile in offers.get_children():tile.inspected=tile.get_index()==index
 if in_cart:return
 clear(detail)
 var row:Dictionary=server_items[index]
 var info:Dictionary=row.presentation
 Paper.art(detail,info,171)
 Paper.label(detail,info.get("title","Item"),24)
 if info.get("game","")!="":Paper.label(detail,info.game,17,Paper.MUTED)
 for fact in info.get("facts",[]):Paper.label(detail,"%s   ·   %s"%[fact.label,fact.value],17)
 var price:=int(row.price)
 if may_buy(row):
  Paper.label(detail,"%d Sparks"%price,23,Color("865021"))
  var added:=order.lines.has(row.id)
  var caption:="Remove from basket" if added else "Add to basket" if supports_cart() else "Buy for %d Sparks"%price
  detail.add_spacer(false)
  var add:=Paper.button(detail,caption,buy_good.bind(row),Paper.RED if added else Paper.TEAL)
  add.custom_minimum_size.y=Counter.ACTION.size.y
 elif row.get("state") in ["sold","withdrawn"]:
  Paper.label(detail,"Returned to your profile" if row.state=="withdrawn" else "Sold for %d Sparks"%price,21,Paper.TEAL)
 elif page=="mine" or (row.get("seller_id")!=null and row.seller_id==world_data.get("player_id")):
  Paper.label(detail,"%d Sparks"%price,22)
  if not client.has_counter:return
  detail.add_spacer(false)
  for action in ["reprice","withdraw"]:
   var slot:=selected
   for place_row in world_data.get("places",[]):
    if row.has("place_id") and place_row.get("id")==row.place_id:slot=int(place_row.slot);break
   var args={"action":action,"slot":slot,"listing_id":row.id,"revision":row.revision,"price":price}
   var b:=Paper.button(detail,"Change price" if action=="reprice" else "Take back",checkout.bind(args),Paper.TEAL if action=="reprice" else Paper.RED)
   b.custom_minimum_size.y=Counter.ACTION.size.y
   b.disabled=loading or resolve_needed or (action=="reprice" and not can_trade())

func draw_order():
 stall_heading(detail,"Basket","basket")
 if order.lines.is_empty():
  Paper.label(detail,"Your basket is empty",20,Paper.MUTED)
  detail.add_spacer(false)
  Paper.button(detail,"Browse items",toggle_cart,Paper.TEAL).custom_minimum_size.y=Counter.ACTION.size.y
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
  var l:=Paper.label(row,"%s\n%d Sparks"%[line.title,line.price],19,Counter.TEXT,HORIZONTAL_ALIGNMENT_LEFT)
  l.size_flags_stretch_ratio=4.
  var remove:=Paper.button(row,"−",drop.bind(line,-1),Paper.RED)
  remove.size_flags_vertical=Control.SIZE_SHRINK_CENTER
  remove.accessibility_name="Remove "+line.title;remove.disabled=order.phase!="browse"
 Paper.button(detail,"Clear basket",drop.bind({},0)).disabled=order.phase!="browse"
 var after:=funds()-order.total()
 if funds()>=0:Paper.label(detail,"After purchase   %d Sparks"%after if after>=0 else "Need %d more Sparks"%-after,18)
 var pay:=Paper.button(detail,"Buy for %d Sparks"%order.total(),begin,Paper.TEAL)
 pay.custom_minimum_size.y=Counter.ACTION.size.y
 pay.add_theme_font_size_override("font_size",22)
 pay.name="Purchase";pay.disabled=not can_trade() or order.phase!="browse" or (funds()>=0 and after<0)

func drop(line:Dictionary,amount:int):
 if order.phase!="browse":return
 if amount==0:order.lines.clear()
 else:order.change(line,amount)
 render()
