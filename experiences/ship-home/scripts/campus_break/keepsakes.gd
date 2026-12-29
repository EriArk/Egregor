# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Tiny landmarks on the existing joinery. One set of pigments, indexed
## interior surface and distance cut with Rooms. None need a physics shape.
const K = preload("../nearshore_arch/joinery.gd")


static func add(k: K) -> void:
	if k.kind not in ["dorm","cafe","archive"]:
		return
	k.place()
	match k.kind:
		"cafe": _bread(k)
		"dorm": _fold(k)
		"archive": _vellum(k)
	k.place()


static func _bread(k: K) -> void:
	# Across from the first bowl, on the near corner of the long table.
	k.place(Vector3(-2.807,.711,.711),PI*.5)
	var p := Vector3(-.874,0,.212)
	k.pad(p+Vector3.UP*.012,Vector3(.462,.024,.399),.049,K.LAGOON,K.ENAMEL)
	k.pad(p+Vector3.UP*.028,Vector3(.417,.012,.353),.049,K.BONE,K.CLOTH)
	var bun := p+Vector3(-.026,.034,0)
	k.drum(bun+Vector3.UP*.043,.119,.086,K.OAK,K.TILE,.148,9)
	k.drum(bun+Vector3.UP*.119,.148,.066,K.HONEY,K.TILE,.096,9)
	for i in [-1,0,1]:
		k.box(bun+Vector3(i*.05,.156,0),Vector3(.021,.009,.112-.024*absf(i)),K.BONE,
				K.TILE,Basis(Vector3.UP,.44))
	var spoon := p+Vector3(.151,.048,.068)
	k.drum(spoon,.047,.019,K.GOLD,K.METAL,-1.,7)
	k.box(spoon+Vector3(0,0,-.116),Vector3(.025,.016,.195),K.CU,K.METAL)
	for i in [0,1]:
		var broth := Vector3(-.858+.566*i,.108,-.227 if i == 0 else .216)
		for j in 3:
			var spin := Basis(Vector3.UP,j*2.094)
			k.box(broth+spin.z*.047,Vector3(.028,.011,.064),K.MOSS if j == 0 else K.APPLE,K.LEAF,spin)


static func _fold(k: K) -> void:
	# A letter on the quilt, folded down over a narrow, sea-green scrap.
	k.place(Vector3(-3.159,.68,1.342),-.24)
	k.box(Vector3.UP*.007,Vector3(.426,.014,.293),K.BONE,K.CLOTH)
	k.box(Vector3(-.133,.016,0),Vector3(.052,.006,.301),K.LAGOON,K.CLOTH)
	var a := Vector3(-.213,.019,-.145)
	var b := Vector3(.213,.019,-.145)
	var tip := Vector3(0,.029,.054)
	k.face(a,tip,b,b,K.MILK,K.CLOTH)
	k.drum(Vector3(0,.031,.044),.042,.018,K.RED,K.ENAMEL,-1.,8)
	# Wooden shuttle with a little strip of the same cloth at the rail.
	k.place(Vector3(.687,0,-3.492))
	k.box(Vector3(0,.238,.35),Vector3(.319,.112,.02),K.BEAM)
	k.box(Vector3(.036,.241,.366),Vector3(.191,.052,.014),K.MILK,K.CLOTH)
	k.box(Vector3(-.109,.196,.367),Vector3(.046,.199,.016),K.LAGOON,K.CLOTH)


static func _vellum(k: K) -> void:
	# Slide the tracing under the loose roll. The chart on the wall and its
	# compass stay visible above it. The rim casts a shadow on the paper.
	k.place(Vector3(.48,.76,-3.134))
	k.box(Vector3.UP*.005,Vector3(.95,.01,.405),K.BONE,K.CLOTH)
	k.box(Vector3(-.382,.013,.005),Vector3(.018,.005,.359),K.RED,K.CLOTH)
	for i in 4:
		var z := .115-.057*i
		k.box(Vector3(-.224,.014,z),Vector3(.215-.018*i,.006,.013),K.OAK,K.CLOTH)
	var p := Vector3(.054,.032,.026)
	k.hoop(p,Vector3.UP,.141,.021,.036,K.GOLD,K.METAL,12)
	k.drum(p,.119,.016,Color("aed9cc"),K.GLASS,-1.,12)
	k.drum(p+Vector3.UP*.012,.028,.012,K.RED,K.ENAMEL)
	k.rod(p+Vector3(.116,0,.05),p+Vector3(.351,0,.139),.024,K.BEAM,K.WOOD,.036,7)
	k.rod(p+Vector3(.152,0,.062),p+Vector3(.196,0,.079),.032,K.CU,K.METAL,-1.,7)
