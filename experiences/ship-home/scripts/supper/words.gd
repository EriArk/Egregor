# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Lang = preload("../game_language.gd")
const PRINT := "res://assets/supper/concourse.jpg"
const DISH := {"fillet":"Grilled fish","greens":"Orchard salad","game":"Roast game",
	"milk":"Pancakes","bread":"Atoll sourdough"}
const RAW := {"fillet":"Fish fillet","greens":"Fruit and herbs","game":"Game meat","milk":"Milk"}


static func t(source: String) -> String:
	return Lang.t(source,"supper")


static func photo() -> Texture2D:
	if ResourceLoader.exists(PRINT): return load(PRINT) as Texture2D
	return null


static func dish(sku: String) -> String:
	return t(DISH.get(sku,""))


static func item(source: String, sku: String) -> String:
	return t(RAW[sku]) if source == "pantry" else dish(sku)


static func question(line: Dictionary) -> String:
	var portion := item(line.source,line.sku)
	if line.source == "house":
		return t("You put out four cups and I’ll make us a salad. We can spare a basket from the orchard.")
	if line.source == "pantry":
		return t("%s! I know just what to do with that. May I take one helping from your stores?") % portion
	return t("%s! How about we split one portion four ways?") % portion
