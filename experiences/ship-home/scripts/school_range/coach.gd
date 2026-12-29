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


static func t(text: String) -> String:
	return L.t(text,"school-range")


func reset() -> void:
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


static func _next_gun(kit) -> bool:
	return kit.item(kit.pair()[1]).get("sku","") in Drill.GUN


func _lesson(h, at: String, p: Vector3, drill: Drill, state: Dictionary) -> Array:
	var kit = h.day.pilot.gear
	var course = h.day.pilot.course
	if not drill.owns(kit):
		var sample := Tryout.suggested(h.day,at)
		if not sample.is_empty():
			return ["swap",t("Try %s") % Catalog.card(sample.sku).name]
		if not course.completed("blade"):
			return ["swap",t("Borrow a steel blade")]
		return ["swap",t("Borrow a carbine")]
	var item: Dictionary = kit.current()
	if course.graduated:
		return _practice(h,at,p,drill,item,state)
	var steel: bool = item.sku in Drill.STEEL
	var gun: bool = item.sku in Drill.GUN
	var previous: String = kit.item(kit.pair()[1]).get("sku","")
	var blade_next: bool = previous in Drill.STEEL or (previous.is_empty() and gun and kit.item(kit.quick_id()).sku in Drill.STEEL)
	var gun_next: bool = _next_gun(kit) or (previous.is_empty() and not gun and drill.page == 0)
	if not course.completed("blade"):
		return ["swap",t("Draw a steel blade") if blade_next else t("Hold · Blade on rack 1")]
	if not course.completed("firearm"):
		return ["swap",t("Draw the firearm") if gun_next else t("Hold · Carbine on rack 1")]
	var transition: bool = not course.completed("switch_back")
	if transition and steel and drill.can_return():
		return ["swap", t("Switch back to the gun")]
	if transition and at == "range" and Drill.Contact.at_pivot(p):
		if gun and drill.at_pad() and kit.item(kit.quick_id()).get("sku","") in Drill.STEEL:
			return ["strike", t("Tap · Cut the side pad")]
		if steel and drill.can_cut():
			return ["fire", t("Cut the side pad")]
	if at == "range" and not (course.completed("aim_hit") and course.completed("reload")):
		if not gun:
			return ["swap",t("Draw the firearm") if gun_next else t("Hold · Carbine on rack 1")]
		if not Drill.Contact.at_line(p):
			var goal: Vector3 = Drill.Layout.POINTS.line_near
			for lane: String in Drill.Layout.LANES:
				var line: Vector3 = Drill.Layout.POINTS["line_"+lane]
				if line.distance_squared_to(p) < goal.distance_squared_to(p):
					goal = line
			return ["",_arrow(h,goal)+t("Stand at the firing line")]
		if item.ammo == 0 and item.reserve == 0:
			return ["swap",t("Hold · Change rack")]
		if item.ammo == 0 or (course.completed("aim_hit") and item.ammo < Catalog.profile(item.sku).capacity):
			return ["reload",t("Reload the firearm")]
		if not h.walker.field_aiming:
			return ["aim",t("Hold · Aim at a plate")]
		return ["fire",t("Fire while aiming")]
	if at == "ring":
		if not Drill.on_mat(p) or p.distance_to(Drill.Layout.POINTS.guard) > 1.:
			return ["",_arrow(h,Drill.Layout.POINTS.guard)+t("Stand on the gold line")]
		if transition:
			if steel and drill.can_cut():
				return ["fire", t("Cut the cloth target")]
			if gun:
				if kit.item(kit.quick_id()).get("sku","") in Drill.STEEL:
					return ["strike",t("Tap · Strike the dummy")]
				return ["swap",t("Hold · Carbine on rack 1")]
			return ["swap",t("Draw the firearm") if gun_next else t("Hold · Carbine on rack 1")]
		if not (course.completed("strike") and course.completed("block") \
				and course.completed("evade") and course.completed("parry")):
			if not steel:
				return ["swap",t("Draw a steel blade") if blade_next else t("Hold · Blade on rack 1")]
			if not course.completed("strike"):
				return ["fire",t("Cut the cloth target")]
			if not course.completed("block"):
				return ["aim",t("Hold · Block the swing")]
			if not course.completed("evade"):
				return ["dodge",t("Dodge as the arm sweeps")]
			return ["reload",t("Parry just before contact")]
		if not course.completed("aim_hit") or not course.completed("reload"):
			return ["",_arrow(h,Drill.Layout.POINTS.range)+t("Visit the firing range")]
	elif not (course.completed("strike") and course.completed("parry") and course.completed("switch_back") \
			and course.completed("block") and course.completed("evade")):
		return ["",_arrow(h,Drill.Layout.POINTS.ring)+t("Visit the ring")]
	return []


# Once the licence has been issued, the ring's centre line belongs to
# sparring only. A graduate at the lever must still be able to use it.
func _practice(h, at: String, p: Vector3, drill: Drill, item: Dictionary, state: Dictionary) -> Array:
	if at == "range" and drill.comparison:
		if not Drill.Comparison.at_mark(p):
			return ["", _arrow(h, Drill.Layout.POINTS.line_mid) + Drill.Comparison.t("Middle lane · 18 m")]
		if item.ammo == 0 and item.reserve == 0:
			return ["swap", t("Hold · Change rack")]
		if item.ammo > 0 and state.phase != "charge":
			var kit = h.day.pilot.gear
			return drill.comparison.hint(item, kit.item(kit.pair()[1]).get("sku",""))
	elif not state.quick and state.phase != "charge" and not drill.comparison:
		var step := Work.cue(item,at,p,drill.station())
		if not step.is_empty():
			var near: bool = not step.goal.is_finite()
			if near and not step.cmd.is_empty() and item.ammo == 0 and Catalog.profile(item.sku).capacity > 0:
				if item.reserve == 0:
					return ["swap",t("Hold · Change rack")]
				return ["reload",t("Reload the firearm")]
			return [step.cmd,step.text if near else _arrow(h,step.goal)+step.text]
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
		_offered = ""
		key = ""
		row[1] = t("Step away from the station")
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
