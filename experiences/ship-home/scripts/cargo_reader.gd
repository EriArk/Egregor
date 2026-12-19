# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Flash-sized spatial compression board. Only the end cap shows after seating.
const Art=preload("interior.gd")
const PCB=Color("126a67")
const CHIP=Color("122e3a")
const CRYSTAL=Color("6bfae5")
const GOLD=Color("edb862")
var board:=Node3D.new()
var led:MeshInstance3D
var animation:Tween
var art:ShipInterior

func build(cargo:Node3D,builder:ShipInterior):
 art=builder
 var slot:=Node3D.new()
 cargo.add_child(slot)
 slot.position=Vector3(.55,1.08,.51)
 art.faceplate(slot,Vector3.ZERO,Vector2(.34,.108),.018,Art.TRIM)
 art.faceplate(slot,Vector3(-.018,0,.007),Vector2(.229,.058),.009,Art.NIGHT)
 for x in [-.149,.15]:art.box(slot,Vector3(x,0,.011),Vector3(.009,.034,.008),Art.BRASS)
 led=art.box(slot,Vector3(.12,0,.013),Vector3(.018,.036,.008),Art.LAMP,false,true)
 slot.add_child(board)
 art.box(board,Vector3(0,0,-.069),Vector3(.198,.008,.134),PCB)
 for i in 18:
  art.box(board,Vector3((i-8.5)*.01,.005,-.127),Vector3(.006,.002,.018),GOLD)
 for i in [-1,1]:
  for j in 4:
   var x:float=i*(.033+j*.014)
   art.box(board,Vector3(x,.005,-.097),Vector3(.002,.002,.041),GOLD)
   art.box(board,Vector3(x,.008,-.047),Vector3(.009,.008,.021),CHIP)
  art.cylinder(board,Vector3(.066*i,.008,-.080),.019,.007,GOLD)
  art.cylinder(board,Vector3(.066*i,.014,-.080),.014,.015,CRYSTAL,.006)
 art.box(board,Vector3(0,.010,-.071),Vector3(.055,.011,.056),CHIP)
 art.box(board,Vector3(0,.017,-.071),Vector3(.030,.005,.03),Art.COPPER)
 art.faceplate(board,Vector3.ZERO,Vector2(.222,.049),.008,Art.TRIM)
 art.box(board,Vector3(0,0,.007),Vector3(.095,.006,.007),Art.BRASS)
 art.batch_static(board)
 board.position=Vector3(-.018,0,.018)
 board.hide()

func sync(online:bool):
 if board.visible!=online:
  if animation:animation.kill()
  board.position.z=.018;board.rotation.x=0.
 board.visible=online
 led.material_override=art.material(CRYSTAL if online else Color("ffa44f"),true)

func insert():
 if animation:animation.kill()
 board.position.z=.164
 board.rotation.x=.46
 animation=board.create_tween()
 animation.tween_property(board,"rotation:x",0.,.23)
 animation.tween_property(board,"position:z",.018,.37).set_trans(Tween.TRANS_SINE)
