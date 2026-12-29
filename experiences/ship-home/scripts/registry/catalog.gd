# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Shared numerical rules. No display strings, player state or IO.
## Keep the order of each WORK row stable within this save format (receipt slot).

const IDS := [
	"pilot", "research", "chart", "trade", "logistics", "industry", "engineering",
	"space", "ground", "magic", "biology", "rescue", "craft", "settlement", "management"
]
const STEPS := [100, 350, 650, 1000]
const GATES := [80, 180, 340, 540, 760, 1000]
const MAJORS := [0, 0, 0, 1, 2, 3]
const LETTERS := ["F", "E", "D", "C", "B", "A", "S"]
const RANK_JOBS := [
	["travel", "errands", "crew"],
	["commercial_freight", "standard_gear"],
	["special_equipment", "commission", "hire"],
	["business", "heavy_fleet", "expedition"],
	["resettlement", "outpost", "experimental_gear"],
	["station", "infrastructure"],
	["strategic_contract", "original_design", "large_operation"]
]
# Absolute baselines, independent of equipment and previous procedure order.
const BODY := {
	"max_health": [100, 115, 130, 150, 175, 205, 250],
	"max_energy": [100, 110, 120, 135, 150, 170, 195],
	"carry": [10, 12, 14, 17, 20, 24, 30],
	"poise": [100, 108, 116, 126, 138, 152, 170]
}
# Percent of a named task parameter, never ship statistics. See registry48.md.
const FACTORS := {
	"pilot": {"load_limit": 120, "spin_time": 75, "approach_sway": 80, "drift_error": 70},
	"research": {"distortion_threshold": 70, "dim_contrast": 125, "adapt_time": 70, "trace_time": 140},
	"chart": {"bearing_time": 150, "height_error": 65, "shift_threshold": 70, "fork_time": 160},
	"trade": {"price_memory": 150, "grade_error": 70, "flaw_threshold": 70, "volume_error": 65},
	"logistics": {"size_error": 65, "cargo_sway": 75, "tie_threshold": 70, "ramp_balance": 125},
	"industry": {"seam_threshold": 70, "tremor_threshold": 75, "heat_tolerance": 120, "tool_fatigue": 80},
	"engineering": {"grip_error": 70, "rhythm": 65, "hotspot_threshold": 70, "vibration_error": 75},
	"space": {"track_error": 80, "flash_time": 70, "impact_error": 65, "contact_time": 140},
	"ground": {"aim_sway": 80, "recoil_time": 80, "parry_window": 125, "stagger_time": 80},
	"magic": {"reserve": 120, "recovery": 120, "form_drain": 80, "cast_error": 75},
	"biology": {"motion_range": 125, "track_threshold": 70, "bite_threshold": 70, "toxin_load": 80},
	"rescue": {"call_threshold": 70, "hold_strength": 125, "exposure_time": 125, "strain_time": 75},
	"craft": {"dose_error": 70, "aroma_threshold": 70, "surface_threshold": 65, "cut_sway": 75},
	"settlement": {"support_threshold": 75, "sink_threshold": 70, "gravity_time": 75, "thermal_time": 125},
	"management": {"voice_overlap": 75, "task_memory": 150, "lag_threshold": 70, "refocus_time": 70}
}
# [points, major, repeat]. Each key names a completed result, never a menu,
# elapsed interval, distance or number of hits. Admission to lead the first
# five jobs follows their position (0..4). Further jobs are alternative proofs.
# A helper's personal contribution still counts before authority to lead.
const WORK := {
	"pilot": {
		"hard_landing": [5, false, true],
		"precision_dock": [12, false, true],
		"damaged_return": [30, true, true],
		"blind_approach": [35, true, true],
		"fleet_recovery": [45, true, true],
		"port_arrival": [5, false, true]
	},
	"research": {
		"island_discovery": [15, false, true],
		"anomaly_verified": [20, false, true],
		"ruin_study": [35, true, true],
		"field_report": [35, true, true],
		"local_law": [45, true, true],
		"oral_history": [20, false, true],
		"study_replicated": [30, true, true]
	},
	"chart": {
		"surface_survey": [10, false, true],
		"level_survey": [16, false, true],
		"return_route": [28, true, true],
		"group_guided": [34, true, true],
		"passage_published": [42, true, true],
		"passage_revised": [32, true, true]
	},
	"trade": {
		"market_supply": [12, false, true],
		"batch_verified": [16, false, true],
		"outlet_opened": [32, true, true],
		"shortage_relieved": [38, true, true],
		"exchange_restored": [44, true, true]
	},
	"logistics": {
		"lab_delivery": [8, false, true],
		"transfer_kept": [16, false, true],
		"special_cargo": [28, true, true],
		"transfer_rerouted": [36, true, true],
		"line_restored": [45, true, true],
		"line_opened": [45, true, true],
		"freight_delivered": [10, false, true],
		"passengers_arrived": [12, false, true]
	},
	"industry": {
		"vein_assayed": [12, false, true],
		"ore_sorted": [15, false, true],
		"order_milled": [28, true, true],
		"shaft_secured": [35, true, true],
		"plant_restarted": [42, true, true]
	},
	"engineering": {
		"fault_traced": [12, false, true],
		"dock_drive": [7, false, true],
		"load_repair": [30, true, true],
		"plant_commissioned": [38, true, true],
		"grid_restored": [45, true, true]
	},
	"space": {
		"ship_screened": [12, false, true],
		"threat_intercepted": [18, false, true],
		"convoy_protected": [30, true, true],
		"crew_returned": [36, true, true],
		"corridor_secured": [45, true, true]
	},
	"ground": {
		"field_combo": [10, false, true],
		"air_defence": [18, false, true],
		"party_guarded": [30, true, true],
		"retreat_covered": [36, true, true],
		"expedition_protected": [44, true, true],
		"range_qualification": [10, false, false]
	},
	"magic": {
		"form_controlled": [10, false, true],
		"spell_combined": [18, false, true],
		"hazard_dispersed": [30, true, true],
		"ward_held": [36, true, true],
		"flow_balanced": [44, true, true],
		"wand_practice": [10, false, false]
	},
	"biology": {
		"catch_recorded": [10, false, true],
		"species_identified": [25, false, true],
		"stock_survived": [32, true, true],
		"spawning_restored": [38, true, true],
		"habitat_revived": [45, true, true],
		"nursery_restored": [40, true, true]
	},
	"rescue": {
		"distress_located": [12, false, true],
		"aid_delivered": [16, false, true],
		"casualty_stabilized": [30, true, true],
		"evacuation_finished": [36, true, true],
		"search_party_home": [45, true, true]
	},
	"craft": {
		"part_finished": [10, false, true],
		"meal_fulfilled": [16, false, true],
		"ration_prepared": [30, true, true],
		"workshop_supplied": [36, true, true],
		"kitchen_reopened": [45, true, true],
		"tool_rebuilt": [32, true, true],
		"batch_certified": [40, true, true]
	},
	"settlement": {
		"site_surveyed": [12, false, true],
		"camp_supplied": [18, false, true],
		"landing_lit": [30, true, true],
		"outpost_connected": [36, true, true],
		"utilities_restored": [45, true, true],
		"camp_rebuilt": [36, true, true]
	},
	"management": {
		"shift_finished": [12, false, true],
		"crew_assigned": [18, false, true],
		"shifts_balanced": [30, true, true],
		"sites_supplied": [36, true, true],
		"enterprise_recovered": [45, true, true]
	}
}
# Additional routes to the same qualifications are open in an established world.
const ALTERNATIVES := {
	"port_arrival": 0, "oral_history": 0, "study_replicated": 2, "passage_revised": 3,
	"line_opened": 4, "freight_delivered": 0, "passengers_arrived": 1,
	"range_qualification": 0, "wand_practice": 0, "nursery_restored": 3,
	"tool_rebuilt": 2, "batch_certified": 4, "camp_rebuilt": 3
}
const TRUST := {
	"declined": 0, "cancelled": 0, "interrupted": 0,
	"failed": -1, "abandoned": -3, "completed": 1
}
const TRUST_LIMIT := 6
const MAGIC := "magic"
const DELIVERY := "freight_delivered"
const VOYAGE := "port_arrival"
const MIXED := 3

static func rules() -> Dictionary:
	var data := {
		"ids": IDS, "steps": STEPS, "gates": GATES, "majors": MAJORS,
		"effects": {}, "factors": FACTORS, "evidence": {}, "trials": {}, "mixed": MIXED,
		"jobs": {}, "responsibility": {}, "ranks": LETTERS, "rank_jobs": RANK_JOBS, "body": BODY,
		"magic": MAGIC, "delivery": DELIVERY, "voyage": VOYAGE,
		"trust": TRUST, "trust_limit": TRUST_LIMIT
	}
	for id: String in IDS:
		var work: Dictionary = WORK[id]
		data.effects[id] = FACTORS[id].keys()
		data.trials[id] = work.keys()
		data.jobs[id] = work.keys().slice(0, STEPS.size() + 1)
		for key: String in work:
			var spec: Array = work[key]
			data.responsibility[key] = ALTERNATIVES.get(key, data.jobs[id].find(key))
			data.evidence[key] = {
				"career": id, "points": spec[0], "major": spec[1], "repeat": spec[2]
			}
	return data.duplicate(true)

static func level(points: int) -> int:
	var result := 0
	for threshold: int in STEPS:
		if points >= threshold:
			result += 1
	return result

static func body(applied: int) -> Dictionary:
	var result := {}
	for id: String in BODY:
		result[id] = BODY[id][applied]
	return result

static func gate_score(points: Dictionary) -> int:
	var best: Array = points.values()
	best.append_array([0, 0, 0])
	best.sort()
	var total: int = best[-1] + best[-2] + best[-3]
	return mini(STEPS[-1], maxi(best[-1], total >> 1))
