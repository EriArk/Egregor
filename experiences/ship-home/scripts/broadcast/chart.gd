# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An orientation diagram, never a tracker. No world positions reach the
## renderer. The only line we draw is the scheduled leg in this clipping.
const Clips = preload("clipping.gd")
const Director = Clips.Director
const R = Director.R
const Line = Director.Line
const Symbols = preload("../bridge_symbols.gd")
const ICONS := {
	"delivery": "cargo", "batch": "modules", "rescue": "life", "assistance": "ship",
	"mission": "assigned", "ferry": "ship", "crew": "friends", "linden": "clock",
	"freight": "cargo", "pump": "fuel", "shortage": "cargo", "unfilled": "clock",
	"shipyard": "station", "workshop": "modules", "settlement": "island",
	"project": "market", "harbour": "ship", "shift": "friends"}


static func route(card: Dictionary, access: Dictionary, now: int) -> Vector2:
	if not is_same(access.get("pilot"), true) or not is_same(access.get("map"), true) \
			or card.scope != "pilot" or "map" not in card.actions or card.channel != "news":
		return Vector2.ZERO
	if card.kind != "ferry" and not (card.kind == "crew" and card.status == "aboard"):
		return Vector2.ZERO
	var sector := Clips.Atlas.sector_id(card.region)
	if sector < 0:
		return Vector2.ZERO
	var contacts: Variant = access.get("contacts")
	if not (contacts is Array or contacts is PackedInt32Array):
		return Vector2.ZERO
	var facts: Dictionary = card.facts
	if not Director.whole(facts.get("line"), 0, Line.ROUTES.size() - 1) or facts.line == Line.LINK:
		return Vector2.ZERO
	var run := Line.service(now, facts.line)
	if card.site != run.origin or facts.get("destination") != run.dest \
			or facts.get("leave") != run.leave or facts.get("arrive") != run.arrive:
		return Vector2.ZERO
	if run.docked != (card.status == "boarding"):
		return Vector2.ZERO
	for id: int in [run.origin, run.dest]:
		if id not in contacts or id not in R.PORT_CONTACT or not Director.valid_site(id):
			return Vector2.ZERO
		var port: Dictionary = R.CONTACTS[id]
		if port.sector != sector or R.moving(port) or port.kind not in ["island", "station"]:
			return Vector2.ZERO
	var offset: Vector3 = R.CONTACTS[run.dest].p - R.CONTACTS[run.origin].p
	return Vector2(offset.x, offset.z).normalized()


static func paint(c: Control, centre: Vector2, radius: float, kind: String,
		direction: Vector2, ink: Color, paper: Color) -> void:
	var edge := maxf(1.5, radius * .045)
	c.draw_circle(centre, radius, Color(ink, .075), true, -1., true)
	c.draw_arc(centre, radius * .98, 0., TAU, 64, Color(ink, .33), edge * .5, true)
	# The split outer ring is shared with the glazed instruments at the helm.
	for side: float in [0., PI]:
		c.draw_arc(centre, radius * .98, side + .44, side + PI - .44, 32, ink, edge, true)
	if direction == Vector2.ZERO:
		Symbols.draw(c, ICONS.get(kind, "radio"), centre, radius * 1.25, ink)
		return
	var start := centre - direction * radius * .59
	var finish := centre + direction * radius * .59
	var normal := direction.orthogonal()
	var delta := direction * radius * .13
	# Hollow origin, arrow towards the solid terminus. No progress marker,
	# interpolated position, unvisited stop or implied continuation.
	c.draw_line(start + delta, finish - delta, ink, edge, true)
	c.draw_circle(start, radius * .13, paper, false, edge, true)
	c.draw_circle(finish, radius * .13, paper, true, -1., true)
	for side: float in [-1., 1.]:
		c.draw_line(centre + delta, centre - delta + normal * radius * .21 * side, paper, edge * 1.35, true)
