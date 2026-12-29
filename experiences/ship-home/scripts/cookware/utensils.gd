# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Unit envelopes for the counter's animated tools. The grip is external.
const Sections := preload("sections.gd")
const WHITE := Color.WHITE


static func ladle(m: Sections) -> void:
	# Pressed metal, turned lip, concave return and central handle seat.
	var rim := Sections.oval(.5,.5,20)
	m.loft(rim,[Vector2(.31,-.5),Vector2(.67,-.34),Vector2(.90,.03),
		Vector2(1,.42),Vector2(.98,.50),Vector2(.91,.50),Vector2(.81,.11),
		Vector2(.64,-.14),Vector2(.37,-.28)],
		[WHITE,WHITE,WHITE,WHITE,WHITE,WHITE,WHITE,WHITE,WHITE])


static func _edge(m: Sections, a: int, b: int) -> void:
	m.triangle(a,a+6,b)
	m.triangle(a+6,b+6,b)


static func spatula(m: Sections) -> void:
	# Two through slots straddle the central shaft. Six columns, two skins,
	# with a thin leading edge and a shoulder that narrows into the grip.
	var levels := PackedFloat32Array([-.5,-.39,-.32,.17,.24,.31,.5])
	var widths := PackedFloat32Array([.45,.5,.5,.47,.46,.42,.21])
	var base := m.points.size()
	for sign_z: float in [-1.,1.]:
		for i in levels.size():
			var gap := .061 if i in [2,3] else .035
			var w := widths[i]
			var band := minf(.30,w*.7)
			var z := sign_z*(.21 if i==0 else .50)
			for x: float in [-w,-band-gap,-band+gap,band-gap,band+gap,w]:
				m.vertex(Vector3(x,levels[i],z),WHITE)
	var back := base+6*levels.size()
	for j in levels.size()-1:
		for i in 5:
			var k := j*6+i
			if i in [1,3] and j in [1,2,3]:
				_edge(m,back+k,base+k)
				_edge(m,base+k+1,back+k+1)
				if j==1: m.bridge(base+k,back+k,2,false)
				if j==3: m.bridge(back+k+6,base+k+6,2,false)
				continue
			m.bridge(base+k,base+k+6,2,false)
			m.bridge(back+k+6,back+k,2,false)
		var row := j*6
		_edge(m,base+row,back+row)
		_edge(m,back+row+5,base+row+5)
	m.bridge(back,base,6,false)
	m.bridge(back-6,back+6*(levels.size()-1),6,false)
