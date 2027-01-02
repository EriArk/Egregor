# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One verified, local copy of a fully validated pre-tariff home. This is
## the whole document, including pending settlements and associated cargo.
## No automatic restoration. A later import may be another 86 home.
const REVISION := 1
const SUFFIX := ".pre-88"
var _path := ""
var _home := PackedByteArray()

func remember(path: String, source: FileAccess) -> bool:
	source.seek(0)
	_home = source.get_buffer(source.get_length())
	_path = path
	return not _home.is_empty() and _home.size() == source.get_length()

func _same(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_length() == _home.size() and f.get_buffer(_home.size()) == _home

func preserve(current: String) -> bool:
	if _path.is_empty():
		return true
	# A different captain or a concurrent write must never be overwritten.
	if _path != current or _home.is_empty() or not _same(current):
		return false
	var backup := current + SUFFIX
	if FileAccess.file_exists(backup) and not _same(backup):
		backup += "." + _home.hex_encode().sha256_text()
	if FileAccess.file_exists(backup):
		return _same(backup)
	var temp := backup + ".tmp"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if not f:
		return false
	f.store_buffer(_home)
	f.flush()
	var result := f.get_error()
	f.close()
	if result != OK or not _same(temp) or FileAccess.file_exists(backup):
		return false
	return DirAccess.rename_absolute(temp, backup) == OK and _same(backup)
