# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same modular head, eyes, hair and fitted separates as the pilot.
## These are stage costumes. Nothing here can be equipped or awarded.
const KITS := {
	"watch":["racing-suit","racing-boots"],
	"flight":["rose-racing-suit","racing-boots"],
	"field":["racing-jacket","denim-breeches","racing-boots"],
	"staff":["polo-short-sleeve","denim-breeches","canvas-shoes"],
	"casual":["everyday-tee","denim-breeches-womens","canvas-shoes"],
	"deck":["everyday-tee","denim-breeches","canvas-shoes"],
	"sport":["polo-short-sleeve","golf-shorts","canvas-shoes"],
}
const HATS := {"court":"golf-cap","range":"golf-visor","ladle":"golf-cap"}
# Hair, eye cut, skin, hair dye, iris, clothing, fabric, trim, kit, expression,
# size and tempo. A returning observer recognises the same shift at a distance.
const PEOPLE := {
	"portal":    ["swept","determined-base","ba8764","302a2d","779486","watch","bb532f","ffd68b","radio","happy",1.02,.95],
	"reception": ["buns","calm-feminine","d9ab86","64888c","98602d","staff","437778","e8bf6d","reader","happy",.97,1.08],
	"clinic":    ["bob","innocent-feminine","614132","e9dcd0","bb8b47","flight","e5ede4","47a598","medic","relieved",1.,.92],
	"dorm":      ["crop","sleepy-base","f0c4a5","a35a69","547d9a","deck","deac61","85494c","satchel","tired",.95,.86],
	"cafe":      ["waves","sly-feminine","8c5e43","302a2d","9794ae","casual","ce6870","f7cb99","scarf","cat_smug",.98,1.06],
	"archive":   ["swept","calm-base","8c5e43","e9dcd0","98602d","staff","956042","bcd0ad","reader","skeptical",1.01,.82],
	"academy":   ["braid","determined-feminine","f0c4a5","62402c","547d9a","flight","32888a","ffdd8b","rank","proud",1.03,.98],
	"court":     ["crop","rogue-base","614132","d1ab68","779486","sport","cc7337","ffdb84","whistle","happy",1.,1.16],
	"lab":       ["bob","innocent-base","f7d8bf","975743","779486","field","659374","b2eff5","lens","curious",.96,1.1],
	"smith":     ["crop","determined-base","ba8764","e9dcd0","6b6269","field","824636","d58454","tools","focused",1.035,.88],
	"range":     ["ponytail","sly-base","d9ab86","302a2d","bb8b47","watch","44586f","e8a55d","lens","focused",1.02,.94],
	"ring":      ["buns","rogue-feminine","8c5e43","a35a69","547d9a","sport","9a414e","f1ce9b","scarf","proud",.98,1.13],
	"yard":      ["swept","rogue-base","614132","62402c","bb8b47","watch","256e68","f5ae42","tools","proud",1.04,.90],
	"quay":      ["ponytail","calm-feminine","f7d8bf","d1ab68","6b6269","field","475880","f7c071","radio","focused",1.,1.02],
	"council":   ["waves","determined-feminine","ba8764","e9dcd0","779486","staff","823e57","e9bd65","rank","skeptical",1.015,.85],
	"magic":     ["braid","sly-feminine","d9ab86","64888c","9794ae","casual","625787","b6dbdd","pendant","cat_smug",.97,.89],
	"watch":     ["ponytail","rogue-feminine","f0c4a5","975743","779486","flight","d68a42","8addd2","radio","happy",.98,1.09],
	"ladle":     ["buns","sleepy-feminine","ba8764","62402c","98602d","staff","a53d35","f3dcbd","apron","happy",.96,1.07],
	"folio":     ["bob","calm-base","614132","64888c","98602d","deck","428785","f1cd81","reader","focused",.97,.97],
	"kite":      ["braid","innocent-feminine","f7d8bf","975743","547d9a","casual","e2a447","428688","scarf","happy",.95,1.15],
	"rivet":     ["crop","determined-feminine","d9ab86","62402c","bb8b47","field","476764","ec9657","tools","proud",.99,1.05],
	"chalk":     ["waves","innocent-base","f0c4a5","d1ab68","6b6269","staff","a97155","eacc8f","satchel","curious",1.,.92],
	"reed":      ["bob","sleepy-feminine","8c5e43","d1ab68","9794ae","casual","9789bd","f3ccaa","pendant","worried",.96,.95],
	"cinder":    ["swept","sly-base","f7d8bf","a35a69","779486","deck","b96149","a6ddd3","satchel","curious",1.01,1.12],
}

static func look(id: String) -> Dictionary:
	var row: Array = PEOPLE[id]
	var hat: String = HATS.get(id,"")
	var clothes: Array = KITS[row[5]].duplicate()
	var hair: String = "hair-"+row[0]
	if not hat.is_empty():
		clothes.append(hat)
		hair += "-"+hat
	return {"hair":row[0], "hair_mesh":hair, "hat":hat, "eyes":row[1], "skin":Color(row[2]), "dye":Color(row[3]),
			"iris":Color(row[4]), "clothes":clothes, "fabric":Color(row[6]),
			"trim":Color(row[7]), "kit":row[8], "expression":row[9], "size":row[10], "tempo":row[11]}
