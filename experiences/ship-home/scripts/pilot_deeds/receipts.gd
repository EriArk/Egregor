# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Short-lived input to the personal registry. No independent log or rewards.
## Keep the result of the actual task, never a tick, request id or display name.
const Career = preload("../registry/career.gd")
const Ledger = Career.Ledger
const Catalog = Career.Catalog

var _work := {}
var _clients := {}
var _invalid := false
var changes: Array = []


func earn(event: String, identity: String) -> void:
	var source := "local/" + event + "/" + identity
	if event in [Catalog.DELIVERY, Catalog.VOYAGE] or identity.is_empty() or not Ledger.valid_id(source):
		_invalid = true
		return
	_work[source] = event


func has_result(event: String) -> bool:
	return _work.values().has(event)


func close(client: String, serial: int, outcome: String) -> void:
	# One ordered stream per issuer. Identical observations can meet in a batch.
	if not _clients.has(client):
		_clients[client] = {}
	if _clients[client].get(serial, outcome) != outcome:
		_invalid = true
		return
	_clients[client][serial] = outcome


func empty() -> bool:
	return not _invalid and _work.is_empty() and _clients.is_empty()


func _action(owner: String, proofs: Array) -> Dictionary:
	if proofs.size() == 1:
		return {"owner": owner, "kind": "practice", "proof": proofs.front()}
	return {"owner": owner, "kind": "batch", "proofs": proofs}


# Career rejects a whole batch containing even one previously known source.
# Use the SAME ledger rules on a disposable copy to remove only duplicates
# and capped practice. Keep a new major and the replacement for a spent trial.
func _filter(book: Career, proofs: Array, wand: bool) -> Array:
	var rules := Career.rules()
	var scratch := Ledger.new()
	if not scratch.read(book.snapshot(), book.owner, rules):
		_invalid = true
		return []
	var fresh := []
	for proof: Dictionary in proofs:
		var problem := scratch.proof_error(proof, rules, wand)
		if problem.is_empty():
			problem = scratch.record_proof(proof.key, proof.source, rules)
		if problem.is_empty():
			fresh.append(proof)
		elif problem not in ["duplicate", "complete"]:
			_invalid = true
			return []
	return fresh


func _standing(book: Career) -> Career:
	if _clients.is_empty():
		return book
	var draft := Ledger.new()
	if not draft.read(book.snapshot(), book.owner, Career.rules()):
		return null
	for client: String in _clients:
		var serials: Array = _clients[client].keys()
		serials.sort()
		for serial: int in serials:
			var problem := draft.contract(client, serial, _clients[client][serial])
			if problem not in ["", "duplicate"]:
				return null
	var result := Career.new()
	return result if result.restore(draft.snapshot(), book.owner) else null


func publish(pilot, day, book: Career, kit, place: String, funds: Dictionary) -> bool:
	if _invalid or _work.size() > Career.MAX_BATCH or not pilot.active() or not kit \
			or book.owner != pilot.actor or day.has_wand() != kit.has_wand():
		return false
	var candidate := _standing(book)
	if not candidate:
		return false
	var proofs := []
	for source: String in _work:
		proofs.append({"owner": pilot.actor, "key": _work[source], "source": source, "contribution": true})
	var staged := {}
	var delta := []
	if not proofs.is_empty():
		var action := _action(book.owner, proofs)
		var quote := candidate.preview(action, day.has_wand())
		if not quote.ok and quote.reason in ["duplicate", "complete"]:
			proofs = [] if proofs.size() == 1 else _filter(candidate, proofs, day.has_wand())
			if _invalid:
				return false
			if not proofs.is_empty():
				action = _action(book.owner, proofs)
				quote = candidate.preview(action, day.has_wand())
		if not proofs.is_empty():
			if not quote.ok:
				return false
			candidate = pilot._copy_career(quote.next)
			if not candidate:
				return false
			delta = quote.changes
			if pilot.link:
				staged = pilot.link.stage(day, candidate, action)
				if staged.is_empty():
					return false
	# Profile is the only writer, and owns ACK, cancel and rollback.
	if not pilot._publish(day, candidate, kit, place, funds, staged):
		return false
	changes = delta
	return true
