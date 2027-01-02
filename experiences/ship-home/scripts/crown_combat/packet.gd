# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A full Crown and a four-person arsenal can otherwise crowd the host
## frame. Keep the existing JSON validator on both paths. Only one layer,
## bounded text, no object deserialization and no omitted receipts.
const MAX_RAW := 32768
const MAX_TEXT := 7800


static func compact(frame: Dictionary, at: int, garden := false) -> Dictionary:
	var raw := JSON.stringify(frame).to_utf8_buffer()
	if raw.size() <= at or raw.size() > MAX_RAW: return frame
	var text := Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))
	if text.length()+120 >= raw.size() or text.length()>MAX_TEXT: return frame
	var row := {"packed":text,"bytes":raw.size()}
	# CrewExpedition reads these two fields to pace its independent feed.
	if garden:
		row.n=frame.n
		row.o=[]
	return row


static func expand(data: Dictionary, garden := false) -> Dictionary:
	if not data.has("packed"): return data
	var length: Variant = data.get("bytes")
	if not (length is int or length is float) or not is_finite(length) or length<1 or length>MAX_RAW or int(length)!=length:
		return {}
	if data.size()!=(4 if garden else 2) or garden and (not data.get("n") is Array or data.get("o")!=[]): return {}
	var text: Variant = data.packed
	if not text is String or text.length()>MAX_TEXT or text.length()<4 or text.length()%4!=0: return {}
	var bytes := Marshalls.base64_to_raw(text)
	if bytes.is_empty(): return {}
	var plain := bytes.decompress(int(length),FileAccess.COMPRESSION_DEFLATE)
	if plain.size()!=length: return {}
	var frame: Variant = JSON.parse_string(plain.get_string_from_utf8())
	if not frame is Dictionary or frame.has("packed"): return {}
	if garden:
		if not frame.get("n") is Array or data.n.size()!=5 or frame.n.size()!=5: return {}
		for i in 5:
			if data.n[i]!=frame.n[i]: return {}
	return frame
