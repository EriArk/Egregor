# SPDX-License-Identifier: GPL-3.0-or-later
extends "loom.gd"
## Small moving subjects. The fore edge of a wing and its softer trailing
## edge are weighted differently. UV2.y is zero on the insect's body.
const INK := Color("331938")
const GOLD := Color("ffbe2f")
const PEARL := Color("fffacf")
const HONEY := Color("d75814")
const SKY := Color("5efffa")

func orchard() -> void:
	# Two pairs of scalloped, asymmetric wings. The forward axis is -Z.
	for i in 7:
		var r: float = [.008,.026,.042,.046,.037,.023,.004][i]
		var c: Color = [INK,INK,GOLD,HONEY,INK,GOLD,PEARL][i]
		ring(Z*(i*.036-.094),X*r,-Y*r,c,6,.34 if i>1 else .0)
		if i: join(6)
	for side: int in [-1,1]:
		oval(X*.023*side-Z*.054+Y*.009,Vector3(.011,.019,.021),INK,0.,0.,Basis.IDENTITY,4)
		for j in 2:
			var shoulder := X*.025*side + Z*(.022*j-.029) + Y*.017
			var w := X*side*(.227-.058*j) + Z*(.118*j-.045)
			for k in 5:
				var u: float = [.0,.39,.75,.92,1.][k]
				var r: float = [.009,.056,.072,.045,.002][k]
				var p := shoulder+w*u+Y*(.034*sin(u*PI))
				var pigment: Color = [HONEY,GOLD,PEARL,GOLD,HONEY][k]
				vertex(p-Z*r*.56,PEARL,.67,1.)
				vertex(p,pigment,.54,.94)
				vertex(p+Z*r,pigment.lerp(HONEY,.22),.32,.71)
				if k: join(3,false)

func autumn() -> void:
	# Double samara. One side has a steeper pitch.
	oval(-Y*.049,Vector3(.06,.077,.049),HONEY,.42,0.,Basis.IDENTITY,5)
	for s: int in [-1,1]:
		for i in 6:
			var u := i*.2
			var w: float = [.02,.05,.082,.108,.076,.004][i]
			var p := Vector3(.32*u*s,.094*sin(u*PI)+u*.08,u*.12*s)
			var c := Color("ce2835").lerp(GOLD,u)
			var chord := Vector3(0.,.39+.26*s,1.)*w*s
			vertex(p-chord,Color("ff6329"),.28,.0)
			vertex(p+Y*.019,PEARL,.48,.0)
			vertex(p+chord,c,.19,.0)
			if i: join(3,false)

func fen() -> void:
	# Buoyant luminous seed head with flexible filaments.
	for j in 6:
		var h: float = [-.073,-.011,.013,.074,.109,.123][j]
		var r: float = [.006,.16,.173,.14,.095,.005][j]
		var tint: Color = [PEARL,SKY,Color("e798ff"),Color("7c64ff"),SKY,PEARL][j]
		ring(Y*h,X*r,Z*r,tint,9,.57,.84)
		if j: join(9)
	for i in 5:
		var f := radial(i*TAU/5.)
		var q := f*.063-Y*.074
		leaf(f*.096,q,q-Y*rand(.13,.31),f.cross(Y)*.019,SKY,PEARL,.79,1.)

func reed() -> void:
	for i in 6:
		var r: float = [.004,.061,.091,.069,.032,.004][i]
		var y: float = [-.12,-.101,-.049,.03,.119,.178][i]
		var c: Color = [PEARL,SKY,Color("2cb2bc"),Color("5adefd"),SKY,PEARL][i]
		ring(Y*y,X*r,Z*r,c,7,.38)
		if i: join(7)
	oval(Vector3(.039,.01,.052),Vector3(.021,.033,.017),PEARL,.84,.0,Basis.IDENTITY,5)

func prism() -> void:
	# A boulder opal enclosed in a broken, double-ended geode.
	for i in 9:
		var r: float = [.004,.13,.173,.178,.211,.199,.167,.137,.005][i]
		var h: float = [-.29,-.16,-.12,-.061,.0,.04,.13,.18,.29][i]
		var c: Color = [SKY,Color("415199"),SKY,Color("b566ef"),PEARL,SKY,
				Color("4b52ce"),Color("ff94ff"),PEARL][i]
		ring(Y*h,X*r,Z*r,c,10,.33+.18*(i%2))
		if i: join(10)
	for i in 4:
		var f := radial(i*PI*.5)
		shard(f*.127-Y*.098,f*.255+Y*.156,.046,4,INK,SKY,.44)

func steppe() -> void:
	# Awned husks caught up in the singing sand.
	for i in 4:
		var ray := radial(i*2.4)
		leaf(-Z*.13,ray*.084,ray*.12+Z*.191,ray.cross(Y).normalized()*.034,
				Color("c14415"),PEARL,.54,.8)
	stem([-Z*.21,-Z*.067,Z*.13],[.01,.062,.007],HONEY,GOLD,5,.0,.74)

func ember() -> void:
	shard(-Y*.16,Y*.215,.112,5,Color("992340"),GOLD,1.,.63)
	shard(-Y*.135,-X*.101+Y*.084,.046,4,HONEY,PEARL,.68,.56)
