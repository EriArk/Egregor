# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Personal, unsellable documents and the reserved wardrobe hook are
## represented by the delivery receipts themselves. No second mutable
## inventory or mailbox to get out of sync with the training ledger.
const CLAIM := {"uniform":"uniform_claim","key":"key_claim","pass":"pass_claim"}


static func room(actor: String) -> String:
	if actor.is_empty():
		return ""
	# The door is private to the wearer. Its short public room number
	# cannot be used as an identity by a visitor.
	var suite := ("threshold/dorm/" + actor).sha256_text().left(7).hex_to_int()
	return "A-%03d" % (101 + suite % 48)


static func left(day) -> Array[String]:
	var contents: Array[String] = []
	if not day.completed("allot"):
		return contents
	for id: String in CLAIM:
		if not day.completed(CLAIM[id]):
			contents.append(id)
	return contents


static func receive(day, actor: String, item: String) -> bool:
	var still := left(day)
	if still.is_empty() or (item != "all" and item not in still):
		return false
	for id: String in still:
		if item != "all" and item != id:
			continue
		var receipt: String = CLAIM[id]
		if not day.record(receipt,{"actor":actor,"place":"reception","proof":day.Plan.STEPS[receipt].proof}):
			return false
	if not left(day).is_empty():
		return true
	return day.record("badge",{"actor":actor,"place":"reception","proof":"kit_issued"})
