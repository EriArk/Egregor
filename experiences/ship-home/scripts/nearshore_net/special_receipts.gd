# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The price belongs to the profession and ordinal. A competing choice
## changes only the effect on that paid receipt, never its debit, key or tick.
const Fund = preload("../keel_book/fund.gd")

static func settle(bank: Fund, actor: String, data: Dictionary, replacements: Array, now: int) -> bool:
	var book := bank.snapshot()
	if book.is_empty() or book.pilot.id != actor or book.at > now or not data.issued:
		return false
	var reg: Dictionary = data.registry
	# Check both sides of a swap, even when the later receipt is outside
	# the server prefix. A rebased send key can be empty, a debit key cannot.
	for edit: Dictionary in replacements:
		var row: Array = edit.row
		var index: int = book.pilot.procedures.find_custom(func(receipt: Dictionary) -> bool:
			return row[1] == receipt.career and row[3] == receipt.rank and row[2] == receipt.effect \
				and receipt.op != "" and row[4] in ["", receipt.op])
		if index < 0:
			return false
		book.pilot.procedures[index]["effect"] = edit.effect
	var applied := 0
	# Pilot.accepted checks a prefix. Local procedures beyond the server's
	# cursors stay in the original order in book, outside that prefix.
	var prefix: Dictionary = book.pilot.duplicate()
	prefix["procedures"] = []
	for receipt: Dictionary in book.pilot.procedures:
		if receipt.career == "":
			applied = receipt.rank
			if applied > reg.applied:
				continue
		else:
			var choices: Array = reg.effects.get(receipt.career, [])
			if receipt.rank > choices.size():
				continue
		prefix.procedures.append(receipt)
	var accepted := Fund.Pilot.accepted(prefix, actor, data, now)
	if accepted.is_empty():
		return false
	for addition: Dictionary in accepted.procedures.slice(prefix.procedures.size()):
		if addition.career != "" or addition.rank > applied:
			book.pilot.procedures.append(addition)
	book.pilot["version"] = accepted.version
	book["at"] = now
	book.erase("check")
	return bank.restore(Fund.Audit.snapshot(book))
