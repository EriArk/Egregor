# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One ephemeral proof or reprint, rebuilt from the same regional plan that
## supplies the flight. The editor never supplies coordinates, XP or a quote.
const Index = preload("catalog.gd")
const E = Index.E
const Reports = preload("reports.gd")
const Relics = preload("relics.gd")
const Charts = preload("charts.gd")
var id: int
var job: int
var pages: Array[Dictionary] = []
var checks: Array[Dictionary] = []


func prepare(book, address: int, section: int) -> bool:
	id = address
	job = section
	pages.clear()
	checks.clear()
	if not E.supports(book, id, job, book.editions.has(id, job)):
		return false
	var plan = book.Plan.new(book.catalogue(), floori(id / 6.0))
	var entry: Dictionary = plan.echoes[id % 6]
	if entry.kind == "relic":
		Relics.describe(self, entry, book.Plan.topology(entry))
	elif job < E.COAST:
		Reports.describe(self, book, entry)
	else:
		Charts.describe(self, book, plan, entry)
	return pages.size() >= 2 and checks.size() == 2


func leaf(title: String, subtitle: String, lines: Array, art := {}, target := -1) -> void:
	pages.append({"title": title, "subtitle": subtitle, "lines": lines, "art": art,
			"target": target if target >= 0 else id})


# Rotate by the address, never by a frame or the language of the answers.
# Equality of the full proof is rechecked on issue. A stale UI cannot attest
# to a different recipe, passage or draft.
func verify(prompt: String, evidence: Array, correct: String, alternatives: Array) -> void:
	var choices := []
	for answer: String in alternatives:
		if answer != correct and answer not in choices:
			choices.append(answer)
	if choices.is_empty():
		return
	var slot := ("%d/%d/%d" % [id, job, checks.size()]).hash() % (choices.size() + 1)
	choices.insert(slot, correct)
	checks.append({"prompt": prompt, "lines": evidence, "choices": choices, "slot": slot})
