# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An admitted pilot can outlive a failed avatar subscription. Keep the
## original SDK session and the current step. Only a real rig ends the wait.
const L = preload("../game_language.gd")
const ROUTE := "arrival_retry"


static func _t(source: String) -> String:
	return L.t(source,"arrival-look")


static func _live(ship) -> bool:
	return ship.day.pilot != null and ship.day.pilot == ship.store.pilot \
			and ship.day.pilot.profile == ship.profile and not ship.profile.is_empty()


static func missing(ship) -> bool:
	var opening = ship.day.opening
	if not (opening.previewing() or opening.mode == opening.CHUTE) or not _live(ship):
		return false
	return not ship.arrival_identity_resolved or ship.walker.avatar_owner != ship.profile \
			or not is_instance_valid(ship.walker.skeleton)


static func show(ship) -> void:
	if ship.paused or ship.transit_locked or ship.suspended_for_focus or ship.closing:
		return
	ship.walker.walking = false
	ship._pause(true)
	ship.menu.build(ROUTE)


static func _retry(menu, pilot: int) -> void:
	var ship = menu.ship
	if not ship.paused or ship.closing or ship.suspended_for_focus or ship.transit_locked \
			or menu.page != ROUTE or not missing(ship) or ship.day.pilot.get_instance_id() != pilot:
		return
	if ship.avatar_client.retry_avatar(ship.profile):
		_update(menu)


static func _update(menu) -> void:
	var loading: bool = menu.ship.avatar_client.awaiting_avatar()
	var label := _t("Loading character…") if loading else _t("Try again")
	var request: Button = menu.items[0]
	if request.text != label:
		request.text = label
		menu.layout_card.call_deferred()


static func build(menu) -> void:
	var ship = menu.ship
	menu.heading(_t("Character unavailable"))
	if ship.avatar_client.avatar_local:
		var attempt: Button = menu.button("Try again",_retry.bind(menu,ship.day.pilot.get_instance_id()),menu.COLORS[0])
		attempt.text = _t("Try again")
		_update(menu)
	menu.button("Save and quit",ship._quit,menu.COLORS[2]).text = menu.book.words("Save and quit")
	menu.footer(_t("The crossing can wait. Try loading your character again.") if ship.avatar_client.avatar_local \
			else _t("Can’t access the character files. Check your game installation, then restart the game."))


static func poll(menu) -> void:
	var ship = menu.ship
	if ship.closing or ship.suspended_for_focus or ship.transit_locked or not _live(ship):
		return
	if not missing(ship):
		ship._pause(false)
	elif menu.items.size() == 2:
		_update(menu)
