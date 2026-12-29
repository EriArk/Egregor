# SPDX-License-Identifier: GPL-3.0-or-later
extends "sprig.gd"
## Fluted fans and spirals echo the glass reef. A pearly band follows
## the scalloped margin. Close to the earth, curled young fronds nest.

func sculpt(_id: String, kind: int) -> void:
	palette("272649","25478a","6addda","9461cc","e9f5ff")
	match kind:
		0:
			rosette(6,.362,.183,.074,.24)
			var neck := Y*.314-X*.036
			var arm := Y*.186+X*.112
			stalk([-Y*.022,neck],.028,dark,green)
			stalk([-Y*.018,arm],.021,dark,green)
			_fan(neck,Y-X*.17,X+Z*.46,.354,12,1)
			_fan(arm,Y+X*.78,Z-X*.39,.239,8,2)
		1:
			rosette(7,.341,.263,.061,.59)
			for i in 2:
				var d := ray(2.98*i)
				var neck := d*.027+Y*(.528-.161*i)
				var p := neck+Y*.124+d*.155
				stalk([-Y*.02,neck,p-d*.11+Y*.045,p],.016,dark,edge)
				var axis := (d+Y*.259).normalized()
				for j in 5:
					var spoke := d.cross(Y).rotated(axis,j*TAU/5.)
					petal(p,spoke,axis,.147-.037*i,.039,.084-.031*i,-.03,flower,lip,i+1,.12,true)
				var pearl := p+axis*.062-Y*.068
				stalk([p,pearl],.012,flower,edge)
				gem(pearl,axis,.053,.077,edge,IVORY,.53)
		2:
			rosette(5,.311,.14,.063,.68)
			for i in 3:
				var d := ray(2.43*i)
				var p := d*.065+Y*.074
				stalk([-Y*.021,p],.016,dark,green)
				_fan(p,Y+d*.81,d.cross(Y),.27-.047*i,7,2 if i==2 else 1)
		3:
			rosette(6,.28,.21,.073,1.26)
			var p := Y*.374-X*.113
			stalk([-Y*.018,p],.022,dark,green)
			# Fiddlehead at the tip of a growing frond.
			for i in 11:
				var angle := .49*i
				var spoke := Vector3(sin(angle),cos(angle),.0)
				var q := p+spoke*(.102-.007*i)
				stalk([p,q],.019-.0008*i,green,edge)
				leaf(p,p+(Y*.051+Vector3(-spoke.y,spoke.x,.19)*.133)*(1.-.065*i),
						.037-.002*i,.011,green,lip)
				p = q
			bloom(p,-Z,.13,6,flower,edge,2,.27)

func _fan(p: Vector3, axis: Vector3, wide: Vector3, radius: float, ribs: int, group: int) -> void:
	axis = axis.normalized()
	var along := wide.cross(axis).normalized()
	var side := axis.cross(along)
	for i in ribs:
		var a := (float(i)/ribs-.5)*2.39
		var b := (float(i+1)/ribs-.5)*2.39
		var tip := _flute(a,axis,side,along,i)*radius
		var next := _flute(b,axis,side,along,i+1)*radius
		var inner_a := tip*.68+along*.109*radius
		var inner_b := next*.68+along*.109*radius
		var close_a := tip+side*(sin(a*.48)-sin(a))*radius
		var close_b := next+side*(sin(b*.48)-sin(b))*radius
		var ca := close_a*.68+along*.109*radius
		var cb := close_b*.68+along*.109*radius
		var rim := lip if i%2 else flower
		var tone := edge if i%2 else green.lightened(.3)
		tri(p,p+inner_a,p+inner_b,dark,green,tone,.05,group,p,p+ca,p+cb)
		tri(p+inner_a,p+inner_b,p+tip,tone,green,rim,.12,group,p+ca,p+cb,p+close_a)
		tri(p+tip,p+next,p+inner_b,rim,edge,tone,.17,group,p+close_a,p+close_b,p+cb)
		# Light-catching rib and a thin broken shell line near the tip.
		var e := along*.0017
		tri(p+e,p+tip+e,p+inner_a.lerp(inner_b,.17)+e,flower,lip,edge,.34,group,
				p+e,p+close_a+e,p+ca.lerp(cb,.17)+e)
		var u := p+tip.lerp(inner_a,.19)+e
		var v := p+next.lerp(inner_b,.19)+e
		var cu := p+close_a.lerp(ca,.19)+e
		var cv := p+close_b.lerp(cb,.19)+e
		tri(u,v,p+tip+e,lip,edge,lip,.31,group,cu,cv,p+close_a+e)
		# A translucent scale on the other side of each pleat.
		tri(p,p+inner_a-e,p+inner_a.lerp(inner_b,.24)-e,dark,edge,green,.17,group,
				p,p+ca-e,p+ca.lerp(cb,.24)-e)
	gem(p,axis,.041,.082,flower,edge,.21)

func _flute(angle: float, up: Vector3, across: Vector3, out: Vector3, i: int) -> Vector3:
	var spoke := up*cos(angle)+across*sin(angle)
	return spoke*(1.08 if i%2 else .91)+out*(.18 if i%2 else -.08)
