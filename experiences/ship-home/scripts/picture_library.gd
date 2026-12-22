# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only a resized local copy is referenced by the layout. Source paths never enter a save.
const MAX_BYTES:=32*1024*1024
const LONG_EDGE:=1024
var cache:Dictionary={}

static func valid_key(key:Variant) -> bool:
 return key is String and key.length()==64 and key.is_valid_hex_number(false) and key==key.to_lower()

static func dimensions(bytes:PackedByteArray, ext:String) -> Vector2i:
 if bytes.size()<30:return Vector2i.ZERO
 if ext=="png" and bytes.slice(0,8).hex_encode()=="89504e470d0a1a0a":
  return Vector2i(big32(bytes,16),big32(bytes,20))
 if ext=="webp" and bytes.slice(0,4).get_string_from_ascii()=="RIFF" and bytes.slice(8,12).get_string_from_ascii()=="WEBP":
  match bytes.slice(12,16).get_string_from_ascii():
   "VP8X":return Vector2i(1+(bytes.decode_u32(24)&0xffffff),1+(bytes[27]|bytes[28]<<8|bytes[29]<<16))
   "VP8 ":return Vector2i(bytes.decode_u16(26)&0x3fff,bytes.decode_u16(28)&0x3fff)
   "VP8L":
    var size:=bytes.decode_u32(21)
    return Vector2i((size&0x3fff)+1,((size>>14)&0x3fff)+1)
 if ext in ["jpg","jpeg"] and bytes[0]==255 and bytes[1]==216:
  var i:=2
  while i+8<bytes.size() and bytes[i]==255:
   i+=1
   if bytes[i]==255:continue
   var marker:=bytes[i];i+=1
   var length:=bytes[i]*256+bytes[i+1]
   if length<2 or i+length>bytes.size() or marker==0xda:break
   if marker in [0xc0,0xc1,0xc2] and length>=8:
    return Vector2i(bytes[i+5]*256+bytes[i+6],bytes[i+3]*256+bytes[i+4])
   i+=length
 return Vector2i.ZERO

static func big32(data:PackedByteArray,offset:int) -> int:
 return data[offset]<<24 | data[offset+1]<<16 | data[offset+2]<<8 | data[offset+3]

static func jpeg_orientation(bytes:PackedByteArray) -> int:
 var start:=2
 while start+4<bytes.size() and bytes[start]==255:
  var marker:=bytes[start+1]
  if marker==255:start+=1;continue
  if marker==0xda:break
  var length:=bytes[start+2]*256+bytes[start+3]
  var end:=start+2+length
  if length<2 or end>bytes.size():break
  if marker==0xe1 and length>=16 and bytes.slice(start+4,start+10).hex_encode()=="457869660000":
   var tiff:=StreamPeerBuffer.new();tiff.data_array=bytes.slice(start+10,end)
   var order:=tiff.get_u16()
   if order not in [0x4949,0x4d4d]:return 1
   tiff.big_endian=order==0x4d4d
   if tiff.get_u16()!=42:return 1
   var offset:=tiff.get_u32()
   if offset<8 or offset+2>tiff.get_size():return 1
   tiff.seek(offset)
   var entries:=tiff.get_u16()
   if offset+2+12*entries>tiff.get_size():return 1
   for i in entries:
    tiff.seek(offset+2+12*i)
    if tiff.get_u16()==0x0112 and tiff.get_u16()==3 and tiff.get_u32()==1:return tiff.get_u16()
   return 1
  start=end
 return 1

func import_file(path:String) -> Dictionary:
 var file:=FileAccess.open(path,FileAccess.READ)
 if file==null:return {"error":"Could not open this picture."}
 if file.get_length()>MAX_BYTES:return {"error":"Choose a picture under 32 MB."}
 var bytes:=file.get_buffer(file.get_length());file.close()
 var ext:=path.get_extension().to_lower()
 var size:=dimensions(bytes,ext)
 if size.x<=0 or size.y<=0:return {"error":"Choose a PNG, JPEG or WebP picture."}
 if size.x*size.y>24000000:return {"error":"Choose a picture up to 24 megapixels."}
 var image:=Image.new()
 var result:Error
 match ext:
  "png":result=image.load_png_from_buffer(bytes)
  "webp":result=image.load_webp_from_buffer(bytes)
  _:result=image.load_jpg_from_buffer(bytes)
 if result!=OK or image.get_size()!=size:return {"error":"Could not read this picture."}
 var scale:=minf(1.0,float(LONG_EDGE)/maxi(size.x,size.y))
 if scale<1:image.resize(maxi(1,roundi(size.x*scale)),maxi(1,roundi(size.y*scale)),Image.INTERPOLATE_BILINEAR)
 if ext in ["jpg","jpeg"]:
  var orientation:=jpeg_orientation(bytes)
  if orientation in [3,4]:image.rotate_180()
  elif orientation in [5,6]:image.rotate_90(CLOCKWISE)
  elif orientation in [7,8]:image.rotate_90(COUNTERCLOCKWISE)
  if orientation in [2,4,5,7]:image.flip_x()
 var png:=image.save_png_to_buffer()
 if png.is_empty():return {"error":"Could not prepare this picture."}
 var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(png)
 var key:=hash.finish().hex_encode()
 return {"key":key,"png":png,"image":image}

static func texture_from(image:Image) -> ImageTexture:
 image.generate_mipmaps()
 return ImageTexture.create_from_image(image)

func texture(store:ShipLayoutStore,key:String) -> Texture2D:
 if not valid_key(key):return null
 var path:=store.picture_path(key)
 if cache.has(path):
  var existing:Texture2D=cache[path].get_ref()
  if existing:return existing
 var image:=Image.new()
 if not FileAccess.file_exists(path) or image.load(path)!=OK:return null
 var result:=texture_from(image);cache[path]=weakref(result)
 return result

func persist(store:ShipLayoutStore, picture:Dictionary) -> bool:
 var path:=store.picture_path(picture.key)
 if not FileAccess.file_exists(path):
  if DirAccess.make_dir_recursive_absolute(path.get_base_dir())!=OK:return false
  var tmp:=path+"."+str(Time.get_ticks_usec())+".tmp"
  var file:=FileAccess.open(tmp,FileAccess.WRITE)
  if file==null:return false
  file.store_buffer(picture.png);file.flush()
  var ok:=file.get_error()==OK
  file.close()
  if not ok or DirAccess.rename_absolute(tmp,path)!=OK:
   DirAccess.remove_absolute(tmp);return false
 cache[path]=weakref(picture.texture)
 return true

func discard_unused(store:ShipLayoutStore, discarded:Array, kept:Array) -> void:
 var used:Dictionary={}
 for bay in store.parked.values():
  for r in bay.items:
   if r.has("picture"):used[r.picture]=true
 for r in kept:
  if r.has("picture"):used[r.picture]=true
 for r in discarded:
  if valid_key(r.get("picture")) and not used.has(r.picture):
   var path:=store.picture_path(r.picture)
   if FileAccess.file_exists(path):DirAccess.remove_absolute(path)
   cache.erase(path);used[r.picture]=true
