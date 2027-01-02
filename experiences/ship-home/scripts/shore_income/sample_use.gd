# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A field sample needs a confirmed inventory entry before refining.
## It cannot serve as the loose salvage bought by the shipyard.
const Shore = preload("../shore_text.gd")


static func purpose(ship, ore: bool, product: String) -> String:
	var key := "After sync, refine this sample into %s for the fabricator. The yard doesn't buy samples." if ore \
			else "After sync, extract %s dye for the fitting room. The yard doesn't buy samples."
	return Shore.t(ship, key, "foundry") % product


static func hold_note(ship) -> String:
	return Shore.t(ship, "Refine after sync. No yard sale.", "foundry")
