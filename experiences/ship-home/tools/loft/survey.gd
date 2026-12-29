# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Offline only. Every office gets a plate containing its actual islands and
## potential colonies. The presence of a tile never opens a passenger line.
const Plan := preload("res://scripts/atlas_region_plan.gd")
const Line := preload("res://scripts/frontier_freight.gd")
# Sample the same graded, weathered triangles as the remote landing field.
# The sheltered home island uses the unmodified coast instead.
const Coast := preload("res://scripts/atlas_coast.gd")
const N := 64
const HALF := 1.44
const UID_KEY := "Egregore/Loft/v1/survey"
var coast := Coast.new(true)
var path: String


func cast(plate: Image, tile: Vector2i, land: Dictionary) -> int:
	var dry := 0
	var radius: float = land.radius
	for row in N:
		for col in N:
			var uv := Vector2(col,row)/(N-1.)-Vector2(.5,.5)
			if uv.length_squared()>.255:
				continue
			var h := coast.shore_height(uv*radius*(2.*HALF),radius,land.angle,land.form)
			if h <= Coast.SEA_Y:
				continue
			var grade := .15 + .85 * sqrt(clampf((h-Coast.SEA_Y)/(.50*radius),0.,1.))
			plate.set_pixelv(tile*N+Vector2i(col,row),Color(grade,grade,grade))
			dry += 1
	return dry


func save(resource: Resource, dest: String, uid: String) -> bool:
	return ResourceSaver.save(resource,dest,ResourceSaver.FLAG_COMPRESS)==OK and ResourceSaver.set_uid(dest,uid.sha256_text().left(15).hex_to_int())==OK


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or not args[0].ends_with("/survey.res"):
		push_error("Supply an absolute survey.res output path in scratch")
		quit(2)
		return
	path = args[0]
	var atlas := Plan.Atlas.new()
	var rows := {}
	var offices := {}
	var count := 0
	var largest := 0
	for i in atlas.zones.size():
		if Plan.kind_at(atlas,i,1)!="island":
			continue
		var plan := Plan.new(atlas,i)
		var office := Line.office(atlas,i)
		if not rows.has(office):
			rows[office] = {}
		if plan.settled:
			offices[office] = plan.echoes[0].key
		for index in plan.echoes.size():
			var island := plan.echoes[index]
			if island.kind=="island":
				rows[office][6*i+index] = [island.land,island.habitat.biome]
				count += 1
	print("Coasts ",count," · offices ",offices.size()," · plates ",rows.size())
	if count!=3970 or offices.size()!=58 or rows.size()!=offices.size():
		quit(3)
		return
	var directory := Resource.new()
	var sources := {}
	var addresses := rows.keys()
	addresses.sort_custom(func(a,b):return rows[a].size()<rows[b].size())
	for port: int in addresses:
		var page: Dictionary = rows[port]
		var width := ceili(sqrt(page.size()))
		var plate := Image.create(N*width,N*width,false,Image.FORMAT_L8)
		var slots := {}
		var colors := {}
		largest = maxi(largest,N*width)
		for id: int in page:
			var land: Dictionary = page[id][0]
			@warning_ignore("integer_division")
			var tile := Vector2i(slots.size()%width,slots.size()/width)
			var pad := Coast.PAD_FROM_CENTER/(2.*float(land.radius)*HALF)+Vector2(.5,.5)
			slots[id] = Vector4(tile.x,tile.y,pad.x,pad.y)
			colors[id] = page[id][1]
			if cast(plate,tile,land)<120:
				push_error("Too little land at "+str(id))
				quit(4)
				return
		plate.set_meta("sheets",slots)
		plate.set_meta("biomes",colors)
		plate.set_meta("home",port*6+1)
		plate.resource_name = "Skyharbour / "+atlas.title(port)
		var filename := "plate_%04d.res"%port
		var dest := path.get_base_dir().path_join(filename)
		if not save(plate,dest,UID_KEY+"/"+str(port)):
			quit(5)
			return
		sources[offices[port]] = filename
		print("Plate ",sources.size(),"/",rows.size()," · ",filename," · ",page.size()," coasts · ",N*width," px")
	directory.set_meta("ports",sources)
	directory.resource_name = "Skyharbour / atlas"
	var ok := save(directory,path,UID_KEY)
	print("Loft · surveyed ",count," islands · ",sources.size()," plates · largest ",largest," · saved ",ok)
	quit(0 if ok else 1)
