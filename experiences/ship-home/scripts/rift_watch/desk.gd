# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shared speech/choices for input. Only the current objective and actual
## pod condition are added to EchoHUD. No second input layer or cursor.
const Orders = preload("orders.gd")
const Rates = preload("../combat_pay/rates.gd")
const Identity = preload("../pilot_deeds/identity.gd")
const FX = preload("../echo_fx.gd")
var _visit := 0


static func _option(id: String, text: String, locked := false) -> Dictionary:
	return {"id": id, "title": text, "disabled": locked}


static func _stamp(r) -> Array:
	return [Identity.local(r.ship), r.site, r.watch.post.get_instance_id(),
			r.watch.serial, r.watch.job, r.watch.returned]


func _say(r, pages: Array, choices: Array, offer := "") -> void:
	_visit += 1
	r.ship.speech.begin("rift_watch", Orders.t("Rift watch"), pages, r.watch.post,
			{"camera": false, "range": 2., "choices": choices,
			"done": _answer.bind(r, _visit, _stamp(r), offer)})


func open(r) -> void:
	var w = r.watch
	if Identity.local(r.ship).is_empty():
		r.ship.notify(Orders.t("Report unavailable · Check your pilot record"))
		return
	if w.returned:
		var events: Array = r.deeds.progress()
		if not r.deeds.objective(w.job, events):
			_say(r, [Orders.t("Team safe · Objective missed · No pay or credit"),
					Orders.t(Orders.BRIEF[w.job])], [_option("report", Orders.t("Stand down"))])
			return
		var pages := [Orders.t("All accounted for. Confirm the report and we’ll log your work, patch you up and recharge your suit.")]
		for id in ["ground", "magic"]:
			var titles := PackedStringArray()
			for event: String in events:
				if event in Orders.Career.Catalog.WORK[id]:
					titles.append(Orders.Career.event_name(event))
			if not titles.is_empty():
				pages.append(Orders.Career.career_name(id) + " · " + " · ".join(titles))
		_say(r, pages, [_option("report", Orders.t("Confirm return") + " · " + Orders.t("+%d cr") % w.reward_due()),
				_option("withdraw", Orders.t("Stand down"))])
	elif w.active():
		_say(r, [Orders.t("Call it off? No pay or credit if we stop here.")],
				[_option("stay", Orders.t("Keep going")), _option("abort", Orders.t("Recall the team"))])
	else:
		var pilot = r.ship.store.pilot
		var choices := [_option(Orders.HELP, Orders.title(Orders.HELP)),
				_option("ground", Orders.Career.career_name("ground"))]
		if Orders.wand(pilot):
			choices.append(_option("magic", Orders.Career.career_name("magic")))
		_say(r, [Orders.t("The scouts are going in for a sample. Cover them at the rift, or lead a specialist run.")], choices)


func _answer(answer: String, r, visit: int, stamp: Array, offer: String) -> void:
	if visit != _visit:
		return
	_visit += 1
	if answer in ["", "stay"] or not is_instance_valid(r) or not r.watch.near(r) or stamp != _stamp(r):
		return
	var w = r.watch
	if w.active():
		if answer == "report" and w.returned:
			w.report(r)
		elif answer == "withdraw" and w.returned:
			_say(r, [Orders.t("Call it off? No pay or credit if we stop here.")],
					[_option("stay", Orders.t("Keep going")), _option("abort", Orders.t("Stand down"))])
		elif answer == "abort":
			w.interrupt(r)
		return
	var p = r.ship.store.pilot
	if answer == "accept" and not offer.is_empty():
		w.start(r, offer)
	elif answer in ["ground", "magic"]:
		var choices := []
		var jobs := Orders.jobs(answer)
		for i in jobs.size():
			var id: String = jobs[i]
			var locked := not Orders.allowed(p, id)
			var prefix := "%d · " % Orders.Career.Catalog.STEPS[i] if locked else ""
			choices.append(_option(id, prefix + Orders.title(id), locked))
		var score := "%s · %d" % [Orders.Career.career_name(answer), p.career.score(answer)]
		_say(r, [score + "   " + Orders.t("The number beside a job is the score you need in this profession.")], choices)
	elif Orders.allowed(p, answer):
		var lines := [Orders.t("Stay with the team. Beat back one wave on the way to the rift, one on the way out. Return here together.")]
		if answer != Orders.HELP:
			lines.append(Orders.t("Land a weapon hit in each wave. Finish off at least one foe with your weapon.") if Orders.track_of(answer) == "ground"
					else Orders.t("Land a wand spell in each wave."))
		lines.append(Orders.t(Orders.BRIEF[answer]))
		lines.append(Orders.t("Blasts in the red circles can hit you and the scouts. No reward if you leave the area, evacuate or miss the objective."))
		var funded: bool = w.funded(r, answer)
		var accept := Rates.t("Watch unavailable for now")
		if funded:
			var rate := Rates.quote(answer)
			accept = Rates.t("Take the watch · %d cr") % rate.base
			if rate.max > rate.base:
				lines[-1] += " " + Rates.t("Bonus +%d cr if all scouts return unhurt.") % (rate.max - rate.base)
		elif Orders.next(p) <= 0:
			accept = Orders.t("No room for another report.")
		_say(r, lines, [_option("accept", accept, not funded), _option("stay", Rates.t("Leave"))], answer)


static func _hint(r) -> String:
	var w = r.watch
	if w.returned:
		return Orders.t("Report at the post")
	if w.danger != 0:
		return Orders.t("Intercept")
	if not w.escorting(r):
		return Orders.t("Stay near the scouts")
	if r.foes.is_empty():
		return Orders.t("Reach the rift") if r.wave == 1 else Orders.t("Bring everyone back")
	return Orders.t(Orders.HINT[w.job])


static func draw(hud, r) -> bool:
	var w = r.watch
	if not is_instance_valid(w.post) or not w.post.visible:
		return false
	if not w.active():
		if r.ship.foot.visible or r.ship.kit.slot in [1, 2]:
			return false
		var distance: float = w.post.global_position.distance_to(r.pilot.global_position)
		if distance > 2. and distance < 18.:
			var point: Vector2 = hud.point_to(w.target() + Vector3.UP * .78, FX.ICE)
			if point.is_finite():
				hud.mark(point, FX.ICE)
				hud.label(point + Vector2.DOWN * 24., Orders.t("Rift watch"), FX.ICE, 15)
		return false
	if r.ship.foot.visible:
		return true
	var centre := Vector2(145., 111.)
	var ready: bool = r.deeds.objective(w.job, r.deeds.progress())
	var hint := "%s%d/2 · %s" % ["✓ " if ready else "", r.wave, _hint(r)]
	hud.label(centre, hint, FX.ICE if ready else FX.GOLD, 15)
	var danger: int = w.danger
	for i in w.scouts.size():
		var scout = w.scouts[i]
		var suit = scout.suit
		var at := centre + Vector2(0., 16. + 13. * i)
		var tone: Color = FX.HOT if danger & (1 << i) else scout.tone
		hud.draw_rect(Rect2(at - Vector2(72,5), Vector2(144,11)), hud.EDGE)
		hud.draw_rect(Rect2(at - Vector2(70,1), Vector2(140. * suit.health / suit.max_health,5)), tone)
		hud.draw_rect(Rect2(at - Vector2(70,4), Vector2(140. * suit.shield / suit.max_shield,2)), FX.ICE)
		var mark: Vector2 = hud.point_to(scout.body.global_position + Vector3.UP * 1.94, tone)
		if mark.is_finite():
			hud.mark(mark, tone)
			if danger & (1 << i):
				hud.label(mark - Vector2.DOWN * 15., Orders.t("Intercept"), FX.HOT, 15)
	var goal: Vector3 = r.global_position + Vector3.UP if r.wave == 1 else w.target()
	var aim: Vector2 = hud.point_to(goal, FX.GOLD)
	if aim.is_finite():
		hud.mark(aim, FX.GOLD)
	return true
