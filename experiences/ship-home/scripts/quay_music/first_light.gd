# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Two bars of twelve eighths, the same dotted quarter as the suite (80).
## A single felted string line. The wide-spaced notes below it are allowed
## to resonate together like the open courses on a small soundboard.
const Take = preload("resonator.gd")
const MS := 6000
const EIGHTH := .25
# Eighth, MIDI pitch, touch, finger displacement in seconds.
const LINE := [
	[0, 58, .68, .054], [2, 61, .53, -.013], [3, 65, .94, .016],
	[6, 63, .61, .027], [8, 68, .85, -.008], [10, 65, .57, .011],
	[12, 63, .76, .037], [15, 61, .68, .014], [17, 65, .43, .009],
	[18, 61, .82, .042]
]


static func _hz(note: int) -> float:
	return 440. * pow(2., (note - 69.) / 12.)


static func _course(s: Take, at: float, note: int, span: float, amp: float) -> void:
	var f := _hz(note)
	s.mode(at, span, f, amp, span * .58, .11, -.67, .17)
	s.mode(at, span, f * 2.002, amp * .49, span * .37, .084)
	s.mode(at, span, f * 3.009, amp * .109, span * .31, .067)


static func play(s: Take) -> void:
	# Gbmaj9 - Ab(sus4) - Db6/9. The ninth remains in the wood.
	_course(s, .018, 42, 2.83, .23)
	_course(s, .093, 49, 3.32, .14)
	_course(s, 2.99, 44, 1.58, .21)
	_course(s, 3.09, 51, 1.89, .12)
	_course(s, 4.47, 37, 1.51, .22)
	_course(s, 4.56, 56, 1.39, .088)
	for i in LINE.size():
		var note: Array = LINE[i]
		var at: float = EIGHTH * note[0] + note[3]
		var f := _hz(note[1])
		var a: float = note[2]
		var span := 1.44 if i == LINE.size() - 1 else 1.16
		# One pair of slightly unequal strings. The upper partials are
		# stretched and die sooner. No rhythm gate on the ringing tail.
		s.mode(at, span, f, a * .51, span * .38, .009, 2.31, .048)
		s.mode(at + .004, span, f * 1.0031, a * .28, span * .35, .015, 1.47, .062)
		s.mode(at, span * .73, f * 2.006, a * .224, .181, .004, 5., .053)
		s.mode(at, span * .51, f * 3.022, a * a * .103, .093, .004)
		s.mode(at, .206, f * 5.117, a * a * .045, .047, .003)
		s.air(at, .097, 1270., 542., a * .32, .004, .022)
		s.mode(at, .163, 173., a * .116, .046, .007, 19.)
	s.room(.158)
