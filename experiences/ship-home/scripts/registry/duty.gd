# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A mandate belongs to the local captain on duty, never to a vessel,
## displayed profile, passenger, procedure or another session's wallet.
const Career = preload("career.gd")
const Lang = Career.Names.Language

static func minimum(privilege: String) -> int:
	for i in Career.Catalog.RANK_JOBS.size():
		if privilege in Career.Catalog.RANK_JOBS[i]:
			return i
	return -1

# Keep no cached rank or strong reference. A clinic confirmation swaps the
# active Career, and a peer can take the helm while a folio is open.
static func current(world):
	if not world is Object or not is_instance_valid(world):
		return null
	var slot = world.get("captain_duty")
	if not slot is WeakRef:
		return null
	var p = slot.get_ref()
	if not is_instance_valid(p) or p.world != world or not p.active() or not p.career \
			or p.actor.is_empty() or p.actor != p.career.owner:
		return null
	return p.career

static func rank(world) -> int:
	var book = current(world)
	return book.rank if book and book.rank in range(Career.Catalog.LETTERS.size()) else -1

static func allows(world, privilege: String) -> bool:
	var book = current(world)
	return book != null and minimum(privilege) >= 0 and book.rank >= 0 and book.rank < Career.Catalog.LETTERS.size() and book.permits(privilege)

static func why(world, privilege: String) -> String:
	var needed := minimum(privilege)
	if needed < 0:
		return Career.reason_text("action")
	if allows(world,privilege):
		return ""
	if rank(world) < 0:
		return Lang.t("Finish the Academy course first.","registry")
	return Lang.t("Requires %s","pilot-card") % Career.rank_letter(needed)
