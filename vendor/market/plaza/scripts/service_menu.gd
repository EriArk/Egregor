# SPDX-License-Identifier: GPL-3.0-or-later
extends PanelContainer
const Deck = preload("res://addons/avatar/deck_ui.gd")
## In-world service surfaces. Availability comes from the host, never local saves.
signal closed
signal outfit_selected(look: Dictionary)
signal turn_model(radians: float)
const Goods = preload("res://market/plaza/scripts/market_goods.gd")
const Population = preload("res://market/plaza/scripts/population.gd")
const SELLERS := ["Casual_Female","Casual_Male","Chef_Female","Kimono_Female","OldClassy_Male","Wizard","Witch","Bunny","Yeti","Dino","Frog","Birb"]
const NAMES := ["Traveller","Wayfarer","Chef","Tailor","Gentleman","Wizard","Witch","Bunny","Yeti","Dino","Frog","Birb"]
var client = preload("res://market/plaza/scripts/services_client.gd").new()
var cue
var shoulder_hint:=HBoxContainer.new()
var world_data: Dictionary = {}
var server_items: Array = []
var store_open := false
var resolve_needed := false
var goods_confirmed := false
var service := "office"
var page := "places"
var selected := 1
var seller := 0
var note: Label
const INITIAL_ASK := 25
var receipt_message := ""
var status := "Connect to OctoFox OS to check rentals and trading."
var square
var shelf: ScrollContainer
var inspector: ScrollContainer
var stock_actions := HBoxContainer.new()
var subtitle: Label
var pointer_attention := false
const Garment = preload("res://market/plaza/scripts/fitting_garment.gd")
var fitting_look := {}
var own_outfit := false
var focused_row := 0
var focus_after: Control
var title: Label
var hint: Label
var body: HBoxContainer
var tabs: HBoxContainer
var content: VBoxContainer
var detail: VBoxContainer
var preview: SubViewport
var preview_actor: Node3D
var preview_population: Node3D
var view_camera: Camera3D
var close_button: Button
var next_page := ""
var request_page := ""
var request_slot := 0
var loading := false
var refresh_clock := 0.0
var view_serial := 0
var request_view := -1
var queued_refresh := false
var seller_offers: Array = []

func text(value: String, size := 17, color := Color("f4ead6")) -> Label:
	var l := Label.new();l.text=value;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",size);l.add_theme_color_override("font_color",color);return l
func button(value: String, action: Callable, target: Node) -> Button:
	var b := Button.new();b.text=value;b.custom_minimum_size=Vector2(0,40);b.pressed.connect(action)
	b.add_theme_font_size_override("font_size",16)
	Deck.button(b,"",Deck.AQUA,9)
	target.add_child(b);return b
func clear(node: Node) -> void:
	for child in node.get_children():node.remove_child(child);child.queue_free()
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left=18;offset_right=-18;offset_top=18;offset_bottom=-18
	Deck.panel(self)
	var column := VBoxContainer.new();column.add_theme_constant_override("separation",7);add_child(column)
	subtitle=text("",13,Deck.AQUA);column.add_child(subtitle)
	var header := HBoxContainer.new();column.add_child(header)
	title=text("STALL OFFICE",26,Color("ffda89"));title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
	header.add_child(shoulder_hint);shoulder_hint.add_theme_constant_override("separation",6)
	shoulder_hint.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	for i in 2:
		var badge=preload("res://addons/avatar/interaction_cue.gd").Badge.new()
		badge.custom_minimum_size=Vector2(26,26);shoulder_hint.add_child(badge)
	var caption:=text("",15,Deck.MUTED);caption.autowrap_mode=TextServer.AUTOWRAP_OFF;shoulder_hint.add_child(caption)
	close_button=button("Back",close,header)
	hint=text(status,14,Color("cad9d2"))
	tabs=HBoxContainer.new();column.add_child(tabs);tabs.add_theme_constant_override("separation",7)
	var divider:=ColorRect.new();divider.color=Deck.LINE;divider.custom_minimum_size.y=1;column.add_child(divider)
	body=HBoxContainer.new();body.add_theme_constant_override("separation",18);body.size_flags_vertical=Control.SIZE_EXPAND_FILL;column.add_child(body)
	var scroll := ScrollContainer.new();shelf=scroll;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.follow_focus=true;scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_child(scroll)
	content=VBoxContainer.new();content.size_flags_vertical=Control.SIZE_EXPAND_FILL;content.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(content);content.add_theme_constant_override("separation",7)
	var detail_scroll := ScrollContainer.new();inspector=detail_scroll;detail_scroll.custom_minimum_size.x=240;detail_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;body.add_child(detail_scroll)
	detail=VBoxContainer.new();detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL;detail_scroll.add_child(detail)
	detail.add_theme_constant_override("separation",8)
	detail_scroll.follow_focus=true
	column.add_child(stock_actions)
	var footer := HBoxContainer.new();column.add_child(footer)
	note = text("ALPHA   /   Purchases closed",13,Color("ffda89"));note.size_flags_horizontal=Control.SIZE_EXPAND_FILL;footer.add_child(note)
	hint.autowrap_mode=TextServer.AUTOWRAP_OFF
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(hint)
	var retry:=button("Retry",refresh,footer);retry.name="Retry";Deck.button(retry,"refresh")
	var resolve:=button("Resolve payment",func():checkout({"action":"resolve"}),footer)
	resolve.name="Resolve"
	resolve.hide()
	add_child(client);client.connected.connect(on_connected)
	client.unavailable.connect(func(reason: String):world_data={};server_items=[];goods_confirmed=false;next_page="";seller_offers=[];queued_refresh=false;loading=false;status="Service offline";if_visible_render())
	client.read_failed.connect(failed);client.snapshot.connect(received)
	hide();client.connect_host()
func on_connected() -> void:
	if visible:refresh()
	else:client.read("bazaar.world")

func _process(delta: float) -> void:
	# Refresh leased appearances while exploring; NPC visuals are never lease authority.
	refresh_clock+=delta
	if refresh_clock<8.0:return
	refresh_clock=0.0
	if not visible and client.ready_for_reads and client.pending.is_empty():
		request_view=-1;client.read("bazaar.world")
func open(kind: String, slot := 1) -> void:
	view_serial+=1;queued_refresh=false;loading=false
	pointer_attention=false
	receipt_message=""
	own_outfit=false
	fitting_look={}
	service=kind;page="places" if kind=="office" else "goods" if kind=="stall" else "clothes"
	if kind in ["tea","curios"]:page="store"
	if kind=="island_office":page="island"
	focused_row=0;status="";selected=clampi(slot,1,12);server_items=[];goods_confirmed=false;next_page="";show();render()
	if not client.active:client.connect_host()
	else:refresh()
func update_guidance() -> void:
	shoulder_hint.visible=cue!=null and cue.gamepad and (tabs.visible or service=="tailor")
	if not shoulder_hint.visible:return
	shoulder_hint.get_child(0).update_icon(cue.button_name(JOY_BUTTON_LEFT_SHOULDER),true,false)
	shoulder_hint.get_child(1).update_icon(cue.button_name(JOY_BUTTON_RIGHT_SHOULDER),true,false)
	shoulder_hint.get_child(2).text="Turn  " if service=="tailor" else "Tabs  "

func _input(event: InputEvent) -> void:
	if not visible:return
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		var step:=1 if event.button_index==JOY_BUTTON_RIGHT_SHOULDER else -1
		if service=="tailor":
			pointer_attention=false;turn_model.emit(-step*PI/4)
		elif tabs.visible and tabs.get_child_count()>1:
			var current:=0
			for tab in tabs.get_children():
				if tab.button_pressed:current=tab.get_index()
			switch(tabs.get_child(posmod(current+step,tabs.get_child_count())).get_meta("service_key"))
		else:return
		get_viewport().set_input_as_handled()
		return
	if service!="tailor":return
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		pointer_attention=true
	elif event is InputEventMouseButton and event.pressed:
		pointer_attention=true
	elif event is InputEventJoypadButton or event is InputEventKey or event is InputEventScreenTouch:
		pointer_attention=false
	elif event is InputEventJoypadMotion and absf(event.axis_value)>.5:
		pointer_attention=false

func attention_control() -> Control:
	var viewport := get_viewport()
	var control := viewport.gui_get_hovered_control() if pointer_attention else viewport.gui_get_focus_owner()
	if not control or not is_ancestor_of(control):return null
	if control.has_meta("pattern_tile"):control=control.get_meta("pattern_tile")
	if control is BaseButton and control.is_visible_in_tree() and not control.disabled:return control
	return null

func close() -> void:
	view_serial+=1;queued_refresh=false;loading=false;server_items=[];goods_confirmed=false
	hide();destroy_preview();closed.emit()
func if_visible_render() -> void:
	if visible:render()
func refresh(after := "") -> void:
	if not visible:return
	if not client.active:client.connect_host();return
	if not client.ready_for_reads:return
	if not client.pending.is_empty():
		queued_refresh=true;loading=true;status="Checking server…";render();return
	var method := "bazaar.world";var args := {}
	if page=="goods":
		var row := place()
		if not row.has("id"):method="bazaar.world"
		else:method="bazaar.listings";args={"place_id":row.id}
	elif page=="sellers":method="bazaar.sellers"
	elif page=="mine":method="bazaar.own_listings"
	elif page in ["clothes","store","decorator"]:method="bazaar.store"
	if not after.is_empty() and method in ["bazaar.listings","bazaar.own_listings"]:args["after"]=after
	if client.read(method,args):
		request_view=view_serial;request_page=page;request_slot=selected;loading=true;status="Checking server…";render()
func finish_queued() -> bool:
	if not queued_refresh or not visible:return false
	queued_refresh=false;refresh();return true
func checkout(args: Dictionary) -> void:
	if resolve_needed and args.get("action") not in ["resolve","inventory"]:return
	if loading or not client.checkout(args):return
	receipt_message = "";status="Review in OctoFox OS…";loading=true
	render()

func can_trade() -> bool:
	return client.has_checkout and world_data.get("payments_available",false) and not loading and not resolve_needed

func failed(method: String, reason: String) -> void:
	if method=="bazaar.checkout":
		loading=false
		resolve_needed=resolve_needed or reason=="checkout_pending"
		receipt_message={"review_cancelled":"Cancelled","checkout_busy":"Another checkout is open","checkout_pending":"Payment pending","insufficient_sparks":"Not enough Sparks","place_changed":"Rental terms changed","listing_changed":"This item is no longer offered at that price","already_owned":"Already in your collection","offer_changed":"Stock changed · check the new price"}.get(reason,reason.replace("_"," ").capitalize())
		if visible:refresh()
		return
	if method=="bazaar.world":world_data={}
	if method=="bazaar.sellers":seller_offers=[]
	if finish_queued():return
	if not visible or request_view!=view_serial:return
	loading=false;server_items=[];goods_confirmed=false;next_page=""
	status={"sign_in_required":"Sign in to your OctoFox OS account to use Bazaar services.","world_not_configured":"Stall rentals are not open on this island yet.","backend_unavailable":"Server unavailable. Availability and balances cannot be confirmed.","unsupported_bazaar_read":"This OctoFox OS version does not support the requested service."}.get(reason,"Service unavailable · "+reason)
	if_visible_render()
func received(method: String, value: Dictionary) -> void:
	# World and offers belong to this connection; per-page replies also need the
	# exact open/switch generation, not just the same page name after reopening.
	if method=="bazaar.checkout":
		loading=false
		if value.get("viewed",false):
			# An inventory visit cannot settle a previous purchase.
			receipt_message="";refresh();return
		resolve_needed=false
		receipt_message={"rent":"Stall and keeper are ready","list":"Item listed","buy":"Item delivered to your profile","build":"Island counter built","weekly":"Weekly rent saved","withdraw":"Returned to your bag","reprice":"Asking price updated"}.get(value.get("action",""),"Purchase resolved")
		if page in ["clothes","store","decorator"]:
			if value.get("action","")=="store":
				receipt_message={"tailor":"Added to wardrobe","tea":"Added to inventory · Food","curios":"Purchase complete"}.get(service,"Purchase complete")
			refresh()
			return
		request_view=view_serial;request_page=page;request_slot=selected
		client.read("bazaar.world")
		return
	if method=="bazaar.world":
		world_data=value
		resolve_needed=value.get("checkout_pending",false)
	if method=="bazaar.sellers":seller_offers=value.get("items",[])
	if finish_queued():return
	if not visible or request_view!=view_serial:return
	loading=false
	if method=="bazaar.world":status=""
	elif method=="bazaar.sellers":status=""
	elif request_page==page and request_slot==selected:
		store_open=method=="bazaar.store" and value.get("payments_available",false)
		goods_confirmed=method in ["bazaar.listings","bazaar.own_listings","bazaar.store"];server_items=value.get("items",[])
		next_page=str(value.get("next") if value.get("next")!=null else "");status=""
	if_visible_render()
	if method=="bazaar.world" and (page=="mine" or page=="goods" and place().has("id")):refresh()
func place() -> Dictionary:
	for row in world_data.get("places",[]):
		if int(row.get("slot",0))==selected:return row
	return {}
func switch(next_page: String) -> void:
	view_serial+=1;loading=false
	page=next_page;focused_row=0;server_items=[];goods_confirmed=false;self.next_page="";render();refresh()
func render() -> void:
	var previous := get_viewport().gui_get_focus_owner()
	var focus_key: String = previous.get_meta("service_key","") if previous and is_ancestor_of(previous) else ""
	destroy_preview()
	for section in [tabs,content,detail,stock_actions]:clear(section)
	var office := service in ["office","island_office"]
	offset_top=38 if service=="stall" else 18
	offset_bottom=-26 if service=="stall" else -18
	anchor_left=0.0 if office else .31 if service=="stall" else .46
	offset_left=18 if office else 0
	subtitle.text={"island_office":"MIKA’S ISLAND   /   BEACH MARKET","office":"FESTIVAL PARK   /   VALE","stall":"FESTIVAL MARKET   /   COUNTER %02d" % selected,"tailor":"THREAD   /   WISP","tea":"MOSS   /   TEA HOUSE","curios":"ROOK   /   CURIOS"}.get(service,"")
	Deck.heading(title,{"island_office":"island","office":"chart","tea":"tea","tailor":"wardrobe","curios":"ore"}.get(service,"market"),Deck.AQUA,27)
	title.text={"island_office":"Island counter","office":"Rental office","stall":"Market wares","tailor":"Fitting room","tea":"Moss & Tea","curios":"Curio shop"}.get(service,"Bazaar")
	if service=="stall":
		if client.world_key=="mika-island":subtitle.text="BEACH MARKET   /   COUNTER 01"
		var tenant=place().get("tenant_name")
		title.text=("%s’s wares" % tenant) if tenant else "Market wares"
	note.text = "" if can_trade() or world_data.get("payments_available",false) and client.has_checkout else "ALPHA   /   Purchases closed"
	if page in ["clothes","store","decorator"]:
		note.text=""
		if goods_confirmed and not store_open:note.text="Shop closed · Browse only"
		elif goods_confirmed and not client.has_checkout:note.text="Update OctoFox OS to buy"
	if not client.endpoint_override.is_empty():note.text=("Test Sparks" if note.text.is_empty() else "Test Sparks · "+note.text)
	if not receipt_message.is_empty() and not loading:note.text=receipt_message
	hint.text=status
	hint.tooltip_text=status
	hint.visible=not status.is_empty()
	find_child("Retry",true,false).visible=hint.visible and not loading
	find_child("Resolve",true,false).visible=resolve_needed and client.has_checkout and not loading and page!="places"
	inspector.visible=office or page in ["goods","mine"] and not server_items.is_empty()
	inspector.custom_minimum_size.x=207 if page=="goods" else 250
	stock_actions.visible=page=="goods" and client.has_checkout
	tabs.visible=office or service=="curios"
	update_guidance()
	focus_after=null
	if service=="curios":
		var sections := [["store","Supplies"],["decorator","Scene decorator"]]
		for entry in sections:
			var key:String=entry[0]
			var tab:=button(entry[1],switch.bind(key),tabs)
			Deck.button(tab,"bag" if key=="store" else "modules",Deck.LILAC)
			tab.set_meta("service_key",key);tab.toggle_mode=true;tab.button_pressed=page==key
	if office:
		for entry in [["places","Park map"],["sellers","Sellers"],["mine","My goods"]]:
			var key: String=entry[0]
			if key=="places" and service=="island_office":key="island"
			var tab := button("Counter" if key=="island" else entry[1],func():switch(key),tabs)
			Deck.button(tab,{"places":"chart","island":"market","sellers":"user","mine":"bag"}[key])
			tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			tab.set_meta("service_key",key)
			tab.toggle_mode=true
			tab.button_pressed=page==key
	if client.world_key=="mika-island":subtitle.text="MIKA’S ISLAND    /    COUNTER 01"
	match page:
		"island":render_island()
		"places":render_places()
		"sellers":render_sellers()
		"clothes":render_clothes()
		"store","decorator":render_store()
		_:render_goods()
	for node in find_children("*","Button",true,false):
		if not node.disabled and not focus_key.is_empty() and node.get_meta("service_key","")==focus_key:
			focus_after=node
			break
	if focus_after:focus_after.grab_focus()
	else:close_button.grab_focus()

func render_store() -> void:
	if not goods_confirmed:return
	if service=="tea":content.add_child(text("Takeaway   /   Eat from your inventory",16,Color("ffcf83")))
	for offer in server_items:
		if (offer.kind=="scene") != (page=="decorator"):continue
		if offer.kind=="garment" or (offer.kind=="food") != (service=="tea"):continue
		var order={"action":"store","offer":offer.id,"price":int(offer.price)}
		var benefits:=PackedStringArray()
		for stat in offer.get("effects",{}):
			benefits.append("+%d %s"%[int(offer.effects[stat]),{"health":"HP","energy":"EN","mana":"MP"}.get(stat,stat)])
		var description:=str(offer.title)
		var tile:=button(description,checkout.bind(order),content)
		var key:="tea" if service=="tea" else ("island" if offer.kind=="scene" else "cargo")
		var tone:Color={"tea":Deck.GOLD,"island":Deck.LILAC,"cargo":Deck.AQUA}[key]
		Deck.button(tile,"",tone)
		tile.alignment=HORIZONTAL_ALIGNMENT_LEFT
		tile.clip_text=true;tile.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var price:="Owned" if offer.get("owned",false) else "%d Sparks"%int(order.price)
		var effects:="    ".join(benefits)
		tile.custom_minimum_size.y=76 if effects!="" else 66
		tile.tooltip_text=description+"   "+price+("   "+effects if effects!="" else "")
		for state in ["normal","hover","pressed","hover_pressed","disabled"]:
			var skin:=tile.get_theme_stylebox(state)
			skin.content_margin_left=69;skin.content_margin_right=132
			if effects!="":skin.content_margin_bottom=22
		tile.draw.connect(_stock_info.bind(tile,price,effects,key,tone))
		tile.disabled=loading or resolve_needed or offer.get("owned",false) or not client.has_checkout or not store_open
		tile.set_meta("service_key","store-"+str(offer.id))
		if not tile.disabled and not focus_after:focus_after=tile
	if content.get_child_count()==(1 if service=="tea" else 0):content.add_child(text("No stock today.",17))

func _stock_info(tile:Button,price:String,effects:String,key:String,tone:Color) -> void:
	var font:=tile.get_theme_font("font")
	var y:=tile.size.y*.5
	if tile.disabled:tone=Deck.MUTED
	tile.draw_circle(Vector2(33,y),23,Color(tone,.15))
	Deck.Icons.draw(tile,key,Vector2(33,y),29,tone)
	var tag:=Rect2(tile.size.x-125,y-17,112,34)
	tile.draw_style_box(Deck.frame(Deck.BG,Color(tone,.42),0,0,12),tag)
	tile.draw_string(font,tag.position+Vector2(0,23),price,HORIZONTAL_ALIGNMENT_CENTER,112,16,Deck.MUTED if tile.disabled else Deck.GOLD)
	if effects!="":tile.draw_string(font,Vector2(69,tile.size.y-15),effects,HORIZONTAL_ALIGNMENT_LEFT,tile.size.x-194,14,Deck.AQUA)

func render_island() -> void:
	var row:=place()
	var owner:bool=world_data.has("owner_id") and world_data.owner_id==world_data.player_id
	content.add_child(text("Island trading place",22))
	if row.is_empty():
		content.add_child(text("The first counter goes here.",17))
		var offer=world_data.get("stall_offer")
		if owner and offer is Dictionary:
			var build:=button("Build counter · %d Sparks"%int(offer.price),func():checkout({"action":"build","slot":1,"revision":offer.revision,"price":offer.price}),content)
			build.disabled=not can_trade()
			focus_after=build
		return
	var weekly=row.get("weekly_price")
	content.add_child(text("Rent not set" if weekly==null else "%d Sparks / week"%int(weekly),20))
	if owner:
		focus_after=button("Set weekly rent",func():checkout({"action":"weekly","slot":1,"revision":row.revision,"price":int(weekly) if weekly!=null else 100}),content)
		focus_after.disabled=not can_trade()
	elif row.get("tenant_id")==null and weekly!=null:
		focus_after=button("Rent · choose keeper",func():switch("sellers"),content)
	else:content.add_child(text("Occupied" if row.get("tenant_id")!=null else "Awaiting rental terms",17))
	if world_data.get("checkout_pending",false):button("Resolve last checkout",func():checkout({"action":"resolve"}),content)

func render_places() -> void:
	var map = preload("res://market/plaza/scripts/rental_map.gd").new()
	map.clip_contents=true
	content.add_child(map)
	var markers := {}
	for slot in range(1,13):
		var marker := button("%02d"%slot,func():select_place(slot),map)
		marker.custom_minimum_size=Vector2(48,0)
		for state in ["normal","hover","pressed","focus","hover_pressed"]:
			var skin:=marker.get_theme_stylebox(state)
			skin.content_margin_top=0;skin.content_margin_bottom=0;skin.set_corner_radius_all(5)
		marker.add_theme_constant_override("h_separation",0)
		marker.add_theme_font_size_override("font_size",14)
		marker.toggle_mode=true
		marker.set_meta("service_key","slot-%d"%slot)
		var place_index:int=world_data.get("places",[]).find_custom(func(item):return int(item.get("slot",0))==slot)
		if place_index>=0:
			var listing:Dictionary=world_data.places[place_index]
			var tenant=listing.get("tenant_id")
			var ink:=Deck.MUTED
			if tenant!=null:ink=Deck.GOLD if tenant==world_data.get("player_id") else Deck.LILAC
			elif listing.get("weekly_price")!=null:ink=Deck.AQUA
			marker.add_theme_color_override("font_color",ink)
			marker.get_theme_stylebox("normal").border_color=ink
			marker.tooltip_text="Stall %02d"%slot+"   ·   "+(str(listing.get("tenant_name","Occupied")) if tenant!=null else ("%d Sparks / week"%int(listing.weekly_price) if listing.get("weekly_price")!=null else "Rent unavailable"))
		marker.focus_entered.connect(select_place.bind(slot))
		markers[slot]=marker
		if slot==selected:focus_after=marker
	map.configure(square,markers)
	select_place(selected)

func select_place(slot: int) -> void:
	selected=slot
	for child in content.get_child(0).markers.values():
		child.set_pressed_no_signal(int(child.text)==slot)
	clear(detail)
	var row := place()
	detail.add_child(text("STALL   %02d"%selected,25,Color("ffcf83")))
	detail.add_child(text("West row" if selected<=6 else "East row",16))
	var terms := "Weekly rent unconfirmed"
	if row.get("weekly_price")!=null:terms="%d Sparks / 7 days"%int(row.weekly_price)
	detail.add_child(text(terms,19))
	if not row.is_empty():
		detail.add_child(text("Occupied" if row.get("tenant_id")!=null else "Available" if row.get("weekly_price")!=null else "Rent not set",15))
	if row.get("tenant_name"):
		var owner:=text(str(row.tenant_name),17,Deck.INK)
		Deck.heading(owner,"user",Deck.LILAC,20);detail.add_child(owner)
	if row.get("expires_at")!=null:detail.add_child(text("Until "+str(row.expires_at),14))
	detail.add_child(text("%d Sparks per seller, per rental"%int(world_data.seller_price) if world_data.has("seller_price") else "Seller fee unconfirmed",15))
	if row.get("tenant_id")!=null:
		button("Browse wares",func():switch("goods"),detail)
	elif world_data.get("owner_id")!=null and world_data.owner_id==world_data.get("player_id"):
		detail.add_child(text("You manage this market.",15))
	else:
		var ready:bool=row.get("weekly_price")!=null and world_data.get("seller_price")!=null and row.has("revision")
		if ready:
			var total:=text("%d Sparks total"%[int(row.weekly_price)+int(world_data.seller_price)],20,Deck.GOLD)
			total.add_theme_stylebox_override("normal",Deck.frame(Deck.SURFACE,Deck.LINE,12,7))
			detail.add_child(total)
		var pick:=button("Choose seller",func():switch("sellers"),detail)
		Deck.button(pick,"user",Deck.GOLD)
		pick.disabled=not can_trade() or not ready
	if resolve_needed:
		button("Resolve last checkout",func():checkout({"action":"resolve"}),detail).disabled=not client.has_checkout or loading

func render_sellers() -> void:
	content.add_child(text("Choose a keeper for stall %02d"%selected,20))
	var grid := GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",7);grid.add_theme_constant_override("v_separation",6)
	content.add_child(grid)
	for i in SELLERS.size():
		var tile := button(NAMES[i],func():select_seller(i),grid)
		tile.set_meta("service_key","keeper-%d"%i)
		tile.focus_entered.connect(select_seller.bind(i))
		if i==seller:focus_after=tile
	select_seller(seller)

func select_seller(index: int) -> void:
	if index==seller and is_instance_valid(preview_actor):return
	seller=index
	destroy_preview()
	clear(detail)
	detail.add_child(text(NAMES[seller],23,Color("ffcf83")))
	make_preview(SELLERS[seller])
	var price := "Price unavailable"
	for row in seller_offers:
		if row.get("id")==SELLERS[seller]:price="%d Sparks"%int(row.price);break
	detail.add_child(text(price+"  /  one rental",16))
	var row := place()
	var weekly = row.get("weekly_price")
	var fee = world_data.get("seller_price")
	var offered:bool=weekly!=null and fee!=null and row.has("revision") and seller_offers.any(func(entry):return entry.get("id")==SELLERS[seller] and entry.get("price")!=null and int(entry.price)==int(fee))
	if offered:
		detail.add_child(text("Stall %02d    ·    %d + %d Sparks"%[selected,int(weekly),int(fee)],15,Deck.AQUA))
	elif fee!=null and not seller_offers.is_empty():
		detail.add_child(text("Check the latest rental terms.",15,Deck.ROSE))
	var keeper: String=SELLERS[index]
	var caption := "Rent with "+str(NAMES[index])
	if offered:caption+=" · %d Sparks"%(int(weekly)+int(fee))
	button(caption,func():checkout({"action":"rent","slot":selected,"revision":row.revision,"price":weekly,"species":keeper,"seller_price":fee}),detail).disabled=not can_trade() or not offered or row.get("tenant_id")!=null or world_data.get("owner_id")==world_data.get("player_id")

func render_goods() -> void:
	var mine := page=="mine"
	var counter := place()
	var tenant: bool = counter.get("tenant_id")!=null and counter.get("tenant_id")==world_data.get("player_id")
	var legend:=text("YOUR LISTINGS" if mine else "ON THE COUNTER",15,Deck.GOLD)
	if not server_items.is_empty():legend.text+="    /    %d"%server_items.size()
	Deck.heading(legend,"cargo" if mine else "market",Deck.GOLD,21)
	content.add_child(legend)
	var recent=counter.get("recent_sale")
	if tenant and recent is Dictionary:
		content.add_child(text("Last sale · %s · +%d Sparks"%[recent.title,int(recent.price)],16,Color("ffcf83")))
	var offers := GridContainer.new()
	offers.add_theme_constant_override("v_separation",9)
	offers.add_theme_constant_override("h_separation",9)
	var fit_columns:=func():
		var count:=clampi(int((shelf.size.x-10)/171.),1,4)
		offers.columns=count if not server_items.is_empty() else 1
	offers.resized.connect(fit_columns)
	fit_columns.call()
	offers.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_child(offers)
	if page=="goods" and client.has_checkout:
		if can_trade() and goods_confirmed and server_items.is_empty() and counter.get("tenant_id")==null and counter.get("weekly_price")!=null and world_data.has("seller_price") and client.world_key=="festival" and world_data.get("owner_id")!=world_data.get("player_id"):
			var total:=int(counter.weekly_price)+int(world_data.seller_price)
			var rental:=button("Rent with keeper · %d Sparks"%total,func():open("office",selected),stock_actions)
			rental.set_meta("service_key","rent-here")
			focus_after=rental
		if can_trade() and tenant and counter.get("species")!=null:
			var list_action := button("List profile item",func():checkout({"action":"list","slot":selected,"price":INITIAL_ASK}),stock_actions)
			list_action.set_meta("service_key","list")
			if goods_confirmed and server_items.is_empty():focus_after=list_action
		if tenant and client.has_counter:button("My sales",func():switch("mine"),stock_actions)
		var bag := button("Profile inventory",func():checkout({"action":"inventory"}),stock_actions)
		Deck.button(bag,"bag",Deck.AQUA,8)
		bag.set_meta("service_key","inventory")
		bag.disabled=loading
		if goods_confirmed and not focus_after and server_items.is_empty() and not loading:focus_after=bag
	if mine and service=="stall":button("Back to counter",func():switch("goods"),content)
	if server_items.is_empty():
		var empty := text("Checking wares…" if loading else "No items listed." if goods_confirmed else "Stock unavailable",22)
		var vacant: bool=not mine and goods_confirmed and not loading and counter.get("tenant_id")==null and counter.get("weekly_price")!=null and can_trade()
		if vacant:
			empty.text="Available for 7 days"
		Deck.heading(empty,"market" if vacant else "cargo",Deck.AQUA,26)
		empty.name="ShelfStatus"
		offers.add_child(empty)
		if vacant and world_data.has("seller_price"):
			offers.add_child(text("Stall %02d   /   %d rent + %d keeper   ·   No auto-renewal"%[selected,int(counter.weekly_price),int(world_data.seller_price)],16,Color("ffda89")))
		return
	focused_row=clampi(focused_row,0,server_items.size()-1)
	for i in server_items.size():
		var offer: Dictionary=server_items[i]
		var info: Dictionary=offer.get("presentation",{})
		var tile := preload("res://market/plaza/scripts/counter_row.gd").new()
		tile.item_title=str(info.get("title","Item"))
		tile.game=str(info.get("game",""))
		tile.face=Goods.illustration(info)
		tile.price="%d"%int(offer.price) if offer.has("price") else "—"
		tile.condition={"sold":"Sold","withdrawn":"Returned"}.get(offer.get("state",""),"")
		tile.tooltip_text=tile.item_title
		tile.accessibility_name=tile.item_title+" · "+tile.price+" Sparks"
		tile.set_meta("service_key","listing-%s"%offer.get("id",i))
		offers.add_child(tile)
		tile.focus_entered.connect(inspect_good.bind(i,offers))
		tile.pressed.connect(func():
			inspect_good(i,offers)
			if may_buy(offer):buy_good(offer))
		if i==focused_row:focus_after=tile
	inspect_good(focused_row,offers)
	if not next_page.is_empty():
		button("More wares  ›",func():refresh(next_page),content).disabled=loading

func may_buy(offer: Dictionary) -> bool:
	return page=="goods" and can_trade() and offer.has("revision") and offer.has("price") and offer.get("seller_id")!=world_data.get("player_id")

func buy_good(offer: Dictionary) -> void:
	checkout({"action":"buy","slot":selected,"listing_id":offer.id,"revision":offer.revision,"price":offer.price})

func inspect_good(index: int, offers: Control) -> void:
	focused_row=index
	for tile in offers.get_children():tile.inspected=tile.get_index()==index
	clear(detail)
	var offer: Dictionary=server_items[index]
	var info: Dictionary=offer.get("presentation",{})
	var mount := preload("res://market/plaza/scripts/item_mount.gd").new()
	var backing := StyleBoxFlat.new()
	backing.bg_color=Deck.SURFACE
	backing.border_color=Deck.LINE
	backing.border_width_bottom=2
	backing.set_content_margin_all(6)
	mount.add_theme_stylebox_override("panel",backing)
	detail.add_child(mount)
	var face := TextureRect.new()
	face.texture=Goods.illustration(info)
	face.custom_minimum_size=Vector2(0,126)
	face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mount.add_child(face)
	detail.add_child(text(str(info.get("title","Item")),23,Color("fff1d6")))
	if not str(info.get("game","")).is_empty():detail.add_child(text(info.game,15,Color("b5cfcc")))
	for fact in info.get("facts",[]):
		detail.add_child(text("%s  ·  %s"%[fact.label,fact.value],15))
	detail.add_child(HSeparator.new())
	if offer.has("price"):
		var value:=text("%d Sparks"%int(offer.price),21,Deck.GOLD)
		value.add_theme_stylebox_override("normal",Deck.frame(Deck.SURFACE,Deck.LINE,10,6))
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		detail.add_child(value)
	if may_buy(offer):
		if receipt_message.is_empty():note.text="Review purchase" + ("     /     Test Sparks" if not client.endpoint_override.is_empty() else "")
		Deck.button(button("Buy",func():buy_good(offer),detail),"bag",Deck.GOLD)
	elif page=="mine" or offer.get("seller_id")!=null and offer.get("seller_id")==world_data.get("player_id"):
		if offer.get("state")=="sold":
			detail.add_child(text("Sold for %d Sparks"%int(offer.price),18,Color("ffda89")))
		elif offer.get("state")=="withdrawn":
			detail.add_child(text("Returned to your bag",15))
		elif client.has_counter:
			for action in ["reprice","withdraw"]:
				var offer_action: String=action
				var edit:=button("Change price" if action=="reprice" else "Take back",func():checkout({"action":offer_action,"slot":selected,"listing_id":offer.id,"revision":offer.revision,"price":offer.price}),detail)
				edit.disabled=loading or resolve_needed or (action=="reprice" and not can_trade())
		else:detail.add_child(text("Your listing",15))

# A preview can work offline. Only a live quote can ever reach checkout.
func garment_order(slot: String) -> Dictionary:
	if not goods_confirmed or not store_open or not client.has_checkout or loading or resolve_needed:return {}
	if fitting_look.is_empty():return {}
	var style: String=fitting_look.get("Top" if slot=="set" else slot,"")
	if slot=="set" and Garment.full_set(style)!=fitting_look:return {}
	for row in server_items:
		if row.get("kind")=="garment" and row.get("sku")==style+"."+slot.to_lower():
			return row
	return {}

func purchase_garment(slot: String) -> void:
	var row:=garment_order(slot)
	if row.is_empty() or row.get("owned",false):return
	checkout({"action":"store","offer":row.id,"price":int(row.price)})

func render_clothes() -> void:
	var caption:=text("Choose a set",16,Color("ffcf83"))
	content.add_child(caption)
	var grid:=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",7);grid.add_theme_constant_override("v_separation",6)
	content.add_child(grid)
	var set_button:=button("",purchase_garment.bind("set"),content)
	Deck.button(set_button,"bag",Deck.GOLD,8)
	set_button.set_meta("service_key","buy-set")
	var controls:=HBoxContainer.new()
	content.add_child(controls)
	var pieces:=GridContainer.new()
	pieces.columns=2
	content.add_child(pieces)
	var update:=func():
		for index in grid.get_child_count():
			grid.get_child(index).set_pressed_no_signal(fitting_look==Garment.full_set(Garment.STYLES[index]))
		var offer:=garment_order("set")
		set_button.visible=not offer.is_empty()
		if not offer.is_empty():
			set_button.disabled=offer.get("owned",false)
			set_button.text="Set owned" if set_button.disabled else "Buy all 4 pieces   ·   %d Sparks"%int(offer.price)
			if not set_button.disabled and int(offer.get("pieces_owned",0))>0:
				set_button.text+="   (%d already owned)"%int(offer.pieces_owned)
		caption.text="Your current outfit" if own_outfit else "Choose a set   /   Mix individual pieces below"
		for index in Garment.SLOTS.size():
			var slot: String=Garment.SLOTS[index]
			var style: String=fitting_look.get(slot,"")
			var pair:=pieces.get_child(index)
			pair.visible=not style.is_empty()
			if not pair.visible:continue
			pair.get_child(0).text=Garment.NAMES[style][index]+"  ›"
			var buy: Button=pair.get_child(1)
			var part:=garment_order(slot)
			buy.visible=not part.is_empty()
			if not part.is_empty():
				buy.disabled=part.get("owned",false)
				buy.text="Owned" if buy.disabled else "Buy %d"%int(part.price)
				buy.tooltip_text="In your wardrobe" if buy.disabled else "Buy %s for %d Sparks"%[Garment.NAMES[style][index],int(part.price)]
	for slot: String in Garment.SLOTS:
		var pair:=HBoxContainer.new()
		pair.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		pieces.add_child(pair)
		var cycle:=func():
			if fitting_look.is_empty():return
			var i:=Garment.STYLES.find(fitting_look[slot])
			fitting_look[slot]=Garment.STYLES[(i+1)%Garment.STYLES.size()]
			outfit_selected.emit(fitting_look)
			update.call()
		var part:=button("",cycle,pair)
		part.set_meta("service_key","piece-"+slot)
		part.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		part.clip_text=true
		part.tooltip_text="Try next "+slot.to_lower()
		Deck.button(part,"wardrobe" if slot in ["Top","Bottom"] else "refresh",Deck.AQUA,5)
		var buy:=button("",purchase_garment.bind(slot),pair)
		buy.set_meta("service_key","buy-"+slot)
		Deck.button(buy,"",Deck.GOLD,7)
		for b in [part,buy]:
			b.add_theme_font_size_override("font_size",14)
			b.custom_minimum_size.y=36
	var first:=not own_outfit and fitting_look.is_empty()
	if first:
		fitting_look=Garment.full_set(Garment.STYLES[0])
		outfit_selected.emit(fitting_look)
	for key: String in Garment.STYLES:
		var choose:=func():
			if fitting_look==Garment.full_set(key):return
			own_outfit=false
			fitting_look=Garment.full_set(key)
			outfit_selected.emit(fitting_look)
			update.call()
		var tile:=button(key.capitalize(),choose,grid)
		tile.set_meta("service_key","pattern-"+key)
		tile.toggle_mode=true
		tile.pressed.connect(func():tile.set_pressed_no_signal(true))
		tile.focus_entered.connect(choose)
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size.y=86
		tile.icon=preload("res://market/plaza/scripts/catalogue_art.gd").LOOKS[key]
		tile.add_theme_constant_override("icon_max_width",69)
		tile.add_theme_font_size_override("font_size",15)
		tile.expand_icon=true
		if fitting_look==Garment.full_set(key):focus_after=tile
	for direction in [1,-1]:
		var turn:=button("Turn left" if direction==1 else "Turn right",func():turn_model.emit(direction*PI/4),controls)
		Deck.button(turn,"back" if direction==1 else "next",Deck.AQUA,6)
		turn.set_meta("service_key","turn-left" if direction==1 else "turn-right")
		turn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var compare:=func():
		own_outfit=true
		fitting_look={}
		outfit_selected.emit(fitting_look)
		update.call()
	var own_button:=button("Own outfit",compare,controls)
	own_button.set_meta("service_key","own-outfit")
	own_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if own_outfit:focus_after=own_button
	update.call()

func destroy_preview() -> void:
	if is_instance_valid(preview_population):preview_population.queue_free()
	preview_population=null;preview_actor=null;preview=null
func make_preview(species: String) -> void:
	var container := SubViewportContainer.new();container.custom_minimum_size=Vector2(220,170);container.stretch=true;container.mouse_filter=Control.MOUSE_FILTER_IGNORE;detail.add_child(container)
	preview=SubViewport.new();preview.size=Vector2i(220,170);preview.own_world_3d=true;preview.transparent_bg=true;container.add_child(preview)
	preview_population=Population.new();preview.add_child(preview_population);preview_population.set_process(false)
	var actor: Dictionary=preview_population.figure(species,Vector3.ZERO,0.48,-1,Population.keeper_key(species,selected));preview_actor=actor.node
	var light := DirectionalLight3D.new();light.rotation_degrees=Vector3(-35,-30,0);light.light_energy=1.5;preview.add_child(light)
	var env := WorldEnvironment.new();env.environment=Environment.new();env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("d9e7e0");env.environment.ambient_light_energy=0.8;preview.add_child(env)
	view_camera=Camera3D.new();preview.add_child(view_camera);view_camera.position=Vector3(0,1.3,3);view_camera.look_at(Vector3(0,0.9,0));view_camera.fov=38
