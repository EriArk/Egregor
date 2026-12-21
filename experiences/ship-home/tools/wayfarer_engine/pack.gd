# SPDX-License-Identifier: GPL-3.0-or-later
extends "../lantern/pack.gd"

func _save(asset: Resource, key: String) -> bool:
    var path := "res://ready/" + key + ".res"
    var uid := ("Egregore/" + key).sha256_text().left(15).hex_to_int()
    asset.resource_name = "Wayfarer / " + key.get_file()
    DirAccess.make_dir_recursive_absolute(path.get_base_dir())
    return (ResourceSaver.save(asset, path, ResourceSaver.FLAG_COMPRESS) == OK
        and ResourceSaver.set_uid(path, uid) == OK)

func _atlas(label:String, size:Vector2i, format:Image.Format, crop:Rect2i) -> bool:
    var data:=FileAccess.get_file_as_bytes("res://lit/"+label+".raw")
    var atlas:=Image.create_from_data(size.x,size.y,false,format,data)
    if not atlas or atlas.is_empty():return false
    var section:=atlas.get_region(crop)
    section.generate_mipmaps()
    return _save(section,"wayfarer_engine/"+label)

func _initialize() -> void:
    # Lantern stores seven equirectangular views. The third is centred in
    # the saucer at (0,1.47,1.7). Keep only that view and the room's 13 m
    # contact patch at the shared 48 pixels/metre sampling density.
    if not _atlas("radiance",Vector2i(512,1792),Image.FORMAT_RGB8,Rect2i(0,512,512,256)) or not _atlas("contacts",Vector2i(2048,2048),Image.FORMAT_RG8,Rect2i(936,168,624,624)):
        push_error("Could not extract the pressure deck lighting")
        quit(1)
        return
    var done := 0
    for file in DirAccess.get_files_at("res://lit/wayfarer_engine"):
        if file.ends_with(".bin") and file!="probe_rig.bin":
            if not _asset("wayfarer_engine/" + file.get_basename()):
                push_error("Could not pack " + file)
                quit(1)
                return
            done += 1
    quit(0 if done else 1)
