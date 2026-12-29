# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Datum shared by the stonecutters, machinery and the walker's collision.
## X across the gate, Y up, Z downstream. All dimensions in metres.
const PLACES := {
	"door": Vector3(0,0,7),
	"clue": Vector3(-5.18,0,.82),
	"station": Vector3(5.24,0,-.26),
	"vista": Vector3(0,0,-6.26)
}
const HALF := 8.3
const RAIL := -8.4
const BACK := 11.4
const ARCH := 7.76
const DIAL := Vector3(-6.23,1.46,-2.86)
const STAFF := Vector3(-5.17,1.46,-2.82)
const WHEEL := Vector3(5.85,1.42,-3.88)
const GAUGE_BASE := Vector3(-6.01,0,-3.18)
const ENGINE_BASE := Vector3(6.04,0,-4.10)
const PIER := 7.21
const VANE := Vector3(0,6.91,-18.708)
const HEAD := Vector3(0,4.00,-21.14)
# Each crest and receiving pool join the same continuous stream.
const LIPS := [Vector2(-18.78,4.), Vector2(-15.72,2.46), Vector2(-12.66,.92)]
const DROP := 1.54
const THROW := 1.10
const TAIL := -8.32
const SPILL := 4.81
