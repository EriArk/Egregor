# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the verified local character in their own live campaign. A profile
## key need not equal the account UUID. Never use a crew name or room host.
static func present(home) -> bool:
	return home is Dictionary or (home is Object and is_instance_valid(home))


static func pilot_of(home):
	if not present(home) or not home.get("store"):
		return null
	return home.store.get("pilot")


static func local(home) -> Array:
	var pilot = pilot_of(home)
	if not pilot or not home is Object or not home.store is Object or not pilot.active() or not home.store.writable \
			or home.profile != pilot.profile or home.store.owner != pilot.profile \
			or pilot.actor != pilot.career.owner or home.crew.bridge.guest or home.flight.remote_helm \
			or pilot.world == null or home.flight.avionics.world != pilot.world:
		return []
	# Object IDs are transient guards, never part of a receipt. A reopened
	# save for the same account is a different session.
	return [pilot.actor, pilot.profile, pilot.get_instance_id(), pilot.world.get_instance_id(),
			home.store.get_instance_id(), home.get_instance_id()]
