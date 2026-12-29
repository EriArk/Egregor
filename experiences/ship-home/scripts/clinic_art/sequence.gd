# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Absolute-time kinematics, in shore metres. The walker stays on the landing.
## The visual, the shoe plate and the mattress ride the same set of trunnions.
const Site = preload("../nearshore/site.gd")
const Court = preload("../arrival_art/craft.gd")
const SCANNER := Vector3(-2,0,-2)
const ENTRY := Vector3(-3.18,0,1.92)
const PIVOT := Vector3(-3.18,.82,.18)
const WINDOW := Vector3(2.65,0,1.45)
const AXLE := Vector3(4.08,2.09,1.45)
const HINGE := Vector3(-.765,-.16,0)
const RAIL := .68
const HEEL := .728
const RISE := PIVOT.y-HEEL
const WALK := ENTRY.z-PIVOT.z-RAIL
const DOOR := 1.55
const PARK := -1.31
const REST_HEIGHT := 2.048
const DURATION := {"stabilize":3.20, "scan":2.45, "general":9.6, "special":9.6}
const IN_STEP := 1.4
const LIE := 2.76
const CLOSE := 3.53
const OUT := 6.07

static func points() -> Dictionary:
	var low := Site.at("capsules")
	return {"stabilize":Site.at("clinic")+SCANNER, "capsule":low+ENTRY, "cradle":low+PIVOT,
		"window":low+WINDOW, "core":Site.LANDING+Vector3(Court.EYE.x,-2.5,Court.EYE.z)}

static func upper(kind: String) -> bool:
	return kind == "stabilize" or kind == "scan"

static func chair(recline: float) -> Transform3D:
	# Cam lifts the heel clear of the lower rail on the way through 22°.
	var slide := Vector3(0,.138*sin(PI*recline),RAIL*(1.-recline))
	return Transform3D(Basis(Vector3.RIGHT,-PI*.5*recline),PIVOT+slide)

static func lid(closed: float) -> Transform3D:
	var rot := Basis(Vector3.BACK,DOOR*(1.-closed))
	return Transform3D(rot,PIVOT+HINGE-rot*HINGE)

static func _view(eye: Vector3, aim: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(aim-eye,Vector3.UP),eye)

# A sample can be obtained directly after a long frame, or replayed in any
# order for the photographic check. No incremental rotations or scene timers.
static func sample(kind: String, seconds: float, still: bool, scale: Vector3) -> Dictionary:
	var duration: float = DURATION[kind]
	var t := clampf(seconds,0.,duration)
	var f := _upright(t/duration,still) if upper(kind) else _reclining(t,duration,still)
	var model: Transform3D = f.visual
	f.visual = Transform3D(model.basis.scaled_local(scale),model.origin)
	f.progress = t/duration
	f.done = t >= duration
	return f

static func _upright(u: float, still: bool) -> Dictionary:
	var stand := Site.at("clinic")+SCANNER
	var heading := Basis(Vector3.UP,PI*.25)
	var travel := smoothstep(.065,.65,u)
	var settle := smoothstep(.55,.87,u)
	var energy := smoothstep(.035,.23,u)*(1.-smoothstep(.74,.979,u))
	var phase := "read" if u < .6 else ("steady" if u < .88 else "out")
	var drift := 0. if still else energy
	var eye := stand+heading*Vector3(-.44+.33*drift,1.24+.08*drift,2.97-.41*drift)
	return {"visual":Transform3D(heading,stand), "phase":phase, "camera":_view(eye,stand+Vector3.UP*.91),
		"fov":44., "tilt":0., "close":0., "step":0., "plane":lerpf(REST_HEIGHT,.13,travel*(1.-settle)),
		"settle":settle, "energy":energy, "rail":PARK}

static func _reclining(t: float, duration: float, still: bool) -> Dictionary:
	var low := Site.at("capsules")
	var edge := minf(t,duration-t)
	var step := clampf(edge/IN_STEP,0.,1.)
	var tilt := smoothstep(IN_STEP,LIE,edge)
	var shut := smoothstep(LIE,CLOSE,edge)
	var progress := smoothstep(CLOSE,5.10,t)
	var settle := smoothstep(4.96,5.89,t)
	var energy := smoothstep(3.36,3.89,t)*(1.-smoothstep(5.44,OUT,t))
	var rail := lerpf(PARK,.721,progress*(1.-settle))
	var chair_pose := chair(tilt)
	var hero := chair_pose*Transform3D(Basis.IDENTITY,Vector3.DOWN*HEEL)
	# Five alternating footfalls for four strides, played in reverse to leave.
	if step < 1.:
		hero.origin = ENTRY+Vector3(0,RISE*smoothstep(.63,.95,step),-WALK*step)
	hero.origin += low
	var phase := "enter" if edge < IN_STEP else ("lie" if edge < LIE else "close")
	if t >= OUT:
		phase = "open" if edge >= LIE else ("rise" if edge >= IN_STEP else "out")
	elif t >= CLOSE:
		phase = "weave" if t < 5.12 else "steady"
	# See the approach, then look down through the window from the open side.
	# The still shot covers both extremes, including the first pair of steps.
	var p := low+PIVOT
	var drift := 0. if still else smoothstep(.65,3.84,edge)
	var eye := p+Vector3(2.58,1.25,2.61).lerp(Vector3(1.67,1.93,.44),drift)
	var aim := p+Vector3(0,.08,.52).lerp(Vector3(0,-.01,.005),drift)
	return {"visual":hero, "camera":_view(eye,aim), "fov":lerpf(44.,39.,drift), "phase":phase,
		"tilt":tilt, "close":shut, "step":step, "plane":HEEL-rail, "settle":settle,
		"energy":energy, "rail":rail}
