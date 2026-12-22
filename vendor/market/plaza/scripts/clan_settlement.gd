# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Goods=preload("clan_goods.gd")
const Plan=preload("ground_plan.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
const ISLES:=["Open water","Palm cay","Copper reef","Violet shoal"]
const DOMES:=["Open space","Botanical dome","Industrial ring","Star observatory"]
const COAST:=["Daylight","Honey sunset","Blue hour"]
const SKIES:=["Halo","Jade moon","Crimson twins"]
var host
var slot:=-1
var readouts:Array=[]
var projects:Array=[]

func _init(scene):
	host=scene

func editable() -> bool:return host.role in ["owner","builder"]
func orbital() -> bool:return host.clan.terrain=="station"
func row() -> HBoxContainer:
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",8)
	host.stack.add_child(line)
	return line

func districts() -> void:
	host.card("districts","Territory","chart")
	var linked:bool=int(host.clan.projects)&1!=0
	host.label_in(host.stack,"Choose a site to manage its bridge." if editable() else ("Choose a connected site to travel." if linked else "Follow the bridges to visit connected sites."),15)
	preload("clan_hub.gd").territory(self)
	var views:=SKIES if orbital() else COAST
	if editable():host.button(host.stack,"Sky    ·    "+views[clampi(int(host.clan.get("vista",0)),0,views.size()-1)],change_view,"camera",Deck.LILAC)
	host.button(host.stack,"Back",host.menu,"back")

func options(i:int) -> void:
	slot=i
	var current:int=host.plan.sites[i]
	var types:=DOMES if orbital() else ISLES
	host.card("socket",Plan.PORTS[i]+(" platform" if orbital() else " island"),host.clan.terrain)
	host.label_in(host.stack,"Changing style keeps your buildings." if current else "Connect a bridge and a 24 m building area.",15)
	if current:host.button(host.stack,"Build here",host.build.bind(i),"work",Deck.GOLD)
	for j in range(1,4):
		var b:Button=host.button(host.stack,types[j]+("   ·   connected" if current==j else ""),connect_site.bind(j),host.clan.terrain)
		b.disabled=current==j
	if current:
		var busy:bool=host.plan.occupied(i)
		var remove:Button=host.button(host.stack,"Clear buildings before disconnecting" if busy else "Disconnect empty site",connect_site.bind(0),"minus",Deck.ROSE)
		remove.disabled=busy
	host.button(host.stack,"Back",districts,"back")

func change_view() -> void:
	host.card("view","Sky","camera")
	for i in 3:
		var b:Button=host.button(host.stack,(SKIES if orbital() else COAST)[i],host.save_plan.bind(host.plan.rows,"view",host.plan.sites,i),"camera",Deck.LILAC)
		b.disabled=i==host.clan.get("vista",0)
	host.button(host.stack,"Back",districts,"back")

func connect_site(style:int) -> void:
	var sites:Array=host.plan.sites.duplicate()
	sites[slot]=style
	host.save_plan(host.plan.rows,"site",sites)

func travel(i:int) -> void:
	if not (int(host.clan.projects)&1) or not host.plan.sites[i]:return
	var p:Vector2i=host.plan.centre(i)-Plan.DIRECTIONS[i]*14
	host.walker.enter_space(Vector3(p.x,host.kit.position.y+.22,p.y),-i*PI*.5)
	host.walk()

func industry() -> void:
	host.card("industry","Crew & projects","assigned")
	readouts=[];projects=[]
	var count:int=0
	var plants:=row()
	for n in 2:
		var key:String=Plan.JOBS[n]
		var total:int=host.plan.count_key(key)
		count+=total
		var tone:=Deck.LILAC if n else Deck.GOLD
		var title:="Lab" if n else "Workshop"
		var tile:=Goods.card(plants,host.build.bind(host.current_slot(),key),"Build "+title,Vector2(312,146),tone)
		tile.button.disabled=not editable()
		var workers:=Goods.heading(tile.content,title,"scan" if n else "work",tone)
		workers.text="%d crew"%total
		var goods:=Goods.row(tile.content,12)
		Goods.picture(goods,"data" if n else "parts",53)
		var text:=Goods.text(goods,"",19,Deck.INK)
		var meter:=ProgressBar.new();tile.content.add_child(meter)
		meter.custom_minimum_size.y=10;meter.show_percentage=false
		meter.mouse_filter=Control.MOUSE_FILTER_IGNORE;Deck.meter(meter,tone)
		var status:=Goods.text(tile.content,"",14,tone)
		readouts.append({"stock":text,"count":total,"meter":meter,"status":status})
	var period:int=int(host.clan.industry.per_unit)
	if (int(host.clan.projects)&8) and host.plan.count_key("quarters"):period/=3
	elif int(host.clan.projects)&2:period/=2
	host.label_in(host.stack,"%d / %d crew    ·    1 unit per %d min %02d s each"%[count,host.plan.crew_limit(),period/60,period%60],14,Deck.AQUA)
	host.label_in(host.stack,"Each workplace brings one resident. Production continues offline until full.",15)
	if host.clan.has("supplies"):
		if editable():
			var builds:=row()
			host.button(builds,"Receiver",host.build.bind(host.current_slot(),"receiver"),"cargo")
			host.button(builds,"Quarters   +2",host.build.bind(host.current_slot(),"quarters"),"life")
			host.label_in(host.stack,"Two berths per module   ·   up to 16 crew.",14)
		var tools:=row()
		host.button(tools,"Clan storage",host.storage.stores,"bag",Deck.GOLD)
		host.button(tools,"Research",host.storage.research,"scan",Deck.LILAC)
		host.button(host.stack,"Back",host.menu,"back")
		refresh();return
	for info in [["transit","Transit link","Travel directly to a connected site",1,1,"jump"],["automation","Automation","Double production and research speed",4,3,"modules"]]:
		var b:Button=host.button(host.stack,info[1],fund.bind(info[0]),info[5])
		host.label_in(host.stack,info[2],14)
		projects.append([b,info])
	host.button(host.stack,"Back",host.menu,"back")
	refresh()

func refresh() -> void:
	var stock:Dictionary=host.clan.industry
	var parts:=int(stock.shop)/int(stock.per_unit)
	var data:=int(stock.lab)/int(stock.per_unit)
	for i in 2:
		var earned:=int(stock[Plan.JOBS[i]])
		var count:int=readouts[i].count
		var full:bool=earned>=stock.cap
		var progress:=100 if full else 100*(earned%int(stock.per_unit))/int(stock.per_unit)
		readouts[i].meter.value=progress
		readouts[i].stock.text="%d / %d  %s"%[[parts,data][i],int(stock.cap)/int(stock.per_unit),"Data" if i else "Parts"]
		var hint:="Storage full" if full else ("Next unit   %d%%"%progress if count else "No workplace")
		readouts[i].status.text=hint+("    ·    + Build" if editable() else "")
	for i in projects.size():
		var b:Button=projects[i][0]
		var info:Array=projects[i][1]
		var done:=int(host.clan.projects)&(1<<i)!=0
		b.text=info[1]+("   ·   Online" if done else "   ·   %d %s   +   %d data"%[info[3],"part" if info[3]==1 else "parts",info[4]])
		b.disabled=done or not editable() or parts<info[3] or data<info[4]

func fund(key:String) -> void:
	host.save_plan(host.plan.rows,"project",host.plan.sites,-1,key)
