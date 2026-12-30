# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Each source has its own performance clock. All cues, including alternates,
## have a written end. There is no short automatic loop.
const TITLE := {
	"signallamp": "Signal Lamp", "mirror_light": "The Looking Glass",
	"stair_window": "Window on the Stairs", "breakwater": "Breakwater",
	"kite_line": "Kite Line", "skyward": "Above the Slipway",
	"galley_light": "Light in the Galley", "umbra": "Umbra Sounding",
	"roots": "Glass Roots", "waterwheel": "Water Wheel",
	"particles": "First Light Particles", "outworld": "Outworld",
	"exploration": "Exploration Theme", "eclipse": "Eclipse Legion",
	"pursuit": "Determined Pursuit",
}
const PROGRAMS := {
	"overture": ["signallamp"],
	"mirror": ["mirror_light", "galley_light", "particles", "roots", "stair_window", "umbra"],
	"settling": [],
	"threshold": ["stair_window", "mirror_light", "waterwheel", "galley_light", "particles"],
	"quay": ["breakwater", "waterwheel", "stair_window", "kite_line"],
	"practice": ["kite_line", "waterwheel", "exploration", "breakwater"],
	"yard": ["umbra", "mirror_light", "breakwater"],
	"lift": ["skyward"],
	"cabin": ["galley_light", "particles", "mirror_light", "stair_window", "roots"],
	"port": ["breakwater", "exploration", "mirror_light", "stair_window"],
	"orbit": ["umbra", "exploration", "outworld", "particles"],
	"cruise": ["outworld", "umbra", "exploration", "particles"],
	"approach": ["waterwheel", "breakwater", "mirror_light"],
	"tension": ["eclipse", "pursuit"],
	"grove": ["waterwheel", "mirror_light", "stair_window", "particles"],
	"wild": ["roots", "umbra", "exploration"],
	"craft": ["mirror_light", "exploration", "kite_line"],
	"line": ["breakwater", "kite_line", "exploration"],
	"glasshouse": ["roots", "waterwheel", "galley_light"],
	"settler": ["kite_line", "breakwater", "outworld"],
	"copper": ["roots", "mirror_light", "particles"],
	"copper_flow": ["waterwheel", "exploration", "kite_line"],
	"rift": ["pursuit", "eclipse"],
	"alert": ["pursuit", "eclipse"],
}
# Correct the five earlier CC0 masters (-19 LUFS) against the new pieces.
# The actual bus sliders always apply after this gain.
const GAIN := {
	"signallamp": .57, "skyward": .51, "mirror_light": .37, "stair_window": .42,
	"galley_light": .42, "breakwater": .41, "kite_line": .39,
	"roots": .38, "waterwheel": .4, "umbra": .43,
	"particles": .32, "exploration": .325, "outworld": .34, "pursuit": .33, "eclipse": .345,
}
const HUSH := {"mirror":24., "cabin":26., "cruise":31., "orbit":19., "threshold":14.,
	"quay":12., "yard":10., "practice":9., "alert":1., "rift":1., "tension":2.}
const EVENTS := ["lift", "overture", "settling"]
const THREAT := ["tension","alert","rift"]
const CAMPUS := ["threshold","quay","practice","yard"]
const SHIP := ["approach","orbit","cruise","cabin","settler"]
const CUES := {"eclipse":14.35, "pursuit":.22, "outworld":1.1}

static func delay(before: String, zone: String) -> float:
	if before.is_empty() or zone in EVENTS or before in EVENTS or zone=="mirror" or before=="mirror": return 0.
	if zone in ["alert","rift"]: return 0.
	if zone=="tension": return .28
	if before in THREAT: return 5.
	if zone in CAMPUS: return 4.8 if before in CAMPUS else 2.6
	if zone in SHIP: return 3.1
	return 2.7

static func transition(before: String, zone: String) -> float:
	if zone=="settling": return .32
	if zone=="overture" or before=="overture": return .5
	if zone=="lift": return 1.35
	if zone in THREAT: return .9
	if before in THREAT: return 2.85
	if before in CAMPUS and zone in CAMPUS: return 4.8
	return 3.35
