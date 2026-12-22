# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const ITEM_ICONS := {
	"inventory":preload("res://market/plaza/assets/market/inventory.png"),
	"star":preload("res://market/plaza/assets/market/star.png"),
	"shield":preload("res://market/plaza/assets/market/shield.png"),
	"shop":preload("res://market/plaza/assets/market/shop.png"),
	"gamepad":preload("res://market/plaza/assets/market/gamepad.png"),
	"map":preload("res://market/plaza/assets/market/map.png")
}

const ART_CATALOGUE = preload("res://market/plaza/assets/market/item-art.json")
const ITEM_ART := {
	"blue-berry":preload("res://market/plaza/assets/market/blue-berry.png"),
	"peach-berry":preload("res://market/plaza/assets/market/peach-berry.png")
}

static func illustration(info: Dictionary) -> Texture2D:
	var collection: Dictionary=ART_CATALOGUE.data.get(str(info.get("game","")),{})
	var key: String=collection.get(str(info.get("title","")),"")
	return ITEM_ART.get(key,ITEM_ICONS.get(info.get("icon"),ITEM_ICONS.inventory))
