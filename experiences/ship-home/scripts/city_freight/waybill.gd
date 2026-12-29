# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A read model of the existing port, never a second source of inventory.
## Gate order is deliberately different from the RegionDirector catalogue.
const Rules = preload("../keel_book/rules.gd")
const Yard = Rules.Yard
const Production = preload("../keel_book/yard.gd")
const HOME := Rules.HOME
const GOODS := [0,Rules.SAMPLE,Rules.COMPONENT]
var available := Vector3i.ZERO
var gap := Vector3i.ZERO
var source := Vector2i(HOME,HOME)
var second := Vector2i(HOME,HOME)
var tracked := Vector2i.ZERO
var batches := 0
var start := -1
var due := 0
var slots := 0
var ready := false
var casting := false
var active := false
var known := false
var _key := str(HOME)
var _raw := Vector4i.ZERO
var _orders := 0
var _crates := 0

# A job, loading event or local sale may happen between integer world ticks.
# Compare scalar fields, never retain the live stock array or scan jobs per frame.
func changed(world) -> bool:
	if not known:
		return false
	if not world or not world.ports.has(_key):
		return true
	var port: Dictionary = world.ports[_key]
	var stock: Array = port.stock
	return stock.size()<3 or _raw!=Vector4i(stock[0],stock[1],stock[2],port.batch_due) \
		or world.jobs.size()!=_orders or _crates!=(port.food_crates.size() if port.has("food_crates") else 0)

# One observation per world tick. display() is the owner/guest boundary.
# A current batch has already paid for *all* recipe inputs. Its optional
# trace only describes the subset with named suppliers, never extra cases.
func read(world, actor: String) -> void:
	known = false
	active = false
	start = -1
	due = 0
	batches = 0
	available = Vector3i.ZERO
	gap = Vector3i.ZERO
	source = Vector2i(HOME,HOME)
	second = Vector2i(HOME,HOME)
	tracked = Vector2i.ZERO
	ready = false
	casting = false
	slots = 0
	if not world or actor.is_empty() or not world.keel:
		return
	var port: Dictionary = world.ports.get(_key,{})
	var stock: Array = port.get("stock",[])
	if stock.size() < 3 or not port.has_all(["batches","batch_due"]):
		return
	var record: Dictionary = world.keel.display(actor)
	if record.get("origin") != HOME or record.get("batches") != port.batches:
		return
	var held := {}
	for i in GOODS.size():
		var good: int = GOODS[i]
		held[good] = world.reserved_exports(HOME,good)
		available[i] = maxi(0,int(stock[good])-int(held[good]))
		if Yard.INPUTS.has(good):
			gap[i] = world.supply_gap(HOME,good)
	_raw = Vector4i(stock[0],stock[1],stock[2],port.batch_due)
	_orders = world.jobs.size()
	_crates = port.food_crates.size() if port.has("food_crates") else 0
	known = true
	batches = port.batches
	slots = Yard.output_slots(port,world.MAX_STOCK,Yard.SHIPYARD)
	ready = slots > 0 and Yard.ready(stock,Yard.SHIPYARD,held)
	var run: Dictionary = record.get("production",{})
	casting = port.get("melt",{}).get("kind") == "assembling"
	if run.is_empty() or casting or run.get("cast",true) or run.get("dest") != HOME:
		return
	if run.get("due") != port.batch_due or run.start > world.now or run.due <= world.now:
		return
	if run.due - run.start not in [Production.SHIFT,Yard.CYCLE]:
		return
	start = run.start
	due = run.due
	active = true
	for item: Dictionary in run.inputs:
		var lane := GOODS.find(item.good)
		if lane in [0,1] and item.used > 0 and item.dest == HOME:
			if tracked[lane] == 0:
				source[lane] = item.source
			tracked[lane] += int(item.used)
			if tracked[lane] > 1:
				second[lane] = item.source

func units(i: int) -> int:
	if active and i<2:
		return Yard.INPUTS[GOODS[i]]
	return mini(available[i],2)

func phase(time: float) -> float:
	if not active:
		return -1.
	return clampf((time-start)/float(due-start),0.,1.)*30.
