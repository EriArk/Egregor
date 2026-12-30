# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A view of the visited port. No timers, withdrawals or saved machine state.
const Director = preload("../region_director.gd")
const Bench = preload("culture_bench.gd")
const RECIPE: Dictionary = Director.Yard.SERVICES.life_sciences

var bench := Bench.new()
var _contact: int
var _port_key: String
var _rotor: Node3D
var _second := -1
var _due := 0
var _duration := 0
var _source := 0
var _stock := Vector3i.ZERO
var _orders := Vector2i.ZERO


func install(berth: int, rotor: Node3D) -> void:
	_contact = Director.R.BERTH_CONTACT[berth]
	_port_key = str(_contact)
	_rotor = rotor
	bench.build(self)
	rest()


func rest() -> void:
	hide()
	_second = -1
	_rotor.hide()


func _empty() -> void:
	_second = -1
	_rotor.hide()
	bench.chamber.hide()
	bench.ticket.hide()
	bench.selector.rotation.y = 0.
	bench.pack(0, 0, Director.LOT)


func sync(world: Director) -> void:
	show()
	if world == null or not world.ports.get(_port_key) is Dictionary:
		_empty()
		return
	var port: Dictionary = world.ports[_port_key]
	if not _valid(world, port):
		_empty()
		return
	# An unloading or pickup can change the warehouse on a paused second.
	var stock := Vector3i(port.stock[0], port.stock[1], port.stock[2])
	# A newly posted order may tag a crate before the dock clock advances.
	# Only rescan the freight book on a change or at the next whole second.
	var orders := Vector2i(world.jobs.size(), world.trade_office.outgoing(_contact, RECIPE.good))
	if _second != world.now or _source != world.get_instance_id() or _stock != stock \
			or _due != port.batch_due or _orders != orders:
		_orders = orders
		_source = world.get_instance_id()
		_second = world.now
		_stock = stock
		_due = port.batch_due
		_dispatch(world, port)
	if _due > 0:
		var left: float = _due - world.now - world.fraction
		bench.fill(1.0 - clampf(left / _duration, 0.0, 1.0))


static func _valid(world: Director, port: Dictionary) -> bool:
	if not port.get("stock") is Array or port.stock.size() != Director.Board.FUEL:
		return false
	for units: Variant in port.stock:
		if not Director.whole(units, 0, Director.MAX_STOCK + Director.LOT):
			return false
	if not Director.whole(port.get("batches"), 0, world.now) \
			or not Director.whole(port.get("batch_due"), 0, world.now + int(RECIPE.cycle)):
		return false
	return port.batch_due == 0 or (port.batch_due > world.now and int(port.batch_due) % 30 == 0 \
			and Director.Yard.has_space(port.stock, Director.MAX_STOCK, RECIPE))


func _dispatch(world: Director, port: Dictionary) -> void:
	# The aft CULTURES carousel is driven by the room clock. Leave its empty
	# plinth in sight until the warehouse actually starts a batch.
	_rotor.visible = _due > 0
	bench.chamber.visible = _due > 0
	bench.selector.rotation.y = PI * (int(port.batches) % 2)
	var stock: int = port.stock[RECIPE.good]
	bench.pack(stock, world.reserved_exports(_contact, RECIPE.good), Director.LOT)

	# A relief team may already have gone home. Only a pending draw can
	# date this batch exactly. Otherwise set the level by time remaining
	# on the standard cycle, including early deadlines on untraced stock.
	var short_cycle := maxi(30, int(RECIPE.cycle) - 30)
	_duration = int(RECIPE.cycle)
	var waiting := false
	var in_use := false
	if world.supply != null:
		for key: String in world.supply.lots:
			var lot: Dictionary = world.supply.lots[key]
			if lot.dest != _contact or not RECIPE.inputs.has(lot.good):
				continue
			var mine: bool = lot.carrier == Director.CAPTAIN
			if mine and lot.left > 0:
				waiting = true
			if _due == 0 or not world.supply.pending(lot):
				continue
			var run: Dictionary = lot.runs.back()
			var duration: int = _due - run.start
			if run.start <= world.now and run.used > 0 and (duration == RECIPE.cycle or duration == short_cycle):
				_duration = duration
				if mine:
					in_use = true
	bench.ticket.visible = waiting or in_use
	bench.ticket.position = Bench.FEED if in_use else Bench.INTAKE
