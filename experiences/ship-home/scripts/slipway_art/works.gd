# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Threshold shore coordinates throughout. No flight transform, campaign
## mutation, input polling, ship instance, timer or autonomous lesson event.
const Site = preload("../nearshore/site.gd")
const Channel = preload("../nearshore/channel.gd")
const Bench = preload("bench.gd")
const Loft = preload("loft.gd")
const Cradle = preload("cradle.gd")
const Exchange = preload("exchange.gd")
const Tally = preload("tally.gd")
const STAGES := ["reserved","framed","painted","trial","issued"]
const WALK_IN := Vector3(-33.4,0,57.4)
var _root: Node3D
var _docked: Node3D
var _mill: Loft
var _dock: Cradle
var _market: Exchange
var _frame: Tally
var _plate: Tally
var _serial := ""
var _feedback := 0.
var _time := 0.
var _eye := Vector3.INF
var _reduced := false

func mount(parent: Node3D, art, layer: int) -> Dictionary:
	if not is_instance_valid(parent) or not is_instance_valid(art) or layer <= 0 or is_instance_valid(_root):
		return {}
	var bench := Bench.new(layer)
	_root = bench.root
	_docked = Node3D.new()
	_docked.name = "WayfarerTools"
	_docked.hide()
	_root.add_child(_docked)
	_mill = Loft.new()
	_mill.build(bench)
	_frame = Tally.new()
	_frame.build(bench,_root,false)
	_plate = Tally.new()
	_plate.build(bench,_docked,true)
	_dock = Cradle.new()
	_dock.build(bench,_docked)
	bench.district("Yard")
	_market = Exchange.new()
	_market.build(bench)
	bench.district("Quay")
	parent.add_child(_root)
	_time = 0.
	_feedback = 0.
	_eye = Vector3.INF
	_reduced = false
	progress({},false)
	var yard := Site.at("yard")
	var quay := Site.at("quay")
	var points := {
		"yard":yard, "master":yard-Vector3.RIGHT*1.45, "frame":Tally.FRAME,
		"early_joint":Loft.JOINT, "hoist":Loft.LIFT, "press":Loft.PRESS, "gantry":Site.at("gantry"),
		"deck":Site.at("deck"), "plate":Tally.PLATE, "read_plate":WALK_IN,
		"toe":Site.LAST_FLOOR+Vector3.BACK*(Tally.Hull.BAY_SILL.z+Tally.Hull.BAY_RUN),
		"quay":quay, "dispatcher":quay+Vector3(1.48,0,-.5), "scales":Exchange.HUB,
		"alder":Channel.PIER
	}
	return {"root":_root, "body":bench.body, "hulls":bench.hulls, "points":points}

# The caller chooses the verified, owner-scoped record. Do not infer booking
# from the stable serial: Rust already has one before the first reservation.
static func _local(record: Dictionary) -> bool:
	var origin: Variant = record.get("origin")
	var epoch: Variant = record.get("epoch",Channel.EPOCH)
	return (origin is int or origin is float) and origin == Channel.HOME and epoch is String and epoch == Channel.EPOCH

static func _order(record: Dictionary) -> String:
	var stage: Variant = record.get("stage")
	var serial: Variant = record.get("serial")
	if not _local(record) or not stage is String or stage not in STAGES or not serial is String:
		return ""
	var issued: bool = stage == "issued"
	var owner := "pilot" if issued else "yard"
	var booked: Variant = record.get("booked",true)
	var act: Variant = record.get("issued",issued)
	var holder: Variant = record.get("owner",owner)
	if not booked is bool or not booked or not act is bool or act != issued:
		return ""
	if not holder is String or holder != owner or serial.length() != 15 or not serial.begins_with("WF-"):
		return ""
	for i in range(3,15):
		if serial[i] not in "0123456789ABCDEF":
			return ""
	return serial

static func _positive(n: Variant) -> bool:
	# Network market stock can include a fractional remainder. At least
	# one whole unit must be present to put a sample out on the stall.
	return (n is int or n is float) and is_finite(n) and n >= 1

static func _arrived(record: Dictionary) -> bool:
	var line: Variant = record.get("alder")
	if not line is Dictionary or not line.get("queue") is Array:
		return false
	for lot: Variant in line.queue:
		if lot is Dictionary and _positive(lot.get("left")):
			return true
	return false

# One physical sample of each available good. A shipment still aboard, an
# offer, a sale or an old delivery receipt cannot refill an empty shelf.
static func _stock(record: Dictionary, stock: Array, arrived: bool) -> Vector3i:
	if not stock.is_empty():
		if stock.size() < 3:
			return Vector3i.ZERO
		return Vector3i(int(_positive(stock[0])),int(_positive(stock[1])),int(_positive(stock[2])))
	var report: Variant = record.get("supply")
	if report is Dictionary and report.get("stores") is Dictionary:
		var shelf: Variant = report.stores.get("port-76")
		if shelf is Dictionary:
			return Vector3i(int(_positive(shelf.get("food"))),int(_positive(shelf.get("components"))),
					int(_positive(shelf.get("medical"))))
	return Vector3i(0,0,int(arrived))

func progress(record: Dictionary, parked: bool, stock: Array = []) -> void:
	if not is_instance_valid(_root):
		return
	var serial := _order(record)
	var stage: String = record.stage if not serial.is_empty() else ""
	# A successful active read can advance the order in the same frame.
	# Its answer should survive that commit, but never a new ship or player.
	if parked != _docked.visible or _serial != serial:
		_feedback = 0.
	_serial = serial
	_docked.visible = parked
	_frame.stamp(serial,stage == "issued")
	_plate.face.visible = parked and not serial.is_empty()
	_plate.stamp(serial if _plate.face.visible else "",stage == "issued")
	_dock.configure(stage,_positive(record.get("wear")))
	_mill.material(record.get("material") if stage == "reserved" else null)
	var local := _local(record)
	var batch: Variant = record.get("production")
	var supply: Variant = record.get("supply")
	var run: bool = local and batch is Dictionary and batch.get("dest") == Channel.HOME and _positive(batch.get("due"))
	var ready: bool = local and supply is Dictionary and supply.get("yard") is Dictionary and supply.yard.get("state") == "ready"
	_mill.production(run,ready,local and _positive(record.get("reserve")))
	var arrived := local and _arrived(record)
	var available := _stock(record if local else {},stock,arrived)
	_market.display(available,arrived)
	_pose()

# The boarding lift can query Brin without looking back towards the crane.
# A stale display or a different stamp is never proof of a matching order.
func gangway_order() -> String:
	if _serial.is_empty() or not is_instance_valid(_root) or not _docked.visible:
		return ""
	for stamp: Tally in [_plate, _frame]:
		if not is_instance_valid(stamp.number) or not stamp.number.is_visible_in_tree() or stamp.number.text != _serial:
			return ""
	return _serial

func legible(target: String, feet: Vector3, forward := Vector3.ZERO) -> bool:
	if not is_instance_valid(_root) or not _docked.visible or _serial.is_empty() or target not in ["frame","plate"]:
		return false
	var stamp := _frame if target == "frame" else _plate
	return stamp.read(feet,forward) == _serial

func identify(target: String, feet: Vector3, forward := Vector3.ZERO) -> String:
	if not legible(target,feet,forward):
		return ""
	_feedback = 1.
	_respond()
	return _serial

func _respond() -> void:
	_frame.respond(_feedback,_reduced)
	_plate.respond(_feedback,_reduced)

func _pose() -> void:
	var t := 0. if _reduced else _time
	_mill.pose(t)
	_market.pose(t,_eye.distance_squared_to(Exchange.HUB) < 28.*28.)
	_dock.pose(t,_eye.distance_squared_to(Cradle.BELT) < 56.*56.,0. if _reduced else _feedback)
	_respond()

func running() -> bool:
	return _mill and _mill.pressing and not _reduced

func seconds() -> float:
	return _time

func tick(dt: float, observer: Vector3, reduced: bool) -> void:
	if not is_instance_valid(_root) or not observer.is_finite() or not is_finite(dt):
		return
	var delta := maxf(0.,dt)
	var far := observer.distance_squared_to(Cradle.BELT) > 87.*87.
	var moved := reduced != _reduced or (far != (_eye.distance_squared_to(Cradle.BELT) > 87.*87.))
	var reading := _feedback > 0.
	_feedback = maxf(0.,_feedback-delta)
	if not reduced and not far:
		_time += delta
	# With reduced motion the physical phase and proximity lights still
	# update. Distant birds' eye views need no per-frame mechanical work.
	if not reading and not moved and (far or (reduced and observer == _eye)):
		return
	_eye = observer
	_reduced = reduced
	_pose()

func unmount() -> void:
	if is_instance_valid(_root):
		if _root.is_inside_tree():
			_root.hide()
			_root.get_parent().remove_child(_root)
		_root.free()
	_root = null
	_docked = null
	_frame = null
	_plate = null
	_market = null
	_mill = null
	_dock = null
	_serial = ""
