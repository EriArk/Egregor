# SPDX-License-Identifier: GPL-3.0-or-later
extends "../station_counter.gd"
## One station in the ship computer. Its rows, confirm, back and input
## ownership use the same controller as the other paper counters.
const Press = preload("press.gd")
const E = Press.E
const Career = Press.Receipts.Career
const Plates = preload("plates.gd")
const VOLUME := 25
const STEPS := ["0", "I", "II", "III", "IV"]
enum {INDEX, VOLUMES, NOTES, CHECK, PROOF, READ}
var epoch := 0
var _mode := INDEX
var _session := []
var _press := Press.new()
var _job := 0
var _ids: Array[int] = []
var _offset := 0
var _selected := 0
var _example := ""
var _caption := ""
var _content := ""
var _art := {}


func setup(computer):
	capacity = 5
	super.setup(computer)


func offer() -> void:
	if Press.owner(pc.ship).is_empty():
		return
	pc.add_entry(Press.t("Atlas office"), Press.t("Field notes"),
			Press.t("Turn your field notes into studies and charts. Open a published page to mark its destination."), "atlas-office")
	pc.items.back().merge({"symbol": "chart", "cta": Press.t("Field notes")})


func enter(section := 0) -> void:
	_session = Press.owner(pc.ship)
	if _session.is_empty():
		return
	_mode = INDEX
	_press = Press.new()
	_ids.clear()
	epoch += 1
	pc.memory[pc.ATLAS_OFFICE] = clampi(section, 0, E.COUNT - 1)
	pc.select_page(pc.ATLAS_OFFICE)


func _go(mode: int, index := 0) -> void:
	_mode = mode
	epoch += 1
	pc.index = index
	pc.confirmation.clear()
	pc.refresh()


func _row(label: String, detail: String, tag := "") -> void:
	pc.add_entry(label, detail, "", "atlas-entry")
	pc.items.back().tag = tag


func _valid() -> bool:
	return not _session.is_empty() and Press.owner(pc.ship) == _session


func populate() -> void:
	if not _valid():
		_row(Press.t("Atlas office"), Press.t("Reopen the field notes."))
		return
	var book = pc.ship.store.frontier
	match _mode:
		INDEX:
			for job in E.COUNT:
				var path := Press.path(job)
				var grade := job % 5
				var tag: String = STEPS[grade] if Press.allows(pc.ship.store.pilot.career, job) else Press.t("Requires") + " " + STEPS[grade]
				_row(Press.t(Press.NAMES[job]), Career.career_name(path) + "   ·   " + Career.stage_title(path, grade), tag)
		VOLUMES:
			for i in range(0, _ids.size(), VOLUME):
				var last := mini(i + VOLUME, _ids.size()) - 1
				var remaining := 0
				for k in range(i, last + 1):
					if not book.editions.has(_ids[k], _job):
						remaining += 1
				var tally := "%d / %d" % [remaining, last - i + 1]
				_row(book.address(_ids[i]) + " … " + book.address(_ids[last]), Press.t("Unpublished"), tally)
		NOTES:
			if _ids.is_empty():
				_row(Press.t("No matching records yet"), _example)
			for i in range(_offset, mini(_ids.size(), _offset + VOLUME)):
				var id := _ids[i]
				var old: bool = book.editions.has(id, _job)
				var label := Press.t("Published") if old else Press.t("Field notes")
				if old and _job == E.PASSAGE and book.berths.line(id - id % 6) != id:
					label = Press.t("Archived stop")
				var title := Press.caption(book, id, _job)
				if _job not in [E.RETURN, E.PASSAGE]:
					title = book.address(id) + "   ·   " + title
				_row(title, label, Press.t("Pinned") if book.pin == id else "")
		CHECK:
			var proof: Dictionary = _press.sheet.checks[_press.step()]
			for choice: String in proof.choices:
				_row(choice, book.address(_press.sheet.id))
		PROOF:
			_row(Press.t(Press.NAMES[_job]), book.address(_press.sheet.id), "2 / 2")
		READ:
			for page: Dictionary in _press.sheet.pages:
				_row(page.title, page.subtitle)


func present() -> void:
	var enabled := _valid()
	pc.action.visible = enabled
	pc.action.disabled = false
	if not enabled:
		_mode = INDEX
		_press = Press.new()
		_ids.clear()
	pc.notice.text = _press.message if enabled else Press.t("Reopen the field notes.")
	_art = {}
	_content = ""
	_caption = Press.t("Atlas office")
	if enabled:
		_details()
	arrange_counter()


func _details() -> void:
	var book = pc.ship.store.frontier
	var career = pc.ship.store.pilot.career
	var job: int = pc.index if _mode == INDEX else _job
	var path := Press.path(job)
	var stage: int = career.stage(path)
	var progress := "%d / %d" % [career.score(path), Career.Catalog.STEPS[mini(stage, 3)]]
	pc.atlas_count.text = progress
	_caption = Press.t(Press.NAMES[job])
	match _mode:
		INDEX, VOLUMES, NOTES:
			var allowed := Press.allows(career, job)
			var label := Career.stage_title(path, stage)
			if not allowed and job % 5 > 0:
				var required := job % 5
				label = "%s   %s   ·   %s   ·   %d" % [Press.t("Requires"), STEPS[required],
						Career.stage_title(path, required), Career.Catalog.STEPS[required - 1]]
			_content = "\n\n".join([label, Press.t(Press.NOTES[job]), Press.t(Press.USES[job])])
			pc.action.text = Press.t("Field notes")
			if _mode == NOTES:
				pc.action.visible = not _ids.is_empty()
				if pc.action.visible:
					var id := _ids[_offset + pc.index]
					var old: bool = book.editions.has(id, job)
					pc.action.text = Press.t("Read") if old else Press.t("Edit")
					pc.action.disabled = not old and not allowed
					var info := Press.t("Published") if old else Career.event_name(Press.event(book, job, id))
					pc.notice.text = book.address(id) + "   ·   " + info
		CHECK:
			var proof: Dictionary = _press.sheet.checks[_press.step()]
			_caption = Press.t("Field notes") + "   " + str(_press.step() + 1) + " / 2"
			_content = proof.prompt + "\n\n" + "\n".join(proof.lines)
			pc.action.text = Press.t("Check")
		PROOF:
			_caption = Press.t("Proof")
			var chosen := []
			for check: Dictionary in _press.sheet.checks:
				chosen.append(check.choices[check.slot])
			_content = "\n".join(chosen) + "\n\n" + Press.t(Press.USES[job]) + "\n\n" + Press.t("One edition per address and section.")
			pc.action.text = Press.t("Publish")
		READ:
			var page: Dictionary = _press.sheet.pages[pc.index]
			_art = page.art
			_content = "\n".join(page.lines)
			pc.action.text = Press.t("Pin %s") % book.address(page.target)


func activate() -> void:
	if not _valid():
		pc.close()
		return
	var book = pc.ship.store.frontier
	match _mode:
		INDEX:
			_job = pc.index
			_offset = 0
			_ids = Press.addresses(book, _job)
			_example = Press.example(book, _job) if _ids.is_empty() else ""
			_go(VOLUMES if _ids.size() > VOLUME else NOTES)
		VOLUMES:
			_offset = pc.index * VOLUME
			_go(NOTES)
		NOTES:
			if _ids.is_empty():
				return
			_selected = pc.index
			if _press.open(pc.ship, _ids[_offset + _selected], _job):
				_go(READ if _press.published else CHECK)
			else:
				_go(INDEX, _job)
		CHECK:
			if _press.answer(pc.ship, pc.index):
				_go(PROOF if _press.step() == 2 else CHECK)
			else:
				present()
		PROOF:
			if _press.issue(pc.ship):
				_go(READ)
			else:
				present()
		READ:
			_press.pin(pc.ship, pc.index)
			present()


func back() -> void:
	if not _valid():
		pc.close()
		return
	if _mode == INDEX:
		pc.select_page(pc.REPORTS)
	elif _mode == VOLUMES or (_mode == NOTES and _ids.size() <= VOLUME):
		_go(INDEX, _job)
	elif _mode == NOTES:
		_go(VOLUMES, floori(float(_offset) / VOLUME))
	elif _press.undo():
		_go(CHECK)
	else:
		_press = Press.new()
		_go(NOTES, _selected)


func _draw() -> void:
	if not visible or pc.items.is_empty() or pc.instrument != self:
		return
	var label := Press.t("Atlas office")
	if _mode in [CHECK, PROOF, READ]:
		label += "   ·   " + pc.ship.store.frontier.address(_press.sheet.id)
	paper(Press.t("Field notes") if _mode != READ else Press.t("Published"), "chart", label)
	for i in buttons.size():
		if not buttons[i].visible:
			continue
		var row: Dictionary = pc.items[first + i]
		var job := first + i if _mode == INDEX else _job
		var chart := job >= E.COAST
		tile(i, row.name, row.measure, "chart" if chart else "scan", P.BLUE if chart else P.PEACH, OCEAN if chart else HONEY, row.tag)
	heading(_caption, "list")
	var y := 202
	if not _art.is_empty():
		Plates.draw(self, pc.ship.store.frontier, _art)
		y = 334
	P.lines(self, Rect2(780, y, 401, 462 - y), _content, 21, INK)
	divider(467)
	note()
