# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Public vocabulary only. No Director instance or player text in the TV edition.
const L = preload("../game_language.gd")
const WORK := {
	"Fabricating": "The yard is making spares",
	"Testing stay cables": "Stay cables under load",
	"Culturing specimens": "Cultures growing in the lab",
	"Processing field surveys": "Chart room checking survey data",
	"Assaying component lots": "Assay office testing a lot",
	"Calibrating instruments": "Hydrographers tuning instruments"
}


static func t(source: String) -> String:
	return L.t(source, "harbour-news")


static func freight(label: String) -> String:
	return L.t(label, "port-freight")


static func cargo(label: String) -> String:
	var caption := label.capitalize()
	var local := freight(L.t(L.t(L.t(caption, "mission"), "station"), "trade-office"))
	return label.replace("_", " ") if local == caption else local


static func place(label: String) -> String:
	var domain := "pilot-card" if label in ["Threshold Isle", "Nearshore"] else "school-map"
	return L.t(L.t(label, domain), "insets-paper")


static func product(label: String) -> String:
	if label == "Materials lab":
		return t("Materials lab")
	return L.t(L.t(L.t(L.t(label, "quilt-signs"), "working-shift"), "dock"), "mission")


static func goods(label: String) -> String:
	return L.t(label.capitalize(), "mission")


static func work(recipe: Dictionary, fallback: String) -> String:
	var activity: String = recipe.get("activity", "")
	return t(WORK[activity]) if WORK.has(activity) else fallback
