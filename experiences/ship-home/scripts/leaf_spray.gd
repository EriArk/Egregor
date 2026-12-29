# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same leaf folds and alpha mip chain as tools/atlas_stencils.gd.
## Keep these two small textures lazy and shared with the named gardens.
static var atlas:ImageTexture
static var grass:ImageTexture

static func texture() -> ImageTexture:
 if not atlas:atlas=load("res://assets/islands/atlas_twig.res")
 return atlas

static func blades() -> ImageTexture:
 if not grass:grass=load("res://assets/islands/atlas_blades.res")
 return grass
