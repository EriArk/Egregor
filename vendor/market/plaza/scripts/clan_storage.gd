# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## All intake terminals address the same clan. Personal stock is requested
## only while using a terminal, never added to the shared visitor snapshot.
const Plan=preload("ground_plan.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Session=preload("res://addons/avatar/world_session.gd")
const Goods=preload("clan_goods.gd")
const RAW:=Goods.RAW
const PAGES:=["stores","receiver","amount","research"]
var host
var personal:Dictionary={}
var source:=""
var selected:=""
var units:=1
var maximum:=0
var number:Label
var after:Label
var submit:Button
var entries:Array=[]
var headline:Dictionary={}
var receipt_at:=Vector3.ZERO

func _init(scene):
	host=scene

func stock(sku:String) -> int:
	return int(host.clan.supplies.get(sku,0))

func budget(key:String) -> int:
	return int(host.clan.industry[key])/int(host.clan.industry.per_unit)

func ore(sku:String) -> bool:return sku in ["bauxite","magnetite"]

func editable() -> bool:return host.role in ["owner","builder"]

func near() -> bool:
	for i in host.models.size():
		if host.plan.rows[i][0]!="receiver":continue
		var p:Vector3=host.models[i].to_local(host.walker.global_position)
		if absf(p.x)<2.6 and p.z>=.25 and p.z<3.15 and absf(p.y)<1.75:
			receipt_at=host.models[i].global_position+Vector3.UP*2.61
			return true
	return false

func open() -> void:
	if not near() or host.client.action!="":return
	host.card("receiver","Reading inventory…","bag")
	personal={}
	host.ask("status",{"inventory":true})

func close() -> void:
	personal={}
	host.walk()

func stores() -> void:
	personal={}
	host.card("stores","Clan storage","cargo")
	host.label_in(host.stack,"Shared by all members   ·   %d per resource"%host.clan.capacity,15)
	headline=Goods.balances(host.stack)
	entries=[]
	var goods:=Goods.row(host.stack)
	for key in RAW:
		var tile:=Goods.tile(goods,key,amount.bind("process",key))
		var icon:="parts" if ore(key) else "data"
		Goods.text(tile.lower,"+",15,Deck.MUTED)
		Goods.picture(tile.lower,icon,22)
		Goods.text(tile.lower,"→",17,Deck.AQUA)
		Goods.picture(tile.lower,"frame" if ore(key) else "biogel",27)
		tile.state=Goods.text(tile.icon.get_parent(),"",13)
		tile.button.custom_minimum_size.y=192
		entries.append(tile)
	var hint:="Choose a resource to process" if editable() else "Builders manage production"
	if not entries.is_empty() and editable():
		if not host.plan.count_key("shop") or not host.plan.count_key("lab"):hint="Ore needs a workshop   ·   Plants need a lab"
		elif not budget("shop") or not budget("lab"):hint="Processing uses one part or one unit of data"
	host.label_in(host.stack,hint,14)
	if near():host.button(host.stack,"Give from inventory",open,"bag",Deck.GOLD)
	elif not host.plan.count_key("receiver") and editable():
		host.button(host.stack,"Build a resource receiver",host.build.bind(host.current_slot(),"receiver"),"plus",Deck.GOLD)
	else:
		var sites:PackedStringArray=[]
		for piece in host.plan.rows:
			if piece[0]=="receiver":
				var site:String=Plan.PORTS[host.plan.sector(Vector2(piece[1],piece[2]))]
				if not sites.has(site):sites.append(site)
		host.label_in(host.stack,"Receivers   ·   "+", ".join(sites) if sites.size() else "Ask a builder to place a resource receiver.",14)
	var line:HBoxContainer=host.settlement.row()
	host.button(line,"Back",host.menu,"back")
	host.button(line,"Research",research,"scan",Deck.LILAC)
	refresh()

func inventory() -> void:
	host.card("receiver","Resource receiver","bag")
	var header:=Goods.row(host.stack,20)
	Goods.text(header,"Your inventory",17,Deck.AQUA)
	Goods.text(header,"→",23)
	Goods.text(header,"Clan storage   ·   "+str(host.clan.name).left(22),17,Deck.GOLD)
	var total:=0
	var goods:=Goods.row(host.stack)
	for key in RAW:
		var have:=int(personal.items.get(key,0))
		total+=have
		var tile:=Goods.tile(goods,key,amount.bind("donate",key))
		tile.count.text="× %d"%have
		Goods.text(tile.lower,"→   %d / %d"%[stock(key),host.clan.capacity],15,Deck.GOLD)
		tile.button.disabled=not have or stock(key)>=host.clan.capacity
		if tile.button.disabled:tile.icon.modulate=Color(.61,.67,.7,.72)
	host.label_in(host.stack,"Choose a resource and quantity to donate." if total else "Collect ore or plants on Egregore islands first.",15)
	var line:HBoxContainer=host.settlement.row()
	host.button(line,"Leave",close,"back")
	host.button(line,"Clan storage",stores,"cargo",Deck.GOLD)

var research_origin:="industry"
func research() -> void:
	if host.page!="research":research_origin=host.page
	host.card("research","Clan research","scan")
	headline=Goods.balances(host.stack)
	entries=[]
	for branch in [[["transit",1,"Transit link","jump"],["freight",4,"Freight hub","cargo"]],[["automation",2,"Automation","work"],["shifts",8,"Shift rotation","clock"]]]:
		var line:=Goods.row(host.stack,6)
		for info in branch:
			var basic:bool=info[1]<=2
			if not basic:Goods.text(line,"→",26,Deck.AQUA)
			var fn:Callable=host.settlement.fund.bind(info[0]) if basic else send.bind("study",info[0],1)
			var tone:=Deck.AQUA if basic else Deck.LILAC
			var tile:=Goods.card(line,fn,info[2],Vector2(330,113),tone)
			var state:=Goods.heading(tile.content,info[2],info[3],tone)
			var desc:=Goods.text(tile.content,"",14,Deck.MUTED)
			var chips:=Goods.row(tile.content,10)
			for key in (["frame","biogel"] if not basic else ["parts","data"]):
				Goods.picture(chips,key,30)
				Goods.text(chips,"",16)
			entries.append({"button":tile.button,"info":info,"effect":desc,"state":state,"cost":chips})
	var line:HBoxContainer=host.settlement.row()
	host.button(line,"Back",back,"back")
	host.button(line,"Clan storage",stores,"cargo")
	refresh()

func refresh() -> void:
	var flags:=int(host.clan.projects)
	var frames:=stock("frame")
	var gel:=stock("biogel")
	var parts:=budget("shop")
	var data:=budget("lab")
	for k in headline:
		headline[k].text=str({"parts":parts,"data":data,"frame":frames,"biogel":gel}[k])
	if host.page=="stores":
		for tile in entries:
			var key:String=tile.key
			var result:="frame" if ore(key) else "biogel"
			var station:="shop" if ore(key) else "lab"
			tile.count.text="× %d"%stock(key)
			var reason:=""
			if not editable():reason="View only"
			elif not stock(key):reason="No stock"
			elif not host.plan.count_key(station):reason="Needs shop" if ore(key) else "Needs lab"
			elif not budget(station):reason="Needs parts" if ore(key) else "Needs data"
			elif stock(result)>=host.clan.capacity:reason="Output full"
			tile.button.disabled=reason!=""
			tile.state.text=reason if reason else "Process"
			tile.state.add_theme_color_override("font_color",Deck.MUTED if reason else Deck.AQUA)
			tile.icon.modulate=Color(.61,.67,.7,.72) if not stock(key) else Color.WHITE
	elif host.page=="research":
		for pair in entries:
			var info:Array=pair.info
			var done:bool=bool(flags&info[1])
			var advanced:bool=info[1]>2
			var missing:=""
			var cost:Array=[]
			var effect:=""
			var ready:=false
			match info[0]:
				"transit":
					cost=[1,1];effect="Travel directly to a connected site"
					ready=parts>=1 and data>=1
				"automation":
					cost=[4,3];effect="Double production and research speed"
					ready=parts>=4 and data>=3
				"freight":
					cost=[2,1];effect="Expand storage to 40 of each resource"
					if not (flags&1):missing="Transit link"
					ready=frames>=2 and gel>=1
				"shifts":
					cost=[1,2];effect="Triple speed with crew quarters"
					if not (flags&2):missing="Automation"
					ready=frames>=1 and gel>=2
			if advanced and not missing and not host.plan.count_key("lab"):missing="Lab"
			pair.state.text="Complete" if done else ("Needs "+missing if missing else ("Fund" if ready and editable() else ""))
			pair.state.add_theme_color_override("font_color",Deck.AQUA if done else (Deck.ROSE if missing else Deck.GOLD))
			pair.cost.visible=not done
			for i in 2:
				var need:Label=pair.cost.get_child(1+i*2)
				need.text="%d / %d"%[([frames,gel] if advanced else [parts,data])[i],cost[i]]
				need.modulate=Deck.AQUA if ([frames,gel] if advanced else [parts,data])[i]>=cost[i] else Deck.ROSE
			pair.button.disabled=done or not editable() or not missing.is_empty() or not ready
			pair.effect.text=effect

func amount(mode:String,key:String) -> void:
	var giving:=mode=="donate"
	var have:=int(personal.items.get(key,0)) if giving else stock(key)
	var target:=key if giving else ("frame" if ore(key) else "biogel")
	maximum=mini(have,int(host.clan.capacity)-stock(target))
	if not giving:maximum=mini(maximum,budget("shop" if ore(key) else "lab"))
	if maximum<=0:return
	source=mode;selected=key;units=1
	host.card("amount","Donate to clan" if giving else "Process resources","cargo")
	var recipe:=Goods.row(host.stack,9)
	Goods.recipe_item(recipe,key)
	if not giving:
		Goods.text(recipe,"+",23,Deck.MUTED)
		Goods.recipe_item(recipe,"parts" if ore(key) else "data")
	Goods.text(recipe,"→",30,Deck.AQUA)
	if giving:
		var to:=VBoxContainer.new();recipe.add_child(to)
		var badge:=Control.new();badge.custom_minimum_size=Vector2(104,80);to.add_child(badge)
		Deck.mark(badge,"cargo",Deck.GOLD,64,20)
		Goods.text(to,"Clan storage",16,Deck.GOLD)
	else:Goods.recipe_item(recipe,target,true)
	host.label_in(host.stack,"Donation is permanent. Everyone shares this stock." if giving else "Each "+target+" uses 1 "+key+" and 1 "+("part." if ore(key) else "data."),15,Deck.GOLD)
	number=host.label_in(host.stack,"",25,Deck.INK);number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var line:HBoxContainer=host.settlement.row()
	host.button(line,"Less",adjust.bind(-1),"minus")
	host.button(line,"More",adjust.bind(1),"plus")
	host.button(line,"Max",adjust.bind(maximum),"extend")
	after=host.label_in(host.stack,"",16,Deck.AQUA)
	host.button(host.stack,"Cancel",cancel_amount,"back")
	submit=host.button(host.stack,"",confirm,"cargo",Deck.GOLD)
	adjust(0)

func adjust(step:int) -> void:
	units=clampi(units+step,1,maximum)
	number.text="%d    /    %d"%[units,maximum]
	if source=="donate":
		after.text="Remaining in inventory    %d     ·     Clan    %d"%[int(personal.items[selected])-units,stock(selected)+units]
		submit.text="Donate %d to clan"%units
	else:
		var target:="frame" if ore(selected) else "biogel"
		after.text="After    ·    %d %s    ·    %d %s    ·    %d %s"%[stock(selected)-units,selected,budget("shop" if ore(selected) else "lab")-units,"parts" if ore(selected) else "data",stock(target)+units,target]
		submit.text="Produce %d"%units

func cancel_amount() -> void:
	if source=="donate":inventory()
	else:stores()

func confirm() -> void:send(source,selected,units)

func send(mode:String,key:String,quantity:int) -> void:
	if host.client.action!="":return
	var op:={"operation_id":Session.uuid(),"mode":mode,"units":quantity,"key":key,"version":str(host.clan.cargo_version)}
	if mode=="donate":
		if not near() or personal.is_empty():close();return
		op.inventory_revision=str(personal.revision)
	host.pending_change=mode
	host.ask("save",{"revision":str(host.clan.revision),"supply":op})

func back() -> void:
	match host.page:
		"receiver":close()
		"stores":host.menu()
		"research":
			if research_origin=="menu":host.menu()
			elif research_origin=="stores":stores()
			else:host.settlement.industry()
		"amount":cancel_amount()
