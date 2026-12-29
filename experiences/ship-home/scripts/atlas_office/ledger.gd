# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only the marks are durable. Content comes from the owner's validated chart.
## Keep these indices append-stable. One 14-bit Atlas address and ten marks fit
## exactly in three bytes. No profile, text, transient route or generation clock.
enum {LETTER, SIGNAL, RUINS, DISPATCH, LAW, COAST, LEVELS, RETURN, GUIDE, PASSAGE, COUNT}
const FIRST := 24
const MASK := (1 << COUNT) - 1
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
var records: Dictionary[int, int] = {}


func empty() -> bool:
	return records.is_empty()


func has(id: int, job: int) -> bool:
	return job >= 0 and job < COUNT and bool(int(records.get(id, 0)) & (1 << job))


func payload() -> String:
	var ids := records.keys()
	ids.sort()
	var raw := PackedByteArray()
	raw.resize(3 * ids.size())
	for i in ids.size():
		var id := int(ids[i])
		var word := (id << COUNT) | records[id]
		raw.encode_u16(i * 3, word & 65535)
		raw[3 * i + 2] = word >> 16
	return Marshalls.raw_to_base64(raw)


# Never reconstruct terrain, a cave mesh, a crew or a flight at load time.
# The two styles that depend on earlier echoes use the same small regional plan
# as the album. Checked partial studies and pending passengers are not results.
static func supports(book, id: int, job: int, history := false) -> bool:
	if id < FIRST or id >= book.LIMIT or id >= (1 << (24 - COUNT)) or job < 0 or job >= COUNT:
		return false
	var region := floori(id / 6.0)
	var port := region * 6
	var atlas = book.catalogue()
	var kind: String = book.Plan.kind_at(atlas, region, id % 6)
	if job in [RUINS, LAW, LEVELS]:
		if kind != "relic" or book.studies.get(id, 0) != 63:
			return false
		if job == RUINS:
			return true
		var entry: Dictionary = book.Plan.new(atlas, region).echoes[id % 6]
		return entry.style == "excavation" if job == LAW else entry.decks > 1
	if kind != "island":
		return false
	var supper: bool = book.suppers.phase(id) == book.Suppers.SHARED
	var tide: bool = book.tides.phase(id) in [book.Tides.GATHERED, book.Tides.NURSERY]
	var start := int(book.passengers.records.get(id, -1))
	var local: bool = start >= FIRST and start != id and floori(start / 6.0) == region
	match job:
		LETTER:
			return supper
		SIGNAL:
			return tide and (book.springs.value(id) == book.Springs.BOTH or book.album.includes(id))
		DISPATCH:
			return supper and start >= FIRST and start != id
		COAST:
			return tide or book.album.includes(id)
		RETURN:
			return tide and book.studies.get(port + 2, 0) == 63
		GUIDE:
			return local and book.springs.value(id) == book.Springs.BOTH
		PASSAGE:
			# A replacement keeps the earlier plate on file. Only the current
			# regular stop can be printed or offered as an active connection.
			if not tide or not local or start != port or atlas.zones[region] < 0:
				return false
			var line: int = book.berths.line(port)
			return line == id or (history and line >= FIRST)
	return false


func restore(book, data: Variant) -> bool:
	if not data is String or data.is_empty() or data.length() % 4 != 0 or data.length() > 4 * (book.LIMIT - FIRST):
		return false
	for ch in data:
		if not ALPHABET.contains(ch):
			return false
	var raw := Marshalls.base64_to_raw(data)
	if raw.size() != 3 * (data.length() >> 2) or Marshalls.raw_to_base64(raw) != data:
		return false
	var fresh: Dictionary[int, int] = {}
	var last := FIRST - 1
	for at in range(0, raw.size(), 3):
		var word := raw.decode_u16(at) | (int(raw[at + 2]) << 16)
		var id := word >> COUNT
		var flags := word & MASK
		if id <= last or id >= book.LIMIT or flags == 0:
			return false
		for job in COUNT:
			if flags & (1 << job) and not supports(book, id, job, true):
				return false
		fresh[id] = flags
		last = id
	records = fresh
	return true
