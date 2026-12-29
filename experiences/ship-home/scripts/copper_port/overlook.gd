# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The open side of the observation deck looks past the freight loop,
## with the actual OuterPort on the right. These are sky models only.
const SKY := preload("res://shaders/copper_port/orchard.gdshader")
const GLOBE := Vector3(-112.,79.,-238.)
const HUE := {
	"orchard": Color("bad657"), "ember": Color("f29358"), "fen": Color("8ad791"),
	"reed": Color("6ddeb5"), "prism": Color("d29ce1"), "autumn": Color("f4b448"),
	"steppe": Color("e4ce77")
}
var world: MeshInstance3D
var sunward: MeshInstance3D
var evening: MeshInstance3D
var _clouds: ShaderMaterial
var _phase := .0


func _orb(parent: Node3D, map: Texture2D, radius: float, pigment: Color, moon: bool) -> MeshInstance3D:
	var surface := SphereMesh.new()
	surface.radius = 1.
	surface.height = 2.
	surface.radial_segments = 18 if moon else 44
	surface.rings = 8 if moon else 21
	var planet := MeshInstance3D.new()
	planet.mesh = surface
	planet.scale = Vector3.ONE * radius
	planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = SKY
	mat.set_shader_parameter(&"surface",Vector3(pigment.r,pigment.g,pigment.b))
	mat.set_shader_parameter(&"moon",moon)
	mat.set_shader_parameter(&"seed",fposmod(_phase+radius*.031,1.))
	mat.set_shader_parameter(&"tides",map)
	planet.material_override = mat
	parent.add_child(planet)
	return planet


func mount(parent: Node3D, image: Image, biome: String, variation: float) -> void:
	_phase = variation
	var map := ImageTexture.create_from_image(image)
	world = _orb(parent,map,49.,HUE.get(biome,HUE.orchard),false)
	world.name = "Garden"
	world.position = GLOBE
	_clouds = world.material_override
	sunward = _orb(parent,map,10.7,Color("ffd0a1"),true)
	sunward.name = "OchreMoon"
	evening = _orb(parent,map,6.7,Color("bce4fa"),true)
	evening.name = "IceMoon"


func turn(time: float) -> void:
	var t := time*.016 + _phase*TAU
	_clouds.set_shader_parameter(&"spin",fposmod(time*.00127,50.))
	sunward.position = Vector3(-112.+4.*cos(t),8.+4.*sin(t),-185.)
	evening.position = Vector3(-37.+6.*cos(t*1.31),72.+5.*sin(t*1.31),-209.)
