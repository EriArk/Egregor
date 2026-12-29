# SPDX-License-Identifier: GPL-3.0-or-later
extends "catalog.gd"
const Identity = preload("../pilot_deeds/identity.gd")
const Receipts = preload("../pilot_deeds/receipts.gd")
const Folio = preload("folio.gd")
var sheet := Folio.new()
var published := false
var message := ""
var _session := []
var _answers: Array[int] = []
var _event := ""


static func owner(h) -> Array:
	var local := Identity.local(h)
	if local.is_empty() or h.outside:
		return []
	var pilot = h.store.pilot
	var book = h.store.frontier
	if not pilot.course.graduated or not pilot.world.captain_duty or pilot.world.captain_duty.get_ref() != pilot \
			or not book or not book.get("editions") is E:
		return []
	return local.slice(2) + [book.get_instance_id(), book.editions.get_instance_id()]


func open(h, id: int, job: int) -> bool:
	_session.clear()
	_answers.clear()
	published = false
	sheet = Folio.new()
	message = ""
	var token := owner(h)
	if token.is_empty():
		return false
	var book = h.store.frontier
	published = book.editions.has(id, job)
	if not published and not allows(h.store.pilot.career, job):
		return false
	if not sheet.prepare(book, id, job):
		return false
	_session = token + [id, job]
	_event = event(book, job, id)
	return true


func step() -> int:
	return _answers.size()


func undo() -> bool:
	if published or _answers.is_empty():
		return false
	message = ""
	_answers.pop_back()
	return true


func _current(h) -> bool:
	return not _session.is_empty() and owner(h) + [sheet.id, sheet.job] == _session


func answer(h, index: int) -> bool:
	if not _current(h) or published or step() >= sheet.checks.size():
		return false
	if sheet.checks[step()].slot != index:
		message = t("Check the field notes and try again.")
		return false
	_answers.append(index)
	message = ""
	return true


func issue(h) -> bool:
	message = t("Reopen the field notes.")
	if not _current(h) or published or step() != 2:
		return false
	var store = h.store
	var book = store.frontier
	var pilot = store.pilot
	var id := sheet.id
	var job := sheet.job
	if not book.available(h):
		message = book.t("Solo flight required")
		return false
	if book.editions.has(id, job) or not allows(pilot.career, job) or event(book, job, id) != _event:
		return false
	var actual := Folio.new()
	if not actual.prepare(book, id, job) or actual.checks != sheet.checks or actual.pages != sheet.pages:
		return false
	for i in actual.checks.size():
		if actual.checks[i].slot != _answers[i]:
			return false

	var prior := int(book.editions.records.get(id, 0))
	var score: int = pilot.career.score(path(job))
	var cache := [store.region_state, store.systems, store.suit, store.meadows, store.territories]
	var out := Receipts.new()
	out.earn(_event, "edition/%d/%d" % [job, id])
	book.editions.records[id] = prior | (1 << job)
	# Profile commits the chart, career and any staged practice together.
	# It also owns cancellation, including an empty delta at the cap.
	if not out.publish(pilot, pilot.course, pilot.career, pilot.gear, pilot.anchor, {}):
		if prior == 0:
			book.editions.records.erase(id)
		else:
			book.editions.records[id] = prior
		_restore(store, cache)
		message = book.t("Save failed. Nothing changed.")
		return false
	published = true
	var delta: int = pilot.career.score(path(job)) - score
	message = t("Published") + ("   ·   +%d" % delta if delta > 0 else "")
	return true


# Pin only the destination actually printed on this page. In particular an
# archived timetable cannot resurrect an old stop or take over a new line.
func pin(h, page: int) -> bool:
	message = t("Reopen the field notes.")
	if not _current(h) or not published or page < 0 or page >= sheet.pages.size():
		return false
	var store = h.store
	var book = store.frontier
	var actual := Folio.new()
	if not book.editions.has(sheet.id, sheet.job) or not actual.prepare(book, sheet.id, sheet.job) or actual.pages != sheet.pages:
		return false
	if not book.available(h):
		message = book.t("Solo flight required")
		return false
	var target: int = actual.pages[page].target
	var cache := [store.region_state, store.systems, store.suit, store.meadows, store.territories]
	if not book.mark(h, target):
		_restore(store, cache)
		message = book.t("Save failed. Nothing changed.")
		return false
	message = t("Pinned") + "   ·   " + book.address(target)
	return true


static func _restore(store, cache: Array) -> void:
	store.region_state = cache[0]
	store.systems = cache[1]
	store.suit = cache[2]
	store.meadows = cache[3]
	store.territories = cache[4]
