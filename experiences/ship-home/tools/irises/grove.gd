# SPDX-License-Identifier: GPL-3.0-or-later
extends "sprig.gd"
## Tangled briars on the orchard fringe, papery fruit and bronze fronds
## in the autumn groves. Short opposite leaves follow a common rachis.

func sculpt(id: String, kind: int) -> void:
	if id=="orchard":
		palette("254537","528245","bbd551","c92a54","ffcad6")
		_briar(kind)
	else:
		palette("562335","a94728","f39f32","d52b18","ffc437")
		_copse(kind)

func _frond(a: Vector3, d: Vector3, length: float, rise: float, pairs: int) -> void:
	var side := d.cross(Y).normalized()
	var joint := a+(d*length+Y*rise)*.55+Y*length*.23
	var end := a+d*length+Y*rise
	stalk([a,joint,end],.011,dark,edge)
	for i in pairs:
		var t := float(i+1)/(pairs+1)
		var p := a.lerp(joint,t/.55) if t<.55 else joint.lerp(end,(t-.55)/.45)
		for k: int in [-1,1]:
			var q := p+(d*.28+side*(.37-.14*t)*k+Y*(.15-.27*t))*length
			leaf(p,q,length*.106,.028,dark,edge if k==1 else green.lightened(.19),false,.21*k)
	leaf(joint,end+d*.054,.043,.02,green,edge)

func _rose(p: Vector3, axis: Vector3, size: float, group: int) -> void:
	axis = axis.normalized()
	var side := axis.cross(X).normalized()
	for i in 5:
		var d := side.rotated(axis,TAU*i/5.)
		petal(p,d,axis,size,size*.24,size*.65,-.017,flower,lip,group,.024)
		var curl := d.rotated(axis,PI/5.)
		petal(p,curl,axis,size*.69,size*.42,size*.47,-.018,flower,IVORY,group,.041)
	gem(p+axis*size*.12,axis,size*.28,size*.29,SUN,IVORY,.081)
	gem(p,axis,size*.3,size*.21,dark,green)

func _briar(kind: int) -> void:
	match kind:
		0:
			var elbow := Y*.39-X*.074
			var flower_at := Y*.68+X*.051
			var bud := elbow-X*.121+Y*.127-Z*.11
			stalk([-Y*.02,elbow,flower_at],.023,dark,green)
			stalk([elbow,bud],.014,dark,green)
			_frond(elbow,Z,.29,.046,3)
			rosette(6,.32,.23,.073,.59)
			_rose(flower_at,Y+X*.33+Z*.075,.19,1)
			bloom(bud,Y-X*.36-Z*.4,.108,5,flower,lip,2,.023)
		1:
			var branch := Y*.39+X*.073
			stalk([-Y*.02,Y*.23,branch],.019,dark,green)
			_frond(Y*.23,-X,.31,.039,3)
			_frond(Y*.23,Z,.29,.09,2)
			for i in 4:
				var d := ray(i*2.26)
				var p := branch+d*.122+Y*(.105+.06*sin(i*4.43))
				stalk([branch,p],.014,green,dark)
				gem(p,Y+d*.61,.049,.073,Color("a2172a"),Color("ff7142"),.061)
				gem(p+(Y+d*.61).normalized()*.069,Y,.024,.015,dark,green,.0,3)
			bloom(branch,Y-X*.3,.089,4,flower,lip,2)
		2:
			for i in 3:
				_frond(-Y*.016,ray(i*2.2),.32,.132+.084*cos(i*3.46),3)
			var p := Y*.29-X*.071
			stalk([-Y*.021,p],.015,dark,green)
			bloom(p,Y-X*.4,.126,5,flower,IVORY,2)
		3:
			flower = Color("e97994")
			lip = IVORY
			rosette(7,.34,.22,.08,.66)
			for i in 2:
				var d := ray(2.83*i)
				var p := d*.15+Y*(.47-.108*i)
				stalk([-Y*.02,p],.021,dark,green)
				_rose(p,Y+d*.59,.127-.022*i,i+1)

# Closed, bellied calyx with six alternating ridges. Light through the
# thin panels is warmest near the enclosed fruit.
func _husk(p: Vector3, size: float) -> void:
	var lower := p-Y*.242*size
	for i in 12:
		var a := ray(i*TAU/12.)*(.098 if i%2 else .067)
		var b := ray((i+1)*TAU/12.)*(.067 if i%2 else .098)
		var top := p+(a*.71-Y*.048)*size
		var corner := p+(b*.71-Y*.048)*size
		var belly := p+(a-Y*.116)*size
		var seam := p+(b-Y*.116)*size
		var ca := lip if i%2 else flower
		var cb := flower if i%2 else lip
		tri(p,top,corner,green,ca,cb,.03)
		tri(top,corner,belly,ca,cb,ca,.17)
		tri(corner,belly,seam,cb,ca,cb,.17)
		tri(belly,seam,lower,ca,cb,flower.darkened(.33),.12)

func _copse(kind: int) -> void:
	match kind:
		0:
			rosette(5,.33,.25,.084,.22)
			var elbow := (Y*.47-X*.049)
			stalk([-Y*.019,elbow],.022,dark,green)
			for i in 2:
				var d := ray(2.57*i)
				var p := elbow+(d*.194+Y*(.262-.167*i))
				stalk([elbow,p+Y*.055-d*.082,p],.017,green,edge)
				leaf(elbow,elbow+(d*.24-Y*.108),.084,.032,green,edge,true)
				_husk(p,1.-.25*i)
			bloom(elbow,Y+Z,.098,6,flower,IVORY,2,.065)
		1:
			rosette(7,.32,.31,.057,1.65)
			for i in 2:
				var d := ray(2.64*i)
				var elbow := Y*(.39-.13*i)+d*.037
				var p := elbow+(d*.086+Y*.19)
				stalk([-Y*.017,elbow,p],.017,dark,green)
				leaf(elbow,elbow+d*.23+Y*.018,.048,.051,green,edge)
				bloom(p,Y+d*.3,.16-.043*i,10-i,Color("921d43"),Color("ff6442"),i+1,.051)
		2:
			for i in 3:
				_frond(-Y*.02,ray(2.06*i),.319,.19+.15*cos(i*3.17),4)
			stalk([-Y*.016,Y*.32],.018,dark,green)
			bloom(Y*.32,Y,.105,4,flower,lip,2)

		3:
			var p := Y*.432+X*.048
			stalk([-Y*.025,p],.023,dark,green)
			for i in 4:
				var d := ray(1.57*i)
				var at := p+d*.196+Y*.054
				stalk([p,at],.011,green,edge)
				leaf(p,p+d*.306+Y*.051,.096,.047,green,edge,true)
				if i%2:
					_husk(at,.626)
			rosette(5,.271,.234,.079,1.54)
			bloom(p,Y,.156,5,flower,lip,2)
