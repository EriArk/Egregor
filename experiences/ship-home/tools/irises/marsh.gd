# SPDX-License-Identifier: GPL-3.0-or-later
extends "sprig.gd"
## The reed banks carry sword fans with three falls and three standards.
## Their fen relatives are instead pollinated beneath pendant lamps.

func sculpt(id: String, kind: int) -> void:
	if id=="reed":
		palette("194342","3c8961","a9d85f","653dbd","c6b3ff")
		_bank(kind)
	else:
		palette("173743","227477","84edba","d02f87","ffaccc")
		_pool(kind)

func _swords(count: int, height: float) -> void:
	for i in count:
		var t := float(i)/(count-1)*2.-1.
		var tip := Vector3(.32*t,height*(.93-.43*absf(t)+.12*sin(i*4.2)),.115*cos(i*3.))
		leaf(X*.032*t-Y*.018,tip,.035+.017*absf(t),.054,dark,edge.lerp(green,.55*absf(t)),
				i%2==0,-.65+.24*i)

func _flag(at: Vector3, axis: Vector3, size: float, group: int) -> void:
	axis = axis.normalized()
	var step := axis.cross(X).normalized()
	for i in 3:
		var d := step.rotated(axis,i*TAU/3.)
		# A humped throat guides the eye to a yellow stripe on each fall.
		petal(at,d,axis,.185*size,-.088*size,.085*size,.102*size,lip,flower,group,.04,true)
		var up := d.rotated(axis,PI/3.)
		petal(at,up,axis,.083*size,.14*size,.074*size,-.016*size,flower,lip,group,.04)
		petal(at,d,axis,.067*size,.06*size,.024*size,.01*size,SUN,IVORY,group,.09)
	gem(at,axis,.034*size,.053*size,flower,SUN,.05)

func _bank(kind: int) -> void:
	match kind:
		0:
			_swords(9,.67)
			var p := Vector3(.063,.765,-.02)
			var b := Vector3(-.126,.6,.062)
			stalk([-Y*.02,Y*.44,p],.022,dark,edge)
			stalk([Y*.44,b],.014,green,edge)
			leaf(Y*.44,p+X*.041-Y*.042,.035,-.036,green,edge)
			_flag(p,Y+X*.34,1.,1)
			_flag(b,Y-X*.48+Z*.26,.61,2)
		1:
			rosette(8,.343,.23,.083,.32)
			for i in 2:
				var d := ray(2.64*i)
				var p := d*.143+Y*(.48-.14*i)
				stalk([-Y*.02,Y*.21+d*.034,p],.018,dark,green)
				leaf(Y*.21+d*.034,p+Z*.13-Y*.08,.063,.035,green,edge)
				bloom(p,Y+d*.51,.164-.052*i,7,Color("f28515"),Color("ffea59"),1+i,.055)
		2:
			_swords(7,.46)
			var p := Vector3(-.11,.42,.04)
			stalk([-Y*.02,Y*.24,p],.025,dark,green)
			gem(p,Y-X*.32,.05,.109,green,edge)
			_flag(p,Y-X*.32,.78,2)
		3:
			_swords(6,.45)
			flower = Color("3655b5")
			lip = Color("c2ebff")
			for i in 2:
				var d := ray(2.62*i)
				var p := d*.162+Y*(.54-.19*i)
				stalk([-Y*.02,p],.019,dark,green)
				_flag(p,Y+d*.62,.77-.12*i,1+i)

# Downward-facing tepals. The pearl is attached to the central style.
func _lamp(at: Vector3, axis: Vector3, size: float, group: int) -> void:
	axis = axis.normalized()
	var pearl := at+axis*.151*size
	stalk([at,pearl],.012*size,flower,SUN)
	var side := axis.cross(X).normalized()
	for i in 6:
		var d := side.rotated(axis,TAU*i/6.)
		petal(at,d,axis,.107*size,(.084+.014*(i%2))*size,.052*size,.041*size,
				flower,lip if i%2 else edge,group,.29)
	gem(pearl,axis,.045*size,.069*size,edge,IVORY,.79)
	gem(at,axis,.051*size,.058*size,dark,green)

func _pool(kind: int) -> void:
	match kind:
		0,3:
			var s := 1. if kind==0 else .66
			rosette(7,.36*s,.38*s,.077,.95+s)
			if kind==3:
				flower = Color("574196")
				lip = Color("60e2ee")
			for i in 2:
				var d := ray(2.71*i)
				var joint := (Y*(.57-.18*i)+d*.022)*s
				var p := joint+(d*.18+Y*.063)*s
				stalk([-Y*.02,joint,joint+(d*.091+Y*.114)*s,p],.019*s,dark,edge)
				leaf(joint,joint+(.22*d-Y*.167)*s,.077*s,.061*s,green,edge,true)
				_lamp(p,d*.23-Y,s*(1.-.19*i),i+1)
		1:
			rosette(5,.32,.31,.102,.48)
			var last := -Y*.02
			for i in 7:
				var d := ray(2.24*i)
				var at := Y*(.21+.079*i)+X*.09*sin(i*.56)
				var end := at+d*(.147-.012*i)+Y*.046
				stalk([last,at,end],.015,dark,green)
				gem(end,d+Y*.48,.049,.074,flower if i%2 else green,lip if i%2 else edge,.33)
				last = at
			bloom(last,Y,.115,5,flower,edge,2,.24)
		2:
			rosette(8,.36,.164,.101,1.99)
			var p := Vector3(.01,.21,.01)
			stalk([-Y*.027,p],.029,dark,green)
			bloom(p,Y,.196,9,Color("512984"),Color("8af9e3"),1,.22)
			bloom(p+Y*.019,Y,.122,6,flower,lip,2,.32)
