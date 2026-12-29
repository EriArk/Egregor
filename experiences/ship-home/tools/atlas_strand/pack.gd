# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## GODOT --headless --script res://pack.gd -- /path/to/NEW.rgb /path/to/sediment.res
## Use an empty Godot project to avoid importing unrelated assets.

const WIDTH := 512

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].is_absolute_path() or not args[1].is_absolute_path() \
			or FileAccess.file_exists(args[1]) or not args[1].ends_with(".res"):
		quit(2)
		return
	var data := FileAccess.get_file_as_bytes(args[0])
	if data.size()!=WIDTH*WIDTH*3:
		quit(3)
		return
	var src := Image.create_from_data(WIDTH,WIDTH,false,Image.FORMAT_RGB8,data)
	src.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	# Colour subsampling would bleed shell coverage into neighbouring stones.
	texture.create_from_image(src,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	if ResourceSaver.save(texture,args[1])!=OK:
		quit(4)
		return
	var verified := load(args[1]) as Texture2D
	if not verified or not verified.get_image().has_mipmaps() \
			or verified.get_image().get_data()!=src.get_data():
		quit(5)
		return
	print("Packed tide mark ",verified.get_size()," ",verified.get_image().get_mipmap_count()," mips")
	quit(0)
