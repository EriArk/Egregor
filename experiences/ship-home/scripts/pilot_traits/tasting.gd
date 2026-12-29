# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Read just the plate still on the worktop. Work.sample validates the cook,
## recipe and complete score exactly as it does before packing a local meal.
const Work = preload("../pilot_deeds/work.gd")
const Traits = preload("effects.gd")
const UI = preload("../activity_paper.gd")
# One set of thresholds. Only the portion receipt awards credit.
const RATION := Work.RATION_SCORE
const BATCH := Work.BATCH_SCORE
const STEP_LOSS := 0.25
const MARGIN := 0.05
const SHIFT_MM := 20.0


static func inspect(g) -> Dictionary:
	if g.step != g.Step.RESULT or not g.local or g.rations:
		return {}
	if not is_instance_valid(g.ship) or g.ship.get("galley") != g:
		return {}
	var book := Traits.current(g.ship)
	if not book or not g.ship.store.pilot.active():
		return {}
	var plate := Work.sample(g.ship, "galley", null)
	if plate.is_empty() or plate.raw <= 0 or plate.ready >= g.Life.CAP:
		return {}
	# The cook's dose, aroma and cutting corrections are already in score.
	# Keep the grade intact, even just below a displayed, rounded threshold.
	var report := {"grade": plate.grade, "trip": not plate.trip.is_empty(), "ready": plate.ready,
			"resolution": book.adjust("trade", "grade_error", MARGIN)}
	var weakest: float = g.score.min()
	var loss := 1.0 - weakest
	if loss >= book.adjust("trade", "flaw_threshold", STEP_LOSS):
		report.step = g.score.find(weakest)
		report.loss = loss / g.score.size()
	if g.counter:
		var shift: float = g.counter.plate_shift_mm()
		if shift >= book.adjust("craft", "surface_threshold", SHIFT_MM):
			report.shift = shift
	return report


static func t(source: String) -> String:
	return UI.t(source, "tasting")


static func _points(value: float) -> String:
	var text := "%.1f" % (100.0 * value)
	return text.replace(".", ",") if UI.Language.current() in ["ru", "es", "pt_BR"] else text


# The sign of the margin is public. Training lets the pilot quantify smaller
# differences without ever moving a goal or changing the actual result.
static func margin(report: Dictionary, goal: float) -> String:
	var delta: float = report.grade - goal
	if delta == 0.0:
		return t("On target")
	if absf(delta) < report.resolution:
		return t("Just above") if delta > 0.0 else t("Just below")
	return ("+" if delta > 0.0 else "−") + _points(absf(delta))


static func lines(report: Dictionary) -> Array:
	if report.is_empty():
		return []
	var trip := t("Expedition ≥%d") if report.trip else t("Expedition ≥%d · no team")
	var batch: String
	if report.ready > 0:
		batch = t("Batch ≥%d · %d stored") % [roundi(BATCH * 100), report.ready]
	else:
		batch = t("Batch ≥%d · need 1 more") % roundi(BATCH * 100)
	var rows := [
		[trip % roundi(RATION * 100), margin(report, RATION), report.trip and report.grade >= RATION],
		[batch, margin(report, BATCH), report.ready > 0 and report.grade >= BATCH]
	]
	if report.has("step"):
		rows.append([t("Loss at step %d") % (report.step + 1), "−" + _points(report.loss), false])
	return rows
