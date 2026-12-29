# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Copy this folder to a disposable Godot 4.7.2 project. Run headlessly
## with --script res://bake.gd -- /absolute/output then copy only the
## baked models to res://assets/frontier/geode_life/ in the game.
const Banks = preload("banks.gd")
const Gardens = preload("gardens.gd")
var errors := 0
var output: String


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Supply an existing output directory")
		quit(1)
		return
	output=args[0]
	for id in ["fen","orchard","prism","ember","reed","steppe","autumn"]:
		var bank:=Banks.new()
		bank.call(id)
		_pack(id,bank.mesh(id))
	for id in ["fern","shelves","pendant","floats","star","lily","moth","skimmer"]:
		var part:=Gardens.new()
		if id in ["moth","skimmer"]:
			part.pollinator(id=="skimmer")
		else:
			part.call(id)
		_pack(id,part.mesh(id))
	quit(int(errors!=0))


func _pack(id: String, mesh: ArrayMesh) -> void:
	var file := output.path_join(id+".res")
	var uid := ("Aquifer/Spore/01/"+id).sha256_text().left(15).hex_to_int()
	var faces := mesh.get_faces()
	var radius := .0
	for i in range(0,faces.size(),3):
		if (faces[i+1]-faces[i]).cross(faces[i+2]-faces[i]).length_squared() < .0000000000001:
			push_error(id+" collapsed triangle "+str(i/3))
			errors+=1
	for p in faces:
		radius=maxf(radius,Vector2(p.x,p.z).length())
	if ResourceSaver.save(mesh,file,ResourceSaver.FLAG_COMPRESS)!=OK or ResourceSaver.set_uid(file,uid)!=OK:
		push_error("Cannot save "+id)
		errors+=1
	print(id," · ",faces.size()/3," triangles · ",radius," radius · ",mesh.get_aabb())
