# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Copper, stitched cloth, stretched glass and the same membrane heard from
## both floors. Durations are in milliseconds; every cue has its own decay.
const Take = preload("resonator.gd")
const CUES := {
	"gate": 620, "matter": 590, "mat": 382, "post": 398,
	"scan": 416, "glass": 693, "recess": 1390, "field": 505,
	"stabilize": 3200, "cradle": 1320, "lid": 770, "capsule": 2540, "unseal": 748
}
const BEDS := {"membrane": 1850, "hoist": 2290, "current": 3070}
const DETAILS := {"links": 494, "press": 645, "wash": 849}


static func play(s: Take, key: String) -> void:
	match key:
		"gate":
			# A valve opens before the weight of the old ring catches up.
			s.air(0., .47, 480., 153., 1.48, .056, .32)
			s.air(.035, .39, 1910., 570., .38, .064, .18)
			s.mode(.012, .55, 92., .44, .26, .043, 34., .082)
			s.mode(.021, .52, 183., .22, .28, .056, 64., .098)
			s.pin(.089, 406., .23, .090)
			s.air(.247, .366, 320., 1030., .46, .118, .26)
		"matter":
			# Suspended grains start far apart and settle into a common mode.
			_cohere(s, 0., .56, 182., 1.)
			for i in 11:
				var t := .022 + .028 * i + .0007 * i * i
				s.mode(t, .075, 182. * (5. - .30 * i), .073, .029, .005, -41.)
			s.air(.04, .5, 980., 305., .72, .182, .42, .52)
		"mat":
			# Two layers, foam compression and a seam dragged under a heel.
			s.mode(0., .24, 77., .81, .066, .006, 81., .022)
			s.mode(.009, .23, 154., .36, .053, .008, 47.)
			s.air(0., .149, 770., 179., 1.45, .007, .046)
			s.air(.048, .28, 1550., 590., .55, .035, .087)
			s.mode(.107, .239, 119., .15, .073, .016, -16.)
		"post":
			# Brass check sliding into the wooden tray, then a loose ring.
			s.air(0., .166, 913., 2580., .69, .043, .106)
			s.pin(.101, 332., .64, .08)
			s.mode(.105, .259, 1020., .16, .086)
			s.pin(.156, 648., .29)
			s.mode(.159, .235, 1692., .095, .075)
		"scan":
			# A slit passing two apertures. No success pitch or UI beep.
			s.air(0., .292, 316., 2010., 1., .087, .23, .33)
			s.air(.14, .25, 2060., 508., .64, .037, .154, .48)
			s.mode(.017, .279, 261., .12, .13, .062, -53., .091)
			s.pin(.311, 598., .15, .043)
		"glass":
			s.air(.003, .147, 2130., 515., .56, .005, .032)
			for p: Vector3 in [Vector3(579., .5, .21), Vector3(584., .3, .18),
					Vector3(1569., .19, .13), Vector3(2963., .063, .055)]:
				s.mode(0., .66, p.x, p.y, p.z, .003, 5., .009)
			s.mode(.076, .395, 285., .17, .097, .012)
		"recess":
			# An unpitched wooden striker and the two lobes of a worn bell.
			# A single signal, never a second tune over the score.
			s.pin(0., 311., .58, .11)
			for p: Vector3 in [Vector3(411., .39, .42), Vector3(414., .29, .47),
					Vector3(933., .16, .27), Vector3(1458., .08, .18), Vector3(2113., .049, .083)]:
				s.mode(.009, 1.36, p.x, p.y, p.z, .006)
			s.pin(.164, 316., .16, .092)
			s.room(.15)
		"field":
			s.mode(0., .46, 114., .59, .135, .015, -54., .054)
			s.mode(.013, .38, 229., .29, .14, .039, 134., .091)
			s.air(.02, .464, 1860., 290., 1.06, .077, .145, .55)
			s.air(.16, .302, 370., 520., .7, .074, .158, .3)
		"stabilize", "capsule":
			_treatment(s, key == "capsule")
		"cradle":
			s.mode(0., 1.23, 131., .22, 1.12, .17, -28., .26)
			s.air(0., 1.29, 219., 495., .88, .19, 1.22, .68)
			s.air(.57, .72, 1140., 370., .29, .19, .76)
			s.pin(1.188, 185., .22, .108)
		"lid":
			s.air(0., .715, 540., 171., .9, .102, .69)
			s.mode(.06, .65, 156., .27, .49, .12, 79., .23)
			s.pin(.642, 246., .35, .117)
			s.mode(.66, .11, 89., .42, .049, .009, 32.)
		"unseal":
			s.pin(0., 279., .22)
			s.air(.015, .61, 1820., 267., .87, .04, .217)
			s.mode(.024, .68, 137., .24, .28, .03, -53., .18)
			s.air(.173, .564, 296., 595., .63, .133, .51)
		"links":
			s.air(0., .39, 375., 1210., .52, .07, .24, .57)
			s.links(.013, 581., .48)
			s.links(.229, 423., .28)
			s.mode(.10, .38, 143., .18, .104)
		"press":
			s.mode(0., .417, 85., .58, .114, .005, 71., .019)
			s.air(0., .19, 1190., 303., 1.2, .008, .075)
			s.pin(.018, 320., .41, .118)
			s.mode(.023, .54, 502., .22, .171)
			s.mode(.025, .46, 782., .103, .122)
			s.air(.228, .405, 362., 1240., .49, .07, .235)
			s.room(.23)
		"wash":
			s.air(.012, .753, 114., 655., 1.7, .174, .462)
			s.air(.175, .63, 1540., 476., .37, .086, .32)
			for i in 7:
				var t := .16 + .056 * i - .012 * sin(i * 3.78)
				s.mode(t, .116, 242. + 38. * i, .09, .035, .008, -114., .034)
		"membrane", "hoist", "current":
			_loop(s, key)


static func _cohere(s: Take, at: float, span: float, hz: float, level: float) -> void:
	for side: float in [-1., 1.]:
		s.mode(at, span, hz + .39 * side, .36 * level, span * .91,
				span * .24, side * hz * .24, span * .21)
		s.mode(at, span, 2. * hz - side, .13 * level, span * .63,
				span * .31, -side * hz * .61, span * .17)
	s.mode(at, span, .5 * hz, .42 * level, span, span * .49, -9., .23 * span)


static func _treatment(s: Take, lower: bool) -> void:
	# Upper ring: a full 3.20 s reading. Lower: only the enclosed interval
	# [3.53, 6.07] of the cradle motion; the lid has separate contact cues.
	var t := s.seconds
	s.air(0., t * .88, 154., 713., .97, t * .21, t * .86, .63)
	s.air(t * .24, t * .74, 1404., 226., .44, t * .31, t * .54)
	s.mode(.016, t * .92, 91., .32, t * .77, t * .16, -27., t * .22)
	_cohere(s, t * .19, t * .79, 182., .68 if lower else .48)
	s.air(t * .62, t * .37, 390., 111., .95, t * .085, t * .21)
	s.mode(t * .71, t * .28, 273., .135, t * .12, .112, 4., .11)


static func _loop(s: Take, key: String) -> void:
	# Integer cycles under the overlap for pitched components. Random air
	# uses an extra strip of *real continuation* across the splice.
	var period := float(BEDS[key]) * .001
	var span := s.seconds
	match key:
		"membrane":
			s.mode(0., span, 168. / period, .23, 48.)
			s.mode(0., span, 338. / period, .097, 42.)
			s.air(0., span, 235., 204., .6, .025, 35., .44)
			s.air(0., span, 651., 705., .19, .016, 43.)
		"hoist":
			s.mode(0., span, 246. / period, .25, 45.)
			s.mode(0., span, 489. / period, .09, 40.)
			s.air(0., span, 360., 312., .7, .03, 40.)
			s.air(0., span, 1320., 1440., .24, .02, 35.)
		"current":
			s.air(0., span, 141., 186., 1.3, .03, 40.)
			s.air(0., span, 862., 718., .36, .03, 40.)
			s.air(.21, 2.14, 234., 497., .72, .69, 1.16)
			s.air(1.36, 1.47, 1136., 2680., .12, .56, 1.34)
