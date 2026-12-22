# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A clan is its own world. No public counters, rent, festival or Egregore coordinates.
signal return_requested
# An embedded visit shares the live game window and SDK endpoint. The Crate
# still owns its window when launched directly from OctoFox.
var embedded:=false
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Hub=preload("clan_hub.gd")
const Plan=preload("ground_plan.gd")
var client=preload("clan_client.gd").new()
var plan:=Plan.new()
var ground
var scenery
var districts:Node3D
var workers
var near_crew:=false
var near_receiver:=false
var storage=preload("clan_storage.gd").new(self)
var settlement=preload("clan_settlement.gd").new(self)
var walker
var visit
var kit
var editor
var models:Array=[]
var lifts:Array=[]
var active_lift
var riding:=false

func end_ride() -> void:
	if not riding:return
	riding=false
	if walker:
		walker.set_physics_process(true)
		walker.set_controls(not locked and page=="walk")
	active_lift=null

var clan:Dictionary={}
var role:=""
var crew:Array=[]
var player:=""
var locked:=true
var resolved:=false
var page:="loading"
var reload_in:=15.
var pending_change:=""
var layer:=CanvasLayer.new()
var backdrop:=TextureRect.new()
var overlay:=CenterContainer.new()
const ISLAND=preload("res://market/plaza/assets/transit/arrival-island.jpg")
const HALL=preload("res://market/plaza/assets/transit/arrival-station.jpg")
var panel:=PanelContainer.new()
var stack:=VBoxContainer.new()
var bar:=HBoxContainer.new()
var feedback:=Label.new()
var presence:=Button.new()
var sit_button:Button
var bench:Node3D
var code_field:LineEdit
var name_field:LineEdit
var ship:="--from-ship" in OS.get_cmdline_user_args()
var closing:=false
var cue=preload("market_cue.gd").new()

func _ready() -> void:
	if embedded:ship=true
	add_child(layer)
	layer.add_child(backdrop)
	backdrop.texture=ISLAND
	backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	backdrop.self_modulate=Color(.82,.9,.93)
	layer.add_child(bar);bar.position=Vector2(16,14)
	button(bar,"Clan",menu,"user")
	bar.add_child(presence);Deck.button(presence,"radio");presence.pressed.connect(roster);presence.hide()
	sit_button=button(bar,"Sit",sit,"tea")
	sit_button.hide()
	layer.add_child(overlay);overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(panel);Deck.panel(panel,22,16);panel.add_child(stack)
	stack.custom_minimum_size.x=380;stack.add_theme_constant_override("separation",8)
	layer.add_child(feedback);feedback.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	feedback.offset_top=-43;feedback.offset_bottom=-9;feedback.offset_left=90;feedback.offset_right=-90
	feedback.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	feedback.add_theme_stylebox_override("normal",Deck.frame(Deck.BG,Deck.LINE))
	feedback.hide()
	layer.add_child(cue)
	cue.used.connect(func(_key):sit())
	add_child(client)
	client.unavailable.connect(disconnected)
	client.rejected.connect(reject)
	client.snapshot.connect(receive)
	reconnect()

func set_transit_controls(value:bool) -> void:
	locked=value
	if walker:walker.set_controls(not locked and page=="walk")
	if not locked:focus_first()

func transit_session() -> Node:return null
func transit_avatar_ready() -> bool:return resolved and (not walker or walker.startup_resolved)

func label_in(parent:Node,txt:String,px:=16,tone:=Deck.MUTED) -> Label:
	var l:=Label.new()
	l.text=txt;l.add_theme_font_size_override("font_size",px);l.add_theme_color_override("font_color",tone)
	parent.add_child(l)
	return l

func button(parent:Node,txt:String,call:Callable,icon:="",tone:=Deck.AQUA) -> Button:
	var b:=Button.new()
	b.text=txt;b.custom_minimum_size.y=36;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",16)
	parent.add_child(b);Deck.button(b,icon,tone)
	b.pressed.connect(call)
	return b

func focus_first() -> void:
	if not overlay.visible:return
	for b in stack.find_children("*","Button",true,false):
		if b.visible and not b.disabled:b.grab_focus();break

func tell(txt:="") -> void:
	feedback.text=txt;feedback.visible=txt!=""

func card(where:String,title:String,icon:="user") -> void:
	page=where
	cue.clear_world()
	backdrop.visible=clan.is_empty()
	if backdrop.visible:backdrop.texture=ISLAND
	if walker:walker.set_controls(false)
	bar.hide();overlay.show();tell()
	for n in stack.get_children():stack.remove_child(n);n.queue_free()
	var orbital:bool=clan.get("terrain","")=="station"
	var caption:="ORBITAL STATION" if orbital else ("ISLAND" if not clan.is_empty() else "PRIVATE SPACE")
	label_in(stack,"CLAN BAZAAR    /    "+caption,13,Deck.LILAC if orbital else Deck.AQUA)
	var head:=label_in(stack,title,25,Deck.INK)
	head.custom_minimum_size.x=388;head.clip_text=true;head.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	Deck.heading(head,icon)
	focus_first.call_deferred()

func exit_button() -> void:
	button(stack,"Return to ship" if ship else "Return to OctoFox",depart,"exit",Deck.LILAC)

func depart() -> void:
	if closing:return
	if client.action=="save":tell("Finishing your edit…");return
	closing=true
	if visit:await visit.leave()
	if embedded:return_requested.emit()
	else:get_tree().quit()

func reconnect() -> void:
	card("loading","Opening private channel…","radio")
	exit_button()
	client.start()

func drop_world() -> void:
	end_ride();lifts.clear();active_lift=null
	if editor:editor.queue_free();editor=null
	if ground:ground.queue_free()
	storage.personal={};near_receiver=false;scenery=null;districts=null;workers=null;near_crew=false;ground=null;walker=null;kit=null;visit=null;bench=null
	models.clear();presence.hide();clan={};plan=Plan.new();crew=[];role="";pending_change=""

func disconnected(reason:String) -> void:
	client.action="";resolved=true
	drop_world()
	card("retry","Connection paused","radio")
	label_in(stack,reason,15)
	button(stack,"Retry",reconnect,"refresh");exit_button()

func welcome() -> void:
	card("welcome","Find your people")
	label_in(stack,"Build a home together or join your crew.\nOne clan per account.")
	var sites:=HBoxContainer.new();stack.add_child(sites)
	sites.add_theme_constant_override("separation",10)
	for image in [ISLAND,HALL]:
		var thumb:=TextureRect.new()
		thumb.texture=image;thumb.custom_minimum_size=Vector2(186,94)
		thumb.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		sites.add_child(thumb)
	button(stack,"Create a clan",found,"plus")
	button(stack,"Join with an invitation",join_clan,"ticket",Deck.GOLD)
	exit_button()

func found() -> void:
	card("create","Choose your home","island")
	label_in(stack,"Clan name    ·    choose a permanent site")
	name_field=LineEdit.new();stack.add_child(name_field)
	name_field.text="Lanterns "+str(randi_range(100,999))
	name_field.max_length=32;name_field.custom_minimum_size.y=38
	var preview:=TextureRect.new()
	preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.custom_minimum_size.y=140;preview.texture=ISLAND;stack.add_child(preview)
	for kind in ["island","station"]:
		var coast:bool=kind=="island"
		var site:=button(stack,"Island   ·   sea and palms" if coast else "Observatory   ·   under glass",submit_create.bind(kind),kind,Deck.AQUA if coast else Deck.LILAC)
		var select:=func():
			preview.texture=ISLAND if coast else HALL
			backdrop.texture=preview.texture
		site.focus_entered.connect(select)
		site.mouse_entered.connect(select)
	button(stack,"Back",welcome,"back")

func submit_create(kind:String) -> void:
	var title:=name_field.text.strip_edges()
	if title=="":tell("Enter a name first");return
	ask("create",{"name":title,"terrain":kind})

func join_clan() -> void:
	card("join","Enter the nine digits","ticket")
	code_field=LineEdit.new();stack.add_child(code_field)
	code_field.max_length=9;code_field.placeholder_text="000 000 000"
	code_field.alignment=HORIZONTAL_ALIGNMENT_CENTER;code_field.add_theme_font_size_override("font_size",24)
	code_field.text_submitted.connect(func(_value):submit_join())
	var grid:=GridContainer.new();grid.columns=3;stack.add_child(grid)
	for n in ["1","2","3","4","5","6","7","8","9","Clear","0","⌫"]:
		button(grid,n,digit.bind(n))
	button(stack,"Join clan",submit_join,"user",Deck.GOLD)
	button(stack,"Back",welcome,"back")

func digit(n:String) -> void:
	if n=="Clear":code_field.clear()
	elif n=="⌫":code_field.text=code_field.text.left(-1)
	else:code_field.text+=n

func submit_join() -> void:
	if code_field.text.length()!=9 or not code_field.text.is_valid_int():tell("Enter all nine digits");return
	ask("join",{"code":code_field.text})

func walk() -> void:
	if not walker:return
	page="walk";overlay.hide();backdrop.hide();bar.show();tell()
	walker.set_controls(not locked)
	get_viewport().gui_release_focus()

func menu() -> void:
	if not walker:return
	if editor:editor.finish()
	card("menu",clan.name,clan.terrain)
	if clan.has("sites"):
		Hub.menu(self)
		return
	button(stack,"Explore",walk,"play")
	if role in ["owner","builder"]:button(stack,"Build",build,"work",Deck.GOLD)
	button(stack,"Members",roster,"user")
	if role=="owner":button(stack,"New invitation",ask.bind("invite"),"ticket")
	else:button(stack,"Leave clan",confirm_change.bind("leave","",clan.name),"minus",Deck.ROSE)
	button(stack,"Return to arrival",respawn,"pin")
	exit_button()

func respawn() -> void:
	walker.enter_space(Vector3(0,kit.position.y+.28,plan.spawn.y),0)
	walk()

func roster() -> void:
	card("roster","Members    ·    "+str(crew.size()))
	Hub.roster(self)

func manage(m:Dictionary) -> void:
	if role!="owner" or m.player_id==player:return
	card("manage",m.name,"friends")
	label_in(stack,"Current access    ·    "+m.role.capitalize(),17,Hub.ROLE_COLORS.get(m.role,Deck.AQUA))
	var op:="demote" if m.role=="builder" else "promote"
	button(stack,"Remove build access" if op=="demote" else "Allow building",ask.bind(op,{"target":m.player_id}),"work")
	button(stack,"Transfer ownership",confirm_change.bind("transfer",m.player_id,m.name),"user",Deck.GOLD)
	button(stack,"Remove member",confirm_change.bind("kick",m.player_id,m.name),"minus",Deck.ROSE)
	button(stack,"Back",roster,"back")

func confirm_change(op:String,target:String,title:String) -> void:
	card("confirm",title)
	label_in(stack,{"kick":"Remove this person from the clan?","transfer":"Make this person owner? You become a builder.","leave":"Leave this clan and lose access to this space?"}[op])
	button(stack,"Cancel",menu,"back")
	button(stack,"Confirm",ask.bind(op,{"target":target}),"user",Deck.ROSE)

func save_plan(rows:Array,op:String,sites:Array,vista:=-1,project:="") -> void:
	if client.action!="":tell("Syncing… Try again shortly.");return
	var args:={"objects":rows,"revision":str(clan.revision).trim_suffix(".0")}
	if clan.has("facilities"):args.facilities=true
	if clan.has("interiors"):args.interiors=true
	if clan.has("sites"):
		args.merge({"sites":sites,"vista":int(clan.vista) if vista<0 else vista,"project":project})
	pending_change=op
	ask("save",args)

func ask(op:String,args:={}) -> void:
	if client.action!="":tell("Waiting for the previous request…");return
	if op not in ["create","join","status"]:args.clan=clan.id
	tell("Saving…" if op=="save" else "Connecting…")
	client.ask(op,args)

func reject(code:String) -> void:
	resolved=true
	var request:=pending_change
	pending_change=""
	if request in ["donate","process","study"] and code not in ["clan_changed","clan_forbidden","sign_in_required","unauthorized","backend_unavailable"]:
		storage.personal={}
		storage.stores()
		tell("Stock changed. Check the current amounts." if code in ["stock_changed","inventory_changed","resource_unavailable"] else code.replace("_"," ").capitalize())
		client.ask("status");return
	if code in ["clan_changed","clan_forbidden","layout_changed"]:
		if editor:editor.finish()
		tell("Space changed. Loading the current plan…")
		client.ask("status");return
	if code in ["sign_in_required","unauthorized","unsupported_method","backend_unavailable"] or page=="loading":
		disconnected("Sign in through OctoFox or Egregore, then retry." if code=="sign_in_required" else code.replace("_"," ").capitalize());return
	tell({"invite_expired":"Invalid, expired or already used invitation","invite_cooldown":"Too many attempts. Wait five minutes."}.get(code,code.replace("_"," ").capitalize()))

func receive(op:String,data:Dictionary) -> void:
	resolved=true;reload_in=15.
	if data.clan==null:
		drop_world();welcome();return
	var fresh:bool=clan.is_empty() or clan.id!=data.clan.id or player!=data.player_id
	if fresh:drop_world()
	var changed:bool=fresh or str(clan.revision)!=str(data.clan.revision)
	var landscape:bool=fresh or clan.get("vista",0)!=data.clan.get("vista",0)
	var redraw_sites:bool=landscape or clan.get("sites")!=data.clan.get("sites")
	var stock_changed:bool=clan.get("cargo_version")!=data.clan.get("cargo_version")
	var update_kind:=pending_change
	var permissions:bool=role!=data.role
	var roster_changed:bool=crew!=data.members
	if changed:
		var before:=plan.rows
		if not plan.restore(data.clan.layout+data.clan.get("annex",[])+data.clan.get("facilities",[])+data.clan.get("interiors",[]),data.clan.terrain,data.clan.get("sites",[0,0,0,0])):
			disconnected("This layout requires a newer client.");return
		if op=="save" and pending_change=="undo":plan.history.pop_back()
		elif op=="save" and update_kind=="edit":
			plan.history.append(before)
			if plan.history.size()>24:plan.history.pop_front()
		else:plan.history.clear()
	pending_change=""
	player=data.player_id;clan=data.clan;role=data.role;crew=data.members
	if fresh:open_world()
	if redraw_sites:render_sites(landscape)
	if changed:render_plan()
	if fresh or permissions:
		menu();return
	if data.has("inventory") and (page=="receiver" or update_kind=="donate"):
		if not storage.near():storage.close();return
		storage.personal=data.inventory
		storage.inventory()
		if update_kind=="donate":tell("Delivered to shared clan storage")
		return
	if page in storage.PAGES and (op=="status" or op=="save"):
		if page=="research":
			if op=="save":storage.research();tell("Research complete")
			else:storage.refresh()
		elif page=="stores" or update_kind=="process":
			if op=="save" or changed:storage.stores()
			else:storage.refresh()
			if update_kind=="process":tell("Production complete")
		elif stock_changed or changed:
			storage.stores();tell("Clan stock changed. Review before confirming.")
		return
	if op=="invite":
		card("invite","One-use invitation","ticket")
		label_in(stack,data.invite,39,Deck.GOLD)
		label_in(stack,"Valid for 15 minutes. A new code replaces this one.")
		button(stack,"Copy code",copy_invite.bind(data.invite),"ticket")
		button(stack,"Done",menu,"back");return
	if op=="save":
		tell()
		if editor:editor.saved()
		elif page=="industry":settlement.industry()
		elif page in ["view","socket","districts"]:settlement.districts()
		elif page=="menu":menu()
	elif op!="status" or (roster_changed and page in ["invite","manage","confirm","roster","member"]):roster()
	elif changed:
		if editor:editor.saved()
		elif page=="industry":settlement.industry()
		elif page in ["view","socket","districts"]:settlement.districts()
		elif page=="menu":menu()
		tell("Updated by another builder. Review before placing.")
	elif page=="industry":settlement.refresh()
	elif page=="menu" and (stock_changed or roster_changed):menu()

func copy_invite(code:String) -> void:
	DisplayServer.clipboard_set(code)
	tell("Invitation copied")

func open_world() -> void:
	ground=Node3D.new();add_child(ground)
	kit=preload("ground_lagoon.gd").new() if clan.terrain=="island" else preload("ground_kit.gd").new()
	ground.add_child(kit)
	kit.position.y=1.46 if clan.terrain=="island" else 0.
	walker=preload("walker.gd").new()
	walker.client.endpoint_override=client.endpoint_override
	ground.add_child(walker)
	walker.spawn_point=Vector3(0,kit.position.y+.28,plan.spawn.y)
	respawn()
	visit=preload("island_visit.gd").new()
	visit.clan_key="clan."+clan.id;visit.visitor=walker;visit.mode_button=presence
	ground.add_child(visit);presence.show();visit.use_endpoint(client.endpoint_override)

func render_sites(landscape:bool) -> void:
	if landscape:
		if scenery:scenery.free()
		scenery=preload("personal_world.gd").new()
		scenery.kind=clan.terrain;scenery.clan_space=true;scenery.vista=int(clan.get("vista",0))
		ground.add_child(scenery)
	if districts:districts.free()
	districts=Node3D.new();kit.add_child(districts)
	var position2:=Vector2(walker.position.x,walker.position.z)
	for i in 4:
		var d=preload("clan_district.gd").new()
		districts.add_child(d);d.build(scenery,i,plan.sites[i])
		if not plan.sites[i] and position2.dot(Vector2(Plan.DIRECTIONS[i]))>(33 if plan.reach==64 else 39):
			# If a remote builder disconnected this route, land back on solid ground.
			if position2.distance_to(Vector2(plan.centre(i)))<23 or absf(position2.cross(Vector2(Plan.DIRECTIONS[i])))<3:
				walker.enter_space(walker.spawn_point,0)

func current_slot() -> int:
	var pos:=Vector2(walker.position.x,walker.position.z)
	for i in 4:
		if plan.sites[i] and pos.distance_to(Vector2(plan.centre(i)))<23:return i
	return -1

func render_plan() -> void:
	if riding:
		end_ride()
		walker.enter_space(walker.spawn_point,0)
	lifts.clear();active_lift=null
	if workers:workers.queue_free()
	workers=preload("clan_workers.gd").new();kit.add_child(workers)
	workers.observer=walker
	if walker.seated:walker.stand()
	for model in models:model.queue_free()
	models.clear()
	for item in plan.rows:
		var piece=kit.piece(item)
		kit.add_child(piece);models.append(piece)
		if item[0]=="loft":
			var lift:=preload("clan_lift.gd").new()
			lift.mount(piece,clan.terrain=="island")
			lifts.append(lift)
		if item[0] in Plan.JOBS:workers.assign(piece,item,workers.residents.size())
	for i in models.size():
		var feet:Vector3=models[i].to_local(walker.global_position)
		if kit.blocks_visitor(plan.rows[i],feet,walker.motor.radius,walker.motor.standing_height):
			walker.enter_space(Vector3(0,kit.position.y+.28,plan.spawn.y),0);break

func build(slot:=-1,job:="") -> void:
	if slot>=0 and not plan.sites[slot]:return
	if editor or role not in ["owner","builder"]:return
	walker.stand();walker.set_controls(false)
	page="build";overlay.hide();bar.hide();tell()
	editor=preload("clan_builder.gd").new()
	editor.host=self;editor.slot=slot;editor.cursor=plan.centre(slot)
	if job!="":editor.kind=editor.keys().find(job)
	layer.add_child(editor)

func sit() -> void:
	if riding:return
	if walker.seated:walker.stand()
	elif active_lift and active_lift.available(walker.global_position):
		cue.clear_world()
		riding=true
		active_lift.travel(walker,end_ride)
	elif near_receiver:storage.open()
	elif near_crew:settlement.industry()
	elif is_instance_valid(bench):walker.sit(bench.global_position+Vector3.UP*.51,bench.rotation.y)

func _process(delta:float) -> void:
	if not walker or closing or riding:return
	reload_in-=delta
	if reload_in<=0 and client.action=="":
		reload_in=15.;client.ask("status")
	if page!="walk":return
	if walker.position.y < -4:respawn()
	active_lift=null
	if not walker.seated:
		for lift in lifts:
			if lift.available(walker.global_position):
				active_lift=lift
				cue.present("lift","Go downstairs" if lift.upper else "Go upstairs",walker.camera,lift.global_position+Vector3.UP*1.85,walker.position+Vector3.UP*1.5,cue.action_symbol())
				sit_button.hide()
				return
	bench=null
	for i in models.size():
		if plan.rows[i][0]=="bench" and models[i].global_position.distance_to(walker.position)<2.3:
			bench=models[i];break
	near_crew=false
	for actor in workers.residents:
		if actor.node.global_position.distance_to(walker.position)<2.9:
			near_crew=true;break
	near_receiver=storage.near()
	if near_receiver and not walker.seated:
		cue.present("intake","Resource receiver",walker.camera,storage.receipt_at,walker.position+Vector3.UP*1.5,cue.action_symbol())
		sit_button.hide()
		return
	cue.clear_world()
	sit_button.visible=walker.seated or bench!=null or near_crew
	sit_button.text="Stand" if walker.seated else ("Crew & projects" if near_crew else "Sit")

func _input(event:InputEvent) -> void:
	if closing or riding or locked or not event.is_pressed():return
	if event.is_echo() and (page!="build" or not event is InputEventKey or event.keycode not in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_W,KEY_A,KEY_S,KEY_D]):return
	var key:int=event.keycode if event is InputEventKey else KEY_NONE
	var pad:int=event.button_index if event is InputEventJoypadButton else -1
	if embedded and pad>=0:
		# Normalize the game's configured accept and cancel positions for the builder.
		if event.is_action("ui_cancel"):pad=JOY_BUTTON_B
		elif event.is_action("ui_accept"):pad=JOY_BUTTON_A
	if client.action=="save" and page in storage.PAGES:
		get_viewport().set_input_as_handled();return
	if page=="build":
		if editor.handle(event,key,pad):get_viewport().set_input_as_handled()
		return
	if page=="walk" and (key in [KEY_E,KEY_F] or cue.physical_face(pad)==JOY_BUTTON_X) and (active_lift or near_receiver or sit_button.visible):sit()
	elif page=="walk" and (key==KEY_TAB or pad==JOY_BUTTON_START or key==KEY_ESCAPE or pad==JOY_BUTTON_B):menu()
	elif page!="walk" and (key==KEY_ESCAPE or pad==JOY_BUTTON_B):
		match page:
			"menu":walk()
			"receiver","amount","stores","research":storage.back()
			"socket","view":settlement.districts()
			"create","join":welcome()
			"member","manage":roster()
			"welcome","retry","loading":depart()
			_:menu()
	else:return
	get_viewport().set_input_as_handled()
