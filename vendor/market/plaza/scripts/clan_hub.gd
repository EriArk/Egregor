# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shared by the Crate and the ship. Only the existing clan actions write data.
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Plan=preload("ground_plan.gd")
const Goods=preload("clan_goods.gd")
const ROLE_COLORS={"owner":Deck.GOLD,"builder":Deck.LILAC,"member":Deck.AQUA}

static func tile(parent:Control,caption:String,summary:String,icon:String,ink:Color,action:Callable)->Button:
	var item:=Goods.card(parent,action,caption+"  "+summary,Vector2(206,79),ink)
	var body:Control=item.content
	var line:=Goods.row(body,10)
	var mark:=Control.new();line.add_child(mark)
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE;mark.custom_minimum_size=Vector2(38,50)
	mark.draw.connect(func():
		mark.draw_circle(Vector2(19,26),19,ink)
		Deck.Icons.draw(mark,icon,Vector2(19,26),23,Deck.BG))
	var labels:=VBoxContainer.new();line.add_child(labels)
	labels.mouse_filter=Control.MOUSE_FILTER_IGNORE;labels.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	labels.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for pair in [[caption,17,Deck.INK],[summary,14,ink]]:
		var label:=Goods.text(labels,pair[0],pair[1],pair[2])
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		label.clip_text=true;label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	item.button.tooltip_text=caption+"  ·  "+summary
	return item.button

static func menu(h):
	var land:bool=h.clan.terrain=="island"
	var tone:Color=Deck.AQUA if land else Deck.LILAC
	var linked:int=4-h.plan.sites.count(0)
	var n:int=h.plan.count_key("shop")+h.plan.count_key("lab")
	var first:=h.settlement.row() as HBoxContainer
	var hero:Button=h.button(first,"Explore",h.walk)
	hero.size_flags_stretch_ratio=2.
	hero.custom_minimum_size=Vector2(426,110);hero.text="";hero.accessibility_name="Explore"
	var art:=TextureRect.new();hero.add_child(art)
	art.texture=h.ISLAND if land else h.HALL
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE;art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_left=7;art.offset_right=-7;art.offset_top=7;art.offset_bottom=-7
	var label:Label=h.label_in(hero,"Explore",21,Deck.INK)
	Deck.heading(label,"play",tone)
	label.add_theme_stylebox_override("normal",Deck.frame(Color(Deck.BG,.93),tone,36,5))
	label.position=Vector2(18,57);label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var role:String=h.role.capitalize()
	tile(first,"Members","%d  ·  %s"%[h.crew.size(),role],"friends",Deck.GOLD,h.roster)
	var grid:=GridContainer.new();grid.columns=3;h.stack.add_child(grid)
	grid.add_theme_constant_override("h_separation",9);grid.add_theme_constant_override("v_separation",8)
	if h.role in ["owner","builder"]:
		tile(grid,"Build","%d / %d pieces"%[h.plan.rows.size(),Plan.LIMIT],"work",Deck.GOLD,h.build.bind(h.current_slot()))
	tile(grid,"Territory","%d / 4 linked"%linked,"chart",tone,h.settlement.districts)
	tile(grid,"Crew & projects","%d / %d workers"%[n,h.plan.crew_limit()],"assigned",Deck.LILAC,h.settlement.industry)
	if h.clan.has("supplies"):
		var amount:=0
		for count in h.clan.supplies.values():amount+=int(count)
		tile(grid,"Clan storage","%d units"%amount,"cargo",Deck.AQUA,h.storage.stores)
		tile(grid,"Research","%d / 4 complete"%count_projects(int(h.clan.projects)),"scan",Deck.LILAC,h.storage.research)
	if h.role=="owner":
		tile(grid,"New invitation","One use   ·   15 min","ticket",Deck.GOLD,h.ask.bind("invite"))
	var foot:HBoxContainer=h.settlement.row()
	h.button(foot,"Return to arrival",h.respawn,"pin")
	if h.role!="owner":h.button(foot,"Leave clan",h.confirm_change.bind("leave","",h.clan.name),"minus",Deck.ROSE)
	h.button(foot,"Return to ship" if h.ship else "Return to OctoFox",h.depart,"exit",tone)

static func count_projects(bits:int)->int:
	var done:=0
	for k in 4:done+=(bits>>k)&1
	return done

static func roster(h):
	var owner:bool=h.role=="owner"
	var caption:= "Choose a member to manage access." if owner else "Only the owner can change access."
	h.label_in(h.stack,caption,15)
	var scroll:=ScrollContainer.new();h.stack.add_child(scroll)
	scroll.follow_focus=true;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size=Vector2(658,mini(253,87*maxi(1,ceili(h.crew.size()/3.))))
	var cards:=GridContainer.new();scroll.add_child(cards)
	cards.columns=3;cards.add_theme_constant_override("v_separation",7)
	cards.add_theme_constant_override("h_separation",7)
	for m in h.crew:
		var mine:bool=m.player_id==h.player
		var action:Callable=h.manage.bind(m) if owner and not mine else member.bind(h,m)
		tile(cards,m.name,m.role.capitalize()+("  ·  You" if mine else ""),{"builder":"work","owner":"shield"}.get(m.role,"user"),ROLE_COLORS.get(m.role,Deck.AQUA),action)
	if owner:h.button(h.stack,"New invitation",h.ask.bind("invite"),"ticket",Deck.GOLD)
	h.button(h.stack,"Back",h.menu,"back")

static func member(h,m:Dictionary):
	h.card("member",m.name,"user")
	var role:String=m.role
	var rights:String={"owner":"Manage members, build and fund projects.","builder":"Build and fund projects.","member":"Visit and contribute resources."}.get(role,"")
	h.label_in(h.stack,role.capitalize(),19,ROLE_COLORS.get(role,Deck.AQUA))
	h.label_in(h.stack,rights,16)
	h.button(h.stack,"Members",h.roster,"back")

static func territory(d):
	var h=d.host
	var names:Array=d.DOMES if d.orbital() else d.ISLES
	var link:bool=(int(h.clan.projects)&1)!=0
	var tint:Color=Deck.LILAC if d.orbital() else Deck.AQUA
	var map:=Control.new();h.stack.add_child(map);map.custom_minimum_size=Vector2(674,263)
	var hub:=Vector2(337,131)
	var here:int=h.current_slot()
	var buttons:Array[Button]=[]
	for i in 4:
		var style:int=h.plan.sites[i]
		var action:Callable=d.options.bind(i) if d.editable() else d.travel.bind(i)
		var b:Button=h.button(map,Plan.PORTS[i]+"\n"+names[style],action,h.clan.terrain if style else "plus",tint if style else Deck.MUTED)
		b.add_theme_font_size_override("font_size",15)
		b.size=Vector2(190,53)
		b.position=hub+Vector2(Plan.DIRECTIONS[i])*Vector2(238,99)-b.size*.5
		if not d.editable():
			b.disabled=not (link and style)
		buttons.append(b)
	map.draw.connect(func():
		map.draw_style_box(Deck.frame(Color("0a1924"),Deck.LINE),Rect2(Vector2.ZERO,map.size))
		for i in 4:
			var endpoint:=buttons[i].get_rect().get_center()
			if h.plan.sites[i]:
				map.draw_line(hub,endpoint,Color(tint,.17),10,true)
				map.draw_line(hub,endpoint,tint,2,true)
			else:map.draw_dashed_line(hub,endpoint,Deck.LINE,2,5)
		map.draw_circle(hub,50,Deck.SURFACE)
		map.draw_circle(hub,50,tint,false,2,true)
		Deck.Icons.draw(map,h.clan.terrain,hub-Vector2(0,11),34,tint)
		map.draw_string(ThemeDB.fallback_font,hub+Vector2(-45,26),"Plaza",HORIZONTAL_ALIGNMENT_CENTER,90,16,Deck.INK)
		var at:=hub+Vector2(40,-33) if here<0 else buttons[here].get_rect().position+Vector2(8,0)
		map.draw_circle(at,8,Deck.BG);map.draw_circle(at,5,Deck.GOLD))
	if link and h.plan.sites.any(func(v):return v!=0):
		var line:HBoxContainer=d.row()
		for i in 4:
			if h.plan.sites[i]:h.button(line,"Travel "+Plan.PORTS[i],d.travel.bind(i),"jump",Deck.GOLD)
