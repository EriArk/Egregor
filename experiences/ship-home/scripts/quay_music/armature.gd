# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## SKU -> excitation, span (ms), dominant body mode (Hz), brightness (Hz),
## moving part delay / fraction of span. These are acoustic dimensions only.
const Take = preload("resonator.gd")
const PROFILE := {
	"sword":       ["edge",    238,  481., 1760., .36],
	"sabre":       ["edge",    308,  539., 2150., .47],
	"rapier":      ["point",   175,  787., 3120., .24],
	"katana":      ["drawn",   287,  652., 2710., .29],
	"greatsword":  ["edge",    393,  258., 1010., .48],
	"hammer":      ["weight",  343,  139.,  585., .53],
	"axe":         ["weight",  280,  255., 1120., .43],
	"twins":       ["pair",    253,  665., 2300., .38],
	"daggers":     ["pair",    158,  870., 2980., .28],
	"gauntlets":   ["cuff",    202,  303., 1195., .28],
	"spear":       ["point",   243,  417., 1630., .33],
	"halberd":     ["pole",    324,  282., 1230., .46],
	"glaive":      ["pole",    385,  438., 1790., .40],
	"staff":       ["wood",    336,  208.,  760., .35],
	"scythe":      ["pole",    397,  387., 1530., .56],
	"whip":        ["cord",    272,  360., 3460., .49],
	"chain":       ["links",   431,  522., 1820., .34],
	"chakram":     ["rim",     311,  741., 2560., .38],
	"shield":      ["cuff",    299,  162.,  796., .46],
	"bracers":     ["cuff",    172,  528., 1860., .25],
	"hands":       ["sleeve",  149,  163.,  881., .28],
	"pistol":      ["slide",   242,  157., 2460., .23],
	"revolver":    ["wheel",   388,  112., 1940., .19],
	"smg":         ["slide",   146,  192., 2750., .26],
	"carbine":     ["slide",   215,  137., 2370., .30],
	"rifle":       ["slide",   247,  122., 2120., .27],
	"shotgun":     ["pump",    488,   83., 1430., .38],
	"lmg":         ["belt",    215,  104., 1790., .21],
	"marksman":    ["bolt",    401,  120., 2960., .42],
	"sniper":      ["bolt",    558,   89., 3230., .52],
	"bow":         ["string",  368,  126., 1530., .32],
	"crossbow":    ["latch",   279,  198., 2230., .18],
	"pulse":       ["cell",    282,  187., 1080., .26],
	"prism":       ["lens",    302,  373., 1970., .38],
	"needle":      ["pipe",    211,  428., 2830., .29],
	"ion":         ["arc",     315,  241., 2720., .23],
	"gravity":     ["well",    498,   85.,  568., .57],
	"beam":        ["stream",  610,  159., 1360., .21],
	"plasma":      ["cloud",   468,  123.,  871., .35],
	"rail":        ["coil",    507,  108., 3270., .17],
	"experimental":["quartz",  412,  310., 2090., .41]
}
const IMPACT := {
	"metal": 392, "wood": 247, "stone": 264, "cloth": 184, "glass": 356,
	"water": 366, "soil": 206, "shell": 293, "field": 317
}
const HANDLING := {
	"leather": 201, "sheath": 238, "rack": 284, "cylinder": 388,
	"belt_feed": 344, "pump_feed": 362, "cell_seat": 304, "nock": 322,
	"catch": 349, "breech": 351, "stopper": 127, "cool": 341,
	"guard": 163, "block": 198, "parry": 328, "evade": 201,
	"limbs": 800, "induction": 1050
}


static func strike(s: Take, sku: String) -> void:
	var row: Array = PROFILE[sku]
	var action: String = row[0]
	var hz: float = row[2]
	var colour: float = row[3]
	var lag: float = row[4] * s.seconds
	match action:
		"slide", "wheel", "pump", "belt", "bolt":
			_report(s, action, hz, colour, lag)
		"string", "latch", "pipe":
			_tension(s, action, hz, colour, lag)
		"cell", "lens", "arc", "well", "stream", "cloud", "coil", "quartz":
			_discharge(s, action, hz, colour, lag)
		_:
			_pass(s, action, hz, colour, lag)


static func _pass(s: Take, action: String, f: float, bright: float, lag: float) -> void:
	# A near pass only. No strike on empty air. The pressure front is wider
	# for a heavy head; the grip and fittings move separately from the edge.
	var t := s.seconds
	s.air(0., t * .87, bright * .25, bright, 1.12, lag, t * .55, .66)
	s.air(lag * .68, t - lag * .68, bright * .66, 215., .95, .021, t * .29)
	match action:
		"sleeve":
			s.air(.012, t * .65, 1750., 491., .66, .018, .057)
		"cuff":
			s.pin(.013, f * 1.62, .18, .068)
			s.mode(lag, t * .54, f, .18, .032, .008, 26.)
		"cord":
			s.air(lag, .073, bright, 437., 1.78, .0014, .013)
			s.mode(lag, .114, f, .38, .024, .001, 682., .007)
		"links":
			s.links(.003, f, .29)
			s.links(lag, f * .89, .4)
		"weight":
			s.mode(.006, t * .9, f, .32, t * .43, lag, .48 * f, lag)
			s.air(.03, t * .72, 153., 293., 1.25, .07, .2)
		"wood", "pole":
			s.mode(.007, t * .93, f * .58, .19, .15, lag * .7, 36., lag)
			s.mode(.009, t * .69, f * 1.43, .09, .09, .015, 22.)
			if action == "pole":
				s.mode(lag, t - lag, f * 2.63, .092, .089, .009, 98., .054)
		"point":
			s.air(.006, t * .77, bright, bright * .44, .67, .012, .06, .29)
			s.mode(.01, t * .92, f * 1.8, .074, .054, .012, -183.)
		"pair":
			s.air(lag, t - lag, bright * .52, bright * 1.3, .98, .031, .081, .48)
			s.pin(.006, f * .6, .094)
		"drawn":
			s.air(0., .085, bright, bright * 1.34, .65, .006, .038, .38)
			s.mode(.038, .24, f, .151, .085, .009, 27.)
			s.mode(.038, .19, f * 2.68, .046, .052)
		"rim":
			for i in 3:
				s.mode(.021 + i * .066, .164, f, .106, .062, .019, 92. - 52. * i)
		"edge":
			s.mode(.012, t * .91, f, .164, t * .45, lag * .8, .28 * f, lag)
			s.mode(lag * .7, t * .62, f * 2.72, .044, .057, .017, 68.)


static func _report(s: Take, action: String, f: float, bright: float, lag: float) -> void:
	var t := s.seconds
	var at := .014 if action == "wheel" else .004
	s.pin(0., f * 5.73, .25, .034)
	# Gas, stock and return spring have different propagation times. Keep
	# the muzzle short, particularly at the SMG's 85 ms inter-round gap.
	s.air(at, t * .46, bright, 317., 1.74, .0015, t * .073)
	s.air(at + .004, t * .84, 534., 125., 1.37, .006, t * .22)
	s.mode(at, t * .74, f, .83, t * .164, .002, f * 1.48, .013)
	s.mode(at + .011, t * .9, f * .71, .31, t * .226, .004, 38., .031)
	match action:
		"wheel":
			s.pin(.008, f * 3.61, .29)
			s.air(.041, .29, 855., 228., .65, .021, .131)
			s.mode(lag, .211, f * 4.41, .112, .069)
		"pump":
			s.air(.019, .134, 1730., 190., 1.55, .005, .059)
			s.air(lag, .154, 475., 1725., .64, .025, .072)
			s.pin(lag + .132, 201., .32, .118)
		"bolt":
			s.air(.051, t * .76, 1080., 328., .55, .027, .15)
			s.mode(.044, t * .69, f * 2.62, .15, .101)
			s.pin(lag, 438., .154)
			s.pin(lag + .079, 289., .207, .115)
		"belt":
			s.links(lag, 430., .255)
			s.pin(lag + .034, 175., .32)
		"slide":
			s.pin(lag, f * 3.6, .205)
			s.pin(lag + .026, f * 1.7, .29)
	s.room(.21)


static func _tension(s: Take, action: String, f: float, bright: float, lag: float) -> void:
	var t := s.seconds
	if action == "pipe":
		# Breath filling a small bore, then the pressure falls as the dart
		# clears it. The pin is the feed pawl, not a gun report.
		s.air(0., .165, 432., 1270., 1.26, .023, .072, .46)
		s.air(.027, .173, bright, 548., .76, .029, .064)
		s.mode(.011, .123, f, .184, .041, .019, -117., .036)
		s.mode(lag, .106, 216., .31, .03, .002, 295., .012)
		s.pin(.094, 568., .108, .046)
		return
	var cross := action == "latch"
	if cross:
		s.pin(0., 492., .51)
		s.pin(.026, 241., .36, .09)
	s.air(.004, .16, bright, 391., .81, .008, .061)
	for p: Vector3 in [Vector3(1., .47, .31), Vector3(2.012, .32, .23),
			Vector3(3.056, .17, .16), Vector3(5.27, .094, .11)]:
		s.mode(.007, t - .01, p.x * f, p.y, p.z * t, .002, p.x * .26 * f, .023)
	s.mode(.025, t * .81, 239. if cross else 167., .26, .084, .013, -21.)
	s.air(lag, .16, 355., 1380., .48, .022, .079)


static func _discharge(s: Take, action: String, f: float, bright: float, lag: float) -> void:
	var t := s.seconds
	if action == "stream":
		# Sustained only between actual beam samples. Three integer modes
		# at the two ends of a 610 ms overlap, no per-tick retrigger.
		s.air(0., t, bright, 980., .61, .018, 44., .39)
		s.air(0., t, 221., 251., .91, .019, 40.)
		for k in [97, 192, 196]:
			s.mode(0., t, float(k) / .61, .24 if k == 97 else .077, 42.)
		return
	s.air(0., t * .81, bright, 205., .93, .009, t * .31, .53)
	s.mode(.003, t * .78, f * .64, .32, t * .2, .011, f * .74, .021)
	match action:
		"cell":
			s.mode(.012, t * .86, f, .29, .063, .004, 281., .027)
			s.air(lag, .163, 517., 1373., .83, .029, .077, .3)
			s.pin(.021, 326., .28)
		"lens":
			for side: float in [-1., 1.]:
				s.mode(.013, .265, f + 4. * side, .15, .106, .029, side * 293., .046)
			s.air(lag, .154, bright * .56, bright * 1.42, .56, .024, .092, .31)
		"arc":
			for i in 5:
				var x := lag * (.11 + .28 * i + .14 * i * i)
				s.air(x, .059, bright + i * 200., 814., .97, .001, .019)
				s.mode(x, .079, f * 2.1, .153, .032, .004, i * 91., .018)
		"well":
			s.mode(.012, .46, f, .57, .28, .075, 95., .141)
			s.mode(.013, .451, 2.07 * f, .26, .247, .066, -93., .096)
			s.air(lag * .53, .34, 121., 306., 1.62, .16, .25, .31)
		"cloud":
			s.air(.014, .443, 190., 1600., 1.33, .064, .16, .47)
			s.mode(.017, .42, f, .35, .18, .045, 94., .081)
			for i in 5:
				s.air(lag + .046 * i, .074, 2290., 458., .42, .006, .028)
		"coil":
			for i in 4:
				s.pin(.002 + i * .012 - i * i * .0014, f * (4.5 + i), .31, .029)
			s.mode(.041, .372, f, .68, .112, .002, 166., .018)
			s.air(.038, .192, bright, 191., 1.83, .002, .028)
			s.mode(lag, .413, 374., .113, .13, .007, -24., .068)
			s.room(.23)
		"quartz":
			for i in 3:
				s.mode(.154 * i, .214, f * (1. + .62 * i), .19 - i * .04,
						.08, .014, 132. - i * 157., .064)
			s.air(lag, .226, 527., 1927., .6, .101, .185, .22)


static func contact(s: Take, material: String) -> void:
	# The resonating body is the target. A shield in front of a steel panel
	# returns "field" from Contacts and must not also ring the steel.
	match material:
		"metal":
			s.pin(0., 493., .62)
			for p: Vector3 in [Vector3(231., .46, .105), Vector3(603., .34, .12),
					Vector3(1187., .21, .095), Vector3(2023., .092, .066)]:
				s.mode(.003, .378, p.x, p.y, p.z, .0014, 11., .012)
		"wood":
			s.air(0., .108, 1430., 231., 1.25, .002, .038)
			s.mode(0., .23, 162., .51, .052, .002, 42.)
			s.mode(.002, .184, 434., .32, .043)
			s.pin(.074, 289., .18)
		"stone":
			s.air(0., .168, 3210., 870., 1.17, .002, .043)
			s.mode(.002, .201, 316., .44, .038, .001, 82., .016)
			for i in 4:
				s.pin(.026 + i * .051, 1081. - 123. * i, .17 - i * .032, .04)
		"cloth":
			s.air(0., .132, 708., 189., 1.54, .006, .062)
			s.air(.021, .158, 1930., 463., .38, .019, .044)
			s.mode(0., .174, 114., .59, .04, .004, 76., .016)
		"glass":
			s.air(0., .092, 2800., 1170., .66, .001, .024)
			s.mode(.002, .34, 911., .38, .104, .001, 24., .006)
			s.mode(.004, .278, 925., .19, .089)
			s.mode(.002, .196, 2421., .17, .053)
			s.mode(.002, .117, 3710., .081, .026)
		"water":
			s.air(0., .31, 199., 1813., 1.45, .012, .106)
			s.air(.028, .28, 3016., 734., .59, .041, .088)
			for i in 6:
				s.mode(.029 + .037 * i, .105, 216. + 74. * i, .24 - .036 * i,
						.038, .004, -134., .026)
		"soil":
			s.mode(.001, .16, 78., .43, .044, .004, 49., .026)
			s.air(0., .155, 435., 118., 2., .004, .058)
			for i in 5:
				s.air(.029 * i, .069, 1675., 482., .38, .003, .031)
		"shell":
			s.pin(0., 684., .36)
			s.mode(.006, .277, 337., .49, .082, .001, -46.)
			s.mode(.017, .215, 769., .27, .053)
			s.air(.043, .19, 372., 906., .68, .016, .053)
		"field":
			s.mode(.001, .302, 153., .47, .12, .009, 278., .033)
			s.mode(.011, .263, 313., .28, .091, .025, -167., .067)
			s.air(0., .293, 1810., 283., 1.11, .008, .076, .35)


static func handle(s: Take, key: String) -> void:
	match key:
		"leather", "guard", "evade":
			s.air(0., s.seconds, 587., 1741., 1.42, .039, .081)
			s.air(.021, .126, 267., 124., 1.2, .036, .051, .49)
			if key != "evade":
				s.pin(.102, 413. if key == "guard" else 236., .29)
		"sheath":
			s.air(0., .211, 721., 2740., .79, .035, .117, .33)
			s.mode(.079, .15, 652., .17, .05, .029, -31.)
			s.pin(.042, 322., .32)
		"block", "parry":
			var deflect := key == "parry"
			s.pin(0., 436. if deflect else 219., .66, .098)
			s.mode(.003, .177, 157., .42, .046, .005, 82.)
			s.air(.015, .155, 2315., 388., .98, .012, .057)
			if deflect:
				s.mode(.007, .31, 827., .34, .093, .002, 136.)
				s.mode(.01, .25, 1764., .17, .067)
		"stopper":
			s.pin(.026, 613., .43, .046)
			s.pin(.067, 301., .38, .055)
		"cool":
			s.pin(.003, 481., .23)
			s.air(.02, .31, 2080., 488., 1.29, .018, .102)
		"limbs":
			# Flexing wood, leather at the grip and rosin as the fingers slip
			# into their final position. No twang before a committed release.
			s.air(0., .72, 280., 780., .6, .16, .62, .39)
			s.air(.236, .518, 965., 1763., .28, .159, .401)
			s.mode(.042, .684, 185., .141, .521, .215, -76., .286)
			for i in 5:
				var t := .14 + .063 * i + i * i * .012
				s.mode(t, .105, 307. + 27. * i, .069, .035, .006, -18., .023)
		"induction":
			s.air(0., 1.03, 171., 874., 1.12, .406, .94, .57)
			s.air(.201, .773, 755., 1667., .27, .302, .79, .64)
			s.mode(0., 1., 129., .253, 1.22, .48, -48., .35)
			s.mode(.019, .957, 264., .109, .98, .318, -61., .26)
		"nock", "catch":
			s.air(0., .29, 374., 1534., .81, .053, .168, .42)
			s.mode(.036, .243, 231., .17, .167, .039, -119., .171)
			if key == "catch":
				s.links(.022, 317., .24)
			s.pin(.224, 387. if key == "nock" else 213., .39, .081)
		"cell_seat":
			s.air(0., .24, 279., 1500., .72, .047, .128)
			s.mode(.024, .24, 191., .26, .113, .036, -91., .081)
			s.pin(.162, 238., .52, .119)
			s.pin(.224, 439., .25)
		"cylinder", "rack", "pump_feed", "belt_feed", "breech":
			s.air(0., .19, 681., 1983., .61, .034, .141)
			s.pin(.013, 341., .41)
			match key:
				"cylinder":
					for i in 6:
						s.pin(.061 + i * .022 + i * i * .002, 618. + 17. * i, .21, .028)
				"belt_feed":
					s.links(.052, 554., .42)
				"breech":
					s.mode(.06, .222, 267., .24, .113, .033, -63., .121)
				"pump_feed":
					s.pin(.13, 188., .41, .119)
					s.air(.139, .136, 510., 1220., .85, .018, .081)
				"rack":
					s.pin(.093, 551., .36)
			s.pin(s.seconds - .126, 218., .58, .121)
			s.pin(s.seconds - .078, 411., .28)
