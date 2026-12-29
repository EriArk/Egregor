# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An optional envelope for a very large local chart. The outer home, owner,
## layout and other inventories remain ordinary JSON. No object deserialization.
## Always subject the decoded chart to the same FrontierLog.read validations.
const FORMAT:="egregore/atlas-deflate/1"
const MAX_JSON:=512*1024
const MAX_BODY:=192*1024

static func unpack(data:Variant)->Variant:
 if not data is Dictionary or not data.has("atlas_format"):return data
 if data.size()!=4 or data.atlas_format!=FORMAT:return null
 var size:Variant=data.get("length")
 if not (size is int or size is float) or not is_finite(size) or size<1 or size>MAX_JSON or size!=int(size):return null
 var text:Variant=data.get("body")
 if not text is String or text.is_empty() or text.length()>MAX_BODY or text.length()%4!=0:return null
 # Detect torn writes before passing a stream to the decoder.
 if data.get("check")!=(str(int(size))+"/"+text).sha256_text():return null
 var raw:=Marshalls.base64_to_raw(text)
 if raw.is_empty() or Marshalls.raw_to_base64(raw)!=text:return null
 var bytes:=raw.decompress(int(size),FileAccess.COMPRESSION_DEFLATE)
 if bytes.size()!=int(size):return null
 var json:=JSON.new()
 var content:=bytes.get_string_from_utf8()
 if content.to_utf8_buffer()!=bytes or json.parse(content)!=OK:return null
 if not json.data is Dictionary or not json.data.has("chart") or json.data.has("atlas_format"):return null
 return json.data

static func pack(chart:Dictionary)->Dictionary:
 var plain:=JSON.stringify(chart).to_utf8_buffer()
 if plain.size()>MAX_JSON or not chart.has("chart") or chart.has("atlas_format"):return {}
 var compressed:=plain.compress(FileAccess.COMPRESSION_DEFLATE)
 # Compare the encoded bytes. The text representation of numbers changes
 # from int to float when they pass through the JSON reader.
 if compressed.is_empty() or compressed.decompress(plain.size(),FileAccess.COMPRESSION_DEFLATE)!=plain:return {}
 var text:=Marshalls.raw_to_base64(compressed)
 if text.length()>MAX_BODY:return {}
 return {"atlas_format":FORMAT,"length":plain.size(),"body":text,
  "check":(str(plain.size())+"/"+text).sha256_text()}
