# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A shore encounter. The journal is optional; the live invitation, goods
## and safety checks all come from the same campaign and physical pavilion.
const Receipt := preload("receipt.gd")
const Company := Receipt.Company
const Host := preload("host.gd")
const Evening := preload("evening.gd")
const Words := preload("words.gd")
const KEY := Receipt.KEY
const STOP := "orchard-supper"
const ENTRY := Vector3(.03,0.,1.22)
var cook: Host
var linen: MeshInstance3D
var table: Evening
var _print: Evening.Print
var _pilot := 0
var _park := 0
var _home
var _offer: Dictionary = {}
var _next := ""
var _options: Dictionary = {}


static func t(source: String) -> String:
	return Words.t(source)


func invitation(h) -> Dictionary:
	if not Receipt.owner(h): return {}
	var w = h.flight.avionics.world
	if not Receipt.invited(w): return {}
	if w.record.dinner.is_empty():
		return {"stage":"invite","people":Company.guests(w)}
	var saved: Dictionary = w.record.dinner.duplicate(true)
	saved.stage = "kept"
	return saved


static func _shore(h) -> bool:
	return h.outside and not h.frontier.active and not h.harbour.active and not h.transit_locked \
		and h.flight.mode == h.flight.Mode.BERTH and h.passage_site() == Receipt.SITE


func waypoint(h) -> Vector3:
	if not _shore(h): return Vector3.INF
	var shelter: Node3D = h.flight.orchard_park.first_pavilion
	return shelter.to_global(ENTRY) if is_instance_valid(shelter) else Vector3.INF


func present(h, host: Node3D) -> bool:
	if not is_instance_valid(host) or host != cook or not cook.is_inside_tree() or not _shore(h) \
			or h.riding or h.rover.driving or h.leisure or not Receipt.owner(h):
		return false
	var park = h.flight.orchard_park
	if _park != park.generation or cook.get_parent() != park.first_pavilion \
			or _pilot != h.store.pilot.get_instance_id(): return false
	# Approach through the open doorway. Leave the two benches accessible.
	var p := cook.get_parent_node_3d().to_local(h.walker.global_position)
	return absf(p.y)<.46 and absf(p.x)<.83 and p.z>=-1.41 and p.z<1.58 \
		and (p.z>.77 or p.z<-.69 or absf(p.x)<.245)


func nearby(h) -> bool:
	return is_instance_valid(cook) and cook.is_visible_in_tree() and present(h,cook)


func caption() -> String:
	return t("Talk to Tisa")


func target() -> Vector3:
	return cook.global_position+Vector3.UP*1.05 if is_instance_valid(cook) else Vector3.INF


func tick(h, dt: float) -> void:
	if not _shore(h):
		if _park or _home: clear()
		return
	var shelter: Node3D = h.flight.orchard_park.first_pavilion
	if not is_instance_valid(shelter) or not shelter.is_visible_in_tree() or not Receipt.owner(h):
		if _park or _home: clear()
		return
	var pos: Vector3 = shelter.to_local(h.walker.global_position)
	if _park and (_park != h.flight.orchard_park.generation or not is_instance_valid(cook) \
			or cook.get_parent()!=shelter or _pilot != h.store.pilot.get_instance_id() \
			or pos.length_squared()>46.*46.):
		clear()
	if not _park:
		if pos.length_squared()>40.*40. or not Receipt.invited(h.flight.avionics.world): return
		var world=h.flight.avionics.world
		if world.record.Courier.away(world):return
		if pos.distance_squared_to(Evening.HEAD)<.62*.62: return
		_park = h.flight.orchard_park.generation
		_pilot = h.store.pilot.get_instance_id()
		linen = Host.napkin()
		shelter.add_child(linen)
		cook = Host.new()
		world.cafe_host=weakref(cook)
		shelter.add_child(cook)
		cook.welcome(Company.spec(Company.guests(h.flight.avionics.world)),h.flight.WALK_LAYER)
	var voiced: bool = _home!=null and h.speech.visible and not h.speech.page.full()
	if is_instance_valid(table):
		table.advance(dt,voiced)
	elif pos.length_squared()<21.*21.:
		cook.greet(dt,h.walker.global_position+Vector3.UP*1.15,pos.length_squared()<5.*5.,voiced)


func clear() -> void:
	if _home and is_instance_valid(_home) and _home.speech and is_instance_valid(_home.speech) \
			and _home.speech.visible:
		_home.speech.interrupt()
	_leave()
	if is_instance_valid(cook):
		cook.hide()
		cook.queue_free()
	if is_instance_valid(linen):
		linen.hide()
		linen.queue_free()
	cook = null
	linen = null
	_park = 0
	_pilot = 0


func _leave() -> void:
	if is_instance_valid(_print):
		_print.hide()
		_print.queue_free()
	_print = null
	if is_instance_valid(table): table.leave()
	table = null
	if is_instance_valid(cook): cook.show()
	_offer = {}
	_options = {}
	_next = ""
	_home = null


func _live() -> bool:
	if not is_instance_valid(_home) or not present(_home,cook) or _home.closing: return false
	if is_instance_valid(table): return table.camera_ready()
	return cook.is_visible_in_tree()


func interact(h) -> void:
	if h.speech.visible or not nearby(h) or h._station()!=STOP: return
	_home=h
	h.walker.acknowledge(target())
	if h.flight.avionics.world.record.dinner.is_empty():
		_invite()
	else:
		_say([t("Well? Any luck finding that waiting hall in the photo?")],[
			_choice("photo","Let’s see the photo"), _choice("hint","What’s good here?"),
			_choice("leave","Not yet")])


static func _choice(key: String, line: String) -> Dictionary:
	return {"id":key,"title":t(line)}


func _say(pages: Array, answers: Array=[], then: String="leave", who:=0, view:=-1, cheers:=false) -> void:
	if not _live():
		_leave()
		return
	_next = then
	var at_table := is_instance_valid(table)
	var id := Company.TISA
	var actor: Node3D = cook
	if at_table:
		id = _home.flight.avionics.world.record.dinner.people[who]
		actor = table.frame(who,view,cheers)
	var opts := {"choices":answers,"alive":_live,"done":_reply,"camera":not at_table,
		"range":.0 if at_table else 3.95,"species":Company.kind(id),"mood":"warm"}
	if not _home.speech.begin(id,Company.title(id),pages,actor,opts):
		_leave()


func _list(source: String) -> Array:
	var out := []
	var w = _home.flight.avionics.world
	for sku: String in (Receipt.SERVED if source == "meals" else Receipt.CATCH):
		if Receipt.available(w,source,sku)>0: out.append(sku)
	return out


func _invite() -> void:
	var rows := []
	_options = {}
	for source: String in ["meals","pantry"]:
		var items := _list(source)
		if items.size() == 1:
			rows.append(_ingredient(source,items[0]))
		elif not items.is_empty():
			rows.append(_choice(source,"A dish of mine" if source=="meals" else "Ingredients"))
	if Receipt.available(_home.flight.avionics.world,"house","greens")>0:
		rows.append(_choice("house","I’ll set the table"))
	var pages := [t("There you are! We’ve got one seat left. Will you stay for supper?")]
	if rows.is_empty(): pages.append(t("Even the last basket from the orchard’s spoken for. Come back when you’ve got something to share, will you?"))
	if rows.size()<3: rows.append(_choice("hint","What can I bring?"))
	rows.append(_choice("leave","I’ll come back"))
	_say(pages,rows)


func _ingredient(source: String, sku: String) -> Dictionary:
	var id := source+"/"+sku
	_options[id] = Receipt.quote(_home,cook,source,sku)
	return {"id":id,"title":Words.item(source,sku)}


func _pantry(source: String, offset: int) -> void:
	_options = {}
	var items := _list(source)
	if offset>=items.size():
		_invite()
		return
	var rows := []
	for i in range(offset,mini(items.size(),offset+3)):
		rows.append(_ingredient(source,items[i]))
	if items.size()>offset+3: rows.append(_choice(source+"+","More"))
	else: rows.append(_choice("other","Something else"))
	_say([t("Ooh, what’s cooking in your galley?" if source=="meals" else "Let’s see what you’ve brought me.")],rows)


func _review(shown: Dictionary) -> void:
	if shown.is_empty() or Receipt.quote(_home,cook,shown.source,shown.sku)!=shown:
		_say([t("The table has changed. Let’s have another look.")])
		return
	_offer = shown
	var action: String = {"house":"Four cups. Got it.","meals":"One for the table","pantry":"It’s yours"}[shown.source]
	_say([Words.question(shown)],[_choice("serve",action),_choice("other","Something else")])


func _reply(key: String) -> void:
	if key=="" or not _live():
		_leave()
		return
	if key=="done": key=_next
	if key in _options:
		_review(_options[key])
		return
	match key:
		"meals","pantry","meals+","pantry+": _pantry(key.trim_suffix("+"),3 if key.ends_with("+") else 0)
		"other": _invite()
		"hint":
			_say([t("They’re biting off Pier 03. Bring me a fillet and I’ll grill it. Or pick some fruit in the garden and give the fish the day off."),
				t("Or bring something you’ve made in the galley. I’ve been dying to try your cooking."),
				t("And if you’ve got something hot to share, the field team won’t say no. When they’re on the island, try the stove at their camp.")])
		"house": _review(Receipt.quote(_home,cook,"house","greens"))
		"serve": _serve()
		"first","second","keepsake","found","photo": _evening(key)
		_: _leave()


func _serve() -> void:
	var error := Receipt.share(_home,cook,_offer)
	if error != "":
		_say([t("Couldn’t save supper. Nothing was used." if error=="save" else "The table has changed. Let’s have another look.")])
		return
	var dinner: Dictionary = _home.flight.avionics.world.record.dinner
	var hidden: Array[Node3D] = []
	if Company.LIO in dinner.people:
		var original: Node3D = _home.search_scene.marks.actor()
		if is_instance_valid(original): hidden.append(original)
	if Company.SELLA in dinner.people:
		var sella: Node3D = _home.orchard.objects.get("met")
		if is_instance_valid(sella): hidden.append(sella)
	if Company.FLORIST in dinner.people:
		var florist: Node3D = _home.search.speaker(_home,_home.search.FLORIST)
		if is_instance_valid(florist): hidden.append(florist)
	cook.hide()
	table = Evening.new()
	cook.get_parent_node_3d().add_child(table)
	table.gather(_home,Company.spec(dinner.people),dinner.sku,hidden)
	_say([t("To the four of us!")],[],"first",0,-1,true)


func _evening(key: String) -> void:
	var row: Dictionary = _home.flight.avionics.world.record.dinner
	if row.is_empty():
		_leave()
		return
	match key:
		"first":
			_say([Company.reaction(row.people[0],row.sku,row.source)],[],"second",0,-2)
		"second":
			_say([Company.reaction(row.people[1],row.sku,row.source)],[],"keepsake",1,1)
		"keepsake":
			_say([Company.reaction(row.people[2],row.sku,row.source)],[],"found",2,2)
		"found":
			_say([t("Oh, before I forget! Look what turned up when I lifted the lining in the old café till.")],[],"photo",0,0)
		"photo":
			var pages := [t("That’s Reed out the window, all right. But since when has Pier 03 had a waiting hall?"),
				t("Look at the clock. The blue hand’s forty seconds ahead of the red one. See that empty line between departures?")]
			if is_instance_valid(table): pages.append(t("Here, keep the photo. Just promise me one thing. If you find that hall, save me a seat by the window."))
			_say(pages)
			if _home:
				if is_instance_valid(table): table.show_print(_home.speech)
				else:
					_print = Evening.Print.new()
					_home.speech.add_child(_print)
