# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The four booth fronts belong to the square's static mesh batches.
## All offsets are in counter space, not in one island's coordinates.
const COLOURS := {
	"tea":["426053","719d7c","b44732"],
	"curios":["194b51","357d76","bb683a"],
	"office":["39465b","617391","ba643e"],
	"tailor":["733e48","b35b5f","538477"]
}
# The 1.5 m plaza residents have a standing board between the house
# and the back of the cabinet. Goods and their mounts use the street datum.
const TOP := .755
const DECK := .165
const WORKSPACE := .707
const BOARD := .075
const RISER := .151
const EDGE := .82
const BRASS := "c68846"
const GOLD := "ffd882"
const OAK := "89543d"
const SHADE := "52393a"

var square
var origin: Transform3D


static func build(parent, at: Vector3, yaw: float, service: String) -> void:
	var joinery := new()
	joinery.square=parent
	joinery.origin=Transform3D(Basis(Vector3.UP,yaw),at)
	# 0.82 m between the shop wall and the back of the counter. Keep
	# the approach, the awning and the sales trigger on the street side.
	var rise := Vector3.UP * DECK
	var middle := at - joinery.origin.basis.z * WORKSPACE
	parent.block(middle+rise*.5,Vector3(3.60,DECK,.824),OAK).rotation.y=yaw
	var cabinet := TOP-BOARD
	parent.block(at+Vector3.UP*(cabinet*.5),Vector3(3.60,cabinet,.61),"905e42").rotation.y=yaw
	parent.block(at+Vector3.UP*(TOP-BOARD*.5),Vector3(3.76,BOARD,.65),"edc78e").rotation.y=yaw
	joinery._front(service)


func _part(x: float,y: float,z: float,width: float,height: float,depth: float,ink: String,angle := .0) -> void:
	var shape:Node3D=square.block(origin * Vector3(x,y,z),Vector3(width,height,depth),ink,false)
	shape.basis=origin.basis * Basis(Vector3.FORWARD,angle)


func _front(service: String) -> void:
	var colors:Array=COLOURS[service]
	# Recessed cabinet, brass shoe, mortises and a canvas counter cloth.
	_part(0,.36,.312,3.57,.61,.022,colors[0])
	_part(0,.06,.318,3.59,.078,.047,SHADE)
	_part(0,.111,.338,3.59,.023,.026,BRASS)
	_part(0,.648,.329,3.68,.054,.036,SHADE)
	_part(0,.675,.334,3.74,.028,.021,BRASS)
	for side in [-1,1]:
		_part(side*1.744,.361,.335,.082,.545,.048,OAK)
		for y:float in [.153,.579]:
			_part(side*1.744,y,.364,.084,.071,.011,BRASS)
			_part(side*1.744,y,.378,.034,.034,.017,GOLD,.7854)
		for i in 2:
			var x:float=side*(.72+.64*i)
			_part(x,.368,.328,.579,.392,.029,colors[1])
			_part(x,.363,.344,.52,.335,.013,colors[0])
			_part(x,.499,.363,.212,.03,.029,BRASS)
			_part(x,.511,.38,.172,.008,.015,GOLD)
	_part(0,TOP+.003,.0,.64,.008,.655,colors[2])
	_part(0,TOP-.32,.363,.64,.65,.014,colors[2])
	for side in [-1,1]:
		_part(side*.274,TOP-.325,.372,.013,.625,.009,GOLD)
		_part(side*.274,TOP+.010,0,.013,.008,.649,GOLD)
	_part(0,TOP-.613,.373,.638,.024,.008,GOLD)
	# One distinct brass device on the shop runner.
	if service=="curios":
		_part(0,TOP-.35,.377,.249,.249,.016,GOLD,.7854)
		_part(0,TOP-.35,.39,.193,.193,.014,colors[0],.7854)
		_part(0,TOP-.353,.404,.059,.19,.016,GOLD,.4)
	elif service=="tea":
		_part(0,TOP-.375,.378,.26,.146,.018,GOLD)
		_part(.15,TOP-.36,.377,.071,.079,.013,GOLD)
		_part(0,TOP-.484,.38,.326,.019,.016,GOLD)
	elif service=="tailor":
		for s in [-1,1]:
			_part(0,TOP-.365,.377+s*.004,.036,.381,.015,GOLD,s*.68)
	else:
		for i in 3:_part(0,TOP-.282-i*.083,.378,.301 if i==0 else .217,.031,.013,GOLD)
	if service in ["curios","tea","office"]:
		# Velvet pad and small parts drawer lift the seal into the conversation shot.
		_part(EDGE,TOP+.064,-.056,.448,.128,.37,SHADE)
		_part(EDGE,TOP+.067,.137,.414,.096,.019,OAK)
		_part(EDGE,TOP+.064,.157,.105,.027,.024,BRASS)
		_part(EDGE,TOP+.133,-.056,.46,.019,.381,BRASS)
		_part(EDGE,TOP+RISER-.005,-.056,.438,.01,.36,colors[0])
