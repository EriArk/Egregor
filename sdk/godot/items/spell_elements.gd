# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Stable indices on the wire. A cast can change affinity once at its first
## landing. Only a pure trace may supply a second element, never a third.
enum Kind { FROST, ARC, FIRE, WIND, GROWTH, SHATTER, STEAM, FLURRY, RIME, FLASH, STORM, BRIAR, CINDERS, ASH, POLLEN }
const BASE := ["Frost", "Arc", "Fire", "Wind", "Growth"]
const NAMES := ["Frost", "Arc", "Fire", "Wind", "Growth",
	"Shatter", "Steam", "Flurry", "Rimebloom", "Flash", "Storm", "Live briar", "Cinders", "Ash bed", "Pollen"]
const NOTES := ["Freeze", "Discharge marks", "Thaw frozen foes", "Push away", "Slow in vines",
	"Freeze + discharge", "Interrupt", "Freeze + push", "Freeze in vines", "Interrupt + discharge",
	"Push + discharge", "Mark in vines", "Hot gust", "Thaw + mark", "Spread a slow field"]
const COLORS := [Color("7af4ff"),Color("cfa2ff"),Color("ff9266"),Color("93ffdf"),Color("aff579"),
	Color("96bdff"),Color("dbf8ff"),Color("92e0ff"),Color("79f8c2"),Color("ff86b8"),
	Color("acacff"),Color("e5a3ff"),Color("ffbf64"),Color("ff9189"),Color("f6ed83")]
const PAIRS := [Vector2i(0,1), Vector2i(0,2), Vector2i(0,3), Vector2i(0,4), Vector2i(1,2),
	Vector2i(1,3), Vector2i(1,4), Vector2i(2,3), Vector2i(2,4), Vector2i(3,4)]
const EFFECTS := [
	{"move":&"frost","power":9.,"freeze":1.25},
	{"move":&"arc","power":17.},
	{"move":&"fire","power":14.,"thaw":true},
	{"move":&"wind","power":6.,"push":2.4},
	{"move":&"growth","power":8.,"slow":.30},
	{"move":&"arc","power":13.,"freeze":.65},
	{"move":&"steam","power":10.,"interrupt":1.8},
	{"move":&"frost","power":7.,"freeze":.75,"push":1.65},
	{"move":&"frost","power":6.,"freeze":.8,"slow":.45},
	{"move":&"arc","power":14.,"interrupt":.85},
	{"move":&"arc","power":12.,"push":1.5},
	{"move":&"prism","power":8.,"slow":.55},
	{"move":&"fire","power":12.,"push":1.95},
	{"move":&"prism","power":10.,"thaw":true},
	{"move":&"growth","power":5.,"slow":.50,"push":.75}
]
const LIFE := 200 # Ten seconds, 20 Hz. Enough for a follow-up even when solo.
const CAP := 12
const TOUCH := 1.85
var beds: Array[Dictionary] = []

static func blend(a: int, b: int) -> int:
	if a == b or b < 0 or a >= BASE.size() or b >= BASE.size(): return a
	return BASE.size() + PAIRS.find(Vector2i(mini(a,b),maxi(a,b)))

static func parts(kind: int) -> Vector2i:
	return Vector2i(kind,-1) if kind < BASE.size() else PAIRS[kind-BASE.size()]

static func reach(kind: int) -> float:
	return 3.15 if kind == Kind.POLLEN else TOUCH

func step() -> void:
	for i in range(beds.size()-1,-1,-1):
		beds[i].left -= 1
		if beds[i].left <= 0: beds.remove_at(i)

func _anchor(at: Vector3, floor_at: Callable, clear: Callable) -> Vector3:
	var p: Vector3 = floor_at.call(at)
	if not p.is_finite() or at.y-p.y > 2.25 or at.y-p.y < -.06: return Vector3.INF
	p.y += .09
	return p if at.is_equal_approx(p) or clear.call(at,p) else Vector3.INF

func _nearest(p: Vector3, clear: Callable) -> int:
	var nearest := -1
	var best := INF
	for i in beds.size():
		var old: Vector3 = beds[i].p
		var d := p.distance_squared_to(old)
		if absf(p.y-old.y) < .8 and d < best and contains(beds[i],p-old) and (p.is_equal_approx(old) or clear.call(p,old)):
			nearest = i
			best = d
	return nearest

func preview(kind: int, at: Vector3, floor_at: Callable, clear: Callable) -> int:
	var p := _anchor(at,floor_at,clear)
	if not p.is_finite(): return kind
	var nearest := _nearest(p,clear)
	return blend(kind,beds[nearest].kind) if nearest >= 0 else kind

func settle(kind: int, at: Vector3, floor_at: Callable, clear: Callable, shape := Vector2.ZERO) -> int:
	var p := _anchor(at,floor_at,clear)
	if not p.is_finite(): return kind
	var nearest := _nearest(p,clear)
	if nearest >= 0:
		kind = blend(kind,beds[nearest].kind)
		beds.remove_at(nearest)
	if beds.size() >= CAP: beds.pop_front()
	beds.append({"p":p,"kind":kind,"left":LIFE,"shape":shape})
	return kind

static func axes(bed: Dictionary) -> Vector2:
	var shape: Vector2 = bed.get("shape",Vector2.ZERO)
	var size := reach(bed.kind)
	if shape.x == 0.: return Vector2.ONE*size
	if shape.x < 0.: return Vector2(-shape.x*size/TOUCH,size)
	return Vector2.ONE*(maxf(shape.x,size) if bed.kind == Kind.POLLEN else shape.x)

static func local_offset(bed: Dictionary, offset: Vector2) -> Vector2:
	var shape: Vector2 = bed.get("shape",Vector2.ZERO)
	return offset.rotated(-shape.y)*axes(bed)

static func contains(bed: Dictionary, delta: Vector3) -> bool:
	var shape: Vector2 = bed.get("shape",Vector2.ZERO)
	var pos := Vector2(delta.x,delta.z).rotated(shape.y)/axes(bed)
	return pos.length_squared() <= 1.

## Roots affect locomotion only. No stacked slows, extra damage or player traps.
func stride(p: Vector3) -> float:
	var speed := 1.
	for bed in beds:
		var effect: Dictionary = EFFECTS[bed.kind]
		if not effect.has("slow"): continue
		var delta: Vector3 = p-bed.p
		if delta.y < -.1 or delta.y > 2.: continue
		if contains(bed,delta):
			speed = minf(speed,effect.slow)
	return speed

## Positive displacement is swept in short steps so gusts cannot launch a
## creature through a trunk, off a cliff, or into a different floor.
static func drift(p: Vector3, direction: Vector3, distance: float, floor_at: Callable, clear: Callable) -> Vector3:
	direction.y = 0
	if distance <= 0. or direction.is_zero_approx(): return p
	var count := ceili(distance/.24)
	var step_to := direction.normalized()*(distance/count)
	for i in count:
		var ground: Vector3 = floor_at.call(p+step_to)
		if not ground.is_finite(): break
		var next := ground + Vector3.UP*1.06
		if absf(next.y-p.y) > .45 or not clear.call(p,next): break
		p = next
	return p
