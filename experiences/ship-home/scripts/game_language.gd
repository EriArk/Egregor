# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local display text only. Never feed translated values back to the account,
## simulation, binding table or saves. Do not globally auto-translate Controls.
const LANGS:=["en","ru","zh_Hans","es","pt_BR","ja"]
const NAMES:=["English","Русский","简体中文","Español","Português (Brasil)","日本語"]
const FILE:="user://language.txt"
static var _code:=""
static var _catalogs:={}
static var _fonts:={}

static func detect(locale:String) -> String:
 var base:=locale.replace("-","_").to_lower().get_slice("_",0)
 return {"zh":"zh_Hans","pt":"pt_BR","es":"es","ru":"ru","ja":"ja"}.get(base,"en")

static func current() -> String:
 if _code.is_empty():
  var saved:=""
  if FileAccess.file_exists(FILE):
   var file:=FileAccess.open(FILE,FileAccess.READ)
   if file and file.get_length()<=32:saved=file.get_as_text().strip_edges()
  _code=saved if saved in LANGS else detect(OS.get_locale())
 return _code

static func choose(index:int) -> bool:
 if index<0 or index>=LANGS.size():return false
 # The updater can read the previous choice while Godot is still running.
 var file:=FileAccess.open(FILE+".tmp",FileAccess.WRITE)
 if not file:return false
 var stored:=file.store_line(LANGS[index])
 file.close()
 if not stored or DirAccess.rename_absolute(FILE+".tmp",FILE)!=OK:
  DirAccess.remove_absolute(FILE+".tmp")
  return false
 _code=LANGS[index]
 _catalogs.clear()
 return true

static func t(source:String,domain:String) -> String:
 var locale:=current()
 if source.is_empty() or locale=="en":return source
 if not _catalogs.has(domain):
  var table:={}
  var path:="res://data/i18n/"+domain+".json"
  var column:=LANGS.find(locale)
  if FileAccess.file_exists(path):
   var rows=JSON.parse_string(FileAccess.get_file_as_string(path))
   if rows is Array:
    for row in rows:
     if row is Array and row.size()==LANGS.size() and row[0] is String and row[column] is String and not row[column].is_empty():
      table[row[0]]=row[column]
  _catalogs[domain]=table
 return _catalogs[domain].get(source,source)

static func daily_catalog(build:int,title:String,lines:Array) -> String:
 var domain:="daily-%d"%build
 var path:="res://data/i18n/"+domain+".json"
 if not FileAccess.file_exists(path):return ""
 var rows=JSON.parse_string(FileAccess.get_file_as_string(path))
 if not rows is Array or rows.size()!=1+lines.size():return ""
 var original:=[title]+lines
 for i in rows.size():
  var row=rows[i]
  if not row is Array or row.size()!=LANGS.size() or row[0]!=original[i]:return ""
  for cell in row:
   if not cell is String or cell.strip_edges().is_empty():return ""
 return domain

static func font_for(locale:String) -> Font:
 if locale not in ["ja","zh_Hans"]:return ThemeDB.fallback_font
 if not _fonts.has(locale):
  var face:=FontVariation.new()
  face.base_font=ThemeDB.fallback_font
  var path:="res://assets/i18n/"+locale+".otf"
  if ResourceLoader.exists(path):face.fallbacks=[load(path)]
  _fonts[locale]=face
 return _fonts[locale]

static func apply_font(view:Control) -> void:
 # A local theme keeps the pilot and settings legible even on a handheld
 # without CJK fonts. Never modify the shared default theme.
 if not view.theme:view.theme=Theme.new()
 view.theme.default_font=font_for(current())

# Measure physical signboards with the actual font, including CJK fallbacks.
static func fit_sign(label: Label3D, value: String, width: float, height: float, ink: Color) -> void:
 label.font = font_for(current())
 label.modulate = ink
 label.text = value
 var pixels := label.font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size)
 label.pixel_size = minf(width / maxf(1., pixels.x), height / maxf(1., pixels.y))
