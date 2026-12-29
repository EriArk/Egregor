# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Use the one training ribbon and the existing field reticle. Captions are
## derived from bindings at display time, never stored in a profile.
const Drill = preload("drill.gd")
const Work = preload("service_cues.gd")
const Tryout = preload("tryout.gd")
const Catalog = preload("../armory/catalog.gd")
const L = preload("../game_language.gd")
const TEXT := {
	"save":"Save failed. Try again",
	"borrow":"Borrow a practice set",
	"line":"Stand at the firing line",
	"mat":"Move onto the ring mat",
	"empty":"Empty · Reload",
	"energy":"Let the suit recharge",
	"hot":"Let the weapon cool",
	"full":"Already loaded",
	"no_reserve":"No spare rounds · Visit Rusk",
	"stance":"Stagger the echo first",
	"weak_point":"Aim at the exposed core",
	"blocked":"Clear the muzzle",
	"range":"Check your distance",
	"authority":"Outside shared reach",
	"timing":"Watch the padded arm",
	"angle":"Face the padded arm",
	"loaded":"Reloaded",
	"block":"Blocked",
	"evade":"Evaded",
	"parry":"Parried",
	"armor":"Armour hit",
	"shield":"Shield hit",
	"mark":"Marked",
	"discharge":"Mark spent",
	"hit":"Hit",
	"miss":"Miss · Face the dummy",
	"wide":"Miss · Check your aim",
	"limit":"Wait for the projectile",
	"landing":"Land to reset the series",
	"stagger":"Recovering",
	"reserve":"Empty · Change rack"
}
const BEARING := ["↑","↗","→","↘","↓","↙","←","↖"]
var _message := ""
var _timer := 0.
var _owns_view := false
var _zoom := 68.
var _fov := 68.
var _shoulder := Vector2.ZERO
var _offers := {}
var _offered := ""
var _extra_round := false


static func t(text: String) -> String:
	return L.t(text,"school-range")


func reset() -> void:
	_extra_round = false
	_timer = 0.
	_message = ""
	_offered = ""
	_offers.clear()


func notice(code: String) -> void:
	_message = code if TEXT.has(code) else ""
	_timer = .62 if code in ["hit","armor","shield","loaded","block","parry","evade"] else 1.24


func miss(ranged := false) -> void:
	if _message.is_empty():
		notice("wide" if ranged else "miss")


func impact(r: Dictionary) -> void:
	if r.has("service"): notice("hit")
	elif r.discharged: notice("discharge")
	elif r.mark: notice("mark")
	elif r.shield_loss > 0.: notice("shield")
	elif r.surface == "metal" and r.health_loss < r.power: notice("armor")
	else: notice("hit")


func tick(dt: float) -> void:
	_timer = maxf(0.,_timer-dt)
	if _timer <= 0.:
		_message = ""


func view(h, item: Dictionary, state: Dictionary, aiming: bool, side: float, dt: float) -> void:
	var w = h.walker
	if not _owns_view:
		_shoulder = w.sight.shoulder
		_fov = w.camera.fov
		_zoom = _fov
		_owns_view = true
	w.field_aiming = aiming
	var stats := Catalog.profile(item.sku,item.mods)
	var scale: float = state.move.get("zoom",stats.zoom) if aiming else 1.
	var wanted := rad_to_deg(2.*atan(tan(deg_to_rad(_fov*.5))/maxf(1.,scale)))
	_zoom = lerpf(_zoom,wanted,1.-exp(-dt*16.))
	w.camera.fov = _zoom
	var offset := Vector2(side*.56,.05) if stats.family == "ranged" else Vector2.ZERO
	w.sight.shoulder = w.sight.shoulder.lerp(offset,1.-exp(-dt*18.))
	w.sight.offset_camera(w)


func hide(h) -> void:
	_offers.clear()
	_offered = ""
	if not _owns_view or not is_instance_valid(h) or not is_instance_valid(h.walker):
		return
	_owns_view = false
	var w = h.walker
	# If an SDK tool already took control, preserve its newly chosen shoulder.
	if h.kit.slot not in [1,2,h.kit.WAND]:
		w.sight.shoulder = _shoulder
		w.sight.offset_camera(w)
		w.field_aiming = false
		w.camera.fov = _fov
	elif not w.field_aiming:
		w.camera.fov = _fov
	h.kit.readout.hide()
	h.kit.reticle = false
	h.kit.display_progress = 0
	h.kit.queue_redraw()


func readout(h, item: Dictionary, state: Dictionary, controls) -> void:
	var field = h.kit
	var progress := 0.
	var p := Catalog.profile(item.sku,item.mods)
	var card := Catalog.card(item.sku)
	var text: String = card.name
	if p.capacity > 0:
		text += "   %d/%d" % [item.ammo,p.capacity]
		if item.ammo_source in ["range","reserve"]:
			text += "  +%d" % item.reserve
	if p.heat > 0. and item.heat > .05:
		text += "   %d%%" % ceili(item.heat)
	if state.phase == "reload":
		progress = state.elapsed/maxf(.01,state.move.windup)
		text = t("Reloading")+"  %d%%" % roundi(progress*100.)
	elif state.phase == "charge":
		progress = state.charge
		text += "   %d%%" % roundi(progress*100.)
	elif not _message.is_empty():
		text = t(TEXT[_message])
	elif state.riposte > 0.:
		text = controls.glyph(h.prompts,"fire")+"   "+t("Riposte")
	elif item.hot:
		text = t(TEXT.hot)
	elif p.capacity > 0 and item.ammo == 0:
		text = controls.glyph(h.prompts,"reload")+"   "+t(TEXT.empty)
		if item.reserve == 0 and item.ammo_source != "cell":
			text = t(TEXT.reserve if item.source == "loan" else TEXT.no_reserve)
	elif field.slot == 3 and item.sku == "pulse" and field.hunt.caption and not field.hunt.action and not field.current_warning:
		text = field.hunt.caption
	elif _show_coat(h,item,state,p.family):
		text = _edge_line(h,controls,state,p.family,card.name,text)
	elif p.family == "melee" and state.step > 0:
		text += "  ×%d" % state.step
	elif item.source != "loan" and not h.prompts.touch and state.phase == "idle" and h.echoes.started:
		# PilotTraining deliberately leaves a rift to EchoHUD. Fit one short
		# remapped action alongside the ammunition instead of another panel.
		var alt := "heavy" if p.family == "ranged" else "strike"
		var key: String = controls.glyph(h.prompts,alt)
		var names := _pair(card.controls)
		if not key.is_empty() and names.size() == 2:
			var shortcut := key+"  "+names[1]
			if p.capacity > 0:
				text = text.trim_prefix(card.name).strip_edges()+"   "+shortcut
			else:
				text = controls.glyph(h.prompts,"fire")+"  "+names[0]+"   "+shortcut
	field.readout.text = text
	field.readout.show()
	var percent := clampi(roundi(progress*100.),0,100)
	if not field.reticle or field.display_progress != percent:
		field.reticle = true
		field.display_progress = percent
		field.queue_redraw()


static func _show_coat(h, item: Dictionary, state: Dictionary, family: String) -> bool:
	if state.get("coat_left",0.) <= 0. or state.zone != "field" or item.source == "loan" \
			or item.sku == "hands" or family not in ["melee","ranged"] or h.kit.current_warning:
		return false
	# Only a local rift applies the paid element. A display rack or a
	# remembered second weapon does not supply a quick draw.
	var p = h.day.pilot
	if not h.echoes.started or h.echoes.shared() or h.echoes.on_crown() \
			or not p.course.has_wand() or not p.gear.carries_wand() or p.gear.hand() != item.id:
		return false
	return family == "melee" or p.gear.quick_id() not in ["","hands"]


static func _edge_line(h, controls, state: Dictionary, family: String, weapon: String, text: String) -> String:
	# After a temporary draw the blade is already in hand. Fire continues
	# the series only once Action accepts a buffered light strike.
	var belt := family == "ranged"
	var ready: bool = state.phase == "idle" or (belt and state.move.get("family") == "ranged") \
			or (state.move.get("mode") == "sweep" and state.elapsed >= state.move.buffer_at and state.queued == "")
	var command := "strike" if belt else "fire"
	var key := ""
	if ready and not h.prompts.touch and not controls.held.has(command):
		key = controls.glyph(h.prompts,command)
	var action := weapon
	var count := ""
	if belt:
		action = t("Quick strike") if key else t("Melee")
		count = text.trim_prefix(weapon).strip_edges().replace("   "," ").replace("  "," ")
	elif state.step > 0:
		count = "×%d" % state.step
	var prefix := (count+"  " if count else "") + (key+" " if key else "")
	var effect := t(String(state.coating).capitalize())+" "+t("%d s") % ceili(state.coat_left)
	# FieldKit centres 360 px including a 4 px outline. Keep numbers and
	# the actual binding intact when a translation or a key name is long.
	var label: Label = h.kit.readout
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var line := prefix+action+" · "+effect
	if font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x <= 352.:
		return line
	if key:
		line = prefix+t("Strike")+" · "+effect
		if font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x <= 352.:
			return line
	line = prefix+effect
	if font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x <= 352.:
		return line
	# Do not abbreviate a remapped key into a different physical button.
	return (count+" " if count else "")+effect


static func _arrow(h, goal: Vector3) -> String:
	var w = h.walker
	var d: Vector3 = h.day.grounds().origin.to_global(goal)-w.global_position
	var view: Basis = w.camera.global_basis
	var angle := atan2(d.dot(view.x),d.dot(-view.z.slide(w.up_direction).normalized()))
	return BEARING[posmod(roundi(angle*4./PI),8)]+" "


# A fresh choice or attack after the local result asks for practice.
# Finishing a burst or accepting the dummy's reply is not a new request.
static func _passed(course, at: String) -> bool:
	if course.graduated:
		return true
	if at == "range":
		return course.completed("aim_hit")
	return course.completed("strike") and (course.completed("block") \
			or course.completed("evade") or course.completed("parry"))


func request_round(course, at: String) -> void:
	_extra_round = _passed(course,at)


func _lesson(h, at: String, p: Vector3, drill: Drill, state: Dictionary) -> Array:
	var kit = h.day.pilot.gear
	var course = h.day.pilot.course
	if not drill.owns(kit):
		var sample := Tryout.suggested(h.day,at)
		if not sample.is_empty():
			return ["swap",t("Try %s") % Catalog.card(sample.sku).name]
		var model: String = Drill.RACKS[0][Drill.first_slot(at)]
		if _passed(course,at):
			var ready := Drill.on_mat(p) if at == "ring" else Drill.Contact.at_line(p)
			if not ready:
				return []
			return ["swap",L.t("Free practice","pointer-options")+" · "+Catalog.card(model).name]
		return ["swap",t("Borrow a steel blade") if model in Drill.STEEL else t("Borrow a carbine")]

	var item: Dictionary = kit.current()
	if state.phase == "reload":
		return ["",t("Reloading")]
	if state.phase == "charge":
		return ["",t("Release to attack")]
	if course.graduated:
		return _practice(h,at,p,drill,item,state)
	if _passed(course,at):
		if _extra_round:
			return _practice(h,at,p,drill,item,state)
		if course.chapter_done("arms"):
			return []
		if at == "ring":
			return ["",_arrow(h,Drill.Layout.POINTS.range)+t("Visit the firing range")]
		return ["",_arrow(h,Drill.Layout.POINTS.ring)+t("Visit the ring")]
	# Keep Aim and the dummy available on touch with a qualifying model.
	# A fitting for another weapon (e.g. a bow) offers its own action.
	if item.sku not in (Drill.GUN if at == "range" else Drill.STEEL):
		var slip = h.day.get("tryout")
		if slip and h.day.chosen == at and slip.return_due(h.day.pilot.actor,at) \
				and slip.display(h.day.pilot.actor,"") == item.sku:
			return _practice(h,at,p,drill,item,state)
	if at == "range":
		return _shoot(h,p,item)
	return _ring(h,p,drill,item,state)


static func _swap(kit, blade: bool) -> Array:
	var previous: String = kit.pair()[1]
	if previous.is_empty():
		previous = kit.slots()[2 if kit.current().sku in Drill.GUN else 0]
	var next: String = kit.item(previous).get("sku","")
	if blade:
		return ["swap",t("Draw a steel blade") if next in Drill.STEEL else t("Hold · Blade on rack 1")]
	return ["swap",t("Draw the firearm") if next in Drill.GUN else t("Hold · Carbine on rack 1")]


static func _empty(item: Dictionary) -> Array:
	if item.reserve == 0 and item.ammo_source != "cell":
		return ["swap",t("Hold · Change rack")]
	return ["reload",t("Reload the firearm")]


func _shoot(h, p: Vector3, item: Dictionary) -> Array:
	if item.sku not in Drill.GUN:
		return _swap(h.day.pilot.gear,false)
	if not Drill.Contact.at_line(p):
		var goal: Vector3 = Drill.Layout.POINTS.line_near
		for lane: String in Drill.Layout.LANES:
			var line: Vector3 = Drill.Layout.POINTS["line_"+lane]
			if line.distance_squared_to(p) < goal.distance_squared_to(p):
				goal = line
		return ["",_arrow(h,goal)+t("Stand at the firing line")]
	if item.ammo == 0:
		return _empty(item)
	if not h.walker.field_aiming:
		return ["aim",t("Hold · Aim at a plate")]
	return ["fire",t("Fire while aiming")]


func _ring(h, p: Vector3, drill: Drill, item: Dictionary, state: Dictionary) -> Array:
	var course = h.day.pilot.course
	var kit = h.day.pilot.gear
	var steel: bool = item.sku in Drill.STEEL
	var quick: bool = Catalog.profile(item.sku).family == "ranged" \
			and kit.item(kit.quick_id()).get("sku","") in Drill.STEEL
	if not course.completed("strike") and not steel and not quick:
		return _swap(kit,true)
	if not Drill.at_guard(p):
		return ["",_arrow(h,Drill.Layout.POINTS.guard)+t("Stand on the gold line")]
	if not course.completed("strike"):
		return ["fire",t("Cut the cloth target")] if steel else ["strike",t("Tap · Strike the dummy")]
	# On a return visit there is no moving arm until the player acts.
	# A brief guard starts the wind-up. Holding through contact can block.
	if not drill.awaiting_blow():
		if steel or item.sku in ["shield","bracers"]:
			return ["aim",t("Tap to spar · Hold to block")]
		return ["dodge",t("Dodge to start sparring")]
	return _defence(item,state,not course.completed("aim_hit"))


static func _defence(item: Dictionary, state: Dictionary, parry: bool) -> Array:
	if state.move.get("mode") == "block" or item.sku == "shield":
		return ["aim",t("Hold · Block the swing")]
	# A quick strike will return to its gun before the cuff reaches us.
	if parry and not state.quick and (item.sku in Drill.STEEL or item.sku == "bracers"):
		return ["reload",t("Parry just before contact")]
	return ["dodge",t("Dodge as the arm sweeps")]


# Comparison and service targets keep their own live readings. A practice
# round before graduation never grants access to a graduate's rack.
func _practice(h, at: String, p: Vector3, drill: Drill, item: Dictionary, state: Dictionary) -> Array:
	if state.quick or state.phase == "charge":
		return _free_play(item,state)
	var kit = h.day.pilot.gear
	if at == "range" and drill.comparison:
		if not Drill.Comparison.at_mark(p):
			return ["", _arrow(h, Drill.Layout.POINTS.line_mid) + Drill.Comparison.t("Middle lane · 18 m")]
		if item.ammo == 0:
			return _empty(item)
		return drill.comparison.hint(item, kit.item(kit.pair()[1]).get("sku",""))
	if h.day.pilot.course.graduated and not drill.comparison:
		var step := Work.cue(item,at,p,drill.station())
		if not step.is_empty():
			var near: bool = not step.goal.is_finite()
			if near and not step.cmd.is_empty() and item.ammo == 0 and Catalog.profile(item.sku).capacity > 0:
				return _empty(item)
			return [step.cmd,step.text if near else _arrow(h,step.goal)+step.text]
	var ranged := Catalog.profile(item.sku).family == "ranged"
	if drill.can_return() and not drill.awaiting_blow() and not h.day.pilot.course.completed("switch_back"):
		return ["swap",t("Switch back to the gun")]
	if at == "ring":
		if not Drill.on_mat(p):
			return []
		if drill.awaiting_blow() and Drill.at_guard(p):
			return _defence(item,state,true)
		if ranged:
			return ["strike",t("Tap · Strike the dummy")]
	elif not Drill.Contact.at_line(p):
		return []
	elif not ranged:
		if item.sku in Drill.STEEL and Drill.Contact.at_pivot(p):
			return ["fire",t("Cut the side pad")]
		return _swap(kit,false)
	elif item.ammo == 0 and Catalog.profile(item.sku).capacity > 0:
		return _empty(item)
	elif drill.at_pad() and Drill.Contact.at_pivot(p) and not h.walker.field_aiming \
			and kit.item(kit.quick_id()).get("sku","") in Drill.STEEL:
		return ["strike",t("Tap · Cut the side pad")]
	return _free_play(item,state)


func _free_play(item: Dictionary, state: Dictionary) -> Array:
	if state.quick:
		return ["fire",t("Continue the blade series")]
	if state.phase == "charge":
		return ["",t("Release to attack")]
	if item.ammo == 0 and Catalog.profile(item.sku).capacity > 0:
		return ["reload",t("Reload the firearm")]
	var alt := "heavy" if Catalog.profile(item.sku).family == "ranged" else "strike"
	return ["fire",Catalog.card(item.sku).controls,alt]


static func _pair(text: String) -> PackedStringArray:
	return text.split("・" if "・" in text else " · ",true,1)


# Do not advertise primary fire at a peaceful site. Give touch the same
# single action as the current remapped key or gamepad glyph.
func socket_hint(ribbon, h, controls, draw: bool) -> bool:
	var m = h.island_trail()
	var label: String = Catalog.card("ion").name
	_offered = "swap"
	if not draw:
		if m.complete() or not preload("bridge.gd").permitted(h,m):
			label = L.t("Stow the driver","relic")
		elif h.day.pilot.gear.current().ammo == 0:
			_offered = "reload"
			label = t("Reload the firearm")
		else:
			_offered = "heavy"
			label = L.t("Bridge the glyph  ·  %s","relic") % m.nodes[m.circuit[m.power]].name
	ribbon._hint(controls.glyph(h.prompts,_offered),label,"",true,label)
	return true


func hint(ribbon, h, controls, at: String, p: Vector3, drill: Drill, state: Dictionary) -> bool:
	var row := _lesson(h,at,p,drill,state) if at in ["range","ring"] \
			else _free_play(h.day.pilot.gear.current(),state)
	_offered = ""
	if row.is_empty():
		return false
	_offered = row[0]
	var key: String = controls.glyph(h.prompts,_offered)
	if row.size() == 3:
		var names := _pair(row[1])
		var alt: String = controls.glyph(h.prompts,row[2])
		if names.size() == 2 and not alt.is_empty() and not h.prompts.touch:
			row[1] = names[0]+"   "+alt+"  "+names[1]
	if _offered == "reload" and h.prompts.gamepad and _hindered(h):
		# On the mat this button means parry. Leave the station button
		# to its owner and offer a defence that still works in place.
		_offered = "dodge" if at == "ring" else ""
		key = controls.glyph(h.prompts,_offered)
		row[1] = t("Dodge as the arm sweeps") if at == "ring" else t("Step away from the station")
	ribbon._hint(key,row[1],"",true,row[1])
	return true


static func _hindered(h) -> bool:
	return h._station() != ""


# A finger may stay on Aim while another touches the updated Fire prompt.
# The release is always routed to the action that captured the first press.
func pointer(e: InputEvent, ribbon: Control) -> String:
	var id: int = e.index if e is InputEventScreenTouch else -1
	if not e.is_pressed():
		var key: String = _offers.get(id,"")
		_offers.erase(id)
		return key
	if _offered.is_empty() or not ribbon.is_visible_in_tree() \
			or not ribbon.get_global_rect().has_point(e.position):
		return ""
	# The wheel owns the swap contact through its release, even if the
	# ribbon disappears. Never leave a stale key on a recycled finger ID.
	_offers.erase(id)
	if _offered != "swap":
		_offers[id] = _offered
	return _offered
