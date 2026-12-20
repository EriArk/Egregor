# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Build neutral components once. The gameplay project ships only these meshes,
## the palette/expression shaders and the runtime assembly in portrait.gd.
const Cheeks := preload("portrait/cheeks.gd")
const Locks := preload("portrait/locks.gd")
const Milliner := preload("portrait/milliner.gd")

func bake(folder := "res://chubriki/portrait/") -> int:
	var code := DirAccess.make_dir_recursive_absolute(folder)
	if code != OK:
		push_error("Cannot prepare portraits at %s (%s)" % [folder,error_string(code)])
		return 1
	var errors := 0
	for shape: String in ["soft","heart","round"]:
		errors += _write(folder,shape,Cheeks.mesh(shape))
	for style: String in ["wave","silver","quiff","crop","buns"]:
		errors += _write(folder,style,Locks.new().style(style))
	for hat: String in ["straw","top","band","toque","sage","cap"]:
		errors += _write(folder,hat,Milliner.new().hat(hat))
	errors += _write(folder,"brows",Locks.new().brows())
	errors += _write(folder,"whiskers",Locks.new().whiskers())
	for reading: bool in [true,false]:
		var name := "reading" if reading else "glasses"
		errors += _write(folder,name,Milliner.new().frames(reading))
		errors += _write(folder,name+"_glass",Milliner.new().frames(reading,true))
	return errors

func _write(folder: String, key: String, mesh: ArrayMesh) -> int:
	var code := ResourceSaver.save(mesh,folder.path_join(key+".res"),ResourceSaver.FLAG_COMPRESS)
	print("Portrait %s  v=%d  triangles=%d  %s" % [key, mesh.surface_get_array_len(0),mesh.surface_get_array_index_len(0)/3, error_string(code)])
	return 0 if code==OK else 1
