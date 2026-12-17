# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single tile for the field, the atmospheric shell and the view below the sea.
## Generated once, before the first staged frame. No readback or per-frame upload.
static var tile:ImageTexture
static var samples:Image

static func texture() -> ImageTexture:
 if not tile:
  var noise:=FastNoiseLite.new()
  noise.seed=7349
  noise.frequency=.033
  noise.fractal_octaves=5
  var map:=noise.get_seamless_image(256,256,false,false,.16)
  map.generate_mipmaps()
  samples=map
  tile=ImageTexture.create_from_image(map)
 return tile
